# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy"]
# ///
"""Build LittleStarBlocks/Resources/Sounds/*.m4a. Run with `make sounds`; needs ffmpeg and network.
Name some to build only those: `uv run tools/build_sounds.py dance`.

Needs ../LittleStarMusic and ../animal. Notes come from the VCSL marimba (CC0) packed in the first, the bark is
"George vuf 1996.ogg" and the roar "Grizzly bear sound effect.wav" from Wikimedia Commons
(public domain, CC0). Everything else is synthesised here.
"""

import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "LittleStarBlocks/Resources/Sounds"
MUSIC = ROOT.parent / "LittleStarMusic/LittleStarMusic/Resources/Samples/marimba"
RATE = 44100
COMMONS = "https://upload.wikimedia.org/wikipedia/commons/"
BARK = COMMONS + "4/4c/George_vuf_1996.ogg"
NOTES = {"C": 72, "D": 74, "E": 76, "F": 77, "G": 79, "A": 81}


def decode(path: Path, *extra: str) -> np.ndarray:
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", *extra, "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
        check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)


def fetch(url: str, folder: Path) -> Path:
    path = folder / url.rsplit("/", 1)[1]
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (compatible; asset-build/1.0)"})
    with urllib.request.urlopen(request, timeout=60) as response:
        path.write_bytes(response.read())
    return path


def shifted(sound: np.ndarray, ratio: float) -> np.ndarray:
    return np.interp(np.arange(0, len(sound) - 1, ratio), np.arange(len(sound)), sound)


def faded(sound: np.ndarray, seconds: float, out: float) -> np.ndarray:
    sound = sound[: int(seconds * RATE)].copy()
    count = min(len(sound), int(out * RATE))
    sound[-count:] *= np.linspace(1, 0, count) ** 2
    return sound


def tone(seconds: float, start: float, end: float, decay: float) -> np.ndarray:
    time = np.arange(int(seconds * RATE)) / RATE
    pitch = start * (end / start) ** (time / seconds)
    return np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-time * decay)


def mixed(*layers: tuple[float, np.ndarray]) -> np.ndarray:
    out = np.zeros(max(int(at * RATE) + len(sound) for at, sound in layers))
    for at, sound in layers:
        begin = int(at * RATE)
        out[begin:begin + len(sound)] += sound
    return out


def wanted(name: str) -> bool:
    return len(sys.argv) < 2 or name in sys.argv[1:]


def save(name: str, sound: np.ndarray, peak: float) -> None:
    if not wanted(name):
        return
    sound = sound / np.abs(sound).max() * peak
    path = OUT / f"{name}.m4a"
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "aac",
         "-b:a", "80k", str(path)], input=sound.astype(np.float32).tobytes(), check=True)
    print(f"{name:8} {len(sound) / RATE:.2f} s {path.stat().st_size // 1024} KB")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    noise = np.random.default_rng(1)
    snap = noise.normal(size=int(0.03 * RATE)) * np.exp(-np.arange(int(0.03 * RATE)) / RATE * 260)
    click = mixed((0, snap * 0.8), (0, tone(0.05, 1900, 1200, 90)), (0.012, tone(0.06, 520, 380, 60) * 0.9))
    low = decode(MUSIC / "72.m4a")
    high = decode(MUSIC / "79.m4a")
    notes = {}
    for name, midi in NOTES.items():
        source, base = (low, 72) if midi < 77 else (high, 79)
        notes[name] = shifted(source, 2 ** ((midi - base) / 12))
        note = notes[name] / np.abs(notes[name]).max()
        save(f"note-{name}", mixed((0, click * 0.42), (0.012, faded(note, 1.1, 0.5))), 0.8)
    top = shifted(high, 2 ** (5 / 12))
    chime = [notes["C"], notes["E"], notes["G"], top]
    save("cheer", mixed(*[(index * 0.11, faded(note / np.abs(note).max(), 1.5, 0.9)) for index, note in enumerate(chime)]), 0.85)
    beat = 0.34
    phrase = [(index * beat, notes[name] / np.abs(notes[name]).max()) for index, name in enumerate("CCGGAAG")]
    save("dance", mixed(*[(at, faded(note, 0.9, 0.5)) for at, note in phrase]), 0.8)
    save("lift", tone(0.09, 420, 880, 22), 0.32)
    save("back", tone(0.16, 620, 300, 16), 0.3)
    save("tick", click, 0.4)
    if wanted("bark"):
        with tempfile.TemporaryDirectory() as folder:
            bark = shifted(decode(fetch(BARK, Path(folder))), 1.25)
            save("bark", mixed((0, bark), (0.34, bark)), 0.9)
    bear = decode(ROOT.parent / "animal/Animals/Resources/Sounds/bear.m4a")
    save("roar", faded(shifted(bear, 0.8), 2.0, 0.6), 0.9)
    time = np.arange(int(0.2 * RATE)) / RATE
    beep = sum(np.sin(2 * np.pi * pitch * part * time) / part for pitch in (392, 494) for part in (1, 2, 3))
    beep *= np.minimum(1, time / 0.01) * np.minimum(1, (0.2 - time) / 0.03)
    motor = np.arange(int(1.5 * RATE)) / RATE
    speed = 48 + 70 * np.minimum(1, motor / 0.9)
    phase = np.cumsum(speed) / RATE
    engine = sum(np.sin(2 * np.pi * phase * part) / part for part in range(1, 7)) * np.minimum(1, motor / 0.08)
    engine *= np.minimum(1, (1.5 - motor) / 0.6)
    save("drive", mixed((0, beep * 0.8), (0.27, beep * 0.8), (0.4, engine * 0.75)), 0.8)


if __name__ == "__main__":
    main()
