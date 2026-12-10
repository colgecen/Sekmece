#!/usr/bin/env python3
"""İki temanın renklerinin WCAG AA metin kontrastını denetler (UI §2). Renkler tokens.gd'den okunur."""

import pathlib
import re
import sys

MINIMUM = 4.5
# (metin, zemin): arayüzde gerçekten kullanılan çiftler.
PAIRS = [
    ("TEXT", "BG"),
    ("TEXT", "SURFACE"),
    ("TEXT", "SURFACE_2"),
    ("TEXT_MUTED", "BG"),
    ("TEXT_MUTED", "SURFACE"),
    ("TEXT_MUTED", "SURFACE_2"),
    ("BG", "ACCENT"),
    ("ACCENT", "BG"),
    ("WIN", "BG"),
    ("LOSE", "BG"),
]


def luminance(code):
    channels = [int(code[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    r, g, b = (c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def themes(source):
    """apply() içindeki `AD = Color("#açık" if use_light else "#koyu")` satırlarından."""
    pattern = r'(\w+) = Color\("#([0-9A-Fa-f]{6})" if use_light else "#([0-9A-Fa-f]{6})"\)'
    found = re.findall(pattern, source)
    dark = {name: code for name, _, code in found}
    light = {name: code for name, code, _ in found}
    initial = dict(re.findall(r'static var (\w+) := Color\("#([0-9A-Fa-f]{6})"\)', source))
    for name, code in dark.items():
        if initial.get(name) != code:
            sys.exit(f"{name}: başlangıç değeri koyu temayla aynı değil")
    return {"koyu": dark, "açık": light}


def main():
    path = pathlib.Path(__file__).resolve().parent.parent / "src/ui/theme/tokens.gd"
    ok = True
    for theme, colors in themes(path.read_text(encoding="utf-8")).items():
        for text, ground in PAIRS:
            high, low = sorted((luminance(colors[text]), luminance(colors[ground])), reverse=True)
            ratio = (high + 0.05) / (low + 0.05)
            passed = ratio >= MINIMUM
            ok = ok and passed
            mark = "tamam" if passed else "YETERSİZ"
            print(f"{mark:8s} {theme:5s} {text:10s} / {ground:10s} {ratio:5.2f}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
