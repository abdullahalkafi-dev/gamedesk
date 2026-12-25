"""Makes the sounds of the Island Hunt: drum, horn and whisper. Computed, so no licence is needed.

.venv/Scripts/python tools/make_hunt_sounds.py   ->  games/island/audio/hunt/*.wav
"""
import pathlib, wave
import numpy as np

OUT = pathlib.Path(__file__).resolve().parent.parent / "games/island/audio/hunt"
RATE = 44100
RNG = np.random.default_rng(3)


def times(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def soft_noise(n, low, high):
    f = np.fft.rfftfreq(n, 1 / RATE)
    spectrum = np.fft.rfft(RNG.standard_normal(n)) / (1 + (low / np.maximum(f, 1)) ** 4) / (1 + (f / high) ** 4)
    s = np.fft.irfft(spectrum, n)
    return s / np.abs(s).max()


def room(sound, seconds=2.2, level=0.35):
    """An open valley: a long, dark echo."""
    n = int(seconds * RATE)
    tail = soft_noise(n, 80, 1800) * np.exp(-times(seconds) * 3.2)
    size = len(sound) + n
    wet = np.fft.irfft(np.fft.rfft(sound, size) * np.fft.rfft(tail, size), size)
    return np.pad(sound, (0, n)) + wet / np.abs(wet).max() * level


def hit(strength):
    """One stroke on a big drum: the skin's falling note, its overtones and the stick."""
    t = times(1.6)
    skin = sum(a * np.sin(2 * np.pi * np.cumsum(f * (1 + 0.35 * np.exp(-t * 26))) / RATE) * np.exp(-t * d)
               for f, a, d in ((62, 1, 3.4), (99, .5, 5.5), (141, .32, 8), (178, .2, 11)))
    return (skin + soft_noise(len(t), 300, 3500) * np.exp(-t * 90) * 0.7) * strength


def drum():
    track = np.zeros(int(3.4 * RATE))
    for at, strength in ((0, 1), (.55, .55), (.80, .65), (1.05, 1), (1.6, .5), (1.75, .6), (1.9, 1)):
        s = hit(strength)
        i = int(at * RATE)
        track[i:i + len(s)] += s[:len(track) - i]
    return room(track)


def horn():
    """A shell horn: breath first, then a rising note with rich overtones."""
    t = times(2.6)
    f = 196 * (1 + 0.06 * np.minimum(t / 0.35, 1) - 0.05 * np.clip((t - 2.0) / 0.6, 0, 1)) * (1 + 0.006 * np.sin(2 * np.pi * 5.2 * t))
    p = 2 * np.pi * np.cumsum(f) / RATE
    bright = np.interp(t, [0, .3, 1.2, 2.6], [.3, 1, .9, .4])
    tone = sum(np.sin(p * k) * bright ** k / k ** 1.15 for k in range(1, 12))
    loud = np.interp(t, [0, .18, .5, 2.0, 2.6], [0, .7, 1, .9, 0])
    return room((tone + soft_noise(len(t), 400, 2600) * 0.25) * loud, level=0.5)


def whisper():
    t = times(1.8)
    voice = sum(soft_noise(len(t), f * 0.85, f * 1.15) * a for f, a in ((900, 1), (1900, .8), (3300, .5)))
    syllables = np.maximum(np.sin(2 * np.pi * 2.6 * t + 0.6 * np.sin(5 * t)), 0) ** 1.5
    return room(voice * syllables * np.sin(np.pi * t / 1.8) + 0.12 * np.sin(2 * np.pi * 660 * t) * np.exp(-t * 3), 1.6, 0.6)


OUT.mkdir(parents=True, exist_ok=True)
for make in (drum, horn, whisper):
    s = make()
    s = np.tanh(s / np.abs(s).max() * 1.4)
    data = (s / np.abs(s).max() * 0.8 * 32767).astype("<i2")
    with wave.open(str(OUT / f"{make.__name__}.wav"), "wb") as f:
        f.setnchannels(1), f.setsampwidth(2), f.setframerate(RATE)
        f.writeframes(data.tobytes())
    print(f"{make.__name__}: {len(data) / RATE:.1f} s")
