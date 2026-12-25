"""Makes the nature sounds: seamless loops, computed, so no recording or licence is needed.

.venv/Scripts/python tools/make_ambience.py   ->  games/island/audio/ambience/*.wav
"""
import pathlib, wave
import numpy as np

OUT = pathlib.Path(__file__).resolve().parent.parent / "games/island/audio/ambience"
RATE = 32000
RNG = np.random.default_rng(5)


def hiss(seconds, shape):
    """Noise with the loudness `shape(frequency)`. It is made from whole waves, so it loops without a click."""
    n = int(seconds * RATE)
    f = np.fft.rfftfreq(n, 1 / RATE)
    s = np.fft.irfft(np.exp(2j * np.pi * RNG.random(len(f))) * shape(np.maximum(f, 1)), n)
    return s / np.abs(s).max()


def band(low, high, slope=1.0):
    return lambda f: 1 / (1 + (low / f) ** 4) / (1 + (f / high) ** 4) / f ** (slope / 2)


def slow(seconds, waves, seed=0):
    """A smooth random curve from 0 to 1 that ends where it starts."""
    t = np.linspace(0, 2 * np.pi, int(seconds * RATE), endpoint=False)
    r = np.random.default_rng(seed)
    c = sum(np.sin(t * k + r.random() * 7) / k ** 0.5 for k in range(1, waves + 1))
    return (c - c.min()) / (c.max() - c.min())


def add(track, sound, at, gain=1.0):
    """Mixes a short sound in; what runs over the end continues at the start."""
    i = (int(at * RATE) + np.arange(len(sound))) % len(track)
    track[i] += sound * gain


def whistle(notes, seconds, wobble=0.0, beat=30.0):
    """A bird note: the pitch moves through `notes` (Hz), with soft ends."""
    t = np.linspace(0, 1, int(seconds * RATE))
    f = np.interp(t, np.linspace(0, 1, len(notes)), notes) * (1 + wobble * np.sin(2 * np.pi * beat * t * seconds))
    p = 2 * np.pi * np.cumsum(f) / RATE
    return (np.sin(p) + 0.18 * np.sin(2 * p)) * np.sin(np.pi * t) ** 0.7


def bubbles(seconds, per_second, low, high):
    track = np.zeros(int(seconds * RATE))
    for _ in range(int(seconds * per_second)):
        t = np.arange(int(RATE * RNG.uniform(0.015, 0.06))) / RATE
        f = np.exp(RNG.uniform(np.log(low), np.log(high)))
        add(track, np.sin(2 * np.pi * f * t * (1 + t * 5)) * np.exp(-t * 70) * np.minimum(t * 900, 1), RNG.uniform(0, seconds), RNG.uniform(0.1, 1))
    return track / np.abs(track).max()


def waterfall():
    return hiss(8, band(70, 5200, 0.9)) * (0.85 + 0.15 * slow(8, 14)) + 0.35 * hiss(8, band(30, 160, 1.5))


def river():
    return 0.5 * hiss(10, band(250, 2600, 1.1)) * (0.7 + 0.3 * slow(10, 10)) + 0.55 * bubbles(10, 55, 350, 1500)


def sea():
    s = np.zeros(int(24 * RATE))
    for i, at in enumerate((0.0, 7.1, 13.2, 19.0)):  # four breakers of different size
        n = int(8.5 * RATE)
        t = np.linspace(0, 1, n)
        crash = np.interp(t, [0, 0.25, 0.36, 0.5, 1], [0, 0.25, 1, 0.55, 0])
        roll = np.interp(t, [0, 0.3, 0.5, 1], [0, 1, 0.5, 0])
        add(s, hiss(8.5, band(350, 6000, 0.8)) * crash ** 1.5 * 0.8 + hiss(8.5, band(50, 500, 1.4)) * roll, at, 0.75 + 0.25 * (i % 2))
    return s + 0.12 * hiss(24, band(80, 900, 1.5))


def wind():
    return hiss(16, band(90, 700, 1.6)) * (0.35 + 0.65 * slow(16, 7, 3)) + 0.4 * hiss(16, band(900, 5000, 1.0)) * slow(16, 9, 4) ** 2


def rain():
    s = 0.6 * hiss(8, band(900, 9000, 0.4)) + 0.25 * hiss(8, band(100, 500, 1.2))
    return s + 0.5 * bubbles(8, 260, 1500, 6000)


