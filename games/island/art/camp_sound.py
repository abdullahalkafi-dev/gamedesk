"""Makes the alarm of the military camp: a hand cranked siren that rises and falls, as a seamless loop.

.venv/Scripts/python games/island/art/camp_sound.py  ->  zones/camp/alarm.wav
"""
import pathlib
import wave

import numpy as np

OUT = pathlib.Path(__file__).resolve().parent.parent / "zones/camp/alarm.wav"
RATE = 32000
SECONDS = 6.0

t = np.linspace(0, SECONDS, int(RATE * SECONDS), endpoint=False)
rise = 0.5 - 0.5 * np.cos(2 * np.pi * t / SECONDS)
pitch = 390 + 360 * rise ** 0.6
# whole turns over the loop, so that the end meets the start
pitch *= np.round(pitch.sum() / RATE) / (pitch.sum() / RATE)
phase = 2 * np.pi * np.cumsum(pitch) / RATE
rng = np.random.default_rng(9)
tone = sum(np.sin(phase * k) / k ** 1.1 for k in range(1, 8)) + 0.5 * np.sin(phase * 1.26)
chop = 1.0 + 0.25 * np.sign(np.sin(phase * 0.125))
air = np.fft.irfft(np.fft.rfft(rng.standard_normal(len(t))) * np.exp(-((np.fft.rfftfreq(len(t), 1 / RATE) - 2200) / 1500) ** 2), len(t))
sound = tone * chop * (0.55 + 0.45 * rise) + air / np.abs(air).max() * 0.12
sound = sound / np.abs(sound).max() * 0.8
with wave.open(str(OUT), "wb") as out:
    out.setnchannels(1)
    out.setsampwidth(2)
    out.setframerate(RATE)
    out.writeframes((sound * 32767).astype("<i2").tobytes())
print("alarm.wav", round(len(t) / RATE, 1), "s")
