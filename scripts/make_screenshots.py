#!/usr/bin/env python3
"""Regenerate the README screenshots and the gameplay video.

The images come from the real game: `godot` runs the app's own screens
(tools/ui_screenshot.tscn and tools/game_screenshot.tscn) in the light theme
with English text, and the PNGs are wrapped here in a macOS-style window
frame (rounded corners, three buttons, centred title). The video is a real
match recorded frame by frame through tools/game_video.tscn.

    python3 scripts/make_screenshots.py            # screenshots -> docs/img/*.svg
    python3 scripts/make_screenshots.py --video    # video -> docs/img/gameplay.mp4
"""

import base64
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "img"
GODOT = shutil.which("godot") or "godot"

WIDTH, HEIGHT = 1280, 720
BAR = 28
RADIUS = 12
BUTTONS = ["#ff5f57", "#febc2e", "#28c840"]
BAR_FILL = "#f2f2f3"
BAR_TEXT = "#3b3b3f"


def run_godot(args: list[str], seconds: float) -> None:
    result = subprocess.run(
        [GODOT, "--audio-driver", "Dummy", "--path", str(ROOT), *args],
        capture_output=True,
        text=True,
        timeout=seconds,
    )
    if result.returncode != 0:
        sys.exit(f"godot failed: {args[0]}\n{result.stdout}\n{result.stderr}")


def capture_screen(name: str, screen: str, path: pathlib.Path) -> None:
    """Real screen from the running app (light theme, English text)."""
    run_godot(
        [
            "tools/ui_screenshot.tscn",
            "--",
            screen,
            "en",
            f"{WIDTH}x{HEIGHT}",
            str(path),
            "1.0",
            "light",
        ],
        120,
    )


def capture_game(path: pathlib.Path) -> None:
    run_godot(["tools/game_screenshot.tscn", "--", str(path), "4.0", "light", "en"], 180)


def window_svg(title: str, png: pathlib.Path) -> str:
    """One PNG inside a rounded window: title bar, three buttons, centred title."""
    data = base64.b64encode(png.read_bytes()).decode("ascii")
    total = HEIGHT + BAR
    dots = "".join(
        f'<circle cx="{20 + i * 20}" cy="{BAR / 2}" r="6" fill="{color}"/>'
        for i, color in enumerate(BUTTONS)
    )
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{total}" viewBox="0 0 {WIDTH} {total}">
  <defs>
    <clipPath id="window">
      <rect x="0" y="0" width="{WIDTH}" height="{total}" rx="{RADIUS}"/>
    </clipPath>
    <clipPath id="body">
      <rect x="0" y="{BAR}" width="{WIDTH}" height="{HEIGHT}"/>
    </clipPath>
  </defs>
  <g clip-path="url(#window)">
    <rect x="0" y="0" width="{WIDTH}" height="{BAR}" fill="{BAR_FILL}"/>
    <text x="{WIDTH / 2}" y="{BAR / 2 + 4}" fill="{BAR_TEXT}" font-family="Helvetica, Arial, sans-serif"
          font-size="13" text-anchor="middle">{title}</text>
    <image clip-path="url(#body)" x="0" y="{BAR}" width="{WIDTH}" height="{HEIGHT}"
           href="data:image/png;base64,{data}"/>
    <rect x="0.5" y="0.5" width="{WIDTH - 1}" height="{total - 1}" rx="{RADIUS}"
          fill="none" stroke="#00000022"/>
  </g>
  {dots}
