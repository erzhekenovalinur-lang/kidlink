"""Рисует PNG-иконки KidLink для Android < 8 (mipmap-*/ic_launcher.png) без внешних библиотек.

Мятный квадрат со скруглением и белое сердце, как адаптивная иконка
(res/mipmap-anydpi-v26/ic_launcher.xml). Запуск: python -I tools/make_icons.py
"""
import math
import struct
import sys
import zlib
from pathlib import Path

BRAND = (0x1F, 0x7A, 0x6D)
WHITE = (255, 255, 255)
SIZES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
SS = 4  # суперсэмплинг для сглаживания краёв


def in_rounded_square(x: float, y: float, margin: float, radius: float) -> bool:
    lo, hi = margin, 1 - margin
    if not (lo <= x <= hi and lo <= y <= hi):
        return False
    cx = min(max(x, lo + radius), hi - radius)
    cy = min(max(y, lo + radius), hi - radius)
    return (x - cx) ** 2 + (y - cy) ** 2 <= radius ** 2


def in_heart(x: float, y: float) -> bool:
    # Классическая кривая сердца (x^2 + y^2 - 1)^3 - x^2 y^3 <= 0, отмасштабированная в центр.
    u = (x - 0.5) / 0.23
    v = -(y - 0.53) / 0.23
    return (u * u + v * v - 1) ** 3 - u * u * v ** 3 <= 0


def render(size: int) -> bytes:
    rows = []
    for py in range(size):
        row = bytearray([0])  # тип фильтра PNG: none
        for px in range(size):
            bg = fg = 0
            for sy in range(SS):
                for sx in range(SS):
                    x = (px + (sx + 0.5) / SS) / size
                    y = (py + (sy + 0.5) / SS) / size
                    if in_rounded_square(x, y, 0.04, 0.22):
                        bg += 1
                        if in_heart(x, y):
                            fg += 1
            n = SS * SS
            a = bg / n
            t = fg / bg if bg else 0
            rgb = [round(BRAND[i] * (1 - t) + WHITE[i] * t) for i in range(3)]
            row += bytes(rgb + [round(a * 255)])
        rows.append(bytes(row))
    raw = b"".join(rows)

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)  # 8 бит, RGBA
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")


def main() -> None:
    res = Path(sys.argv[1] if len(sys.argv) > 1 else "android/app/src/main/res")
    for density, size in SIZES.items():
        out = res / f"mipmap-{density}" / "ic_launcher.png"
        out.write_bytes(render(size))
        print(f"{out} ({size}x{size})")


if __name__ == "__main__":
    main()
