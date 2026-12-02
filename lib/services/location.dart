import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

/// Где был телефон ребёнка, когда он нажал «Нужна помощь».
class HelpLocation {
  const HelpLocation({required this.lat, required this.lng, required this.accuracy, required this.at});
  final double lat;
  final double lng;

  /// Точность в метрах (радиус, в котором телефон почти наверняка находится).
  final double accuracy;

  /// Когда телефон определил это место (у последнего известного места может быть давно).
  final DateTime at;
}

/// Местоположение только для сигнала «Нужна помощь». Постоянного отслеживания нет:
/// место определяется один раз, когда ребёнок сам нажимает кнопку.
class HelpLocator {
  /// Сколько ждать свежее место. Сигнал не должен задерживаться дольше.
  static const wait = Duration(seconds: 5);

  /// Последнее известное место старше этого не отправляем: родителю оно скорее помешает.
  static const _maxAge = Duration(hours: 12);

  /// Разрешение уже дано (ничего не спрашивает).
  static Future<bool> granted() async {
    try {
      return (await Permission.locationWhenInUse.status).isGranted;
    } catch (_) {
      return false;
    }
  }

  /// Спросить разрешение. Если отказано навсегда, открывает настройки приложения.
  static Future<bool> request() async {
    final s = await Permission.locationWhenInUse.request();
    if (s.isPermanentlyDenied) await openAppSettings();
    return s.isGranted;
  }

  /// Место для сигнала или null: нет разрешения, геолокация выключена, телефон не успел.
  /// Никогда не бросает исключение и не ждёт дольше [wait] (плюс доля секунды).
  /// Разрешение здесь не спрашивается: в момент тревоги ребёнка нельзя отвлекать.
  static Future<HelpLocation?> forHelp() async {
    try {
      if (!await granted()) return null;
      Position? pos;
      if (await Geolocator.isLocationServiceEnabled()) {
        try {
          pos = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: wait),
          ).timeout(wait + const Duration(milliseconds: 500));
        } catch (_) {
          pos = null; // не успел или ошибка: пробуем последнее известное место
        }
      }
      pos ??= await Geolocator.getLastKnownPosition().timeout(const Duration(seconds: 1));
      if (pos == null) return null;
      final at = pos.timestamp;
      if (DateTime.now().difference(at) > _maxAge) return null;
      return HelpLocation(
        lat: pos.latitude,
        lng: pos.longitude,
        accuracy: pos.accuracy.isFinite && pos.accuracy >= 0 ? pos.accuracy : 0,
        at: at,
      );
    } catch (_) {
      return null;
    }
  }
}
