"""Makes the recorded-style sounds in assets_src/sounds/list.json with the ElevenLabs sound service and prepares them for the game.

.venv/Scripts/python tools/fetch_sounds.py [most credits]    needs soundfile and numpy; the key is in ~/.gamedesk/elevenlabs.key

A raw file that exists is never asked for again, so each sound is paid once. Without a number it only prepares files.
"to"    path in games/island/audio      "cut"  splits into that many single sounds: name_0, name_1 ...
"loop"  the end is blended into the start, so the sound repeats without a gap
"""
import json, pathlib, sys, urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np, soundfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets_src/sounds"
TARGET = ROOT / "games/island/audio"
URL = "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128"
PEAK = 0.7
AT_ONCE = 3
BLEND = 0.4                       # seconds


def order(name, item, key):
    body = {"text": item["text"], "duration_seconds": item["seconds"], "prompt_influence": 0.5, "loop": item.get("loop", False), "model_id": "eleven_text_to_sound_v2"}
    ask = urllib.request.Request(URL, json.dumps(body).encode(), {"xi-api-key": key, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(ask, timeout=90) as answer:
            (SOURCE / f"raw/{name}.mp3").write_bytes(answer.read())
            return int(answer.headers.get("character-cost", 0))
    except urllib.error.HTTPError as error:
        print(f"{name}: {error.code} {error.read()[:200]}")
        return 0


def edges(sound, rate, start, end):
    """Cuts out a part with short fades, so that it never clicks."""
    part = sound[max(start, 0):end].copy()
    fade = min(int(rate * 0.006), len(part) // 4)
    part[:fade] *= np.linspace(0, 1, fade)
    out = min(int(rate * 0.04), len(part) // 3)
    part[-out:] *= np.linspace(1, 0, out)
    return part


def loudness(sound, rate):
    window = int(rate * 0.012)
    return np.sqrt(np.convolve(sound ** 2, np.ones(window) / window, "same"))


def cut(sound, rate, count):
    """The loudest moments that are at least 0.3 s apart, each until it is quiet or the next one starts."""
    level, gap, peaks = loudness(sound, rate), int(rate * 0.3), []
    rest = level.copy()
    while len(peaks) < count and rest.max() > level.max() * 0.2:
        at = int(rest.argmax())
        peaks.append(at)
        rest[max(at - gap, 0):at + gap] = 0
    peaks.sort()
    parts = []
    for i, at in enumerate(peaks):
        start = at
        while start > 0 and at - start < rate * 0.12 and level[start] > level[at] * 0.08:
            start -= 1
        last = min(peaks[i + 1] - int(rate * 0.12) if i + 1 < len(peaks) else len(sound), at + int(rate * 0.9))
        end = at
        while end < last and level[end:end + int(rate * 0.05)].max() > level[at] * 0.03:
            end += int(rate * 0.02)
        parts.append(edges(sound, rate, start, min(end, last)))
    return parts


def prepare(name, item):
    sound, rate = soundfile.read(SOURCE / f"raw/{name}.mp3")
    sound = sound.mean(axis=1) if sound.ndim > 1 else sound
    if "cut" in item:
        parts = {f"{item['to']}_{i}": part for i, part in enumerate(cut(sound, rate, item["cut"]))}
    elif item.get("loop"):
        n = int(rate * BLEND)
        blend = np.linspace(0, 1, n)
        body = sound[n:].copy()
        body[-n:] = body[-n:] * np.sqrt(1 - blend) + sound[:n] * np.sqrt(blend)
        parts = {item["to"]: body}
    else:
        loud = np.flatnonzero(loudness(sound, rate) > np.abs(sound).max() * 0.01)
        parts = {item["to"]: edges(sound, rate, loud[0] - int(rate * 0.01), loud[-1] + int(rate * 0.05))}
    for to, part in parts.items():
        path = TARGET / f"{to}.ogg"
        path.parent.mkdir(parents=True, exist_ok=True)
        soundfile.write(path, part / np.abs(part).max() * PEAK, rate, format="OGG", subtype="VORBIS")
    return len(parts)


def main():
    left = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    items = json.loads((SOURCE / "list.json").read_text(encoding="utf8"))
    wanted = []
    for name, item in items.items():
        price = round(item["seconds"] * 10)
        if price <= left and not (SOURCE / f"raw/{name}.mp3").exists():
            wanted.append(name)
            left -= price
    if wanted:
        key = (pathlib.Path.home() / ".gamedesk/elevenlabs.key").read_text().strip()
        with ThreadPoolExecutor(AT_ONCE) as pool:
            print("credits used now:", sum(pool.map(lambda name: order(name, items[name], key), wanted)))
    for name, item in items.items():
        if (SOURCE / f"raw/{name}.mp3").exists():
            print(f"{name}: {prepare(name, item)}")


main()
