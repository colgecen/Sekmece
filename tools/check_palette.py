#!/usr/bin/env python3
"""Tank paletini renk körlüğü simülasyonunda denetler (TANKS §8).

Renkler tank_palette.gd'den okunur. Simülasyon: Machado vd. 2009 (tam şiddet).
Fark ölçüsü: CIEDE2000. Eşik: TANKS §2'deki çakışma kuralı (delta E >= 12).
Ölçüt: her görme türünde en az 8 renk ikişer ikişer ayırt edilebilmeli.
"""

import itertools
import math
import pathlib
import re
import sys

THRESHOLD = 12.0
NEEDED = 8
MATRICES = {
    "normal": ((1, 0, 0), (0, 1, 0), (0, 0, 1)),
    "deutan": (
        (0.367322, 0.860646, -0.227968),
        (0.280085, 0.672501, 0.047413),
        (-0.011820, 0.042940, 0.968881),
    ),
    "protan": (
        (0.152286, 1.052583, -0.204868),
        (0.114503, 0.786281, 0.099216),
        (-0.003882, -0.048116, 1.051998),
    ),
    "tritan": (
        (1.255528, -0.076749, -0.178779),
        (-0.078411, 0.930809, 0.147602),
        (0.004733, 0.691367, 0.303900),
    ),
}


def linear(channel):
    return channel / 12.92 if channel <= 0.04045 else ((channel + 0.055) / 1.055) ** 2.4


def to_lab(hex_code, matrix):
    rgb = [linear(int(hex_code[i : i + 2], 16) / 255) for i in (0, 2, 4)]
    r, g, b = (min(1.0, max(0.0, sum(m * c for m, c in zip(row, rgb)))) for row in matrix)
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883

    def f(t):
        return t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116

    return 116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z))


def ciede2000(first, second):
    l1, a1, b1 = first
    l2, a2, b2 = second
    c_bar = (math.hypot(a1, b1) + math.hypot(a2, b2)) / 2
    g = 0.5 * (1 - math.sqrt(c_bar**7 / (c_bar**7 + 25**7)))
    a1p, a2p = (1 + g) * a1, (1 + g) * a2
    c1, c2 = math.hypot(a1p, b1), math.hypot(a2p, b2)
    h1 = math.degrees(math.atan2(b1, a1p)) % 360
    h2 = math.degrees(math.atan2(b2, a2p)) % 360
    dh = h2 - h1
    if c1 * c2 == 0:
        dh = 0
    elif dh > 180:
        dh -= 360
    elif dh < -180:
        dh += 360
    d_l, d_c = l2 - l1, c2 - c1
    d_h = 2 * math.sqrt(c1 * c2) * math.sin(math.radians(dh / 2))
    l_bar, cp = (l1 + l2) / 2, (c1 + c2) / 2
    h_sum = h1 + h2
    if c1 * c2 == 0:
        h_bar = h_sum
    elif abs(h1 - h2) <= 180:
        h_bar = h_sum / 2
    else:
        h_bar = (h_sum + 360) / 2 if h_sum < 360 else (h_sum - 360) / 2
    t = (
        1
        - 0.17 * math.cos(math.radians(h_bar - 30))
        + 0.24 * math.cos(math.radians(2 * h_bar))
        + 0.32 * math.cos(math.radians(3 * h_bar + 6))
        - 0.20 * math.cos(math.radians(4 * h_bar - 63))
    )
    s_l = 1 + 0.015 * (l_bar - 50) ** 2 / math.sqrt(20 + (l_bar - 50) ** 2)
    s_c = 1 + 0.045 * cp
    s_h = 1 + 0.015 * cp * t
    r_t = -2 * math.sqrt(cp**7 / (cp**7 + 25**7)) * math.sin(
        math.radians(60 * math.exp(-(((h_bar - 275) / 25) ** 2)))
    )
    return math.sqrt(
        (d_l / s_l) ** 2
        + (d_c / s_c) ** 2
        + (d_h / s_h) ** 2
        + r_t * (d_c / s_c) * (d_h / s_h)
    )


def largest_distinct_set(labs):
    for size in range(len(labs), 1, -1):
        for subset in itertools.combinations(range(len(labs)), size):
            if all(ciede2000(labs[i], labs[j]) >= THRESHOLD for i, j in itertools.combinations(subset, 2)):
                return subset
    return (0,)


def main():
    # Bağımsız denetim: Sharma vd. test verisinden bir çift (beklenen 2.0425).
    reference = ciede2000((50.0, 2.6772, -79.7751), (50.0, 0.0, -82.7485))
    assert abs(reference - 2.0425) < 1e-4, reference
    source = pathlib.Path(__file__).resolve().parent.parent / "src/game/tank_palette.gd"
    colors = re.findall(r'Color\("#([0-9A-Fa-f]{6})"\)', source.read_text(encoding="utf-8"))
    assert len(colors) == 12, colors
    ok = True
    for name, matrix in MATRICES.items():
        labs = [to_lab(code, matrix) for code in colors]
        best = largest_distinct_set(labs)
        first_four = [7, 0, 4, 2]
        closest = min(
            (ciede2000(labs[i], labs[j]), colors[i], colors[j])
            for i, j in itertools.combinations(first_four, 2)
        )
        print(
            f"{name:7s} ayırt edilebilen en büyük küme: {len(best):2d}/12 | "
            f"ilk 4 oyuncu rengi en yakın çift: dE={closest[0]:.1f} (#{closest[1]} #{closest[2]})"
        )
        ok = ok and len(best) >= NEEDED
    print("TAMAM" if ok else f"BAŞARISIZ: bazı türlerde {NEEDED} renkten az")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
