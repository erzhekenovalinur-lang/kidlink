#!/usr/bin/env bash
# Превращает этот каталог (наложение на `flutter create`) в собираемый Flutter-проект.
# Требуется: flutter, python3. Firebase-проект и `flutterfire configure` делаются отдельно.
set -euo pipefail
cd "$(dirname "$0")/.."

command -v flutter >/dev/null || { echo "Нет flutter в PATH"; exit 1; }
command -v python3 >/dev/null || { echo "Нет python3 в PATH"; exit 1; }

if [ ! -f pubspec.yaml ]; then
  echo "== flutter create (во временную папку, существующие файлы не трогаем)"
  TMP="$(mktemp -d)"
  flutter create --org com.kidlink --project-name kidlink --platforms android "$TMP/kidlink"
  # копируем только то, чего ещё нет: наш lib/, манифест и Kotlin остаются нашими
  (cd "$TMP/kidlink" && tar cf - .) | tar xf - --keep-old-files 2>/dev/null || true
  rm -rf "$TMP"
fi

echo "== зависимости Flutter (версии подберёт pub; после первой удачной сборки закоммитьте pubspec.lock)"
flutter pub add firebase_core firebase_auth cloud_firestore flutter_webrtc permission_handler

echo "== Gradle: minSdk 23, TensorFlow Lite, JUnit"
python3 tools/patch_gradle.py .

if [ ! -f android/app/src/main/assets/models/yamnet.tflite ]; then
  echo "== модель YAMNet (нужен интернет; при ошибке см. tools/fetch_model.sh)"
  ./tools/fetch_model.sh || echo "ВНИМАНИЕ: модель не скачана, мониторинг звуков не запустится, пока файлов нет."
fi

cat <<MSG

Дальше вручную:
  1) firebase login && dart pub global activate flutterfire_cli && flutterfire configure
     (заменит lib/firebase_options.dart и добавит google-services.json)
  2) в консоли Firebase включите Authentication: Email/Password и Anonymous
  3) firebase deploy --only firestore:rules,firestore:indexes
  4) flutter analyze && flutter test && (cd android && ./gradlew testDebugUnitTest)
  5) flutter run  (на реальном Android-телефоне: эмулятор не годится для микрофона)
MSG
