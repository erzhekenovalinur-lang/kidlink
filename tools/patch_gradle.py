#!/usr/bin/env python3
"""Правит android/app/build.gradle(.kts) после `flutter create`:
  - minSdk не ниже 23 (нужно flutter_webrtc и фоновому микрофону);
  - зависимость TensorFlow Lite (нейросеть мониторинга звуков);
  - JUnit для теста EventDetectorTest.
Повторный запуск безопасен. Шаблоны Flutter меняются от версии к версии, поэтому
скрипт честно сообщает, что не смог сделать, и тогда правки нужно внести вручную.
"""
import re
import sys
from pathlib import Path

TFLITE = "2.16.1"   # проверьте актуальную версию на Maven Central при обновлении
JUNIT = "4.13.2"


def main(root: Path) -> int:
    app = root / "android" / "app"
    kts, groovy = app / "build.gradle.kts", app / "build.gradle"
    if kts.exists():
        path, is_kts = kts, True
    elif groovy.exists():
        path, is_kts = groovy, False
    else:
        print(f"ОШИБКА: нет {kts} и {groovy}. Сначала выполните flutter create.")
        return 1

    src = path.read_text(encoding="utf-8")
    out = src
    notes = []

    # --- minSdk ---
    # flutter.minSdkVersion в Flutter 3.35+ уже 24 (>= нужных 23), и миграции Flutter
    # возвращают это значение при сборке. Поэтому его не трогаем, а число ниже 23 поднимаем.
    if re.search(r"minSdk(?:Version)?\s*=?\s*flutter\.minSdkVersion", out):
        notes.append("minSdk = flutter.minSdkVersion (24+), не меняем")
    else:
        m = re.search(r"(minSdk(?:Version)?\s*=?\s*)(\d+)", out)
        if m and int(m.group(2)) < 23:
            out = out[: m.start(2)] + "23" + out[m.end(2):]
            notes.append(f"minSdk {m.group(2)} -> 23")
        elif m:
            notes.append(f"minSdk уже {m.group(2)}")
        else:
            notes.append("ВНИМАНИЕ: minSdk не найден, установите не ниже 23 вручную")

    # --- зависимости ---
    if is_kts:
        deps = [f'    implementation("org.tensorflow:tensorflow-lite:{TFLITE}")',
                f'    testImplementation("junit:junit:{JUNIT}")']
    else:
        deps = [f"    implementation 'org.tensorflow:tensorflow-lite:{TFLITE}'",
                f"    testImplementation 'junit:junit:{JUNIT}'"]
    missing = [d for d in deps if d.strip() not in out]
    if missing:
        m = re.search(r"^dependencies\s*\{", out, re.M)
        if m:
            out = out[: m.end()] + "\n" + "\n".join(missing) + out[m.end():]
        else:
            out = out.rstrip("\n") + "\n\ndependencies {\n" + "\n".join(missing) + "\n}\n"
        notes.append("добавлены зависимости: " + ", ".join(d.strip() for d in missing))
    else:
        notes.append("зависимости уже есть")

    if out != src:
        path.write_text(out, encoding="utf-8")
    print(f"{path.name}: " + "; ".join(notes))
    return 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()))
