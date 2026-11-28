import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import 'presence.dart';
import 'repo.dart';

/// Класс с наибольшей уверенностью в текущем окне (для экрана отладки).
class TopClass {
  TopClass(this.label, this.score);
  final String label;
  final double score;
}

/// Мониторинг звуков на телефоне ребёнка (сторона Dart).
///
/// Захват микрофона и нейросеть работают в Android-сервисе (SoundMonitorService.kt).
/// Сюда приходят только события и служебные данные, звук в Dart не попадает.
/// Событие уходит родителю через Firestore только если распознано реально:
/// единственное исключение - кнопка «тестовое событие», оно помечено isTest.
class MonitorController extends ChangeNotifier {
  MonitorController._();
  static final MonitorController instance = MonitorController._();

  static const MethodChannel _method = MethodChannel('kidlink/monitor');
  static const EventChannel _events = EventChannel('kidlink/monitor/events');

  /// Подсказка из ChildController: идёт ли режим живого прослушивания.
  bool Function()? liveListenActive;

  bool running = false;
  String? error;
  String? modelInfo;
  List<String> unmatched = const [];
  List<TopClass> top = const [];
  String? lastEventLabel;
  DateTime? lastEventTime;
  int sentCount = 0;
  String? sendError;

  String? _parentUid;
  String? _errorCode; // код ошибки от сервиса, которую он может потом снять ('silent')
  String? _codedErrorText;
  String _modelVersion = 'unknown';
  bool _starting = false;
  String? _stoppedWhileStarting; // сервис мог остановиться, пока start() ещё не вернулся
  StreamSubscription<dynamic>? _sub;

  /// Включить мониторинг. Вызывать только по нажатию пользователя при видимом приложении.
  Future<void> start() async {
    if (running) return;
    error = null;
    sendError = null;
    notifyListeners();

    if (liveListenActive?.call() == true) {
      error = 'Сначала выключите «готовность» к живому прослушиванию: '
          'два режима с микрофоном одновременно не поддерживаются.';
      notifyListeners();
      return;
    }
    if (!(await Permission.microphone.status).isGranted) {
      error = 'Нужно разрешение на микрофон (экран «Разрешения»).';
      notifyListeners();
      return;
    }
    // Без уведомления режим был бы невидим для ребёнка, поэтому не запускаем.
    if (!(await Permission.notification.status).isGranted) {
      error = 'Нужно разрешение на уведомления: по нему ребёнок видит, что '
          'микрофон включён (экран «Разрешения»).';
      notifyListeners();
      return;
    }
    try {
      final link = await Repo.getChildLink();
      if (link == null) {
        error = 'Телефон не привязан к родителю.';
        notifyListeners();
        return;
      }
      _parentUid = link.parentUid;
    } catch (e) {
      error = 'Не удалось прочитать привязку: $e';
      notifyListeners();
      return;
    }

    _attach();
    _starting = true;
    _stoppedWhileStarting = null;
    try {
      final info = await _method.invokeMapMethod<String, dynamic>('start');
      _applyInfo(info);
      if (_stoppedWhileStarting != null) {
        // Сервис успел сообщить об остановке (например, не открылся микрофон).
        error = _stoppedWhileStarting!.isEmpty ? 'Мониторинг не запустился.' : _stoppedWhileStarting;
        await _detach();
      } else {
        running = true;
        Presence.instance.update(monitoring: true);
      }
    } on PlatformException catch (e) {
      error = _explain(e);
      await _detach();
    } on MissingPluginException {
      error = 'Нативный модуль мониторинга не найден (проверьте сборку Android).';
      await _detach();
    } finally {
      _starting = false;
    }
    notifyListeners();
  }

  Future<void> stop() async {
    try {
      await _method.invokeMethod<void>('stop');
    } on PlatformException catch (_) {
    } on MissingPluginException catch (_) {}
    await _markStopped();
  }

  /// Вызывать при открытии экрана ребёнка: если сервис уже работает
  /// (например, пересоздалась Activity), подключаемся к нему.
  Future<void> syncState() async {
    try {
      final info = await _method.invokeMapMethod<String, dynamic>('status');
      final isRunning = info?['running'] == true;
      if (isRunning && !running) {
        final link = await Repo.getChildLink();
        if (link == null) {
          await stop();
          return;
        }
        _parentUid = link.parentUid;
        _applyInfo(info);
        _attach();
        running = true;
        Presence.instance.update(monitoring: true);
        notifyListeners();
      } else if (!isRunning && running) {
        await _markStopped();
      }
    } on PlatformException catch (_) {
    } on MissingPluginException catch (_) {}
  }

