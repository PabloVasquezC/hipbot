#!/usr/bin/env python3
"""Genera assets/sonido/base.wav, la base de rap de la batalla.

Todo se sintetiza aquí, sin muestras ajenas, así que la base es libre de
derechos. Son ocho compases de boom bap a 90 BPM que se repiten sin corte: las
colas que pasan del final suenan al principio. Requiere numpy.

    python3 herramientas/crear_base.py
"""

import wave
from pathlib import Path

import numpy as np

HZ = 32000
BPM = 90
COMPASES = 8
NEGRA = 60 / BPM
TOTAL = round(COMPASES * 4 * NEGRA * HZ)
SWING = 0.17  # Cuánto se atrasa la segunda semicorchea de cada par.

azar = np.random.default_rng(90)
mezcla = np.zeros(TOTAL)


def tiempo(segundos):
    return np.arange(round(segundos * HZ)) / HZ


def nota(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def suavizar(x, corte):
    """Pasabajos de fase cero, para quitar brillo."""
    f = np.fft.rfftfreq(len(x), 1 / HZ)
    return np.fft.irfft(np.fft.rfft(x) / (1 + (f / corte) ** 4), len(x))


def poner(sonido, compas, semicorchea, volumen):
    """Suma un sonido en una semicorchea (0 a 15) del compás."""
    s = semicorchea + (SWING if semicorchea % 2 == 1 else 0)
    inicio = round((compas * 4 + s / 4) * NEGRA * HZ)
    lugares = (inicio + np.arange(len(sonido))) % TOTAL
    mezcla[lugares] += sonido * volumen


def bombo():
    t = tiempo(0.32)
    fase = 2 * np.pi * (48 * t + 90 / 28 * (1 - np.exp(-28 * t)))
    golpe = azar.standard_normal(len(t)) * np.exp(-t * 400) * 0.25
    return np.sin(fase) * np.exp(-t * 11) + golpe


def caja():
    t = tiempo(0.28)
    ruido = azar.standard_normal(len(t))
    ruido = suavizar(ruido, 7000) - suavizar(ruido, 900)
    cuerpo = np.sin(2 * np.pi * 185 * t) * np.exp(-t * 26)
    return 0.6 * ruido * np.exp(-t * 17) + 0.6 * cuerpo


def platillo(caida):
    t = tiempo(0.3)
    ruido = azar.standard_normal(len(t))
    return (ruido - suavizar(ruido, 7500)) * np.exp(-t * caida)


def bajo(midi, dura):
    t = tiempo(dura)
    onda = np.sin(2 * np.pi * nota(midi) * t)
    onda += 0.3 * np.sin(4 * np.pi * nota(midi) * t)
    return onda * np.minimum(1, t / 0.008) * np.minimum(1, (dura - t) / 0.04)


def teclas(midis, dura):
    """Piano eléctrico apagado, que deja sitio a la voz."""
    t = tiempo(dura)
    suma = np.zeros(len(t))
    for m in midis:
        f = nota(m)
        brillo = 1.2 * np.exp(-t * 5) * np.sin(2 * np.pi * f * t)
        suma += np.sin(2 * np.pi * f * t + brillo)
    vibra = 1 + 0.12 * np.sin(2 * np.pi * 4.5 * t)
    caida = np.exp(-t * 1.6) * np.minimum(1, t / 0.006)
    return suavizar(suma * vibra * caida * np.minimum(1, (dura - t) / 0.05), 1400)


# La menor: Am7, Dm7, Fmaj7, E7.
ACORDES = [
    (33, (57, 60, 64, 67)),
    (38, (57, 60, 62, 65)),
    (29, (57, 60, 64, 65)),
    (28, (56, 59, 62, 64)),
]
MELODIA = {4: [(6, 76), (10, 74), (12, 72)], 6: [(6, 72), (10, 71), (12, 69)]}

for compas in range(COMPASES):
    raiz, acorde = ACORDES[compas % 4]
    ultimo = compas == COMPASES - 1

    for s in (0, 7, 10) if compas % 2 == 0 else (0, 3, 10):
        poner(bombo(), compas, s, 0.95)
    for s in (4, 12):
        poner(caja(), compas, s, 0.75)
    if ultimo:
        for s, v in ((13, 0.25), (14, 0.4), (15, 0.55)):
            poner(caja(), compas, s, v)
    for s in range(0, 16, 2):
        abierto = s == 14 and compas % 4 == 3
        poner(platillo(14 if abierto else 55), compas, s, 0.2 if s % 4 else 0.28)
    poner(platillo(70), compas, 9, 0.1)

    for s, m, dura in ((0, raiz, 0.75), (7, raiz, 0.3), (10, raiz + 12, 0.45)):
        poner(bajo(m, dura), compas, s, 0.42)
    poner(teclas(acorde, 1.5), compas, 0, 0.1)
    poner(teclas(acorde, 0.6), compas, 10, 0.07)
    for s, m in MELODIA.get(compas, []):
        poner(teclas((m,), 0.6), compas, s, 0.16)

mezcla = np.tanh(mezcla * 1.1)
mezcla *= 0.8 / np.abs(mezcla).max()

destino = Path(__file__).parent.parent / "assets/sonido/base.wav"
destino.parent.mkdir(parents=True, exist_ok=True)
with wave.open(str(destino), "wb") as archivo:
    archivo.setnchannels(1)
    archivo.setsampwidth(2)
    archivo.setframerate(HZ)
    archivo.writeframes((mezcla * 32767).astype("<i2").tobytes())
