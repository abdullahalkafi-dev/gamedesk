"""Makes the sounds of the horror night, computed, so no recording or licence is needed.

.venv/Scripts/python tools/make_horror_sounds.py   ->  games/island/audio/horror/*.wav
"""
import pathlib
import wave

import numpy as np

OUT = pathlib.Path(__file__).resolve().parent.parent / "games/island/audio/horror"
RATE = 32000
RNG = np.random.default_rng(17)


def time(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(seconds, low, high):
    """Noise between two pitches. It is made from whole waves, so it loops without a click."""
    n = int(seconds * RATE)
    f = np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1)
    shape = 1 / (1 + (low / f) ** 6) / (1 + (f / high) ** 6)
    s = np.fft.irfft(np.exp(2j * np.pi * RNG.random(len(f))) * shape, n)
    return s / np.abs(s).max()


def tone(f, seconds, wobble=0.0, rate=5.0):
    """A sine whose pitch follows `f` (one number or points along the sound)."""
    n = int(seconds * RATE)
    f = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(np.atleast_1d(f))), np.atleast_1d(f))
    f = f * (1 + wobble * np.sin(2 * np.pi * rate * time(seconds)[:n]))
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def shape(points, seconds):
    """A loudness curve through (share of the length, level) points."""
    x, y = zip(*points)
    return np.interp(np.linspace(0, 1, int(seconds * RATE)), x, y)


def voice(pitch, seconds, formants, breath=0.3):
    """A hollow voice: harmonics of `pitch` shaped by vowel formants, with air in it."""
    s = sum(tone(np.atleast_1d(pitch) * k, seconds, 0.012 * (1 + k % 3), 4.3 + k * 0.17)
            * sum(g / (1 + ((np.mean(pitch) * k - f) / 120) ** 2) for f, g in formants) for k in range(1, 14))
    air = sum(noise(seconds, f * 0.85, f * 1.15) * g for f, g in formants)
    return s / np.abs(s).max() * (1 - breath) + air / np.abs(air).max() * breath


def save(name, sound, peak=0.85):
    sound = sound / max(np.abs(sound).max(), 1e-9) * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((sound * 32767).astype("<i2").tobytes())


def beat(f, seconds=0.2):
    return tone([f * 1.6, f * 0.7], seconds) * np.exp(-time(seconds) * 24) * np.minimum(time(seconds) * 200, 1)


def heartbeat():
    s = np.zeros(int(1.0 * RATE))
    for at, f, g in ((0.02, 62, 1.0), (0.28, 52, 0.65)):
        b = beat(f) + 0.15 * noise(0.2, 40, 180) * np.exp(-time(0.2) * 30)
        s[int(at * RATE):int(at * RATE) + len(b)] += b * g
    return s


def breath():
    """One slow in and out, shaky."""
    into = noise(1.3, 500, 2600) * shape([(0, 0), (0.6, 0.7), (1, 0)], 1.3)
    out = noise(1.6, 250, 1500) * shape([(0, 0), (0.25, 1), (1, 0)], 1.6)
    shake = 0.85 + 0.15 * tone(11, 3.2)
    return np.concatenate([into, np.zeros(int(0.15 * RATE)), out, np.zeros(int(0.15 * RATE))])[:int(3.2 * RATE)] * shake


def gasp():
    return noise(0.7, 700, 3800) * shape([(0, 0), (0.12, 1), (0.45, 0.35), (1, 0)], 0.7) + 0.25 * voice([320, 420], 0.7, [(800, 1), (1600, 0.5)], 0.6) * shape([(0, 0), (0.1, 1), (0.6, 0), (1, 0)], 0.7)


def friction(seconds, pitches, clicks):
    """Wood against wood: a train of small slips whose rate wanders."""
    n = int(seconds * RATE)
    s = np.zeros(n)
    at = 0.0
    while at < seconds - 0.03:
        rate = np.interp(at / seconds, np.linspace(0, 1, len(clicks)), clicks)
        t = time(0.03)
        slip = sum(np.sin(2 * np.pi * p * t * (1 + RNG.uniform(-0.04, 0.04))) for p in pitches) * np.exp(-t * 190)
        i = int(at * RATE)
        s[i:i + len(slip)] += slip * RNG.uniform(0.4, 1.0)
        at += 1 / rate * RNG.uniform(0.85, 1.15)
    return s * shape([(0, 0), (0.1, 1), (0.8, 0.8), (1, 0)], seconds)


def creak():
    return friction(0.9, (430, 1120, 1770), [38, 95, 60, 130, 45])


def slide():
    return noise(0.8, 120, 900) * shape([(0, 0), (0.15, 0.8), (0.75, 0.5), (0.9, 1), (1, 0)], 0.8) + 0.5 * friction(0.8, (240, 610), [30, 55, 40])


def slam():
    knock = noise(0.9, 50, 700) * np.exp(-time(0.9) * 11) + tone([110, 60], 0.9) * np.exp(-time(0.9) * 9)
    return knock + 0.3 * noise(0.9, 900, 3000) * np.exp(-time(0.9) * 18) * tone(47, 0.9)


