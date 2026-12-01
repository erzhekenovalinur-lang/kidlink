import 'package:flutter/services.dart';

/// Мост к Android-коду (MainActivity.kt / MicService.kt).
class Native {
  static const MethodChannel _ch = MethodChannel('kidlink/native');

  /// Запускает foreground-сервис с типом microphone.
  /// Бросает исключение, если Android не разрешил запуск.
  static Future<void> startService(String text) =>
      _ch.invokeMethod<void>('startService', {'text': text});

  static Future<void> updateService(String text) =>
      _soft('updateService', {'text': text});

  static Future<void> stopService() => _soft('stopService');

  static Future<void> alert(String title, String text) =>
      _soft('alert', {'title': title, 'text': text});

  static Future<void> cancelAlert() => _soft('cancelAlert');

  /// Заряд батареи: (уровень 0..100, заряжается). null, если Android не сообщил.
  static Future<({int level, bool charging})?> battery() async {
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('battery');
      final level = m?['level'];
      if (level is! int) return null;
      return (level: level.clamp(0, 100), charging: m?['charging'] == true);
    } on PlatformException catch (_) {
      return null;
    } on MissingPluginException catch (_) {
      return null;
    }
  }

  static Future<void> openBatterySettings() => _soft('openBatterySettings');

  /// Не гасить экран (экран «Зарядка»: ребёнок двигается и не касается телефона).
  static Future<void> keepScreenOn(bool on) => _soft('keepScreenOn', {'on': on});

  static Future<void> _soft(String method, [Map<String, dynamic>? args]) async {
    try {
      await _ch.invokeMethod<void>(method, args);
    } on PlatformException catch (_) {
    } on MissingPluginException catch (_) {}
  }
}
