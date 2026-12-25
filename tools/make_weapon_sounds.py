"""Synthesises every weapon sound as 44.1 kHz mono WAV files and checks them.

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


def thump(length, start, end, time):
    t = seconds(length)
    freq = end + (start - end) * np.exp(-t / .025)
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE) * decay(length, time, .001)


# Shots: how loud and long the crack, the body, the low punch and the tail are, per weapon.
SHOTS = {
    "rifle": dict(crack=1.0, body=(180, 4200, .045), punch=(190, 55, .07, .9), action=2600, tail=(.32, 2200, .3), drive=2.6),
    "smg": dict(crack=.85, body=(300, 4800, .028), punch=(220, 80, .045, .6), action=3300, tail=(.2, 2800, .2), drive=2.2),
    "pistol": dict(crack=1.1, body=(350, 3800, .032), punch=(260, 75, .05, .7), action=2900, tail=(.24, 2400, .22), drive=2.4),
    "shotgun": dict(crack=.9, body=(90, 3200, .085), punch=(150, 38, .13, 1.3), action=1800, tail=(.55, 1600, .4), drive=3.4),
    "sniper": dict(crack=1.3, body=(120, 5200, .065), punch=(170, 40, .12, 1.2), action=2200, tail=(.9, 2000, .42), drive=3.2),
}


def shot(spec):
    low, high, time = spec["body"]
    high *= rng.uniform(.9, 1.1)
    punch_start, punch_end, punch_time, punch_level = spec["punch"]
    tail_time, tail_high, tail_level = spec["tail"]
    length = tail_time * 3.2
    crack = band(noise(.012), 1800) * decay(.012, .0018, .00005) * spec["crack"] * 2.2
    body = band(noise(.4), low, high) * decay(.4, time) * 1.6
    punch = thump(.5, punch_start, punch_end, punch_time) * punch_level
    tail = band(noise(length), 120, tail_high) * decay(length, tail_time, .012) * tail_level
    tail *= 1 + .35 * band(noise(length), None, 14) * 8
    parts = [(0, crack), (0.0004, body), (0, punch), (.004, tail), (rng.uniform(.028, .04), click(spec["action"], .28))]
    for _ in range(3):  # the sound coming back off walls and ground
        parts.append((rng.uniform(.06, .22), band(noise(.12), 200, tail_high * .7) * decay(.12, .03, .004) * tail_level * .6))
    out = np.tanh(mix(*parts) * spec["drive"])
    out = band(out, None, 8500) + band(out, None, 220) * .8  # keep the weight, soften the fizz
    return out


def far_shot(spec):
    """Heard from far away: the sharp parts are gone and the echoes take over."""
    tail_time = spec["tail"][0] * 1.7
    base = band(shot(spec), None, 1100, 3)
    echoes = [(0, base * .7)]
    for _ in range(5):
        echoes.append((rng.uniform(.05, .45), band(base[:int(.12 * RATE)], 90, rng.uniform(400, 900)) * rng.uniform(.2, .45)))
    echoes.append((.02, band(noise(tail_time * 3), 80, 700) * decay(tail_time * 3, tail_time, .05) * .25))
    return mix(*echoes)


def handling():
    scrape = lambda length, low, high: band(noise(length), low, high) * np.sin(np.pi * seconds(length) / length)
    return {
        "mag_out": mix((0, click(2100, .7)), (.015, scrape(.16, 700, 3500) * .22), (.15, click(1100, .5, .012))),
        "mag_in": mix((0, scrape(.13, 500, 2800) * .25), (.12, click(1300, .9, .012)), (.125, thump(.12, 260, 120, .025) * .6), (.2, click(3200, .5))),
        "bolt": mix((0, click(2400, .8)), (.01, scrape(.09, 900, 5000) * .3), (.14, click(1700, 1.0, .01)), (.145, ring(.2, (2150, 3420), .04) * .12)),
        "bolt_cycle": mix((0, click(1900, .7)), (.05, scrape(.13, 800, 4200) * .28), (.19, click(1500, .6)), (.33, scrape(.12, 900, 4600) * .3),
                          (.45, click(2300, .9, .01)), (.5, click(2800, .5))),
        "pump": mix((0, click(1200, .8, .012)), (.02, scrape(.14, 400, 3200) * .42), (.17, click(900, .9, .016)), (.29, scrape(.11, 500, 3800) * .38),
                    (.41, click(1600, 1.0, .012)), (.415, thump(.1, 200, 90, .02) * .5)),
        "shell_load": mix((0, click(2600, .4)), (.02, scrape(.07, 600, 3000) * .25), (.09, click(1400, .8, .012)), (.095, thump(.08, 300, 150, .015) * .35)),
        "dry": mix((0, click(3200, .8, .004)), (.035, click(2200, .35, .004))),
        "switch": mix((0, scrape(.18, 300, 2500) * .2), (.04, click(1500, .35)), (.16, click(2600, .45))),
        "pin": mix((0, click(4200, .6)), (.03, ring(.4, (3900, 6100, 8300), .09) * .25)),
        "throw": scrape(.3, 250, 1600) * .5,
    }


def shells_and_hits():
    out = {}
    for i in range(3):
        brass = (rng.uniform(3600, 4400), rng.uniform(5800, 6600), rng.uniform(8600, 9400))
        out[f"shell_casing_{i}"] = mix((0, ring(.25, brass, .05) * .5), (.085 + .01 * i, ring(.18, brass, .035) * .25), (.14 + .012 * i, ring(.12, brass, .02) * .12))
        out[f"impact_metal_{i}"] = mix((0, band(noise(.02), 2000) * decay(.02, .003)),
                                       (0, ring(.5, (rng.uniform(900, 1500), rng.uniform(2300, 3100), rng.uniform(4300, 5600)), .09) * .6))
        out[f"impact_concrete_{i}"] = mix((0, band(noise(.06), 700, 6000) * decay(.06, .008)), (0, thump(.1, 300, 110, .016) * .5),
                                          (.02, band(noise(.2), 1800, 7000) * decay(.2, .05, .01) * .18))
        out[f"impact_wood_{i}"] = mix((0, band(noise(.05), 300, 3500) * decay(.05, .007)),
                                      (0, ring(.15, (rng.uniform(230, 320), rng.uniform(620, 760), 1450), .03) * .7))
        out[f"impact_earth_{i}"] = mix((0, band(noise(.14), 90, 1600) * decay(.14, .022, .002)), (0, thump(.12, 170, 60, .03) * .8),
                                       (.03, band(noise(.2), 1200, 4000) * decay(.2, .05, .02) * .1))
        out[f"impact_water_{i}"] = mix((0, band(noise(.3), 500, 6500) * decay(.3, .06, .006)), (.01, thump(.2, 420, 130, .04) * .5),
                                       (.08, band(noise(.3), 2000, 9000) * decay(.3, .08, .03) * .25))
    for i in range(2):
        low = (rng.uniform(1500, 1900), rng.uniform(2700, 3300))
        out[f"shell_shot_{i}"] = mix((0, ring(.2, low, .025) * .5), (.0, click(900, .4)), (.11, ring(.14, low, .015) * .2))
        out[f"target_clang_{i}"] = mix((0, band(noise(.03), 1000) * decay(.03, .004) * .8), (0, ring(1.0, (523 + 40 * i, 1244 + 70 * i, 2093, 3150), .22) * .55))
        out[f"bounce_{i}"] = mix((0, click(1100 + 300 * i, .7, .012)), (0, ring(.15, (780 + 120 * i, 1930), .03) * .4))
    return out


def big():
    out = {}
    for i in range(2):
        boom = thump(1.4, 120, 28, .3) * 1.4
        blast = band(noise(.6), 60, 2500) * decay(.6, .11) * 2.2
        crack = band(noise(.02), 1500) * decay(.02, .004) * 2
        rumble = band(noise(2.6), 30, 420) * decay(2.6, .7, .04) * 1.3
        debris = band(noise(1.8), 1500, 7000) * decay(1.8, .45, .15) * np.clip(band(noise(1.8), None, 30) * 14, 0, 1) * .5
        heavy = np.tanh(mix((0, crack), (0, blast), (0, boom), (.03, rumble), (.12, debris)) * 1.8)
        out[f"explosion_{i}"] = band(heavy, None, 5000) + band(heavy, None, 180) * .8
    out["flash_bang"] = np.tanh(mix((0, band(noise(.05), 900) * decay(.05, .008) * 3), (0, band(noise(.5), 150, 6000) * decay(.5, .07)),
                                    (0, thump(.4, 200, 60, .08))) * 3)
    t = seconds(4.0)
    out["flash_ring"] = (np.sin(2 * np.pi * 4100 * t) + .5 * np.sin(2 * np.pi * 4127 * t) + .2 * np.sin(2 * np.pi * 8200 * t)) * np.minimum(t / .02, 1) * np.exp(-t / 1.2) * .5
    t = seconds(5.0)
    hiss = band(noise(5.0), 1600, 9000) * np.minimum(t / .08, 1) * np.clip((5 - t) / 3.5, 0, 1)
    out["smoke_hiss"] = mix((0, hiss * (1 + .5 * band(noise(5.0), None, 9) * 6)), (0, click(1800, .8)))
    t = seconds(2.6)
    crackle = band(noise(2.6), 900, 6000) * np.clip(band(noise(2.6), None, 45) * 16 - .35, 0, 1) * 1.6
    out["burn"] = (band(noise(2.6), 100, 900) * .5 + crackle) * np.minimum(t / .3, 1) * np.clip((2.6 - t) / .2, 0, 1)
    return out


def interface():
    tone = lambda f, length, time: (np.sin(2 * np.pi * f * seconds(length)) + .25 * np.sin(4 * np.pi * f * seconds(length))) * decay(length, time, .002)
    return {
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
    sounds = {}
    for name, spec in SHOTS.items():
        for i in range(3):
            sounds[f"shot_{name}_{i}"] = (shot(spec), .92)
            sounds[f"shot_{name}_far_{i}"] = (far_shot(spec), .6)
    quiet = {"dry": .4, "switch": .35, "pin": .5, "throw": .35, "hit": .45, "headshot": .55}
    for group in (handling(), shells_and_hits(), big(), interface()):
        for name, x in group.items():
            sounds[name] = (x, quiet.get(name, .92 if name.startswith(("explosion", "flash_bang")) else .7))
    for name, (x, peak) in sounds.items():
        x = finish(x, peak)
        save(name, x)
        if "--report" in sys.argv:
            report(name, x)
    print(len(sounds), "sounds")
