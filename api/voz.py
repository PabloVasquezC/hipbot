"""La voz de los rivales: rapea cualquier verso, con cada sílaba a tiempo.

    GET /api/voz?voz=alex&toma={...}   el verso, ver leer()
    GET /api/voz                       despierta al servicio y dice cuánto demora

Contesta el largo de un JSON (4 bytes), el JSON con el milisegundo en que
empieza cada vocal, y el sonido en enteros de 16 bits a 24000 Hz.

La voz es Kokoro-82M (Apache 2.0) y corre aquí mismo. En vez de dejar que ella
decida cuánto dura cada sonido, se le dice: así la vocal de cada sílaba cae en su
semicorchea. La app calcula las sílabas y sus lugares, y ajusta al tempo de la
pista. El modelo lo baja herramientas/bajar_voz.sh.
"""

import json
import os
import re
import time
from functools import lru_cache
from http.server import BaseHTTPRequestHandler
from pathlib import Path
from urllib.parse import parse_qs, urlparse

import numpy as np
import onnx
import onnxruntime

MODELO = Path(__file__).parent / "_modelo"
HZ = 24000
CUADRO = 600  # Muestras por cuadro del modelo: 25 ms.
BPM = 90  # Tempo de grabación, a medio camino entre las pistas.
SEMICORCHEA = 60 / BPM / 4 * HZ / CUADRO  # En cuadros.

VOCES = {"dora": "ef_dora", "alex": "em_alex", "santa": "em_santa"}
MAX_SILABAS = 24
# «Tu verso no convence ni al espejo»: un verso normal, para entrar en calor.
SALUDO = (
    ["tu", "βˈeɾ", "so", "no", "kom", "bˈen", "se", "njal", "es", "pˈe", "xo"],
    [0, 1, 1, 2, 3, 3, 3, 4, 6, 6, 6],
    [2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 13],
    False,
)

SIMBOLOS = {
    **{" ": 16, "A": 24, "I": 25, "O": 31, "W": 39, "Y": 41, "a": 43, "b": 44},
    **{"d": 46, "e": 47, "f": 48, "i": 51, "j": 52, "k": 53, "l": 54, "m": 55},
    **{"n": 56, "o": 57, "p": 58, "r": 60, "s": 61, "t": 62, "u": 63, "w": 65},
    **{"x": 66, "β": 75, "ð": 81, "ɡ": 92, "ʝ": 103, "ŋ": 112, "ɲ": 114},
    **{"ɾ": 125, "ʧ": 133, "ɣ": 139, "ˈ": 156, ".": 4},
}
VOCALES = "aeiouAIOWY"
PARTES = re.compile(rf"^([^{VOCALES}]*)([{VOCALES}][{VOCALES}]*)(.*)$")
# Una «i» o «u» que se desliza hacia la vocal: «tiempo», «vuelta».
DESLIZADA = re.compile(rf"[jw]ˈ?[{VOCALES}]")
# Cuadros que ocupa cada consonante; la vocal se queda con el resto.
LARGO = {"ɾ": 1, "ˈ": 1, " ": 1, "s": 3, "ʧ": 3, "f": 3, "x": 3, "r": 3}
SILENCIO = 6  # Cuadros antes y después de la frase.
# El modelo se adelanta: cada sonido empieza 60 ms antes de lo que se le pide.
ADELANTO = HZ * 60 // 1000
# Una vocal muy larga le sale temblorosa. Las esperas mayores, en semicorcheas,
# las completa la app.
MAX_ESPERA = 1.3
# Lo más que se busca una vocal alrededor de donde se pidió, en muestras.
BUSCA = HZ * 60 // 1000
# Cuántos decibeles tiene que subir la voz en 10 ms para reconocer su comienzo.
SUBIDA = 8


