"""Sirena antiaérea y silbido de bomba que cae, a partir de grabaciones de Freesound.

Uso: python3 tools/sound_gen/siren_and_whistle.py siren_bulgaria.ogg whistle_artillery.ogg assets/audio

(Los originales están en la rama audio-raw.)
- `air_raid_siren.ogg`: «Air Raid Siren» de cocaine (Freesound 157463, CC0), una sirena de motor
  grabada en Bulgaria. Desde que arranca (0,6 s) hasta el final de la segunda subida y bajada
  (30 s), con la bajada final fundida: dos ciclos, como suena una sirena que avisa y se para.
- `bomb_whistle.ogg`: el silbido que baja de 2,5 kHz a 840 Hz de «Incoming Artillery» de bendodge
  (Freesound 170991, CC BY 3.0), cortado justo antes de su explosión (la pone el juego).
Los dos a 22 050 Hz mono y con el pico a -1 dBFS.
"""
import os
import subprocess
import sys

SIREN, WHISTLE, OUT = sys.argv[1], sys.argv[2], sys.argv[3]


def cut(src, start, length, fade_in, fade_out, dest):
    af = f"highpass=f=80,afade=t=in:d={fade_in},afade=t=out:st={length - fade_out:.3f}:d={fade_out},loudnorm=I=-16:TP=-1:LRA=11"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(start), "-t", str(length), "-i", src, "-ac", "1", "-ar", "22050",
        "-af", af, "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, dest)], check=True)
    print(dest)


cut(SIREN, 0.6, 29.4, 0.05, 2.5, "air_raid_siren.ogg")
cut(WHISTLE, 0.15, 2.57, 0.08, 0.03, "bomb_whistle.ogg")
