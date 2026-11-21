#!/usr/bin/env python3
"""Banco de pruebas de las órdenes por voz: qué entiende un reconocedor cuando se le dicen.

Dice cada orden con varias voces y velocidades (Kokoro), le mezcla el ruido del juego (motor y
cañonazos) a varios niveles, le recorta a veces el principio (como cuando se habla antes de que el
micrófono esté listo) y lo pasa por Whisper en varios tamaños. Guarda lo que se entendió en cada
caso, para medir cuántas órdenes acierta `VoiceOrders.recognize` y cuánta charla toma por orden
(`SHOTS_ONLY=vozbanco`).

No es el reconocedor de Google del móvil, pero se equivoca de forma parecida (palabras que suenan
igual, sílabas perdidas), que es lo que tiene que aguantar el emparejador de órdenes.

Uso:
    python3 tools/voice_gen/order_corpus.py KOKORO.onnx VOCES.bin SALIDA.jsonl WHISPER [WHISPER ...]
"""
import json
import os
import subprocess
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from check_voices import Whisper  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
VOICES = ["ef_dora", "em_alex", "em_santa"]
SPEEDS = [1.0, 1.25]
# Lo que diría un jugador: la frase que enseña el juego y un par de formas naturales de decirla.
ORDERS = {
    "follow": ["Todos conmigo.", "Todos conmigo, seguidme.", "¡Seguidme!"],
    "attack": ["Atacar a mi objetivo.", "Atacad a mi objetivo.", "Ataque al objetivo."],
    "locate": ["Localizar objetivo.", "Localiza el objetivo.", "Localizar el objetivo más cercano."],
    "missile": ["Lanzar misil.", "Lanza el misil.", "¡Misil!"],
    "strike": ["Solicito bombardeo.", "Solicito bombardeo aéreo.", "Pido bombardeo."],
}
# Charla que no es una orden (no debe disparar ninguna).
CHATTER = [
    "Espera un momento, que ahora voy.", "¿Qué hay para cenar esta noche?", "Mañana tengo que madrugar.",
    "Pásame el mando de la tele, por favor.", "No encuentro las llaves del coche.", "Creo que va a llover esta tarde.",
    "Baja un poco el volumen.", "¿Has visto el partido de ayer?", "Me voy a hacer un café.",
    "Este nivel es bastante difícil.", "Casi me dan, qué susto.", "Voy a rodear la colina por la derecha.",
    "Ese tanque está muy lejos.", "Me queda poca vida.", "A ver si llego a la bandera.",
    "Vaya puntería tiene el enemigo.", "Luego te llamo, que estoy jugando.", "¿Dónde he dejado el cargador?",
    "Qué bien suena este juego.", "Ahora mismo no puedo, dame cinco minutos.", "Hay que comprar pan y leche.",
    "El perro quiere salir a la calle.", "Abre la ventana, que hace calor.", "Se me ha acabado la batería.",
]
# [nombre, relación voz/ruido en dB (None = sin ruido), segundos recortados del principio]
CONDITIONS = [["limpio", None, 0.0], ["ruido", 6.0, 0.0], ["mucho_ruido", 0.0, 0.0], ["cortado", 6.0, 0.25]]
RATE = 16000


def load(path: str) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
        capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).copy()


def resample(samples: np.ndarray, rate: int) -> np.ndarray:
    with tempfile.NamedTemporaryFile(suffix=".raw", delete=False) as tmp:
        tmp.write(samples.astype(np.float32).tobytes())
    out = subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "f32le", "-ar", str(rate), "-ac", "1", "-i", tmp.name,
        "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    os.unlink(tmp.name)
    return np.frombuffer(out, dtype=np.float32).copy()


def rms(wave: np.ndarray) -> float:
    return float(np.sqrt(np.mean(wave * wave)) + 1e-9)


def main() -> int:
    if len(sys.argv) < 5:
        print(__doc__)
        return 2
    from kokoro_onnx import Kokoro

    kokoro = Kokoro(sys.argv[1], sys.argv[2])
    out_path = sys.argv[3]
    recognizers = [(os.path.basename(folder.rstrip("/")).replace("sherpa-onnx-whisper-", ""), Whisper(folder)) for folder in sys.argv[4:]]
    engine = load(os.path.join(ROOT, "assets", "audio", "engine_tank.wav"))
    cannon = load(os.path.join(ROOT, "assets", "audio", "cannon.ogg"))
    random = np.random.default_rng(7)
    said = [(order, phrase) for order, phrases in ORDERS.items() for phrase in phrases] + [("", phrase) for phrase in CHATTER]
    count = 0
    with open(out_path, "w", encoding="utf-8") as out:
        for order, phrase in said:
            voices = VOICES if order else VOICES[:1]
            speeds = SPEEDS if order else SPEEDS[:1]
            for voice in voices:
                for speed in speeds:
                    samples, rate = kokoro.create(phrase, voice=voice, speed=speed, lang="es")
                    speech = resample(np.asarray(samples, dtype=np.float32), rate)
                    for name, snr, cut in CONDITIONS if order else CONDITIONS[:2]:
                        wave = np.concatenate([np.zeros(int(RATE * 0.3), dtype=np.float32), speech, np.zeros(int(RATE * 0.4), dtype=np.float32)])
                        if snr is not None:
                            start = int(random.integers(0, max(len(engine) - len(wave), 1)))
                            noise = np.resize(engine[start:], len(wave)).copy()
                            # Un cañonazo en dos de cada tres, en un punto cualquiera.
                            if random.random() < 0.66:
                                at = int(random.integers(0, max(len(wave) - RATE // 2, 1)))
                                shot = cannon[:len(wave) - at] * 0.6
                                noise[at:at + len(shot)] += shot
                            wave = wave + noise * (rms(speech) / rms(noise)) / (10.0 ** (snr / 20.0))
                        if cut > 0.0:
                            wave = wave[int(RATE * (0.3 + cut)):]
                        wave = np.clip(wave / max(float(np.abs(wave).max()), 1e-6) * 0.9, -1.0, 1.0).astype(np.float32)
                        for model, recognizer in recognizers:
                            heard = recognizer.transcribe(wave, "es")
                            out.write(json.dumps({"order": order, "said": phrase, "voice": voice, "speed": speed,
                                "condition": name, "asr": model, "heard": heard}, ensure_ascii=False) + "\n")
                            count += 1
                    out.flush()
            print(order or "charla", phrase, flush=True)
    print(f"{count} transcripciones en {out_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
