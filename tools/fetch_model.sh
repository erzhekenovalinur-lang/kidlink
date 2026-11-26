#!/usr/bin/env bash
# Скачивает YAMNet (TFLite) и список классов в android/app/src/main/assets/models/.
# Адреса могли измениться: если скачивание не удалось, откройте страницу модели
# (TensorFlow Hub / Kaggle: "yamnet tflite classification") и скопируйте файлы вручную.
set -euo pipefail

DEST="$(cd "$(dirname "$0")/.." && pwd)/android/app/src/main/assets/models"
mkdir -p "$DEST"

# Старый адрес tfhub-lite-models с 2026 отвечает 403. Это та же YAMNet-классификация из MediaPipe
# (Google, Apache-2.0): вход float32[1,15600], выход [1,521].
MODEL_URL="${MODEL_URL:-https://storage.googleapis.com/mediapipe-models/audio_classifier/yamnet/float32/1/yamnet.tflite}"
LABELS_URL="${LABELS_URL:-https://raw.githubusercontent.com/tensorflow/models/master/research/audioset/yamnet/yamnet_class_map.csv}"

echo "Модель:  $MODEL_URL"
curl -fL --retry 3 -o "$DEST/yamnet.tflite" "$MODEL_URL"
echo "Классы:  $LABELS_URL"
curl -fL --retry 3 -o "$DEST/yamnet_class_map.csv" "$LABELS_URL"

# Контрольная сумма проверенного файла (2026-11-26): вход float32[15600], выход [1,521].
# Другая модель по тому же адресу - повод заново проверить формат и пороги.
EXPECTED_SHA256="4d8b4a53282dc83ef04e3e7dbc4fbc98082e34e44ed798e16c3a0cdd4c584faf"
ACTUAL_SHA256=$(sha256sum "$DEST/yamnet.tflite" | cut -d' ' -f1)
if [ "$ACTUAL_SHA256" != "$EXPECTED_SHA256" ] && [ -z "${MODEL_URL_OVERRIDE_OK:-}" ]; then
  echo "ВНИМАНИЕ: sha256 модели $ACTUAL_SHA256, ожидалась $EXPECTED_SHA256."
  echo "Это другая версия файла: проверьте формат тензоров и пороги (README, «Калибровка»)."
fi

LINES=$(wc -l < "$DEST/yamnet_class_map.csv")
echo "Строк в yamnet_class_map.csv: $LINES (ожидается 522: заголовок + 521 класс)"
ls -l "$DEST"