def birds():
    s = 0.012 * hiss(40, band(300, 3000, 1.0))
    r = np.random.default_rng(21)
    for _ in range(9):  # warbler (uguisu): a long flat note, then a quick curl
        at, k = r.uniform(0, 40), r.uniform(0.94, 1.07)
        g = r.uniform(0.15, 0.5)
        add(s, whistle([1650 * k, 1660 * k], 0.85), at, g * 0.8)
        for j, notes in enumerate(([2700, 3700], [3900, 2300], [2500, 2150])):
            add(s, whistle([n * k for n in notes], 0.15), at + 0.92 + j * 0.14, g)
    for _ in range(26):  # sparrows and other small birds
        at, k, g = r.uniform(0, 40), r.uniform(0.85, 1.25), r.uniform(0.05, 0.22)
        for j in range(r.integers(2, 7)):
            add(s, whistle([4300 * k, 5200 * k, 3900 * k], 0.07), at + j * r.uniform(0.11, 0.17), g)
    for _ in range(4):  # koel: rising double call
        at, g = r.uniform(0, 40), r.uniform(0.1, 0.22)
        for j in range(4):
            add(s, whistle([820 + j * 50, 900 + j * 55, 1250 + j * 70], 0.42), at + j * 0.75, g)
    return s


def night():
    n = int(20 * RATE)
    t = np.arange(n) / RATE
    s = 0.02 * hiss(20, band(200, 1500, 1.4))
    for pitch, pulse, slow_beat, g in ((4400, 30, 1.5, 0.30), (4850, 26, 1.05, 0.2), (3600, 40, 0.65, 0.16)):  # crickets
        s += np.sin(2 * np.pi * pitch * t) * np.clip(np.sin(2 * np.pi * pulse * t), 0, 1) * np.clip(np.sin(2 * np.pi * slow_beat * t) * 3, 0, 1) * g
    r = np.random.default_rng(8)
    for _ in range(26):  # frogs in the paddies
        at, k, g = r.uniform(0, 20), r.uniform(0.8, 1.3), r.uniform(0.1, 0.4)
        for j in range(r.integers(2, 5)):
            u = np.arange(int(0.16 * RATE)) / RATE
            croak = np.sin(2 * np.pi * 620 * k * u) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 55 * u))) * np.sin(np.pi * u / 0.16)
            add(s, croak, at + j * 0.27, g)
    return s


def dread():
    """For the haunted forest: a low moan, creaks and far whispers."""
    n = int(30 * RATE)
    t = np.arange(n) / RATE
    s = sum(np.sin(2 * np.pi * f * t + 2.5 * np.sin(2 * np.pi * t * k / 30)) * g for f, k, g in ((41.2, 2, 0.5), (43.6, 3, 0.4), (61.8, 5, 0.22), (87.0, 4, 0.10)))
    s = s * (0.45 + 0.55 * slow(30, 5, 9)) + 0.5 * hiss(30, band(150, 420, 1.5)) * slow(30, 8, 10) ** 2
    s += 0.10 * hiss(30, band(2200, 5200, 0.5)) * np.clip(slow(30, 60, 12) * 2 - 1, 0, 1)
    r = np.random.default_rng(13)
    for _ in range(5):
        u = np.arange(int(r.uniform(0.6, 1.4) * RATE)) / RATE
        f = r.uniform(190, 320) * (1 + 0.25 * np.sin(u * r.uniform(2, 5)))
        creak = np.sign(np.sin(2 * np.pi * np.cumsum(f * 0.12) / RATE)) * np.sin(2 * np.pi * np.cumsum(f * 3) / RATE)
        add(s, creak * np.sin(np.pi * u / u[-1]) ** 2, r.uniform(0, 30), 0.10)
    return s


OUT.mkdir(parents=True, exist_ok=True)
for make in (waterfall, river, sea, wind, rain, birds, night, dread):
    s = make()
    s = s / np.abs(s).max() * 0.85
    with wave.open(str(OUT / f"{make.__name__}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((s * 32767).astype("<i2").tobytes())
    print(f"{make.__name__:10} {len(s) / RATE:4.0f} s  loudness {20 * np.log10(np.sqrt((s ** 2).mean())):6.1f} dB  joint {abs(s[0] - s[-1]):.3f}")
