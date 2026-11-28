import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/native.dart';

/// Отметка «устройство на связи» для родителя: документ devices/{uid}.
/// Пишется только пока включён хотя бы один режим (готовность к прослушиванию
/// или мониторинг звуков), раз в минуту. Это экономит бесплатную квоту Firestore.
/// Вместе с отметкой уходит заряд батареи: родителю видно, что телефон скоро сядет.
class Presence {
  Presence._();
  static final Presence instance = Presence._();

  static const Duration interval = Duration(seconds: 60);

  final ValueNotifier<bool> online = ValueNotifier(true);
  bool ready = false;
  bool inSession = false;
  bool monitoring = false;
  Timer? _timer;

  void update({bool? ready, bool? inSession, bool? monitoring}) {
    if (ready != null) this.ready = ready;
    if (inSession != null) this.inSession = inSession;
    if (monitoring != null) this.monitoring = monitoring;
    _tick();
    final active = this.ready || this.inSession || this.monitoring;
    if (active && _timer == null) {
      _timer = Timer.periodic(interval, (_) => _tick());
    } else if (!active) {
      _timer?.cancel();
      _timer = null;
    }
  }

  /// Выключить всё сразу (выход из аккаунта).
  Future<void> clear() async {
    ready = false;
    inSession = false;
    monitoring = false;
    _timer?.cancel();
    _timer = null;
    await _tick();
  }

  Future<void> _tick() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    final bat = await Native.battery();
    try {
      await FirebaseFirestore.instance
          .collection('devices')
          .doc(u.uid)
          .set({
        'ready': ready,
        'inSession': inSession,
        'monitoring': monitoring,
        'lastSeen': FieldValue.serverTimestamp(),
        if (bat != null) 'battery': bat.level,
        if (bat != null) 'charging': bat.charging,
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 8));
      online.value = true;
    } catch (_) {
      // Без сети запись ставится в очередь Firestore и уйдёт позже.
      online.value = false;
    }
  }
}
