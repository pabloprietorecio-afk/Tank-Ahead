"""Quita del estampido de la antiaérea (flak.ogg) el silbido que viene colado en la grabación.

Uso: python3 tools/sound_gen/clean_flak.py ENTRADA.ogg assets/audio/flak.ogg

La grabación (un disparo de un Sexton de 25 libras en Fort Nelson) trae, medio segundo después
del estampido, un silbido que sube y baja (850 -> 1250 -> 600 Hz) y unos pitidos más débiles:
en el juego, con la antiaérea disparando sin parar, sonaba como un aullido. Son líneas finas en
el espectrograma, así que a partir de 0,35 s y entre 400 y 3200 Hz cada punto del espectro se
recorta a lo que tiene alrededor (mediana de ±300 Hz y ±0,15 s): el ruido ancho del retumbo
se queda igual y los tonos desaparecen. El golpe del principio no se toca.
"""
import subprocess
import sys

import numpy as np
from scipy.ndimage import median_filter
from scipy.signal import istft, stft

SRC, OUT = sys.argv[1], sys.argv[2]
SR = 22050
raw = subprocess.run(["ffmpeg", "-v", "error", "-i", SRC, "-ac", "1", "-ar", str(SR), "-f", "s16le", "-"],
    capture_output=True, check=True).stdout
x = np.frombuffer(raw, np.int16).astype(np.float64) / 32768.0

f, t, z = stft(x, SR, nperseg=1024, noverlap=768)
mag = np.abs(z)
phase = np.angle(z)
bin_hz = f[1] - f[0]
smooth = median_filter(mag, size=(int(round(600.0 / bin_hz)) | 1, 27), mode="nearest")
band = ((f >= 400.0) & (f <= 3200.0))[:, None]
band = band * np.clip((f[:, None] - 400.0) / 100.0, 0.0, 1.0)
# Entrada gradual a partir de 0,35 s (el estampido acaba antes).
after = np.clip((t - 0.35) / 0.1, 0.0, 1.0)[None, :]
limit = smooth * 0.9
cleaned = mag * (1.0 - band) + np.minimum(mag, limit) * band
mag = mag * (1.0 - after) + cleaned * after
_, y = istft(mag * np.exp(1j * phase), SR, nperseg=1024, noverlap=768)
y = y[:len(x)]
peak = np.max(np.abs(y))
if peak > 0.98:
    y *= 0.98 / peak
pcm = (np.clip(y, -1.0, 1.0) * 32767).astype(np.int16)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis",
    "-q:a", "6", OUT], input=pcm.tobytes(), check=True)
print(OUT, f"{len(pcm) / SR:.2f} s")
