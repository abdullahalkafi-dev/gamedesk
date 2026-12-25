"""Create seamless vehicle effects from filtered noise and motor pulses."""
from pathlib import Path
import wave
import numpy as np

RATE = 24000
OUT = Path(__file__).resolve().parents[1] / "games" / "island" / "audio" / "vehicles"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(42)
t = np.arange(RATE * 2) / RATE


def noise(low, high):
    spectrum = np.fft.rfft(rng.normal(size=t.size))
    frequency = np.fft.rfftfreq(t.size, 1/RATE)
    spectrum *= np.exp(-frequency / high) * (1 - np.exp(-frequency / low))
    result = np.fft.irfft(spectrum, t.size)
    return result / max(np.std(result), 0.001)


def write(name, signal):
    signal = np.tanh(signal) * 0.72
    with wave.open(str(OUT / (name + ".wav")), "wb") as sound:
        sound.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        sound.writeframes((signal * 32767).astype("<i2").tobytes())


pulse = sum(np.sin(2*np.pi*40*k*t + .13*k) / k for k in range(1, 14))
write("engine", .39*pulse + .12*noise(45, 650))
write("horn", .42*np.sin(2*np.pi*390*t) + .31*np.sin(2*np.pi*495*t) + .12*np.sin(2*np.pi*780*t))
write("tyre", .24*noise(400, 3500) + .07*np.sin(2*np.pi*830*t))
write("splash", .27*noise(150, 2900)*(0.7+.3*np.sin(2*np.pi*2*t)))
