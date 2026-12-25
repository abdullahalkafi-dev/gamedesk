"""Synthesises the short signals of the guns that are computed, not recorded: dry click, bolt lock, near miss, glass and cloth hits, ringing ears, hit marks and range tones.

python tools/make_weapon_sounds.py [--report]
"""
import pathlib, sys, wave
import numpy as np
from scipy.signal import butter, sosfilt

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parent.parent / "games/island/audio/weapons"
rng = np.random.default_rng(7)


def seconds(length):
    return np.arange(int(length * RATE)) / RATE


def noise(length):
    return rng.uniform(-1, 1, int(length * RATE))


def band(x, low=None, high=None, order=2):
    if low and high:
        sos = butter(order, (low, high), "bandpass", fs=RATE, output="sos")
    elif low:
        sos = butter(order, low, "highpass", fs=RATE, output="sos")
    else:
        sos = butter(order, high, "lowpass", fs=RATE, output="sos")
    return sosfilt(sos, x)


def decay(length, time, attack=.0004):
    t = seconds(length)
    return np.minimum(t / attack, 1) * np.exp(-t / time)


def mix(*parts):
    """Each part is (start in seconds, samples)."""
    size = max(int(at * RATE) + len(x) for at, x in parts)
    out = np.zeros(size)
    for at, x in parts:
        start = int(at * RATE)
        out[start:start + len(x)] += x
    return out


def ring(length, freqs, time, gains=None):
    """A struck piece of metal or wood: a few partials that die away."""
    t = seconds(length)
    gains = gains or [1 / (i + 1) for i in range(len(freqs))]
    return sum(g * np.sin(2 * np.pi * f * rng.uniform(.98, 1.02) * t + rng.uniform(0, 6)) * np.exp(-t / (time / (1 + .5 * i)))
               for i, (f, g) in enumerate(zip(freqs, gains)))


def click(freq, level=1.0, time=.006):
    return level * mix((0, band(noise(.03), freq * .6, min(freq * 1.8, 18000)) * decay(.03, time * .5)),
                       (0, ring(.05, (freq, freq * 1.63, freq * 2.4), time) * .35))


def signals():
    tone = lambda f, length, time: (np.sin(2 * np.pi * f * seconds(length)) + .25 * np.sin(4 * np.pi * f * seconds(length))) * decay(length, time, .002)
    t = seconds(4.0)
    ringing = (np.sin(2 * np.pi * 4100 * t) + .5 * np.sin(2 * np.pi * 4127 * t) + .2 * np.sin(2 * np.pi * 8200 * t)) * np.minimum(t / .02, 1) * np.exp(-t / 1.2) * .5
    crack = mix((0, band(noise(.004), 2500) * decay(.004, .0012, .00005)), (.002, band(noise(.12), 900, 9000) * decay(.12, .022) * .45))
    glass = mix((0, band(noise(.05), 3000) * decay(.05, .012)), (0, ring(.3, (2900, 4700, 6800, 8100), .09) * .5),
                *[(at, click(5200 + 900 * i, .3 - .04 * i, .004)) for i, at in enumerate((.07, .11, .17, .24))])
    cloth = mix((0, band(noise(.09), 150, 1400) * decay(.09, .022, .002)), (.004, band(noise(.14), 900, 3500) * decay(.14, .04, .004) * .3))
    return {
        "crack": crack,
        "impact_glass": glass,
        "impact_cloth": cloth,
        "bolt_lock": mix((0, click(1500, .9, .007)), (.028, click(3900, .5, .004))),
        "dry": mix((0, click(3200, .8, .004)), (.035, click(2200, .35, .004))),
        "flash_ring": ringing,
        "hit": mix((0, tone(1850, .07, .016)), (0, click(2600, .3))),
        "headshot": mix((0, tone(2480, .2, .05)), (.035, tone(3310, .25, .06) * .8), (0, click(3800, .35))),
        "range_start": mix((0, tone(880, .16, .08)), (.2, tone(880, .16, .08)), (.4, tone(1760, .5, .2))),
        "range_end": mix((0, tone(1320, .25, .1)), (.18, tone(990, .25, .1)), (.36, tone(660, .6, .25))),
    }


def finish(x, peak):
    x = band(x, 25)  # no DC offset
    start = int(np.argmax(np.abs(x) > .02 * np.abs(x).max()))
    x = x[max(start - 20, 0):]
    loud = np.nonzero(np.abs(x) > .002 * np.abs(x).max())[0]
    x = x[:loud[-1] + 1].copy()
    fade = min(len(x), int(.012 * RATE))
    x[-fade:] *= np.linspace(1, 0, fade)
    x[:8] *= np.linspace(0, 1, 8)
    return x / np.abs(x).max() * peak


def save(name, x):
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x * 32767).astype("<i2").tobytes())


def report(name, x):
    spectrum = np.abs(np.fft.rfft(x))
    freqs = np.fft.rfftfreq(len(x), 1 / RATE)
    centre = (spectrum * freqs).sum() / spectrum.sum()
    onset = np.argmax(np.abs(x) > .5 * np.abs(x).max()) / RATE * 1000
    rms = 20 * np.log10(np.sqrt(np.mean(x[:int(.1 * RATE)] ** 2)))
    print(f"{name:22} {len(x) / RATE:5.2f} s  peak {np.abs(x).max():.2f}  dc {x.mean():+.4f}  rms100 {rms:6.1f} dB  centre {centre:6.0f} Hz  onset {onset:6.1f} ms")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    peaks = {"impact_cloth": .5, "bolt_lock": .45, "dry": .4, "hit": .45, "headshot": .55}
    sounds = signals()
    for name, x in sounds.items():
        x = finish(x, peaks.get(name, .7))
        save(name, x)
        if "--report" in sys.argv:
            report(name, x)
    print(len(sounds), "sounds")
