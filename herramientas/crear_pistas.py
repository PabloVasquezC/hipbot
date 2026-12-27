#!/usr/bin/env python3
"""Genera assets/pistas, las bases de rap de la batalla.

Todo se sintetiza aquí, sin muestras ajenas, así que las pistas son libres de
derechos. Cada una dura dieciséis compases, en cuatro partes de cuatro que van
cambiando, y se repite sin corte: las colas que pasan del final suenan al
principio. Requiere numpy y ffmpeg.

    python3 herramientas/crear_pistas.py            # todas
    python3 herramientas/crear_pistas.py trap lofi  # algunas

El tempo y el swing también están en lib/voz/pistas.dart, y tienen que coincidir
para que los rivales rapeen a tiempo. Todas empiezan justo en el primer golpe.
"""

import subprocess
import sys
from pathlib import Path

import numpy as np

HZ = 32000
COMPASES = 16


def empezar(bpm, swing, semilla):
    """Deja lista una pista en blanco. El swing atrasa las semicorcheas pares."""
    global NEGRA, SWING, TOTAL, azar, bateria, graves, musica, golpes
    NEGRA = 60 / bpm
    SWING = swing
    TOTAL = round(COMPASES * 4 * NEGRA * HZ)
    azar = np.random.default_rng(semilla)
    # Cada grupo de instrumentos se mezcla aparte, en estéreo.
    bateria, graves, musica = (np.zeros((2, TOTAL)) for _ in range(3))
    golpes = []


def tiempo(segundos):
    return np.arange(round(segundos * HZ)) / HZ


