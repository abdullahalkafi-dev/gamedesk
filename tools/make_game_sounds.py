"""Makes the sounds of the small games: whistle, cheer, reel, net, drum roll, ball and taunt."""
from pathlib import Path
import wave
import numpy as np

RATE = 24000
OUT = Path(__file__).resolve().parents[1] / "games" / "island" / "audio" / "games"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(7)


def time(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(size, low, high):
    spectrum = np.fft.rfft(rng.normal(size=size))
    frequency = np.fft.rfftfreq(size, 1 / RATE)
    spectrum *= np.exp(-(frequency / high) ** 2) * (1 - np.exp(-(frequency / low) ** 2))
    result = np.fft.irfft(spectrum, size)
    return result / max(np.std(result), 0.001)


def fade(signal, rise=0.01, fall=0.05):
    signal = signal.copy()
    a, b = int(RATE * rise), int(RATE * fall)
    signal[:a] *= np.linspace(0, 1, a)
    signal[-b:] *= np.linspace(1, 0, b)
    return signal


def write(name, signal):
    signal = signal / max(np.abs(signal).max(), 0.001) * 0.8
    with wave.open(str(OUT / (name + ".wav")), "wb") as sound:
        sound.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        sound.writeframes((signal * 32767).astype("<i2").tobytes())


# a pea whistle: a high tone that flutters, blown twice
t = time(0.9)
pitch = 2300 + 140 * np.sign(np.sin(2 * np.pi * 38 * t))
tone = np.sin(2 * np.pi * np.cumsum(pitch) / RATE) + 0.3 * np.sin(4 * np.pi * np.cumsum(pitch) / RATE)
gate = ((t < 0.22) | (t > 0.32)).astype(float)
write("whistle", fade((tone + 0.15 * noise(t.size, 2000, 5000)) * gate))

# a small crowd: many voices that rise and fall, and hand claps
t = time(3.0)
crowd = np.zeros(t.size)
for _ in range(45):
    start = rng.uniform(0, 0.6)
    voice = rng.uniform(260, 640) * (1 + 0.12 * np.sin(np.pi * np.clip((t - start) / 2.0, 0, 1)))
    phase = 2 * np.pi * np.cumsum(voice * (1 + 0.02 * np.sin(2 * np.pi * rng.uniform(4, 7) * t))) / RATE
    envelope = np.clip((t - start) / 0.25, 0, 1) * np.clip((start + rng.uniform(1.4, 2.4) - t) / 0.6, 0, 1)
    crowd += (np.sin(phase) + 0.5 * np.sin(2 * phase) + 0.25 * np.sin(3 * phase)) * envelope
crowd = crowd / np.std(crowd) + 0.9 * noise(t.size, 500, 2600) * np.sin(np.pi * t / 3.0)
clap = noise(int(RATE * 0.02), 900, 4000) * np.exp(-time(0.02) * 260)
for at in rng.uniform(0.2, 2.6, 160):
    i = int(at * RATE)
    crowd[i:i + clap.size] += clap * rng.uniform(0.5, 1.2)
write("cheer", fade(crowd, 0.1, 0.6))

# a reel: quick clicks of the ratchet
reel = np.zeros(int(RATE * 0.5))
click = noise(int(RATE * 0.008), 1800, 6000) * np.exp(-time(0.008) * 700)
for i in range(11):
    at = int(i * 0.045 * RATE)
    reel[at:at + click.size] += click * rng.uniform(0.7, 1.0)
write("reel", reel)

t = time(0.6)
write("net", fade(noise(t.size, 300, 2200) * np.exp(-t * 8), 0.02))

t = time(1.6)
drum = np.zeros(t.size)
hit = time(0.12)
stroke = (np.sin(2 * np.pi * 180 * hit) + 0.8 * noise(hit.size, 200, 3000)) * np.exp(-hit * 45)
for i, at in enumerate(np.arange(0, 1.2, 0.045)):
    j = int(at * RATE)
    drum[j:j + stroke.size] += stroke * (0.3 + 0.7 * at / 1.2)
crash = np.sin(2 * np.pi * 90 * t[:int(RATE * 0.35)]) * 3 * np.exp(-t[:int(RATE * 0.35)] * 12)
j = int(1.22 * RATE)
drum[j:j + crash.size] += crash
write("drum", fade(drum))

t = time(0.35)
write("post", (np.sin(2 * np.pi * 420 * t) + 0.6 * np.sin(2 * np.pi * 1130 * t)) * np.exp(-t * 14))

t = time(0.15)
write("bounce", (np.sin(2 * np.pi * (150 - 300 * t) * t) + 0.25 * noise(t.size, 100, 900)) * np.exp(-t * 35))

# two teasing notes, as a child calls "you can't find me"
parts = []
for freq, seconds in [(880, 0.16), (660, 0.16), (990, 0.16), (660, 0.3)]:
    t = time(seconds)
    parts.append(fade(np.sin(2 * np.pi * freq * t) + 0.3 * np.sin(4 * np.pi * freq * t), 0.01, 0.06))
write("taunt", np.concatenate(parts))
