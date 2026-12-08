#!/usr/bin/env python3
"""Oyunun ses efektlerini sıfırdan üretir (T-092). Hiçbir kayıt ya da dış ses kullanılmaz:
her şey sinüs, tarama ve tohumlu gürültüden hesaplanır, aynı betik aynı baytları verir.

    python3 -I tools/gen_sfx.py           assets/audio/ içine yazar
    python3 -I tools/gen_sfx.py --check   dosyalar betikle aynı mı (çıkış 1: değil)
"""

import io
import pathlib
import sys
import wave

import numpy as np

RATE = 44100
OUTPUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio"
SEED = 7


def times(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def sweep(t, start, end):
    """Frekansı `start`tan `end`e üstel kayan sinüs."""
    frequency = start * (end / start) ** (t / t[-1])
    return np.sin(2 * np.pi * np.cumsum(frequency) / RATE)


def lowpass(signal, cutoff):
    """Tek kutuplu alçak geçiren süzgeç."""
    keep = np.exp(-2 * np.pi * cutoff / RATE)
    result = np.empty_like(signal)
    last = 0.0
    for index, value in enumerate(signal):
        last = keep * last + (1 - keep) * value
        result[index] = last
    return result


def finish(signal, peak):
    """Tıklamasız baş ve son, sabit tepe düzeyi."""
    fade_in = int(RATE * 0.002)
    fade_out = int(RATE * 0.008)
    signal = signal.copy()
    signal[:fade_in] *= np.linspace(0, 1, fade_in)
    signal[-fade_out:] *= np.linspace(1, 0, fade_out)
    return signal / np.max(np.abs(signal)) * peak


def fire(rng):
    t = times(0.14)
    crack = lowpass(rng.uniform(-1, 1, t.size), 3500) * np.exp(-t * 55)
    thump = sweep(t, 190, 55) * np.exp(-t * 28)
    return finish(crack * 1.4 + thump, 0.55)


def bounce(_rng):
    t = times(0.05)
    return finish(sweep(t, 1500, 850) * np.exp(-t * 95), 0.3)


def explosion(rng):
    t = times(0.7)
    rumble = lowpass(rng.uniform(-1, 1, t.size), 700) * np.exp(-t * 6)
    crack = lowpass(rng.uniform(-1, 1, t.size), 4000) * np.exp(-t * 30)
    sub = sweep(t, 90, 32) * np.exp(-t * 7)
    return finish(rumble * 2.5 + crack * 0.8 + sub, 0.8)


def pickup(_rng):
    parts = []
    for note, length in ((660, 0.07), (990, 0.16)):
        t = times(length)
        tone = np.sin(2 * np.pi * note * t) + 0.25 * np.sin(2 * np.pi * note * 2 * t)
        parts.append(finish(tone * np.exp(-t * 14), 0.4))
    return np.concatenate(parts)


def menu(_rng):
    t = times(0.045)
    return finish(np.sin(2 * np.pi * 520 * t) * np.exp(-t * 90), 0.3)


def laser(rng):
    t = times(0.32)
    wobble = 1 + 0.03 * np.sin(2 * np.pi * 38 * t)
    frequency = 1900 * (260 / 1900) ** (t / t[-1]) * wobble
    phase = np.cumsum(frequency) / RATE
    saw = 2 * (phase % 1) - 1
    hiss = rng.uniform(-1, 1, t.size) * np.exp(-t * 40)
    return finish(lowpass(saw, 5000) * np.exp(-t * 7) + hiss * 0.3, 0.45)


SOUNDS = {
    "fire": fire,
    "bounce": bounce,
    "explosion": explosion,
    "pickup": pickup,
    "menu": menu,
    "laser": laser,
}


def render(name):
    samples = SOUNDS[name](np.random.default_rng(SEED))
    data = np.round(samples * 32767).astype("<i2").tobytes()
    buffer = io.BytesIO()
    with wave.open(buffer, "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes(data)
    return buffer.getvalue()


def main():
    check = "--check" in sys.argv[1:]
    stale = []
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for name in SOUNDS:
        path = OUTPUT / f"{name}.wav"
        data = render(name)
        if check:
            if not path.exists() or path.read_bytes() != data:
                stale.append(path.name)
        else:
            path.write_bytes(data)
            print(f"{path.relative_to(OUTPUT.parent.parent)}  {len(data)} bayt")
    if stale:
        print("betikle uyuşmayan ses dosyaları: " + ", ".join(stale), file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