def nota(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def filtrar(x, desde=0, hasta=None):
    """Deja pasar una banda, sin mover nada en el tiempo."""
    f = np.fft.rfftfreq(x.shape[-1], 1 / HZ)
    paso = np.ones(len(f))
    if hasta:
        paso /= 1 + (f / hasta) ** 4
    if desde:
        paso *= 1 - 1 / (1 + (f / desde) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * paso, x.shape[-1])


def lugar(compas, semicorchea):
    """La muestra en que cae una semicorchea (0 a 15,99) del compás."""
    s = semicorchea + (SWING if semicorchea % 2 == 1 else 0)
    return round((compas * 4 + s / 4) * NEGRA * HZ)


def poner(grupo, sonido, compas, semicorchea, volumen, lado=0.0):
    """Suma un sonido. [lado] va de -1, izquierda, a 1, derecha."""
    lugares = (lugar(compas, semicorchea) + np.arange(sonido.shape[-1])) % TOTAL
    for canal, signo in enumerate((-1, 1)):
        onda = sonido if sonido.ndim == 1 else sonido[canal]
        grupo[canal, lugares] += onda * volumen * np.sqrt(1 + signo * lado)


def borde(t, entra=0.004, sale=0.04):
    """Sube y baja el volumen en las puntas, para que no haga clic."""
    dura = len(t) / HZ
    return np.minimum(1, t / entra) * np.clip((dura - t) / sale, 0, 1)


# Batería


def bombo(tono=48, caida=9, golpe=0.35):
    t = tiempo(0.42)
    fase = 2 * np.pi * (tono * t + 120 / 34 * (1 - np.exp(-34 * t)))
    cuerpo = np.tanh(1.7 * np.sin(fase) * np.exp(-t * caida))
    clic = filtrar(azar.standard_normal(len(t)), 900, 6000) * np.exp(-t * 260)
    return (cuerpo + golpe * clic) * borde(t, 0.0005)


def caja(tono=190, caida=16, brillo=7500):
    t = tiempo(0.36)
    ruido = filtrar(azar.standard_normal(len(t)), 1100, brillo)
    cuerpo = np.sin(2 * np.pi * (tono * t + 1.6 * (1 - np.exp(-60 * t))))
    cuerpo += 0.5 * np.sin(2 * np.pi * tono * 1.78 * t)
    golpe = 0.75 * ruido * (np.exp(-t * caida) + 0.5 * np.exp(-t * 90))
    return np.tanh(1.3 * (golpe + 0.55 * cuerpo * np.exp(-t * 30))) * borde(t, 0.0005)


def aplauso():
    t = tiempo(0.32)
    lados = []
    for _ in range(2):
        ruido = filtrar(azar.standard_normal(len(t)), 900, 5200)
        dedos = sum(np.exp(-(t - d) * 260) * (t >= d) for d in (0, 0.009, 0.019))
        lados.append(ruido * (0.55 * dedos + 0.7 * np.exp(-t * 17) * (t > 0.019)))
    return np.array(lados)


def platillo(caida=60, desde=7000):
    t = tiempo(0.45 if caida < 25 else 0.14)
    # El metal es un montón de tonos que no afinan entre sí, más ruido.
    tonos = (3271, 4517, 5423, 6791, 8219, 9137)
    metal = sum(np.sign(np.sin(2 * np.pi * f * t + f)) for f in tonos) / 6
    x = filtrar(metal + 0.8 * azar.standard_normal(len(t)), desde)
    return x * np.exp(-t * caida) * borde(t, 0.0005, 0.02)


def aro():
    t = tiempo(0.09)
    x = np.sin(2 * np.pi * 1720 * t) + 0.6 * np.sin(2 * np.pi * 2630 * t)
    return x * np.exp(-t * 75) * borde(t, 0.0005)


def conga(tono, seca=False):
    t = tiempo(0.3)
    x = np.sin(2 * np.pi * (tono * t + 0.8 * (1 - np.exp(-50 * t))))
    piel = filtrar(azar.standard_normal(len(t)), 700, 3500) * np.exp(-t * 120)
    return (x * np.exp(-t * (40 if seca else 14)) + 0.5 * piel) * borde(t, 0.0005)


def sacudidor():
    t = tiempo(0.09)
    return filtrar(azar.standard_normal(len(t)), 5000) * np.sin(np.pi * t / 0.09) ** 2


def plato():
    """El plato grande, que abre cada parte."""
    t = tiempo(2.2)
    lados = [filtrar(azar.standard_normal(len(t)), 3500, 12000) for _ in range(2)]
    return np.array(lados) * np.exp(-t * 2.4) * borde(t, 0.001, 0.2)


def rasguido(sube):
    """Un disco rasguñado hacia adelante o hacia atrás."""
    t = tiempo(0.13)
    mano = t / 0.13 if sube else 1 - t / 0.13
    tono = 260 + 1500 * mano**1.5
    x = 2 * ((np.cumsum(tono) / HZ) % 1) - 1
    x += 0.7 * azar.standard_normal(len(t))
    return filtrar(x, 500, 4200) * np.sin(np.pi * t / 0.13) ** 0.6


# Bajos


def bajo(midi, dura, brillo=0.35):
    """Bajo tocado con los dedos."""
    t = tiempo(dura)
    f = nota(midi)
    x = np.sin(2 * np.pi * f * t)
    for k in range(2, 7):
        x += brillo / (k - 1) * np.sin(2 * np.pi * f * k * t) * np.exp(-t * 4 * k)
    return np.tanh(1.2 * x * (0.55 + 0.45 * np.exp(-t * 5))) * borde(t, 0.005)


def bajo808(midi, dura, hacia=None, cuando=0.5):
    """Un bombo afinado que se queda sonando y puede resbalar a otra nota."""
    t = tiempo(dura)
    f = nota(midi) * np.ones(len(t))
    if hacia is not None:
        avance = np.clip((t - cuando * dura) / 0.07, 0, 1)
        f *= (nota(hacia) / nota(midi)) ** avance
    f += 130 * np.exp(-t * 50)
    x = np.tanh(2.4 * np.sin(2 * np.pi * np.cumsum(f) / HZ) * np.exp(-t * 0.9))
    return filtrar(x, hasta=1500) * borde(t, 0.002, 0.05)


# Música


def teclas(midis, dura, brillo=1.3):
    """Piano eléctrico, con su vibrato de un lado a otro."""
    t = tiempo(dura)
    x = np.zeros(len(t))
    for m in midis:
        f = nota(m)
        campanita = 0.35 * np.exp(-t * 9) * np.sin(2 * np.pi * 7 * f * t)
        x += np.sin(
            2 * np.pi * f * t
            + brillo * np.exp(-t * 4) * np.sin(2 * np.pi * f * t)
            + campanita
        )
    x = filtrar(x * np.exp(-t * 1.3) * borde(t, 0.004, 0.08), hasta=2600)
    vaiven = 0.25 * np.sin(2 * np.pi * 4.3 * t)
    return np.array([x * (1 - vaiven), x * (1 + vaiven)])


def piano(midi, dura):
    """Piano de cola, con las cuerdas apenas desafinadas."""
    t = tiempo(dura)
    lados = []
    for corre in (-0.0006, 0.0007):
        x = np.zeros(len(t))
        for k in range(1, 11):
            f = nota(midi) * (1 + corre) * k * np.sqrt(1 + 0.0004 * k * k)
            if f < HZ / 2.2:
                x += (
                    np.sin(2 * np.pi * f * t + k)
                    / k**1.3
                    * np.exp(-t * (1.4 + 0.7 * k))
                )
        lados.append(x)
    martillo = filtrar(azar.standard_normal(len(t)), 400, 3000) * np.exp(-t * 150)
    return (np.array(lados) + 0.12 * martillo) * borde(t, 0.002, 0.06)


def cuerdas(midis, dura, brillo=1900, ataque=0.12):
    """Sección de cuerdas: varias sierras desafinadas por nota."""
    t = tiempo(dura)
    lados = np.zeros((2, len(t)))
    for m in midis:
        for i, cents in enumerate((-11, -4, 5, 12)):
            f = nota(m + cents / 100) * (1 + 0.002 * np.sin(2 * np.pi * 5.2 * t + i))
            lados[i % 2] += 2 * ((np.cumsum(f) / HZ + azar.random()) % 1) - 1
    return filtrar(lados, 180, brillo) * borde(t, ataque, 0.18) / 2


def coro(midis, dura):
    """Voces lejanas diciendo «uh»."""
    x = cuerdas(midis, dura, 5000, 0.25)
    return 2.2 * filtrar(x, 250, 620) + 0.5 * filtrar(x, 900, 1300)


def guitarra(midi, dura):
    """Cuerda de nailon pulsada: un ruido que da vueltas y se va apagando."""
    largo = round(dura * HZ)
    vuelta = HZ / nota(midi)
    n = int(vuelta - 0.5)
    resto = vuelta - 0.5 - n
    ruido = filtrar(azar.uniform(-1, 1, n), hasta=3200)
    x = np.zeros(largo + n + 2)
    x[:n] = ruido - ruido.mean()
    # De a una vuelta por vez: cada muestra depende solo de la vuelta anterior.
    i = n
    while i < largo:
        j = min(i + n - 1, largo)
        a = np.arange(i, j)
        previa = (1 - resto) * x[a - n] + resto * x[a - n - 1]
        otra = (1 - resto) * x[a - n - 1] + resto * x[np.maximum(a - n - 2, 0)]
        x[i:j] = 0.4985 * (previa + otra)
        i = j
    t = tiempo(dura)
    # Las cuerdas agudas guardan menos energía: se compensa.
    return x[: len(t)] * borde(t, 0.001, 0.05) * 2 * np.sqrt(nota(midi) / 165)


def campana(midi, dura=1.6):
    t = tiempo(dura)
    f = nota(midi)
    lados = []
    for corre in (0.9985, 1.0015):
        modula = 1.8 * np.exp(-t * 6) * np.sin(2 * np.pi * 3.5 * f * corre * t)
        lados.append(np.sin(2 * np.pi * f * corre * t + modula))
    return np.array(lados) * np.exp(-t * 3.2) * borde(t, 0.002, 0.1)


def flauta(midi, dura):
    t = tiempo(dura)
    vibra = 0.006 * np.clip(t / 0.3, 0, 1) * np.sin(2 * np.pi * 5 * t)
    fase = 2 * np.pi * np.cumsum(nota(midi) * (1 + vibra)) / HZ
    x = np.sin(fase) + 0.28 * np.sin(2 * fase) + 0.1 * np.sin(3 * fase)
    aire = filtrar(azar.standard_normal(len(t)), 1500, 5000)
    return 0.65 * (x + 0.07 * aire) * borde(t, 0.045, 0.09)


def vientos(midis, dura):
    """Trompetas y saxos juntos, con el ataque que se abre."""
    t = tiempo(dura)
    lados = np.zeros((2, len(t)))
    for m in midis:
        for canal, corre in enumerate((0.997, 1.003)):
            fase = 2 * np.pi * nota(m) * corre * t
            for k in range(1, 10):
                abre = np.exp(-((k - 1) * 0.16) * (1 + 4 * np.exp(-t * 28)))
                lados[canal] += np.sin(k * fase) * abre / k**0.7
    return filtrar(lados, 200, 4200) * borde(t, 0.012, 0.05) * np.exp(-t * 1.5)


def clavinete(midi, dura=0.16):
    t = tiempo(dura)
    f = nota(midi)
    x = sum(np.sin(2 * np.pi * f * k * t) * np.sin(k * 0.6) / k for k in range(1, 14))
    return filtrar(x, 250, 3800) * np.exp(-t * 9) * borde(t, 0.001, 0.02)


# La mezcla


def eco(x, semicorcheas, vuelve):
    """Repite con retraso, cruzando de un lado al otro."""
    salida = x.copy()
    paso = round(semicorcheas * NEGRA / 4 * HZ)
    for vez in range(1, 4):
        copia = np.roll(x, vez * paso, axis=1) * vuelve**vez
        salida += copia[::-1] if vez % 2 else copia
    return salida


def sala(x, dura, cuanto):
    """Suma el eco de una sala. Da la vuelta, así el bucle no se corta."""
    t = np.arange(TOTAL) / HZ
    salida = x.copy()
    for canal in range(2):
        cola = azar.standard_normal(TOTAL) * np.exp(-t * 6.9 / dura) * (t > 0.012)
        cola = filtrar(cola, 250, 4200)
        cola /= np.sqrt(np.sum(cola**2))
        salida[canal] += cuanto * np.fft.irfft(
            np.fft.rfft(x[canal]) * np.fft.rfft(cola), TOTAL
        )
    return salida


def respirar(x, cuanto, vuelve=0.16):
    """Baja un poco en cada bombo, para que el golpe se sienta."""
    baja = np.zeros(TOTAL)
    t = tiempo(vuelve * 2.5)
    for inicio in golpes:
        lugares = (inicio + np.arange(len(t))) % TOTAL
        baja[lugares] = np.maximum(baja[lugares], np.exp(-t / vuelve))
    return x * (1 - cuanto * baja)


def ritmo(compas, bombos, cajas, tipo_bombo, tipo_caja, fuerza_caja=0.75):
    """Pone los bombos y cajas de un compás. Los suaves van entre paréntesis."""
    for s in bombos:
        suave = isinstance(s, tuple)
        s = s[0] if suave else s
        golpes.append(lugar(compas, s))
        poner(bateria, tipo_bombo(), compas, s, 0.55 if suave else 0.95)
    for s in cajas:
        suave = isinstance(s, tuple)
        s = s[0] if suave else s
        poner(bateria, tipo_caja(), compas, s, fuerza_caja * (0.22 if suave else 1))


def mano():
    """Lo que varía la fuerza de un golpe a otro cuando toca una persona."""
    return azar.uniform(0.82, 1.12)


def boombap():
    empezar(90, 0.17, 90)
    # La menor. Ocho compases de armonía: la segunda vuelta resuelve distinto.
    armonia = [
        (33, (57, 60, 64, 67)),
        (33, (57, 60, 64, 66)),
        (29, (57, 60, 64, 65)),
        (28, (56, 59, 62, 64)),
        (38, (57, 60, 62, 65)),
        (31, (55, 59, 62, 65)),
        (36, (55, 59, 60, 64)),
        (28, (56, 59, 62, 65)),
    ]
    frase = {
        0: [(0, 76), (3, 72), (6, 69), (10, 71), (12, 72)],
        1: [(2, 76), (6, 74), (10, 72), (13, 71)],
        2: [(0, 77), (3, 76), (6, 72), (10, 69), (12, 72)],
        3: [(2, 71), (6, 68), (10, 71), (14, 74)],
    }
    for c in range(COMPASES):
        parte, (raiz, acorde) = c // 4, armonia[c % 8]
        bombos = [(0, 7, 10), (0, (3,), 10), (0, 7, 10, (15,)), (0, 2, 9, 10)][c % 4]
        cajas = [4, 12] + ([(7,), (15,)] if c % 2 else [(9,)])
        if c == 11:
            bombos, cajas = (0,), []  # Se queda solo la música, y vuelve todo.
        if c == 15:
            cajas = [4, 10, 12, (13,), 14, 15]
        ritmo(c, bombos, cajas, bombo, caja)
        for s in range(0, 16, 2):
            if c == 11 and s > 0:
                break
            abierto = s == 14 and c % 4 == 1
            poner(
                bateria,
                platillo(16 if abierto else 55),
                c,
                s,
                (0.2 if s % 4 else 0.28) * mano(),
                0.25,
            )
        if parte in (1, 3):
            for s in range(1, 16, 2):
                poner(bateria, sacudidor(), c, s, 0.16 * mano(), -0.4)
        linea = [
            (0, raiz, 0.55),
            (3, raiz, 0.2),
            (7, raiz + 7, 0.28),
            (10, raiz + 12, 0.3),
            (14, raiz + 10, 0.22),
        ]
        for s, m, dura in linea if c != 11 else linea[:1]:
            poner(graves, bajo(m, dura), c, s, 0.5 * mano())
        # El piano, cortado como si viniera de un disco.
        for s, dura in ((0, 0.75), (6, 0.32), (10, 0.6)):
            for i, m in enumerate(acorde):
                poner(musica, piano(m, dura), c, s, 0.13, -0.3 + 0.2 * i)
        if parte != 2:
            for s, m in frase[c % 4]:
                poner(musica, piano(m, 0.7), c, s, 0.17 * mano(), 0.3)
        else:
            for s, m, dura in (
                (0, acorde[3] + 12, 0.9),
                (8, acorde[2] + 12, 0.5),
                (12, acorde[1] + 12, 0.5),
            ):
                poner(musica, flauta(m, dura), c, s, 0.2, 0.2)
        if parte >= 2:
            poner(musica, cuerdas(acorde[1:], 4 * NEGRA), c, 0, 0.075)
        if parte == 3:
            for s in (4, 12):
                poner(
                    musica,
                    vientos((acorde[0] + 12, acorde[2] + 12), 0.2),
                    c,
                    s + 2,
                    0.06,
                )
    for c, s, sube in (
        (3, 12, 1),
        (3, 13, 0),
        (3, 14, 1),
        (7, 8, 1),
        (7, 10, 0),
        (7, 11, 1),
        (15, 6, 1),
        (15, 7, 0),
    ):
        poner(bateria, rasguido(sube), c, s, 0.3, -0.35)
    for c in (0, 12):
        poner(bateria, plato(), c, 0, 0.22, -0.2)
    return bateria + graves + respirar(sala(musica, 1.1, 0.35), 0.3)


def trap():
    # Se siente a 140: cada compás de rap trae dos de trap.
    empezar(70, 0, 140)
    raices = [37, 33, 40, 32, 37, 33, 30, 32]
    acordes = [
        (61, 64, 68),
        (61, 64, 69),
        (59, 64, 68),
        (60, 63, 68),
        (61, 64, 68),
        (61, 64, 69),
        (61, 66, 69),
        (60, 63, 66),
    ]
    frases = [
        [(0, 85), (1.5, 80), (3, 76), (6, 78), (8, 80), (11, 76), (14, 75)],
        [(0, 81), (1.5, 80), (3, 76), (6, 73), (8, 76), (11, 73)],
        [(0, 83), (1.5, 80), (3, 76), (6, 78), (8, 80), (11, 83), (14, 85)],
        [(0, 84), (1.5, 80), (3, 75), (6, 78), (8, 75), (11, 72)],
    ]
    for c in range(COMPASES):
        parte, raiz, acorde = c // 4, raices[c % 8], acordes[c % 8]
        golpe808 = [
            [(0, 0.8, None), (6, 0.4, None), (8, 0.7, raiz + 12), (11, 0.5, None)],
            [(0, 1.1, None), (7, 0.5, None), (10, 0.5, raiz + 7), (14, 0.35, None)],
        ][c % 2]
        if c == 11:
            golpe808 = golpe808[:1]
        for s, dura, hacia in golpe808:
            golpes.append(lugar(c, s))
            poner(bateria, bombo(52, 16, 0.6), c, s, 0.6)
            poner(graves, bajo808(raiz, dura, hacia), c, s, 0.62)
        if c != 11:
            for s in (4, 12):
                poner(bateria, caja(215, 20, 9500), c, s, 0.5)
                poner(bateria, aplauso(), c, s, 0.75)
        if c % 2:
            poner(bateria, aro(), c, 7, 0.2, -0.5)
            poner(bateria, aro(), c, 15, 0.16, 0.5)
        # Los redobles de platillo cambian en cada compás.
        rapido = {0: (6, 8, 6), 1: (14, 16, 8), 2: (10, 12, 8), 3: (2, 4, 6)}[
            (c + parte) % 4
        ]
        for s in range(16):
            if c == 11 and s > 1:
                break
            if rapido[0] <= s < rapido[1]:
                continue
            poner(
                bateria,
                platillo(70, 8000),
                c,
                s,
                (0.26 if s % 4 == 0 else 0.17) * mano(),
                0.2,
            )
        if c != 11:
            desde, hasta, veces = rapido
            for i in range(veces):
                s = desde + i * (hasta - desde) / veces
                poner(
                    bateria, platillo(95, 8000), c, s, 0.1 + 0.015 * i, -0.4 + 0.1 * i
                )
        if c % 4 == 2:
            poner(bateria, platillo(9, 6500), c, 14, 0.18, -0.3)
        if parte != 2:
            for s, m in frases[c % 4]:
                poner(
                    musica,
                    campana(m - (12 if parte == 3 and s >= 8 else 0)),
                    c,
                    s,
                    0.13 * mano(),
                    0.15,
                )
        else:
            for i, s in enumerate(range(0, 16, 2)):
                poner(
                    musica,
                    guitarra((acorde * 3)[i] + 12 * (i % 3 == 2), 0.9),
                    c,
                    s,
                    0.2,
                    -0.35,
                )
        poner(musica, coro(acorde, 4 * NEGRA), c, 0, 0.11 if parte else 0.07)
        if parte in (1, 3):
            poner(
                musica,
                cuerdas((acorde[0] - 12, acorde[2]), 4 * NEGRA, 1200, 0.3),
                c,
                0,
                0.09,
            )
    # El ruido que sube y anuncia la parte siguiente.
    t = tiempo(4 * NEGRA)
    sube = filtrar(azar.standard_normal(len(t)), 2500, 9000) * (t / t[-1]) ** 3
    for c in (3, 11):
        poner(bateria, sube, c, 0, 0.16)
    for c in (0, 4, 12):
        poner(bateria, plato(), c, 0, 0.22, 0.2)
    return bateria + graves + respirar(sala(eco(musica, 3, 0.35), 2.4, 0.5), 0.35)


def lofi():
    empezar(80, 0.24, 80)
    armonia = [
        (38, (57, 60, 64, 65)),
        (31, (53, 59, 62, 64)),
        (36, (55, 59, 62, 64)),
        (33, (55, 61, 64, 70)),
        (38, (57, 60, 62, 65)),
        (31, (53, 57, 59, 64)),
        (40, (55, 59, 62, 64)),
        (33, (55, 61, 64, 70)),
    ]
    frases = {
        0: [(2, 77, 0.35), (4, 76, 0.35), (7, 72, 0.7), (12, 69, 0.5)],
        1: [(2, 71, 0.35), (4, 74, 0.35), (7, 76, 1.0)],
        2: [(0, 74, 0.5), (4, 71, 0.35), (7, 67, 0.7), (13, 69, 0.3)],
        3: [(2, 70, 0.35), (4, 73, 0.35), (7, 76, 0.5), (11, 79, 0.8)],
    }

    def bombo_suave():
        return filtrar(bombo(50, 10, 0.2), hasta=1100)

    def caja_suave():
        return filtrar(caja(175, 19, 5000), hasta=4200)

    for c in range(COMPASES):
        parte, (raiz, acorde) = c // 4, armonia[c % 8]
        bombos = [(0, 10), (0, 7, (11,)), (0, 9, 10), (0, (3,), 10)][c % 4]
        cajas = [4, 12] + ([(15,)] if c % 2 else [(10,)])
        if c == 7:
            bombos, cajas = (0,), [4]
        ritmo(c, bombos, cajas, bombo_suave, caja_suave, 0.68)
        for s in range(0, 16, 2):
            poner(
                bateria,
                platillo(75, 6000),
                c,
                s,
                (0.09 if s % 4 else 0.15) * mano(),
                0.3,
            )
        if parte in (1, 3):
            for s in (3, 7, 11, 15):
                poner(bateria, sacudidor(), c, s, 0.13 * mano(), -0.5)
            poner(bateria, aro(), c, 6, 0.09, 0.45)
        for s, m, dura in (
            (0, raiz, 1.0),
            (7, raiz + 7, 0.3),
            (10, raiz + 12, 0.45),
            (14, raiz + 11, 0.25),
        ):
            poner(graves, bajo(m, dura, 0.15), c, s, 0.46 * mano())
        poner(musica, teclas(acorde, 1.5), c, 0, 0.12)
        poner(musica, teclas(acorde[1:], 0.8), c, 7 if c % 2 else 9, 0.1)
        if parte == 1:
            for s, m, dura in frases[c % 4]:
                poner(musica, flauta(m, dura), c, s, 0.17 * mano(), 0.25)
        elif parte == 2:
            for i, s in enumerate((0, 2, 3, 6, 8, 10, 11, 14)):
                m = (acorde + acorde[::-1])[i]
                poner(musica, guitarra(m, 0.8), c, s, 0.2 * mano(), -0.35)
        elif parte == 3:
            for s, m, dura in frases[c % 4]:
                poner(musica, guitarra(m, dura + 0.4), c, s, 0.26 * mano(), -0.3)
            poner(musica, cuerdas(acorde[1:], 4 * NEGRA, 1300, 0.4), c, 0, 0.06)
    # El crujido de un vinilo gastado.
    for canal in range(2):
        chispas = azar.standard_normal(TOTAL) * (azar.random(TOTAL) > 0.9997)
        bateria[canal] += 0.4 * filtrar(chispas, 600, 6000)
        bateria[canal] += 0.007 * filtrar(azar.standard_normal(TOTAL), 300, 5000)
    # La cinta gastada: el tono de las teclas flota apenas.
    t = np.arange(TOTAL)
    vuelta = 0.0011 * HZ * np.sin(2 * np.pi * 9 * t / TOTAL)
    for canal in range(2):
        musica[canal] = np.interp(t + vuelta, t, musica[canal], period=TOTAL)
    return bateria + graves + respirar(sala(musica, 1.3, 0.35), 0.4, 0.2)


def vieja_escuela():
    empezar(100, 0.08, 100)
    raices = [40, 40, 45, 40, 40, 43, 45, 47]
    for c in range(COMPASES):
        parte, raiz = c // 4, raices[c % 8]
        # Un quiebre de batería de funk, con muchas cajas suaves.
        bombos = [(0, 2, 10), (0, (3,), 10, 11), (0, 2, 7, 10), (0, 9, 10)][c % 4]
        cajas = [4, (7,), (9,), 12, (15,)] if c % 2 else [4, (7,), 12]
        if c == 15:
            cajas = [2, 4, 6, 8, 10, 12, 13, 14, 15]
        ritmo(c, bombos, cajas, bombo, lambda: caja(205, 14, 8000), 0.7)
        for s in range(0, 16, 2):
            abierto = s == (6 if c % 2 else 14)
            poner(
                bateria,
                platillo(15 if abierto else 55),
                c,
                s,
                (0.18 if s % 4 else 0.26) * mano(),
                0.3,
            )
        if parte >= 1:
            for s, tono, seca in (
                (0, 210, 1),
                (3, 290, 0),
                (4, 210, 1),
                (6, 290, 0),
                (8, 210, 1),
                (10, 195, 0),
                (11, 195, 0),
                (14, 290, 0),
            ):
                poner(bateria, conga(tono, seca), c, s, 0.17 * mano(), -0.45)
        linea = [
            [(0, 0), (2, 0), (3, 12), (6, 10), (8, 0), (10, 7), (11, 10), (14, 12)],
            [
                (0, 0),
                (3, 0),
                (4, 12),
                (7, 7),
                (8, 10),
                (10, 0),
                (12, 3),
                (13, 5),
                (14, 6),
                (15, 7),
            ],
        ][c % 2]
        for s, salto in linea:
            poner(graves, bajo(raiz + salto, 0.15, 0.8), c, s, 0.45 * mano())
        if parte != 1:
            for s, m in (
                (1, 12),
                (3, 15),
                (5, 12),
                (6, 19),
                (9, 12),
                (11, 22),
                (13, 19),
                (14, 15),
            ):
                poner(musica, clavinete(raiz + m), c, s, 0.17 * mano(), 0.4)
        acorde = (raiz + 24, raiz + 28, raiz + 31, raiz + 34)
        if parte in (1, 3):
            golpe = (
                ((0, 0.14), (3, 0.14), (10, 0.35))
                if c % 2 == 0
                else ((6, 0.14), (8, 0.3), (14, 0.2))
            )
            for s, dura in golpe:
                poner(musica, vientos(acorde, dura), c, s, 0.075)
        if parte == 2:
            poner(musica, teclas(acorde, 1.0), c, 0, 0.09)
            poner(musica, teclas(acorde, 0.3), c, 6, 0.08)
            melodia = [
                [(0, 76), (3, 79), (6, 81), (8, 82), (10, 81), (12, 79)],
                [(0, 76), (4, 74), (7, 71), (10, 74)],
            ][c % 2]
            for s, m in melodia:
                poner(musica, flauta(m, 0.25), c, s, 0.2, 0.2)
    for c, s, sube in (
        (3, 10, 1),
        (3, 12, 0),
        (3, 13, 1),
        (3, 14, 0),
        (3, 15, 1),
        (11, 8, 1),
        (11, 10, 0),
        (11, 12, 1),
        (11, 14, 1),
    ):
        poner(bateria, rasguido(sube), c, s, 0.32, 0.35)
    for c in (0, 4, 12):
        poner(bateria, plato(), c, 0, 0.2, -0.3)
    return bateria + graves + respirar(sala(musica, 0.7, 0.25), 0.2)


def drill():
    # Se siente a 142, con el bajo que resbala y la caja corrida.
    empezar(71, 0, 142)
    raices = [36, 36, 32, 31, 36, 39, 32, 35]
    acordes = [
        (60, 63, 67),
        (60, 63, 68),
        (60, 63, 68),
        (59, 62, 67),
        (60, 63, 67),
        (58, 63, 67),
        (56, 60, 65),
        (59, 62, 65),
    ]
    for c in range(COMPASES):
        parte, raiz, acorde = c // 4, raices[c % 8], acordes[c % 8]
        bajos = [
            [
                (0, 0.55, None),
                (3, 0.5, raiz + 12),
                (7, 0.4, None),
                (10, 0.75, raiz - 5),
            ],
            [(0, 0.8, raiz + 7), (6, 0.35, None), (8, 0.5, None), (11, 0.7, raiz + 12)],
        ][c % 2]
        for s, dura, hacia in bajos if c != 7 else bajos[:2]:
            golpes.append(lugar(c, s))
            poner(bateria, bombo(54, 18, 0.7), c, s, 0.6)
            poner(graves, bajo808(raiz, dura, hacia), c, s, 0.6)
        for s in (4, 14 if c % 2 == 0 else 12):
            poner(bateria, caja(230, 24, 9500), c, s, 0.62)
            poner(bateria, aplauso(), c, s, 0.45)
        if c % 4 == 3:
            poner(bateria, caja(230, 24, 9500), c, 15, 0.35)
        # El platillo a contratiempo, de a tres, que hace al drill.
        for s in (0, 1.5, 3, 4, 5.5, 7, 8, 9.5, 11, 12, 13.5, 15):
            poner(
                bateria,
                platillo(65, 8000),
                c,
                s,
                (0.26 if s % 4 == 0 else 0.18) * mano(),
                0.25,
            )
        if c % 2:
            for i in range(5):
                poner(
                    bateria, platillo(95, 8000), c, 14 + i * 0.4, 0.1 + 0.02 * i, -0.4
                )
        for s in (2.5, 6, 10.5) if parte >= 1 else (6,):
            poner(bateria, aro(), c, s, 0.15 * mano(), -0.5)
        # El piano oscuro, que da vueltas sobre el acorde.
        if parte != 2:
            vueltas = [0, 1, 2, 1, 0, 2, 1, 2]
            for i, s in enumerate((0, 1.5, 3, 5, 8, 9.5, 11, 13)):
                m = acorde[vueltas[(i + c) % 8]] + (12 if i in (2, 6) else 0)
                poner(musica, piano(m, 1.0), c, s, 0.26 * mano(), -0.25 + 0.07 * i)
        else:
            for s, m, dura in (
                (0, acorde[2] + 12, 1.1),
                (6, acorde[1] + 12, 0.4),
                (8, acorde[0] + 12, 1.2),
            ):
                poner(musica, cuerdas((m, m - 12), dura, 2600, 0.05), c, s, 0.13)
        poner(musica, coro(acorde, 4 * NEGRA), c, 0, 0.12)
        if parte in (1, 3):
            for s, m in ((4, acorde[2] + 12), (12, acorde[1] + 12)):
                poner(musica, campana(m + 12), c, s, 0.08, 0.5)
        if parte == 3:
            poner(
                musica,
                cuerdas((acorde[0] - 12, acorde[1], acorde[2]), 4 * NEGRA, 1500, 0.2),
                c,
                0,
                0.08,
            )
    for c in (0, 8):
        poner(bateria, plato(), c, 0, 0.22, 0.2)
    return bateria + graves + respirar(sala(musica, 2.0, 0.5), 0.35)


def latina():
    empezar(94, 0.06, 94)
    # Mi frigio, con guitarra de nailon y percusión de mano.
    armonia = [
        (40, (52, 59, 64, 67, 71)),
        (45, (45, 57, 60, 64, 69)),
        (41, (53, 57, 60, 65, 69)),
        (40, (52, 56, 59, 64, 68)),
        (45, (45, 57, 60, 64, 69)),
        (43, (43, 55, 59, 62, 67)),
        (41, (53, 57, 60, 65, 72)),
        (40, (52, 56, 59, 65, 68)),
    ]
    frases = {
        0: [(0, 76, 0.5), (3, 77, 0.3), (6, 76, 0.3), (8, 74, 0.3), (10, 72, 0.7)],
        1: [(2, 72, 0.3), (4, 74, 0.3), (6, 76, 0.7), (12, 69, 0.5)],
        2: [(0, 77, 0.5), (3, 76, 0.3), (6, 74, 0.3), (8, 72, 0.3), (10, 74, 0.7)],
        3: [(2, 71, 0.3), (4, 72, 0.3), (6, 74, 0.3), (8, 71, 0.4), (11, 68, 0.8)],
    }
    for c in range(COMPASES):
        parte, (raiz, acorde) = c // 4, armonia[c % 8]
        bombos = [(0, 6, 10), (0, (3,), 6, 10), (0, 6, 11), (0, 3, 6, 10)][c % 4]
        cajas = [4, 12] + ([(15,)] if c % 2 else [])
        if c == 11:
            bombos, cajas = (0,), []
        if c == 15:
            cajas = [4, 8, 11, 12, 14]
        ritmo(c, bombos, cajas, bombo, lambda: caja(200, 17, 7000), 0.68)
        if c != 11:
            for s in range(0, 16, 2):
                poner(
                    bateria, platillo(60), c, s, (0.15 if s % 4 else 0.22) * mano(), 0.3
                )
        for s in range(16):
            poner(
                bateria, sacudidor(), c, s, (0.2 if s % 4 == 2 else 0.1) * mano(), -0.5
            )
        for s, tono, seca in (
            (2, 240, 1),
            (3, 330, 0),
            (6, 330, 1),
            (7, 240, 1),
            (10, 240, 0),
            (11, 240, 0),
            (14, 330, 0),
            (15, 330, 1),
        ):
            poner(
                bateria,
                conga(tono, seca),
                c,
                s,
                (0.26 if parte else 0.18) * mano(),
                0.45,
            )
        for s, m, dura in (
            (0, raiz, 0.45),
            (6, raiz + 7, 0.3),
            (10, raiz + 12, 0.35),
            (14, raiz + 7, 0.25),
        ):
            poner(
                graves,
                bajo(m - (12 if raiz > 43 else 0), dura, 0.3),
                c,
                s,
                0.5 * mano(),
            )
        # El arpegio va cambiando de dibujo.
        dibujo = [(0, 2, 3, 4, 3, 2, 3, 1), (0, 3, 4, 2, 4, 3, 2, 3)][parte % 2]
        for i, cuerda in enumerate(dibujo):
            poner(musica, guitarra(acorde[cuerda], 0.8), c, 2 * i, 0.3 * mano(), -0.3)
        if c % 4 == 3:
            for i, m in enumerate(acorde):
                poner(musica, guitarra(m, 1.0), c, 12 + 0.18 * i, 0.24, -0.1)
        if parte in (1, 3):
            for s, m, dura in frases[c % 4]:
                if parte == 1:
                    poner(musica, guitarra(m, dura + 0.4), c, s, 0.42 * mano(), 0.35)
                else:
                    poner(musica, vientos((m,), dura), c, s, 0.12 * mano(), 0.3)
        if parte >= 2:
            poner(musica, cuerdas(acorde[2:], 4 * NEGRA, 1700, 0.2), c, 0, 0.06)
    for c in (0, 4, 12):
        poner(bateria, plato(), c, 0, 0.18, -0.2)
    return bateria + graves + respirar(sala(musica, 1.2, 0.4), 0.25)


destino = Path(__file__).parent.parent / "assets/pistas"
destino.mkdir(parents=True, exist_ok=True)
todas = (boombap, trap, lofi, vieja_escuela, drill, latina)
for crear in todas:
    if sys.argv[1:] and crear.__name__ not in sys.argv[1:]:
        continue
    mezcla = filtrar(crear(), 28)
    # Un hueco suave donde va la voz, para que se entienda lo que dice.
    mezcla -= 0.25 * filtrar(mezcla, 1000, 3000)
    # Todas igual de fuertes, para que la voz se oiga parecido sobre cualquiera.
    mezcla *= 0.23 / np.sqrt(np.mean(mezcla**2))
    mezcla = np.tanh(mezcla * 1.15)
    mezcla *= min(1, 0.95 / np.abs(mezcla).max())
    muestras = (mezcla.T * 32767).astype("<i2").tobytes()
    # FLAC no pierde ni agrega muestras: el bucle calza justo.
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(HZ), "-ac", "2"]
        + [
            "-i",
            "-",
            "-compression_level",
            "12",
            str(destino / f"{crear.__name__}.flac"),
        ],
        input=muestras,
        check=True,
    )
