#!/usr/bin/env bash
# Скачивает YAMNet (TFLite) и список классов в android/app/src/main/assets/models/.
# Адреса могли измениться: если скачивание не удалось, откройте страницу модели
# (TensorFlow Hub / Kaggle: "yamnet tflite classification") и скопируйте файлы вручную.
set -euo pipefail

DEST="$(cd "$(dirname "$0")/.." && pwd)/android/app/src/main/assets/models"
mkdir -p "$DEST"

MODEL_URL="${MODEL_URL:-https://storage.googleapis.com/tfhub-lite-models/google/lite-model/yamnet/classification/tflite/1.tflite}"
LABELS_URL="${LABELS_URL:-https://raw.githubusercontent.com/tensorflow/models/master/research/audioset/yamnet/yamnet_class_map.csv}"

echo "Модель:  $MODEL_URL"
curl -fL --retry 3 -o "$DEST/yamnet.tflite" "$MODEL_URL"
echo "Классы:  $LABELS_URL"
curl -fL --retry 3 -o "$DEST/yamnet_class_map.csv" "$LABELS_URL"

LINES=$(wc -l < "$DEST/yamnet_class_map.csv")
echo "Строк в yamnet_class_map.csv: $LINES (ожидается 522: заголовок + 521 класс)"
ls -l "$DEST"
