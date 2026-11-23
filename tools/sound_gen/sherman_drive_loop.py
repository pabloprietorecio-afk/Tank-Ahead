"""Bucle del tanque propio en marcha a partir de un Sherman de verdad pasando a toda velocidad.

Uso: python3 tools/sound_gen/sherman_drive_loop.py tank_sherman_fast.ogg assets/audio/engine_drive.wav

Fuente: «Sherman tank, met grote snelheid rijden» (Nederlands Instituut voor Beeld en Geluid,
Wikimedia Commons, CC BY-SA 3.0; en la rama audio-raw como tank_sherman_fast.ogg). Se usa el
tramo en que el carro pasa más cerca (38,5-45,5 s: motor, orugas y rodaje a la vez). Se parte en
granos de 0,6 s, cada uno llevado al mismo nivel (para que no se oiga el acercarse y alejarse
del paso) y encadenados en otro orden con fundidos de igual potencia hasta un bucle de 10 s;
se cierra fundiendo el final con el principio, se quita lo de debajo de 25 Hz y se deja al nivel
del bucle anterior en la banda que da un móvil (por encima de 150 Hz), con el pico a -0,3 dBFS.
"""
import subprocess
import sys
import wave

import numpy as np

SRC, OUT = sys.argv[1], sys.argv[2]
SR = 22050
START, LENGTH = 38.5, 7.0
GRAIN, FADE, TOTAL = 0.6, 0.08, 10.0
TARGET_RMS_DB = -15.0

raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(START), "-t", str(LENGTH), "-i", SRC, "-vn", "-ac", "1",
    "-ar", str(SR), "-af", "highpass=f=25", "-f", "s16le", "-"], capture_output=True, check=True).stdout
x = np.frombuffer(raw, np.int16).astype(np.float64) / 32768.0

rng = np.random.default_rng(1944)
g = int(GRAIN * SR)
fade = int(FADE * SR)
step = g - fade
n_out = int(TOTAL * SR)
t = np.linspace(0.0, np.pi / 2.0, fade)
fade_in, fade_out = np.sin(t), np.cos(t)
level = np.sqrt(np.mean(x ** 2))

out = np.zeros(n_out + g + fade)
pos = 0
last = -10 * g
while pos < n_out + fade:
    while True:
        begin = int(rng.integers(0, len(x) - g))
        if abs(begin - last) > g:
            break
    last = begin
    grain = x[begin:begin + g].copy()
    grain *= level / (np.sqrt(np.mean(grain ** 2)) + 1e-9)
    grain[:fade] *= fade_in
    grain[-fade:] *= fade_out
    out[pos:pos + g] += grain
    pos += step

loop = out[:n_out].copy()
loop[:fade] = loop[:fade] * fade_in + out[n_out:n_out + fade] * fade_out

spec = np.fft.rfft(loop)
spec[np.fft.rfftfreq(len(loop), 1.0 / SR) < 150.0] = 0.0
rms = np.sqrt(np.mean(np.fft.irfft(spec, len(loop)) ** 2))
loop *= 10 ** (TARGET_RMS_DB / 20.0) / rms
peak = np.max(np.abs(loop))
if peak > 0.97:
    loop *= 0.97 / peak
pcm = (np.clip(loop, -1.0, 1.0) * 32767).astype(np.int16)
with wave.open(OUT, "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(pcm.tobytes())
print(OUT, f"{len(pcm) / SR:.1f} s, pico {20 * np.log10(np.max(np.abs(pcm)) / 32767):.1f} dBFS")