  /// ТЕСТОВОЕ событие для проверки доставки до родителя. Помечено isTest и типом
  /// 'test' (правила Firestore не пропустят иначе), показывается как «ТЕСТ».
  Future<void> sendTestEvent() async {
    sendError = null;
    try {
      final link = await Repo.getChildLink();
      if (link == null) throw StateError('нет привязки');
      await Repo.createEvent(
        parentUid: link.parentUid,
        type: 'test',
        label: 'Тестовое событие (кнопка в приложении ребёнка)',
        confidence: 0,
        modelVersion: 'test',
        isTest: true,
      ).timeout(const Duration(seconds: 10));
    } catch (e) {
      sendError = 'Тестовое событие не отправлено: $e';
    }
    notifyListeners();
  }

  // ---------- внутреннее ----------

  void _applyInfo(Map<String, dynamic>? info) {
    if (info == null) return;
    modelInfo = info['model'] as String?;
    _modelVersion = (info['modelVersion'] as String?) ?? 'unknown';
    final um = info['unmatched'];
    unmatched = um is List ? um.map((e) => e.toString()).toList() : const [];
  }

  void _attach() {
    _sub ??= _events.receiveBroadcastStream().listen(_onNative, onError: (Object e) {
      error = 'Ошибка канала событий: $e';
      notifyListeners();
    });
  }

  Future<void> _detach() async {
    await _sub?.cancel();
    _sub = null;
  }

  Future<void> _markStopped() async {
    await _detach();
    running = false;
    top = const [];
    Presence.instance.update(monitoring: false);
    notifyListeners();
  }

  void _onNative(dynamic raw) {
    if (raw is! Map) return;
    final m = Map<String, dynamic>.from(raw);
    switch (m['kind']) {
      case 'event':
        _sendRealEvent(m);
        break;
      case 'top':
        final items = m['items'];
        if (items is List) {
          top = items
              .whereType<Map>()
              .map((e) => TopClass(e['label'].toString(), (e['score'] as num).toDouble()))
              .toList();
          notifyListeners();
        }
        break;
      case 'state':
        if (m['running'] == false) {
          final reason = (m['reason'] as String?) ?? '';
          if (_starting) {
            _stoppedWhileStarting = reason;
          } else if (running) {
            if (reason.isNotEmpty && reason != 'Мониторинг выключен.') error = reason;
            _markStopped();
          }
        }
        break;
      case 'error':
        error = (m['message'] as String?) ?? 'Ошибка мониторинга';
        _errorCode = m['code'] as String?;
        _codedErrorText = error;
        notifyListeners();
        break;
      case 'error_cleared':
        // Например, микрофон снова отдаёт звук: снимаем только ту ошибку, которую сняли в сервисе,
        // и только если её не сменила другая.
        if (_errorCode != null && _errorCode == m['code'] && error == _codedErrorText) {
          error = null;
          _errorCode = null;
          _codedErrorText = null;
          notifyListeners();
        }
        break;
    }
  }

  void _sendRealEvent(Map<String, dynamic> m) {
    final parent = _parentUid;
    if (parent == null) return;
    final type = m['type'] as String;
    final label = m['label'] as String;
    final conf = (m['confidence'] as num).toDouble().clamp(0.0, 1.0);
    lastEventLabel = label;
    lastEventTime = DateTime.now();
    notifyListeners();
    // Firestore сам ставит запись в очередь, если сети нет, и отправит позже.
    Repo.createEvent(
      parentUid: parent,
      type: type,
      label: label,
      confidence: conf,
      modelVersion: _modelVersion,
    ).then((_) {
      sentCount++;
      notifyListeners();
    }, onError: (Object e) {
      sendError = 'Событие не отправлено: $e';
      notifyListeners();
    });
  }

  String _explain(PlatformException e) {
    switch (e.code) {
      case 'model_missing':
        return 'В приложении нет файла модели. Положите yamnet.tflite и '
            'yamnet_class_map.csv в android/app/src/main/assets/models/ (см. README, '
            'tools/fetch_model.sh) и пересоберите. Без модели мониторинг не запускается.';
      case 'labels_missing':
        return 'Нет файла yamnet_class_map.csv в assets/models/. Мониторинг не запущен.';
      case 'model_bad_input':
      case 'model_bad_output':
        return 'Файл модели не подходит: ${e.message}';
      case 'mic_permission':
        return 'Нет разрешения на микрофон.';
      case 'notifications_disabled':
        return 'Уведомления KidLink выключены в настройках телефона. По уведомлению '
            'ребёнок видит, что микрофон включён, поэтому без него режим не запускается.';
      case 'audio_init_failed':
        return 'Не удалось открыть микрофон: ${e.message}';
      case 'fgs_failed':
        return 'Android не разрешил фоновый сервис: ${e.message}';
      default:
        return e.message ?? e.code;
    }
  }
}