@lru_cache
def abrir():
    """El modelo, con las duraciones como entrada en vez de resultado."""
    m = onnx.load(MODELO / "model_quantized.onnx")
    suya = "/encoder/Clip_output_0"
    for nodo in m.graph.node:
        for i, entrada in enumerate(nodo.input):
            if entrada == suya:
                nodo.input[i] = "duraciones"
    tipo = onnx.TensorProto.FLOAT
    m.graph.input.append(
        onnx.helper.make_tensor_value_info("duraciones", tipo, [1, None])
    )
    opciones = onnxruntime.SessionOptions()
    opciones.intra_op_num_threads = os.cpu_count() or 1
    return onnxruntime.InferenceSession(m.SerializeToString(), opciones)


@lru_cache
def timbre(nombre):
    voz = np.fromfile(MODELO / f"{VOCES[nombre]}.bin", np.float32)
    return voz.reshape(-1, 1, 256)


def leer(texto):
    """El verso que pide la app; ValueError si no es uno.

    silabas: en alfabeto fonético; palabra: a cuál pertenece cada sílaba;
    lugares: la semicorchea en que cae; golpe: si la última es aguda.
    """
    toma = json.loads(texto)
    try:
        silabas = [str(s) for s in toma["silabas"]]
        palabra = [int(p) for p in toma["palabra"]]
        lugares = [float(x) for x in toma["lugares"]]
        golpe = bool(toma["golpe"])
    except (KeyError, TypeError) as e:
        raise ValueError("toma incompleta") from e
    if not 0 < len(silabas) == len(palabra) == len(lugares) <= MAX_SILABAS:
        raise ValueError("sílabas de más o de menos")
    sonidos = set(SIMBOLOS) - {" ", "."}
    if not all(
        PARTES.match(s) and sonidos.issuperset(s) and len(s) <= 12 for s in silabas
    ):
        raise ValueError("sonidos desconocidos")
    if not 0 <= lugares[0] <= lugares[-1] <= 20 or any(
        not 0.5 <= b - a <= 16 for a, b in zip(lugares, lugares[1:])
    ):
        raise ValueError("lugares fuera del compás")
    return silabas, palabra, lugares, golpe


def medir(silabas, palabra, lugares, golpe):
    """Los símbolos de la frase, cuánto dura cada uno y dónde va cada vocal."""
    simbolos, largos, vocales, inicios = [], [], [], []
    # La primera sílaba empieza justo tras el silencio.
    cae = SILENCIO + 5.0
    ahora = 0
    for i, silaba in enumerate(silabas):
        if i and palabra[i] != palabra[i - 1]:
            silaba = " " + silaba
        antes, nucleo, despues = PARTES.match(silaba).groups()
        if i:
            espera = min(lugares[i] - lugares[i - 1], MAX_ESPERA)
            cae += espera * SEMICORCHEA
        ataque = [LARGO.get(s, 2) for s in antes]
        # Lo que falta para que la vocal caiga en su lugar lo pone la anterior.
        falta = round(cae) - ahora - sum(ataque)
        if i == 0:
            simbolos.append(None)
            largos.append(max(1, falta))
        else:
            while falta < 0 and max(ataque, default=1) > 1:
                ataque[ataque.index(max(ataque))] -= 1
                falta += 1
            largos[ultima] = max(2, largos[ultima] + falta)
        inicios.append(sum(largos))
        simbolos += antes
        largos += ataque
        vocales.append(sum(largos))
        simbolos.append(nucleo[0])
        ultima = len(largos)
        largos.append(1)
        for s in nucleo[1:] + despues:
            simbolos.append(s)
            largos.append(2 if s in VOCALES else min(2, LARGO.get(s, 2)))
        ahora = sum(largos)
    # La última vocal, tan larga como su lugar en el compás.
    largos[ultima] += 5 if golpe else 3
    fin = sum(largos)
    simbolos += [".", None]
    largos += [3, SILENCIO]
    return simbolos, largos, inicios, vocales, fin


