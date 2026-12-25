"""Makes the wind and night loops: computed, seamless, so no recording or licence is needed.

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


def wind():
    return hiss(16, band(90, 700, 1.6)) * (0.35 + 0.65 * slow(16, 7, 3)) + 0.4 * hiss(16, band(900, 5000, 1.0)) * slow(16, 9, 4) ** 2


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


OUT.mkdir(parents=True, exist_ok=True)
for make in (wind, night):
    s = make()
    s = s / np.abs(s).max() * 0.85
    with wave.open(str(OUT / f"{make.__name__}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((s * 32767).astype("<i2").tobytes())
    print(f"{make.__name__:10} {len(s) / RATE:4.0f} s  loudness {20 * np.log10(np.sqrt((s ** 2).mean())):6.1f} dB  joint {abs(s[0] - s[-1]):.3f}")
