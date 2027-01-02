"""Recorta las pistas de productores que trae la app, en assets/pistas.

    python3 herramientas/recortar_pistas.py [archivo…]

Lee herramientas/pistas_reales.json: de dónde sale cada una, su licencia, su tempo, el
segundo en que cae un primer tiempo y cuántos compases se usan. Baja la canción del
Free Music Archive (la copia que está en Hugging Face), la corta en compases enteros
desde ese primer tiempo y la deja igual de fuerte que las demás. Necesita ffmpeg y numpy.
"""

import json
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

import numpy as np

HZ = 44100
COPIA = "https://huggingface.co/datasets/Lucasgitguy-co/FMA-CC-BY-Text-to-Music/resolve/main/audio"
# Esta es la que viene puesta. Va en FLAC, que suena en cualquier teléfono; las demás
# van en Ogg Vorbis, tres veces más livianas y también exactas al repetirse.
EN_FLAC = {"did_it_all"}

carpeta = Path(__file__).parent
destino = carpeta.parent / "assets/pistas"


def leer(cancion: Path) -> np.ndarray:
    orden = ["ffmpeg", "-v", "error", "-i", str(cancion)]
    orden += ["-ac", "2", "-ar", str(HZ), "-f", "f32le", "-"]
    salida = subprocess.run(orden, capture_output=True, check=True).stdout
    return np.frombuffer(salida, np.float32).reshape(-1, 2)


def recortar(x: np.ndarray, pista: dict) -> np.ndarray:
    # Dos milésimas antes del golpe, para no cortarle el ataque.
    desde = round((pista["desde"] - 0.002) * HZ)
    largo = round(pista["compases"] * 240 / pista["bpm"] * HZ)
    y = np.zeros((largo, 2), np.float32)
    trozo = x[max(0, desde) : desde + largo]
    y[max(0, -desde) :][: len(trozo)] = trozo
    # El final se funde con lo que sonaba antes del comienzo: la vuelta no hace clic.
    n = HZ // 100
    if desde >= n:
        sube = np.linspace(0, 1, n)[:, None]
        y[-n:] = y[-n:] * (1 - sube) + x[desde - n : desde] * sube
    # Igual de fuertes que las de crear_pistas.py. Lo que se pasa se redondea.
    y *= 0.23 / np.sqrt(np.mean(y**2))
    tope = 0.8
    alto = np.abs(y) > tope
    y[alto] = np.sign(y[alto]) * (tope + 0.17 * np.tanh((np.abs(y[alto]) - tope) / 0.17))
    return y


for pista in json.loads((carpeta / "pistas_reales.json").read_text()):
    nombre = pista["archivo"]
    if sys.argv[1:] and nombre not in sys.argv[1:]:
        continue
    with tempfile.TemporaryDirectory() as temporal:
        cancion = Path(temporal) / "cancion.mp3"
        urllib.request.urlretrieve(f"{COPIA}/{pista['id']}.mp3", cancion)
        y = recortar(leer(cancion), pista)
    orden = ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(HZ), "-ac", "2"]
    orden += ["-i", "-", "-map_metadata", "-1"]
    for dato, valor in [
        ("title", pista["titulo"]),
        ("artist", pista["autor"]),
        ("license", pista["licencia"]),
        ("comment", f"Recortada y nivelada para HipBot. Original: {pista['fuente']}"),
    ]:
        orden += ["-metadata", f"{dato}={valor}"]
    if nombre in EN_FLAC:
        orden += ["-ar", "32000", "-sample_fmt", "s16", "-compression_level", "12"]
        orden += [str(destino / f"{nombre}.flac")]
    else:
        orden += ["-c:a", "libvorbis", "-q:a", "4", str(destino / f"{nombre}.ogg")]
    subprocess.run(orden, input=y.tobytes(), check=True)
    print(nombre)
