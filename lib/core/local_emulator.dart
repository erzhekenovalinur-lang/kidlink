import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Локальный режим для разработки: приложение работает с Firebase Emulator Suite
/// на компьютере разработчика вместо настоящего проекта Firebase.
/// Включается только явно: `flutter run --dart-define=KIDLINK_LOCAL=true`.
/// В release-сборке запрещён.
const bool useLocalEmulator = bool.fromEnvironment('KIDLINK_LOCAL');

/// 10.0.2.2 — это компьютер, если смотреть из Android-эмулятора.
/// Для настоящего телефона в той же Wi-Fi сети укажите IP компьютера:
/// `--dart-define=KIDLINK_EMULATOR_HOST=192.168.x.x`.
const String emulatorHost =
    String.fromEnvironment('KIDLINK_EMULATOR_HOST', defaultValue: '10.0.2.2');

/// Проект с префиксом `demo-` эмулятор принимает без аккаунта Firebase.
/// Ключи ненастоящие: с ними нельзя подключиться ни к какому реальному проекту.
const FirebaseOptions localEmulatorOptions = FirebaseOptions(
  apiKey: 'demo-local-key',
  appId: '1:000000000000:android:0000000000000000',
  messagingSenderId: '000000000000',
  projectId: 'demo-kidlink',
);

Future<void> connectToLocalEmulator() async {
  if (kReleaseMode) {
    throw StateError('KIDLINK_LOCAL нельзя включать в release-сборке.');
  }
  await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8080);
}
