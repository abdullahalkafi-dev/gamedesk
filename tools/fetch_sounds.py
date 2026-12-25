"""Makes the recorded-style sounds and the spoken lines in assets_src/sounds/list.json with the ElevenLabs sound service and prepares them for the game.

.venv/Scripts/python tools/fetch_sounds.py [most credits]    needs soundfile, numpy and scipy; the key is in ~/.gamedesk/elevenlabs.key

A raw file that exists is never asked for again, so each sound is paid once. Without a number it only prepares files.
It never goes over LIMIT credits: the rest is kept for wishes of the owner. The counter of the account comes late,
so the prices of all raw files are added up too.
"to"    path in games/island/audio      "cut"  splits into that many single sounds: name_0, name_1 ...
"variants"  makes that many slightly different copies of one hit: name_0, name_1 ...
"from", "pitch"  uses the raw file of another sound, higher or lower      "start", "end"  uses only this part
"hold"  the longest of these, in seconds       "far"  also makes name_far_0 ...: the same shot heard from far away
"loop"  the end is blended into the start, so the sound repeats without a gap
"level" wanted loudness (0 to 1), "peak" highest value       "wav"  writes .wav instead of .ogg
"voice", "say"  a spoken line: the id of one of the ready-made voices of the account, and only the words
"""
import json, math, pathlib, sys, urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np, soundfile
from scipy.signal import butter, sosfilt

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets_src/sounds"
TARGET = ROOT / "games/island/audio"
SERVICE = "https://api.elevenlabs.io/v1/"
LIMIT = 9500
SPEECH_MODEL, SPEECH_PRICE = "eleven_v4_turbo", 0.5     # speaks English, Bangla and Japanese; credits for one character
LOST = 526                        # credits for sounds that were thrown away or lost on the way
PEAK = 0.7
FAR_LEVEL, FAR_PEAK = 0.35, 0.6
AT_ONCE = 2
BLEND = 0.4                       # seconds


def price(item):
    return math.ceil(len(item["say"]) * SPEECH_PRICE) if "say" in item else round(item.get("seconds", 0) * 10)


