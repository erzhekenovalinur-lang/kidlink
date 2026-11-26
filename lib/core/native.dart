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

  static Future<void> openBatterySettings() => _soft('openBatterySettings');

  static Future<void> _soft(String method, [Map<String, dynamic>? args]) async {
    try {
      await _ch.invokeMethod<void>(method, args);
    } on PlatformException catch (_) {
    } on MissingPluginException catch (_) {}
  }
}
