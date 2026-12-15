#!/usr/bin/env python3
"""Makes timer.oga, the sound of a finished timer: three low, soft notes that
rise, like a kalimba in another room. Run by `make sounds`; needs ffmpeg."""
import io
import math
import pathlib
import struct
import subprocess
import wave

RATE = 48000
# Start (s), frequency (Hz), strength.
NOTES = [(0.00, 392.00, 0.80), (0.26, 493.88, 0.72), (0.52, 587.33, 0.85)]
# Of each note: multiple of its frequency, level, seconds to fade to a third.
PARTIALS = [(1, 1.0, 0.55), (2, 0.16, 0.22), (3.01, 0.05, 0.09)]
# Seconds to rise, seconds in all and the loudest sample, of 1.
ATTACK, LENGTH, PEAK = 0.018, 2.6, 0.22

samples = [0.0] * int(RATE * LENGTH)
for start, pitch, strength in NOTES:
    for at in range(int(start * RATE), len(samples)):
        t = at / RATE - start
        rise = 0.5 - 0.5 * math.cos(math.pi * min(1, t / ATTACK))
        samples[at] += strength * rise * sum(
            level * math.exp(-t / fade) * math.sin(2 * math.pi * pitch * ratio * t)
            for ratio, level, fade in PARTIALS)
tail = int(0.3 * RATE)
for k in range(tail):
    samples[-1 - k] *= k / tail
top = max(map(abs, samples))
plain = io.BytesIO()
with wave.open(plain, "wb") as out:
    out.setnchannels(1)
    out.setsampwidth(2)
    out.setframerate(RATE)
    out.writeframes(b"".join(struct.pack("<h", round(32767 * PEAK * s / top)) for s in samples))
target = pathlib.Path(__file__).with_name("timer.oga")
subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "5", target],
               input=plain.getvalue(), check=True)
