#!/usr/bin/env python3
"""Genera assets/pistas, las bases de rap de la batalla.

Todo se sintetiza aquí, sin muestras ajenas, así que las pistas son libres de
derechos. Cada una dura ocho compases y se repite sin corte: las colas que pasan
del final suenan al principio. Requiere numpy.

    python3 herramientas/crear_pistas.py

El tempo y el swing también están en lib/voz/pistas.dart, y tienen que coincidir
para que los rivales rapeen a tiempo.
"""

import wave
from pathlib import Path

import numpy as np

HZ = 32000
COMPASES = 8

azar = np.random.default_rng(90)


def empezar(bpm, swing):
    """Deja lista una pista en blanco. El swing atrasa las semicorcheas pares."""
    global NEGRA, SWING, TOTAL, mezcla
    NEGRA = 60 / bpm
    SWING = swing
    TOTAL = round(COMPASES * 4 * NEGRA * HZ)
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
    """Suma un sonido en una semicorchea (0 a 15,5) del compás."""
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


def aplauso():
    t = tiempo(0.25)
    ruido = azar.standard_normal(len(t))
    ruido = suavizar(ruido, 4500) - suavizar(ruido, 800)
    golpes = sum(np.exp(-np.abs(t - d) * 220) for d in (0, 0.011, 0.023))
    return ruido * (0.5 * golpes + 0.7 * np.exp(-t * 22) * (t > 0.023))


def bajo808(midi, dura, desde=None):
    """Un bombo afinado que se queda sonando y puede resbalar entre notas."""
    t = tiempo(dura)
    f = nota(midi) * np.ones(len(t))
    if desde is not None:
        f += (nota(desde) - nota(midi)) * np.exp(-t * 18)
    f += 110 * np.exp(-t * 45)
    onda = np.tanh(1.8 * np.sin(2 * np.pi * np.cumsum(f) / HZ))
    return onda * np.exp(-t * 1.3) * np.minimum(1, (dura - t) / 0.05)


def campana(midi, dura=1.1):
    t = tiempo(dura)
    f = nota(midi)
    onda = np.sin(2 * np.pi * f * t + 1.5 * np.exp(-t * 9) * np.sin(7 * np.pi * f * t))
    return onda * np.exp(-t * 4) * np.minimum(1, t / 0.003)


def corneta(midis):
    """Un golpe corto de vientos sintéticos."""
    t = tiempo(0.22)
    suma = np.zeros(len(t))
    for m in midis:
        for k in range(1, 9):
            suma += np.sin(2 * np.pi * nota(m) * k * t) / k
    return suavizar(suma, 2600) * np.minimum(1, t / 0.01) * np.exp(-t * 9)


def boombap():
    empezar(90, 0.17)
    # La menor: Am7, Dm7, Fmaj7, E7.
    acordes = [
        (33, (57, 60, 64, 67)),
        (38, (57, 60, 62, 65)),
        (29, (57, 60, 64, 65)),
        (28, (56, 59, 62, 64)),
    ]
    melodia = {
        4: [(6, 76), (10, 74), (12, 72)],
        6: [(6, 72), (10, 71), (12, 69)],
    }
    for compas in range(COMPASES):
        raiz, acorde = acordes[compas % 4]
        for s in (0, 7, 10) if compas % 2 == 0 else (0, 3, 10):
            poner(bombo(), compas, s, 0.95)
        for s in (4, 12):
            poner(caja(), compas, s, 0.75)
        if compas == COMPASES - 1:
            for s, v in ((13, 0.25), (14, 0.4), (15, 0.55)):
                poner(caja(), compas, s, v)
        for s in range(0, 16, 2):
            abierto = s == 14 and compas % 4 == 3
            fuerza = 0.2 if s % 4 else 0.28
            poner(platillo(14 if abierto else 55), compas, s, fuerza)
        poner(platillo(70), compas, 9, 0.1)
        for s, m, dura in ((0, raiz, 0.75), (7, raiz, 0.3), (10, raiz + 12, 0.45)):
            poner(bajo(m, dura), compas, s, 0.42)
        poner(teclas(acorde, 1.5), compas, 0, 0.1)
        poner(teclas(acorde, 0.6), compas, 10, 0.07)
        for s, m in melodia.get(compas, []):
            poner(teclas((m,), 0.6), compas, s, 0.16)