def order(name, item, key):
    if "say" in item:
        url = f"{SERVICE}text-to-speech/{item['voice']}?output_format=mp3_44100_128"
        body = {"text": item["say"], "model_id": SPEECH_MODEL}
    else:
        url = SERVICE + "sound-generation?output_format=mp3_44100_128"
        body = {"text": item["text"], "duration_seconds": item["seconds"], "prompt_influence": 0.5, "loop": item.get("loop", False), "model_id": "eleven_text_to_sound_v2"}
    ask = urllib.request.Request(url, json.dumps(body).encode(), {"xi-api-key": key, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(ask, timeout=90) as answer:
            (SOURCE / f"raw/{name}.mp3").write_bytes(answer.read())
            return int(answer.headers.get("character-cost", 0))
    except urllib.error.HTTPError as error:
        print(f"{name}: {error.code} {error.read()[:200]}")
    except OSError as error:
        print(f"{name}: {error}")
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


def cut(sound, rate, count, hold):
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
        last = min(peaks[i + 1] - int(rate * 0.12) if i + 1 < len(peaks) else len(sound), at + int(rate * hold))
        end = at
        while end < last and level[end:end + int(rate * 0.05)].max() > level[at] * 0.03:
            end += int(rate * 0.02)
        parts.append(edges(sound, rate, start, min(end, last)))
    return parts


def far_away(sound, rate):
    """Air takes the high tones, and hills send the shot back."""
    dull = sosfilt(butter(2, 900, fs=rate, output="sos"), np.pad(sound, (0, int(rate * 0.9))))
    out = dull.copy()
    for delay, level in ((0.11, 0.45), (0.23, 0.35), (0.41, 0.24), (0.68, 0.14)):
        n = int(rate * delay)
        out[n:] += dull[:-n] * level
    return edges(out, rate, 0, len(out))


def fit(part, rate, level, peak):
    """Brings a sound to the wanted loudness. What would be over the peak is pressed down softly."""
    part = part / np.abs(part).max() * peak
    if level:
        gain = min(level / loudness(part, rate).max(), 4.0)
        part = np.tanh(part * gain / peak) * peak
    return part


def retune(sound, pitch):
    return np.interp(np.arange(0, len(sound) - 1, pitch), np.arange(len(sound)), sound)


def variants(sound, rate, count, hold):
    """The same hit a little lower, higher, duller, so that it does not sound like a machine."""
    hit = max(int(np.argmax(np.abs(sound) > np.abs(sound).max() * 0.08)) - int(rate * 0.003), 0)
    sound, parts = sound[hit:hit + int(rate * hold)], []
    for i in range(count):
        part = retune(sound, (1.0, 0.955, 1.045)[i])
        dull = sosfilt(butter(1, (16000, 7000, 11000)[i], fs=rate, output="sos"), part)
        parts.append(edges(dull, rate, 0, len(dull)))
    return parts


def prepare(name, item):
    sound, rate = soundfile.read(SOURCE / f"raw/{item.get('from', name)}.mp3")
    sound = sound.mean(axis=1) if sound.ndim > 1 else sound
    sound = retune(sound[int(rate * item.get("start", 0)):int(rate * item.get("end", 60))], item.get("pitch", 1.0))
    level, peak = item.get("level"), item.get("peak", PEAK)
    if "cut" in item or "variants" in item:
        split = cut if "cut" in item else variants
        singles = split(sound, rate, item.get("cut") or item["variants"], item.get("hold", 0.9))
        parts = {f"{item['to']}_{i}": fit(part, rate, level, peak) for i, part in enumerate(singles)}
        if item.get("far"):
            parts |= {f"{item['to']}_far_{i}": fit(far_away(part, rate), rate, FAR_LEVEL, FAR_PEAK) for i, part in enumerate(singles)}
    elif item.get("loop"):
        n = int(rate * BLEND)
        blend = np.linspace(0, 1, n)
        body = sound[n:].copy()
        body[-n:] = body[-n:] * np.sqrt(1 - blend) + sound[:n] * np.sqrt(blend)
        parts = {item["to"]: fit(body, rate, level, peak)}
    else:
        loud = np.flatnonzero(loudness(sound, rate) > np.abs(sound).max() * 0.01)
        parts = {item["to"]: fit(edges(sound, rate, loud[0] - int(rate * 0.01), loud[-1] + int(rate * 0.05)), rate, level, peak)}
    for to, part in parts.items():
        path = TARGET / to
        path.parent.mkdir(parents=True, exist_ok=True)
        if item.get("wav"):
            soundfile.write(path.with_suffix(".wav"), part, rate, subtype="PCM_16")
        else:
            with soundfile.SoundFile(path.with_suffix(".ogg"), "w", rate, 1, format="OGG", subtype="VORBIS") as file:
                for start in range(0, len(part), rate):          # a long sound in one piece crashes the library
                    file.write(part[start:start + rate])
    return len(parts)


def used(key):
    ask = urllib.request.Request(SERVICE + "user/subscription", headers={"xi-api-key": key})
    with urllib.request.urlopen(ask, timeout=30) as answer:
        return json.load(answer)["character_count"]


def main():
    left = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    items = json.loads((SOURCE / "list.json").read_text(encoding="utf8"))
    key = (pathlib.Path.home() / ".gamedesk/elevenlabs.key").read_text().strip() if left else ""
    if left:
        paid = LOST + sum(price(i) for n, i in items.items() if (SOURCE / f"raw/{n}.mp3").exists())
        left = min(left, LIMIT - max(paid, used(key)))
        print("paid so far:", paid)
    wanted = []
    for name, item in items.items():
        if price(item) <= left and "from" not in item and not (SOURCE / f"raw/{name}.mp3").exists():
            wanted.append(name)
            left -= price(item)
    if wanted:
        with ThreadPoolExecutor(AT_ONCE) as pool:
            print("credits used now:", sum(pool.map(lambda name: order(name, items[name], key), wanted)))
    for name, item in items.items():
        if (SOURCE / f"raw/{item.get('from', name)}.mp3").exists():
            print(f"{name}: {prepare(name, item)}")


main()
