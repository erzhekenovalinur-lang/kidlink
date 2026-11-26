import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/native.dart';
import 'presence.dart';
import 'repo.dart';
import 'sound_monitor.dart';
import 'webrtc_session.dart';

/// Вся логика телефона ребёнка: «готовность», входящие запросы,
/// приём или отклонение, сам сеанс. Один экземпляр на приложение.
class ChildController extends ChangeNotifier {
  ChildController._() {
    // Два режима с микрофоном одновременно не поддерживаются.
    MonitorController.instance.liveListenActive = () => ready || busy;
  }
  static final ChildController instance = ChildController._();

  static const _idleText = 'Готов к сеансу. Микрофон выключен.';
  static const _activeText = 'Идёт аудиосеанс. Микрофон ВКЛЮЧЁН.';

  bool ready = false;
  bool busy = false; // идёт сеанс
  String? error;
  String? pendingSessionId;
  ValueNotifier<bool> get online => Presence.instance.online;

  ChildAudioSession? _audio;
  String? _activeId;
  bool _ending = false;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _reqSub;
  Timer? _permTimer;

  Future<void> startReady() async {
    if (ready) return;
    error = null;
    if (MonitorController.instance.running) {
      error = 'Сначала выключите мониторинг звуков: два режима с микрофоном '
          'одновременно не поддерживаются.';
      notifyListeners();
      return;
    }
    final mic = await Permission.microphone.status;
    if (!mic.isGranted) {
      error = 'Нужно разрешение на микрофон (экран «Разрешения»).';
      notifyListeners();
      return;
    }
    // Без уведомления ребёнок не увидит, что приложение готово и микрофон может включиться.
    final notif = await Permission.notification.status;
    if (!notif.isGranted) {
      error = 'Нужно разрешение на уведомления: по нему ребёнок видит состояние '
          'микрофона (экран «Разрешения»).';
      notifyListeners();
      return;
    }
    try {
      await Native.startService(_idleText);
    } catch (e) {
      error = 'Не удалось запустить фоновый сервис: $e';
      notifyListeners();
      return;
    }
    ready = true;
    final uid = FirebaseAuth.instance.currentUser!.uid;
    Presence.instance.update(ready: true);
    _reqSub = FirebaseFirestore.instance
        .collection('sessions')
        .where('childUid', isEqualTo: uid)
        .where('status', isEqualTo: 'requested')
        .snapshots()
        .listen(_onRequests, onError: (Object e) {
      error = 'Нет связи с сервером: $e';
      notifyListeners();
    });
    notifyListeners();
  }

  void _onRequests(QuerySnapshot<Map<String, dynamic>> snap) {
    String? found;
    for (final doc in snap.docs) {
      final ts = doc.data()['createdAt'];
      if (ts is Timestamp &&
          DateTime.now().difference(ts.toDate()).inSeconds > 120) {
        continue; // старый запрос
      }
      found = doc.id;
      break;
    }
    if (busy) return;
    if (found != pendingSessionId) {
      pendingSessionId = found;
      if (found != null) {
        Native.alert('KidLink',
            'Родитель просит подключиться к аудио. Откройте приложение, чтобы принять или отклонить.');
      } else {
        Native.cancelAlert();
      }
      notifyListeners();
    }
  }

  Future<void> accept() async {
    final id = pendingSessionId;
    if (id == null || busy) return;
    pendingSessionId = null;
    busy = true;
    error = null;
    _activeId = id;
    notifyListeners();
    await Native.cancelAlert();
    try {
      await Native.updateService(_activeText);
      final a = ChildAudioSession(id);
      _audio = a;
      a.onFatal = (reason) {
        endSession(reason);
      };
      a.onRemoteEnded = () {
        endSession('remote', notifyRemote: false);
      };
      await a.start();
      _permTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
        final s = await Permission.microphone.status;
        if (!s.isGranted) endSession('mic_permission_lost');
      });
      Presence.instance.update(inSession: true);
    } catch (e) {
      error = 'Не удалось начать сеанс: $e';
      await endSession('error');
    }
    notifyListeners();
  }

  Future<void> decline() async {
    final id = pendingSessionId;
    if (id == null) return;
    pendingSessionId = null;
    notifyListeners();
    await Native.cancelAlert();
    await Repo.declineSession(id);
  }

  /// Завершение сеанса: микрофон выключается в любом случае.
  Future<void> endSession(String reason, {bool notifyRemote = true}) async {
    if (!busy || _ending) return;
    _ending = true;
    _permTimer?.cancel();
    final a = _audio;
    _audio = null;
    await a?.dispose();
    final id = _activeId;
    _activeId = null;
    if (id != null) {
      if (notifyRemote) {
        await Repo.endSession(id, reason);
      } else {
        await Repo.purgeSignaling(id);
      }
    }
    busy = false;
    _ending = false;
    if (ready) await Native.updateService(_idleText);
    Presence.instance.update(inSession: false);
    notifyListeners();
  }

  Future<void> stopReady() async {
    if (busy) await endSession('child_stopped');
    await _reqSub?.cancel();
    _reqSub = null;
    _permTimer?.cancel();
    ready = false;
    pendingSessionId = null;
    await Native.cancelAlert();
    await Native.stopService();
    Presence.instance.update(ready: false, inSession: false);
    notifyListeners();
  }
}