def afinar(onda, vocales, silabas):
    """Corrige cada vocal, en muestras, a donde de verdad empieza a sonar.

    El modelo no es puntual: según la consonante, la voz entra hasta 50 ms antes o
    después. Se oye donde más sube la energía entre 200 y 900 Hz, que deja fuera
    el soplo de las consonantes. Tras una «m» o una «n» casi no sube: ahí vale lo
    pedido, contando desde la «u» en «vuelta».
    """
    espectro = np.fft.rfft(onda)
    tono = np.fft.rfftfreq(len(onda), 1 / HZ)
    bajo, alto = (tono / 200) ** 8, (tono / 900) ** 8
    voz = np.fft.irfft(espectro * bajo / (1 + bajo) / (1 + alto), len(onda))
    ventana = np.hanning(HZ // 100)
    fuerza = np.convolve(voz**2, ventana / ventana.sum(), "same")
    nivel = 20 * np.log10(np.sqrt(np.maximum(fuerza, 0)) + 3e-3)
    paso = HZ // 100
    sube = nivel[paso:] - nivel[:-paso]
    salida = []
    for v, silaba in zip(vocales, silabas):
        a = max(0, v - BUSCA - paso // 2)
        tramo = sube[a : v + BUSCA - paso // 2]
        k = int(np.argmax(tramo)) if len(tramo) else 0
        # En el borde, lo que sube es la sílaba vecina.
        borde = k < paso // 4 or k >= len(tramo) - paso // 4
        clara = not borde and tramo[k] >= SUBIDA
        if clara:
            v = a + k + paso // 2
        elif DESLIZADA.search(silaba):
            v -= HZ * 35 // 1000
        salida.append(v)
    # Dos sílabas no pueden empezar juntas.
    juntas = any(b - a < HZ * 40 // 1000 for a, b in zip(salida, salida[1:]))
    return list(vocales) if juntas else salida


def grabar(nombre, verso):
    """El sonido del verso y el milisegundo en que empieza cada vocal."""
    simbolos, largos, inicios, vocales, fin = medir(*verso)
    ids = [0 if s is None else SIMBOLOS[s] for s in simbolos]
    onda = (
        abrir()
        .run(
            None,
            {
                "input_ids": np.array([ids], np.int64),
                "style": timbre(nombre)[len(ids) - 2],
                "speed": np.ones(1, np.float32),
                "duraciones": np.array([largos], np.float32),
            },
        )[0]
        .ravel()
    )
    # Todas las frases, igual de fuertes.
    fuerza = np.sqrt(np.mean(onda[np.abs(onda) > 0.02] ** 2))
    a = inicios[0] * CUADRO - ADELANTO
    b = (fin + 2) * CUADRO
    corte = np.clip(onda[a:b] * 0.13 / fuerza, -0.98, 0.98)
    borde = HZ // 200
    rampa = np.linspace(0, 1, borde)
    corte[:borde] *= rampa
    corte[-borde:] *= rampa[::-1]
    vocales = afinar(corte, [v * CUADRO - ADELANTO - a for v in vocales], verso[0])
    return corte, [round(v / HZ * 1000) for v in vocales]


class handler(BaseHTTPRequestHandler):
    def do_GET(self):
        pedido = parse_qs(urlparse(self.path).query)
        if not pedido:
            inicio = time.monotonic()
            grabar("alex", SALUDO)
            demora = round((time.monotonic() - inicio) * 1000)
            return self.contestar(200, json.dumps({"ms": demora}).encode())
        try:
            nombre = pedido["voz"][0]
            if nombre not in VOCES:
                raise ValueError("voz desconocida")
            verso = leer(pedido["toma"][0])
        except (KeyError, ValueError) as e:
            return self.contestar(400, str(e).encode())
        corte, vocales = grabar(nombre, verso)
        indice = json.dumps(vocales).encode()
        self.contestar(
            200,
            len(indice).to_bytes(4, "little")
            + indice
            + (corte * 32767).astype("<i2").tobytes(),
            # Un mismo verso suena siempre igual: la red lo guarda.
            "public, max-age=86400, s-maxage=31536000",
        )

    def contestar(self, estado, cuerpo=b"", guardar="no-store"):
        self.send_response(estado)
        self.send_header("Content-Type", "application/octet-stream")
        self.send_header("Content-Length", str(len(cuerpo)))
        self.send_header("Cache-Control", guardar)
        self.end_headers()
        self.wfile.write(cuerpo)
