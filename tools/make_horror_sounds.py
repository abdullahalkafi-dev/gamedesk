"""Makes the computed sounds of the horror night. The recorded ones are in assets_src/sounds (tools/fetch_sounds.py).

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


def gasp():
    return noise(0.7, 700, 3800) * shape([(0, 0), (0.12, 1), (0.45, 0.35), (1, 0)], 0.7) + 0.25 * voice([320, 420], 0.7, [(800, 1), (1600, 0.5)], 0.6) * shape([(0, 0), (0.1, 1), (0.6, 0), (1, 0)], 0.7)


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


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for make in (gasp, call, flicker, found, altar, incense):
        save(make.__name__, make())


main()