def trap():
    empezar(72, 0)
    # Do sostenido menor, con la caja en el tercer golpe.
    raices = [37, 37, 33, 32]
    frases = [
        [(0, 73), (3, 76), (6, 80), (10, 78), (12, 76)],
        [(0, 73), (3, 76), (6, 80), (10, 81), (12, 80)],
        [(0, 73), (3, 76), (6, 81), (10, 80), (12, 76)],
        [(0, 72), (3, 75), (6, 80), (10, 78), (12, 75)],
    ]
    for compas in range(COMPASES):
        raiz = raices[compas % 4]
        poner(bajo808(raiz, 1.1), compas, 0, 0.62)
        poner(bajo808(raiz, 0.4), compas, 6, 0.55)
        poner(bajo808(raiz, 0.9, desde=raiz + 12), compas, 11, 0.55)
        if compas % 2:
            poner(bajo808(raiz + 12, 0.3), compas, 14, 0.45)
        poner(caja(), compas, 8, 0.6)
        poner(aplauso(), compas, 8, 0.6)
        for s in range(16):
            poner(platillo(75), compas, s, 0.24 if s % 4 == 0 else 0.15)
        # Los redobles de platillo, que hacen al trap.
        redoble = np.arange(12, 16, 0.5) if compas % 2 else np.arange(6, 8, 1 / 3)
        for s in redoble:
            poner(platillo(90), compas, s, 0.13)
        for s, m in frases[compas % 4]:
            poner(campana(m), compas, s, 0.13)
            poner(campana(m), compas, s + 1.5, 0.04)


def lofi():
    empezar(80, 0.24)
    acordes = [
        (38, (57, 60, 64, 65)),
        (31, (53, 59, 62, 64)),
        (36, (55, 59, 62, 64)),
        (33, (55, 60, 61, 64)),
    ]
    for compas in range(COMPASES):
        raiz, acorde = acordes[compas % 4]
        for s in (0, 10) if compas % 2 == 0 else (0, 7, 10):
            poner(suavizar(bombo(), 900), compas, s, 0.9)
        for s in (4, 12):
            poner(suavizar(caja(), 3500), compas, s, 0.7)
        for s in range(0, 16, 2):
            poner(platillo(80), compas, s, 0.09 if s % 4 else 0.13)
        poner(bajo(raiz, 1.2), compas, 0, 0.42)
        poner(bajo(raiz + 7, 0.4), compas, 10, 0.34)
        poner(teclas(acorde, 2.4), compas, 0, 0.13)
        poner(teclas(acorde[1:], 0.8), compas, 9, 0.09)
        if compas % 2:
            for s, m in ((4, acorde[3] + 12), (7, acorde[2] + 12), (12, acorde[1] + 12)):
                poner(teclas((m,), 0.9), compas, s, 0.13)
    # El crujido de un vinilo gastado.
    chispas = azar.standard_normal(TOTAL) * (azar.random(TOTAL) > 0.9996)
    mezcla[:] += 0.35 * suavizar(chispas, 6000)
    mezcla[:] += 0.006 * suavizar(azar.standard_normal(TOTAL), 5000)


def vieja_escuela():
    empezar(100, 0.08)
    raices = [40, 40, 45, 43]
    for compas in range(COMPASES):
        raiz = raices[compas % 4]
        for s in (0, 3, 6, 10):
            poner(bombo(), compas, s, 0.9 if s in (0, 10) else 0.6)
        for s in (4, 12):
            poner(caja(), compas, s, 0.5)
            poner(aplauso(), compas, s, 0.6)
        for s in range(0, 16, 2):
            abierto = s in (6, 14)
            poner(platillo(18 if abierto else 60), compas, s, 0.2)
        # Bajo de funk, saltando a la octava.
        notas = ((0, 0), (2, 0), (3, 12), (6, 10), (8, 0), (10, 7), (11, 10), (14, 12))
        for s, salto in notas:
            poner(bajo(raiz + salto, 0.17), compas, s, 0.45)
        acorde = (raiz + 24, raiz + 27, raiz + 31, raiz + 34)
        for s in (0, 3) if compas % 2 == 0 else (0, 3, 14):
            poner(corneta(acorde), compas, s, 0.07)


destino = Path(__file__).parent.parent / "assets/pistas"
destino.mkdir(parents=True, exist_ok=True)
for crear in (boombap, trap, lofi, vieja_escuela):
    crear()
    # Todas igual de fuertes, para que la voz se oiga parecido sobre cualquiera.
    mezcla *= 0.23 / np.sqrt(np.mean(mezcla**2))
    mezcla = np.tanh(mezcla * 1.1)
    mezcla *= min(1, 0.95 / np.abs(mezcla).max())
    with wave.open(str(destino / f"{crear.__name__}.wav"), "wb") as archivo:
        archivo.setnchannels(1)
        archivo.setsampwidth(2)
        archivo.setframerate(HZ)
        archivo.writeframes((mezcla * 32767).astype("<i2").tobytes())
