"""Bucle de motor en marcha a partir del sonido del carro al principio del vídeo de introducción.

Uso: python3 tools/sound_gen/intro_engine_loop.py assets/video/intro.ogv assets/audio/engine_drive.wav

Toma el tramo del carro avanzando (de 0,25 s a 4,35 s, antes del cañonazo), lo parte en granos
de 0,6 s y los encadena en otro orden con fundidos de igual potencia (así el bucle dura 10 s y no
se oye la repetición de 4 s), cierra el bucle fundiendo el final con el principio, quita lo que
hay por debajo de 25 Hz, rebaja 6 dB el retumbo de 55 Hz (que un móvil no da y solo quita margen) y lo deja al nivel del bucle anterior contando solo lo que pasa de 150 Hz
(lo que da un altavoz de móvil): -15 dBFS RMS en esa banda, con el pico por debajo de -0,3 dBFS.

Después se le quitan los silbidos finos que trae entre 1,4 y 4 kHz (tonos que suben y bajan, un
resto de la generación del vídeo): cada punto del espectro se recorta a la mediana de lo que
tiene alrededor (±300 Hz, ±0,15 s), con el bucle repetido tres veces para que el cierre no se
note.
"""
import subprocess
import sys
import wave

import numpy as np
from scipy.ndimage import median_filter
from scipy.signal import istft, stft

SRC, OUT = sys.argv[1], sys.argv[2]
SR = 22050
START, LENGTH = 0.25, 4.1
GRAIN, FADE, TOTAL = 0.6, 0.08, 10.0
TARGET_RMS_DB = -15.0

raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(START), "-t", str(LENGTH), "-i", SRC, "-vn", "-ac", "1",
    "-ar", str(SR), "-af", "highpass=f=25,equalizer=f=55:t=q:w=1:g=-6", "-f", "s16le", "-"], capture_output=True, check=True).stdout
x = np.frombuffer(raw, np.int16).astype(np.float64) / 32768.0

rng = np.random.default_rng(1944)
g = int(GRAIN * SR)
fade = int(FADE * SR)
step = g - fade
n_out = int(TOTAL * SR)
t = np.linspace(0.0, np.pi / 2.0, fade)
fade_in, fade_out = np.sin(t), np.cos(t)

out = np.zeros(n_out + g + fade)
pos = 0
last = -10
while pos < n_out + fade:
    # Un trozo cualquiera del tramo, que no empiece cerca del anterior.
    while True:
        begin = int(rng.integers(0, len(x) - g))
        if abs(begin - last) > g:
            break
    last = begin
    grain = x[begin:begin + g].copy()
    grain[:fade] *= fade_in
    grain[-fade:] *= fade_out
    out[pos:pos + g] += grain
    pos += step

loop = out[:n_out].copy()
# Cierre del bucle: lo que sobra tras el final se funde sobre el principio.
tail = out[n_out:n_out + fade]
loop[:fade] = loop[:fade] * fade_in + tail * fade_out

# Fuera los silbidos (en el bucle repetido tres veces, y se queda con la copia del medio).
tiled = np.concatenate([loop, loop, loop])
fr, _, z = stft(tiled, SR, nperseg=1024, noverlap=768)
mag, phase = np.abs(z), np.angle(z)
floor = median_filter(mag, size=(int(round(600.0 / (fr[1] - fr[0]))) | 1, 27), mode="nearest")
weight = (np.clip((fr - 1400.0) / 200.0, 0.0, 1.0) * np.clip((4200.0 - fr) / 200.0, 0.0, 1.0))[:, None]
mag = mag * (1.0 - weight) + np.minimum(mag, floor * 0.95) * weight
_, tiled = istft(mag * np.exp(1j * phase), SR, nperseg=1024, noverlap=768)
loop = tiled[n_out:2 * n_out].copy()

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
