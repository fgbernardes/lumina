#!/usr/bin/env python3
"""Gera os sons da Casa Viva em app/assets/sounds/.

São ondas calculadas aqui, sem gravações nem amostras de ninguém. Usa só a
biblioteca padrão do Python e dá sempre os mesmos ficheiros:

    python3 app/tool/sons/gerar_sons.py
"""
import math
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parents[2] / "assets" / "sounds"


def silence(seconds):
    return [0.0] * int(RATE * seconds)


def tone(track, start, seconds, pitch, volume, decay, glide=0.0, partials=(1.0,)):
    """Soma uma nota com ataque curto e queda suave, para não dar estalidos."""
    first = int(start * RATE)
    phase = 0.0
    for i in range(int(seconds * RATE)):
        if first + i >= len(track):
            break
        now = i / RATE
        phase += 2 * math.pi * (pitch + glide * now) / RATE
        attack = min(1.0, now / 0.006)
        release = min(1.0, (seconds - now) / 0.02)
        envelope = attack * release * math.exp(-decay * now)
        sample = sum(a * math.sin(phase * (n + 1)) for n, a in enumerate(partials))
        track[first + i] += volume * envelope * sample


def save(name, track):
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / name), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(
            b"".join(
                struct.pack("<h", round(max(-1.0, min(1.0, s)) * 32767)) for s in track
            )
        )


# Colocar um objeto: um toque de madeira, grave e curto.
place = silence(0.16)
tone(place, 0, 0.15, 210, 0.42, 34, glide=-320, partials=(1.0, 0.3, 0.1))
save("colocar.wav", place)

# Regar: três gotas que sobem.
water = silence(0.46)
for start, pitch in ((0.0, 620), (0.13, 760), (0.27, 900)):
    tone(water, start, 0.17, pitch, 0.26, 20, glide=1900)
save("regar.wav", water)

# Tarefa feita: duas notas quentes, dó e sol.
done = silence(0.62)
tone(done, 0.0, 0.34, 523.25, 0.24, 9, partials=(1.0, 0.25, 0.08))
tone(done, 0.13, 0.48, 783.99, 0.26, 7, partials=(1.0, 0.25, 0.08))
save("feito.wav", done)
