import 'package:firebase_core/firebase_core.dart';

class AppError implements Exception {
  AppError(this.message);
  final String message;
  @override
  String toString() => message;
}

String errText(Object e) {
  if (e is AppError) return e.message;
  if (e is FirebaseException) {
    switch (e.code) {
      case 'permission-denied':
        return 'Нет доступа (permission-denied). Частые причины: email не '
            'подтверждён, запросы чаще раза в 30 секунд, правила Firestore не опубликованы.';
      case 'unavailable':
        return 'Нет связи с сервером.';
      default:
        return e.message ?? e.code;
    }
  }
  return e.toString();
}
