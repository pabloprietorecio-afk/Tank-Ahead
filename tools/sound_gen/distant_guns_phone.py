"""Cañones lejanos que se oigan también en el altavoz de un móvil.

Uso: python3 tools/sound_gen/distant_guns_phone.py ORIGINAL.ogg SALIDA.ogg

Las grabaciones (Andykub, Freesound 415293, CC0) tienen casi toda su energía por debajo de 80 Hz,
y un altavoz de móvil apenas da nada por debajo de 200-300 Hz: en el móvil no se oían. Se les
añaden los armónicos del retumbo (bajo psicoacústico: el oído reconstruye el grave a partir de
ellos), se realza el cuerpo del estampido (150-700 Hz), se rebaja el subgrave unos 8 dB, se comprime con una saturación
suave y se deja el pico a -1 dBFS. El grave sigue ahí para quien juegue con auriculares.
"""
import subprocess
import sys

import numpy as np
from scipy.signal import butter, sosfilt

SRC, OUT = sys.argv[1], sys.argv[2]
SR = 22050
raw = subprocess.run(["ffmpeg", "-v", "error", "-i", SRC, "-ac", "1", "-ar", str(SR), "-f", "s16le", "-"],
    capture_output=True, check=True).stdout
x = np.frombuffer(raw, np.int16).astype(np.float64) / 32768.0


def band(sig, lo, hi):
    return sosfilt(butter(4, [lo, hi], btype="band", fs=SR, output="sos"), sig)


low = sosfilt(butter(4, 140.0, btype="low", fs=SR, output="sos"), x)
peak = np.max(np.abs(low)) + 1e-9
# Armónicos 2.º y 3.º del retumbo, sin el grave de partida.
harm = np.tanh(3.0 * low / peak) + 0.5 * np.abs(low) / peak
harm = band(harm, 140.0, 900.0)
harm *= np.max(np.abs(low)) / (np.max(np.abs(harm)) + 1e-9)
body = band(x, 150.0, 700.0)
# El subgrave se rebaja (unos 8 dB): si no, se come todo el margen antes de que lo demás suene.
sub = sosfilt(butter(4, 90.0, btype="low", fs=SR, output="sos"), x)
y = x - 0.6 * sub + 1.3 * harm + 2.2 * body
# Compresión suave (saturación): el golpe del principio no se lleva todo el nivel y el retumbo
# que sigue se oye más; de lejos un cañón suena así, sin ataque seco.
y = np.tanh(3.0 * y / np.max(np.abs(y)))
y *= 10 ** (-1.0 / 20.0) / np.max(np.abs(y))
pcm = (np.clip(y, -1.0, 1.0) * 32767).astype(np.int16)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis",
    "-q:a", "6", OUT], input=pcm.tobytes(), check=True)
print(OUT)