def call():
    """A far, soft voice with two syllables, as if somebody says a name."""
    one = voice([262, 294, 282], 0.55, [(750, 1), (1150, 0.7), (2600, 0.2)]) * shape([(0, 0), (0.2, 1), (0.8, 0.7), (1, 0)], 0.55)
    two = voice([330, 300, 220], 1.1, [(380, 1), (2000, 0.4), (2700, 0.2)]) * shape([(0, 0), (0.15, 1), (0.6, 0.5), (1, 0)], 1.1)
    dry = np.concatenate([one, np.zeros(int(0.06 * RATE)), two, np.zeros(int(1.2 * RATE))])
    wet = dry.copy()
    for delay, gain in ((0.13, 0.45), (0.29, 0.3), (0.47, 0.2), (0.71, 0.12)):
        d = int(delay * RATE)
        wet[d:] += dry[:-d] * gain
    return wet


def moan():
    s = voice([147, 165, 139, 123], 3.4, [(420, 1), (880, 0.5), (2500, 0.15)], 0.35)
    rattle = 0.55 + 0.45 * np.clip(tone([19, 31, 14], 3.4) * 3, -1, 1)
    return s * rattle * shape([(0, 0), (0.2, 1), (0.75, 0.8), (1, 0)], 3.4)


def sting():
    seconds = 1.7
    high = sum(tone([f * 0.93, f * 1.05, f], seconds, 0.02, 17) for f in (587, 622, 932, 988, 1397))
    low = tone([75, 38], seconds) * 4
    hit = noise(seconds, 200, 7000) * np.exp(-time(seconds) * 6) * 5
    return np.tanh((high + low + hit) * 0.55 * shape([(0, 1), (0.35, 0.75), (1, 0)], seconds))


def chase():
    """A loop of 8 beats: low drum, a racing string figure and a thin high note."""
    beat_time = 0.375
    seconds = beat_time * 8
    s = np.zeros(int(seconds * RATE))
    for i in range(16):
        b = beat(70 if i % 4 == 0 else 55, 0.18)
        at = int(i * beat_time / 2 * RATE)
        s[at:at + len(b)] += b * (1.0 if i % 4 == 0 else 0.55)
        f = (110, 116.5)[(i // 2) % 2]
        t = time(beat_time / 2)
        saw = sum(np.sin(2 * np.pi * f * k * t) / k for k in range(1, 12)) * np.exp(-t * 11)
        s[at:at + len(saw)] += saw * 0.3
    s += 0.06 * (tone(1245, seconds, 0.006, 6) + tone(1319, seconds, 0.006, 6.5))
    return s + 0.1 * noise(seconds, 3000, 8000) * np.abs(tone(1 / (beat_time / 2), seconds)) ** 8


def drone():
    """A loop of low unease under the hunt."""
    seconds = 8.0
    s = sum(tone(f, seconds) * g for f, g in ((55, 1.0), (58.25, 0.8), (82.5, 0.35), (110.5, 0.2)))
    return s + 0.8 * noise(seconds, 30, 220) + 0.12 * noise(seconds, 1800, 2400) * (0.5 + 0.5 * tone(0.25, seconds))


def flicker():
    s = np.zeros(int(0.45 * RATE))
    for at in (0.0, 0.07, 0.2, 0.26, 0.31):
        t = time(0.04)
        i = int(at * RATE)
        s[i:i + len(t)] += (np.sin(2 * np.pi * 100 * t) + noise(0.04, 1500, 6000)) * np.exp(-t * 90)
    return s


def bell(f, seconds, partials=(1.0, 2.76, 5.4, 8.93)):
    t = time(seconds)
    return sum(tone(f * p, seconds) * np.exp(-t * (1.2 + i * 1.6)) / (i + 1) for i, p in enumerate(partials))


def found():
    return bell(660, 1.4) + np.concatenate([np.zeros(int(0.12 * RATE)), bell(880, 1.28)]) * 0.7


def altar():
    return bell(220, 3.5) + 0.5 * bell(331, 3.5)


def incense():
    return bell(1320, 2.6, (1.0, 2.0, 2.41)) + 0.25 * noise(2.6, 2500, 7000) * np.exp(-time(2.6) * 4)


def gate():
    return np.concatenate([friction(1.6, (90, 230, 540), [14, 40, 22, 60]), np.zeros(int(0.4 * RATE))]) + np.concatenate([np.zeros(int(0.6 * RATE)), bell(294, 1.4)])


def caught():
    return voice([520, 700, 180], 1.4, [(900, 1), (1500, 0.8), (3000, 0.4)], 0.5) * shape([(0, 0), (0.06, 1), (0.5, 0.6), (1, 0)], 1.4) + 0.7 * tone([60, 32], 1.4) * shape([(0, 1), (1, 0)], 1.4)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for make in (heartbeat, breath, gasp, creak, slide, slam, call, moan, sting, chase, drone, flicker, found, altar, incense, gate, caught):
        save(make.__name__, make())


main()