</svg>
"""


def poster(frame: pathlib.Path, title: str) -> str:
    """A window frame around one video frame, with a play badge and a label."""
    svg = window_svg(title, frame)
    badge = (
        f'<circle cx="{WIDTH / 2}" cy="{BAR + HEIGHT / 2}" r="54" fill="#00000066"/>'
        f'<path d="M{WIDTH / 2 - 14} {BAR + HEIGHT / 2 - 24} '
        f'L{WIDTH / 2 + 26} {BAR + HEIGHT / 2} '
        f'L{WIDTH / 2 - 14} {BAR + HEIGHT / 2 + 24} Z" fill="#ffffff"/>'
    )
    return svg.replace("</g>\n  ", badge + "</g>\n  ")


def screenshots() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        work = pathlib.Path(tmp)
        shots = [
            ("app-game.svg", "Gameplay", lambda p: capture_game(p)),
            ("app-menu.svg", "Sekmece", lambda p: capture_screen("menu", "menu", p)),
            ("app-setup.svg", "Match setup", lambda p: capture_screen("setup", "setup", p)),
        ]
        for name, title, take in shots:
            png = work / (name.replace(".svg", ".png"))
            take(png)
            (OUT / name).write_text(window_svg(title, png), encoding="utf-8")
            print(f"docs/img/{name}")


# One short match per scene: the README shows this montage under the title.
SCENES = [
    # label, preset, humans, bots, seconds, seed, maze, warm-up
    ("1v1", "fast", 0, 2, 7.0, 21, "small", 2.0),
    ("4 players", "chaos", 0, 4, 7.0, 22, "medium", 2.5),
    ("5 players", "chaos", 0, 5, 6.0, 23, "medium", 2.5),
]
SOUNDS = ["fire", "bounce", "explosion", "pickup", "laser"]
RATE = 44100
FONT = ROOT / "assets" / "fonts" / "BarlowSemiCondensed-SemiBold.ttf"


def mix_audio(sounds: list[dict], seconds: float, path: pathlib.Path) -> None:
    """The game's own effect files, placed at the times the match played them."""
    import array
    import wave

    total = round(seconds * RATE)
    buffer = array.array("h", bytes(2 * total))
    cache = {}
    for item in sounds:
        name = item["sound"]
        if name not in cache:
            with wave.open(str(ROOT / "assets" / "audio" / f"{name}.wav"), "rb") as wav:
                cache[name] = array.array("h", wav.readframes(wav.getnframes()))
        start = round(float(item["at"]) * RATE)
        samples = cache[name]
        for i, value in enumerate(samples):
            at = start + i
            if at >= total:
                break
            mixed = buffer[at] + int(value * 0.55)
            buffer[at] = max(-32768, min(32767, mixed))
    with wave.open(str(path), "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(RATE)
        wav.writeframes(buffer.tobytes())


def video() -> None:
    """Three real matches (1v1, 4 and 5 players) joined into one clip, game audio only."""
    if not shutil.which("ffmpeg"):
        sys.exit("ffmpeg not found")
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        work = pathlib.Path(tmp)
        parts = []
        for index, (label, preset, humans, bots, seconds, seed, size, warmup) in enumerate(SCENES):
            frames = work / f"frames{index}"
            frames.mkdir()
            events = work / f"events{index}.json"
            run_godot(
                [
                    "tools/game_video.tscn", "--", str(frames), str(events),
                    str(seconds), str(humans), str(bots), preset,
                    str(seed), size, str(warmup),
                ],
                900,
            )
            audio = work / f"audio{index}.wav"
            mix_audio(__import__("json").loads(events.read_text()), seconds, audio)
            part = work / f"part{index}.webm"
            subprocess.run(
                [
                    "ffmpeg", "-y", "-loglevel", "error",
                    "-framerate", "30", "-i", str(frames / "%04d.png"),
                    "-i", str(audio),
                    "-vf",
                    (
                        f"drawtext=fontfile={FONT}:text='{label}':fontcolor=white:fontsize=30:"
                        "x=28:y=24:box=1:boxcolor=black@0.45:boxborderw=12"
                    ),
                    "-c:v", "libvpx-vp9", "-pix_fmt", "yuv420p", "-b:v", "0",
                    "-crf", "34", "-row-mt", "1", "-cpu-used", "4", "-deadline", "good",
                    "-c:a", "libopus", "-b:a", "96k", "-shortest",
                    str(part),
                ],
                check=True,
            )
            parts.append(part)
        listing = work / "list.txt"
        listing.write_text("".join(f"file '{part}'\n" for part in parts), encoding="utf-8")
        out = OUT / "gameplay.webm"
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0",
             "-i", str(listing), "-c", "copy", "-movflags", "+faststart", str(out)],
            check=True,
        )
        # Poster for the README: one frame of the clip, with a play badge.
        frame = work / "poster.png"
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-ss", "10.5", "-i", str(out),
             "-frames:v", "1", str(frame)],
            check=True,
        )
        (OUT / "gameplay-poster.svg").write_text(poster(frame, "Gameplay"), encoding="utf-8")
        print(f"docs/img/{out.name} ({out.stat().st_size // 1024} KB)")
        print("docs/img/gameplay-poster.svg")


if __name__ == "__main__":
    if "--video" in sys.argv[1:]:
        video()
    else:
        screenshots()
