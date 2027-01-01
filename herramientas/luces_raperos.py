"""Convierte lo que deja crear_raperos.py en las imágenes de la app.

    pip install pillow numpy
    python herramientas/luces_raperos.py CARPETA_DE_LOS_PNG

En assets/escena deja cada figura, su boca abierta, la cara de cada rival y el humo, que va en
blanco: la app lo tiñe con el color de la luz. Con la figura de Hipbot hace también
los íconos de la app.
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageFilter

RAIZ = Path(__file__).parent.parent
DESTINO = RAIZ / "assets" / "escena"
RIVALES = ("hipbot", "dora", "bruno", "alex", "chispa")
# De la host y los jueces se usa solo la cara.
SOLO_CARA = ("host", "rima", "ingenio", "medida")


def nubes(ancho, alto, azar):
    """Ruido suave de varias escalas, de 0 a 1."""
    suma = np.zeros((alto, ancho), np.float32)
    for i in range(6):
        celdas = 2 ** (i + 1)
        grano = Image.fromarray(azar.random((celdas + 1, celdas + 1), np.float32))
        suma += np.asarray(grano.resize((ancho, alto), Image.BICUBIC)) / 1.8**i
    suma -= suma.min()
    return suma / suma.max()


def humo(ancho=600, alto=640):
    """Un foco que baja desde la esquina de arriba a la izquierda, con humo."""
    azar = np.random.default_rng(7)
    y, x = np.mgrid[0:alto, 0:ancho].astype(np.float32)
    x, y = x / ancho, y / alto
    dx, dy = x + 0.08, y + 0.12
    lejos = np.hypot(dx, dy)
    haces = sum(
        fuerza * np.exp(-(((np.arctan2(dy, dx) - angulo) / abertura) ** 2))
        for angulo, abertura, fuerza in ((0.95, 0.13, 0.55), (0.62, 0.09, 0.3))
    )
    resplandor = np.exp(-(((lejos - 0.1) / 0.62) ** 2))
    capas = nubes(ancho, alto, azar) * 0.75 + nubes(ancho, alto, azar) ** 2 * 0.6
    luz = (haces * np.exp(-lejos * 0.9) + resplandor * 0.62) * (0.25 + capas)
    luz = np.clip(luz, 0, 1) * 215
    # Un grano fino, para que el degradado no haga franjas.
    luz += azar.normal(0, 2.2, luz.shape)
    alfa = Image.fromarray(np.clip(luz, 0, 255).astype(np.uint8))
    imagen = Image.new("RGBA", (ancho, alto), "white")
    imagen.putalpha(alfa)
    return imagen


def cara(figura):
    """Un cuadrado de la cara, sobre el resplandor de su propia luz."""
    borde = figura.width * 9 // 40
    lado = figura.width - 2 * borde
    recorte = figura.crop((borde, 0, borde + lado, lado))
    halo = recorte.resize((lado // 4, lado // 4)).filter(ImageFilter.GaussianBlur(16))
    fondo = Image.new("RGBA", (lado, lado), (30, 28, 30, 255))
    fondo.alpha_composite(halo.resize((lado, lado), Image.BICUBIC))
    fondo.alpha_composite(recorte)
    return fondo.convert("RGB").resize((192, 192), Image.LANCZOS)


def solo_boca(figura):
    """La boca abierta, con el borde difuso para ponerla encima de la cara."""
    x0, y0, x1, y1 = figura.getbbox()
    aire = (x1 - x0) // 7
    mascara = Image.new("L", figura.size)
    mascara.paste(255, (x0 + aire, y0 + aire, x1 - aire, y1 - aire))
    mascara = mascara.filter(ImageFilter.GaussianBlur(aire / 3))
    alfa = ImageChops.multiply(figura.getchannel("A"), mascara)
    figura.putalpha(alfa)
    return figura


def iconos(figura):
    """La cabeza de Hipbot contra su luz, en cada ícono que ya existe."""
    ancho = figura.width
    fondo = Image.new("RGBA", (ancho, ancho), (12, 11, 12, 255))
    luz = humo().resize((ancho, ancho), Image.BICUBIC)
    roja = Image.new("RGBA", luz.size, (219, 43, 43, 255))
    roja.putalpha(luz.getchannel("A").transpose(Image.FLIP_LEFT_RIGHT))
    fondo.alpha_composite(luz)
    fondo.alpha_composite(roja)

    def con_cabeza(lienzo, parte):
        """[parte] es cuánto del ancho ocupa la cabeza."""
        # En la figura, la cabeza mide un 41 % del ancho y su centro está al 28 %.
        lado = int(ancho * parte / 0.41)
        grande = figura.resize((lado, lado * figura.height // ancho), Image.LANCZOS)
        capa = Image.new("RGBA", lienzo.size)
        capa.paste(grande, ((ancho - lado) // 2, ancho // 2 - int(lado * 0.28)))
        return Image.alpha_composite(lienzo, capa)

    lleno = con_cabeza(fondo, 0.7)
    # Android recorta los bordes de estos.
    con_margen = con_cabeza(fondo, 0.5)
    android = RAIZ / "android/app/src/main/res"
    for imagen, rutas in (
        (con_margen, android.glob("drawable-*/ic_launcher_foreground.png")),
        (lleno, android.glob("mipmap-*/ic_launcher.png")),
        (lleno, (RAIZ / "ios/Runner/Assets.xcassets/AppIcon.appiconset").glob("*.png")),
        (lleno, [RAIZ / "web/favicon.png", *(RAIZ / "web/icons").glob("Icon-[0-9]*")]),
        (con_margen, (RAIZ / "web/icons").glob("Icon-maskable-*")),
    ):
        for ruta in rutas:
            medida = Image.open(ruta).size
            imagen.convert("RGB").resize(medida, Image.LANCZOS).save(ruta)


def main():
    DESTINO.mkdir(parents=True, exist_ok=True)
    humo().save(DESTINO / "humo.webp", quality=70)
    for ruta in sorted(Path(sys.argv[1]).glob("*.png")):
        figura = Image.open(ruta).convert("RGBA")
        if ruta.stem.endswith("_boca"):
            figura = solo_boca(figura)
        if ruta.stem in (*RIVALES, *SOLO_CARA, "dj"):
            cara(figura).save(DESTINO / f"cara_{ruta.stem}.webp", quality=82)
        if ruta.stem in SOLO_CARA:
            continue
        chica = figura.resize((900, 900 * figura.height // figura.width), Image.LANCZOS)
        chica.save(DESTINO / f"{ruta.stem}.webp", quality=82, method=6)
        if ruta.stem == "hipbot":
            iconos(figura)


if __name__ == "__main__":
    main()
