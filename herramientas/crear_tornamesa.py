"""Hace la tornamesa en 3D de la app: el cuerpo con su vinilo, los surcos y el brazo.

Los surcos van encima de la miniatura de un video. La app gira la etiqueta del vinilo
y mueve el brazo; lib/widgets/tornamesa.dart
repite las medidas de aquí, que están en decímetros. Necesita Blender como módulo y el
Python que él pida:

    pip install bpy pillow
    python herramientas/crear_tornamesa.py

Deja tornamesa.webp, surcos.webp, perilla.webp y brazo.webp en assets/escena.
"""

import math
import tempfile
from pathlib import Path

import bpy
from PIL import Image, ImageChops, ImageDraw

DESTINO = Path(__file__).parent.parent / "assets" / "escena"

# El centro del cuerpo está en (0, 0) y el eje del plato en EJE.
ANCHO, ALTO = 4.5, 3.5
EJE = (-0.55, 0.0)
RADIO = 1.5
ETIQUETA = 0.53
PIVOTE = (1.5, 0.95)
LARGO_BRAZO = 2.38
PUNTOS = 240  # por decímetro


def material(nombre, color, aspereza, metal=0.0, luz=0.0):
    m = bpy.data.materials.new(nombre)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = aspereza
    b.inputs["Metallic"].default_value = metal
    if luz:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = luz
    return m


def surcos(m, cada, fuerza):
    """Círculos finos alrededor del eje, que estiran el brillo como en un vinilo."""
    nodos, enlaces = m.node_tree.nodes, m.node_tree.links
    b = next(n for n in nodos if n.type == "BSDF_PRINCIPLED")
    tangente = nodos.new("ShaderNodeTangent")
    tangente.direction_type, tangente.axis = "RADIAL", "Z"
    enlaces.new(tangente.outputs[0], b.inputs["Tangent"])
    b.inputs["Anisotropic"].default_value = 0.85
    lugar = nodos.new("ShaderNodeTexCoord")
    ondas = nodos.new("ShaderNodeTexWave")
    ondas.wave_type, ondas.rings_direction = "RINGS", "Z"
    ondas.inputs["Scale"].default_value = cada
    ondas.inputs["Distortion"].default_value = 0
    enlaces.new(lugar.outputs["Object"], ondas.inputs["Vector"])
    bulto = nodos.new("ShaderNodeBump")
    bulto.inputs["Strength"].default_value = fuerza
    bulto.inputs["Distance"].default_value = 0.01
    enlaces.new(ondas.outputs["Fac"], bulto.inputs["Height"])
    enlaces.new(bulto.outputs["Normal"], b.inputs["Normal"])


def terminar(m, borde=0.0):
    o = bpy.context.object
    o.data.materials.append(m)
    if borde:
        redondo = o.modifiers.new("borde", "BEVEL")
        redondo.width, redondo.segments = borde, 5
        redondo.limit_method = "ANGLE"
        for cara in o.data.polygons:
            cara.use_smooth = True
        o.modifiers.new("normales", "WEIGHTED_NORMAL")
    return o


def cilindro(x, y, z, radio, alto, m, borde=0.01):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=160, radius=radio, depth=alto, location=(x, y, z + alto / 2)
    )
    return terminar(m, borde)


def caja(x, y, z, ancho, largo, alto, m, borde=0.02, giro=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z + alto / 2))
    o = bpy.context.object
    o.scale = (ancho, largo, alto)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.rotation_euler.z = giro
    return terminar(m, borde)


def tubo(puntos, radio, m):
    curva = bpy.data.curves.new("tubo", "CURVE")
    curva.dimensions, curva.bevel_depth, curva.bevel_resolution = "3D", radio, 8
    linea = curva.splines.new("BEZIER")
    linea.bezier_points.add(len(puntos) - 1)
    for p, lugar in zip(linea.bezier_points, puntos):
        p.co = lugar
        p.handle_left_type = p.handle_right_type = "AUTO"
    o = bpy.data.objects.new("tubo", curva)
    o.data.materials.append(m)
    bpy.context.collection.objects.link(o)


def luz(x, y, z, ancho, largo, fuerza, color=(1, 1, 1)):
    bpy.ops.object.light_add(type="AREA", location=(x, y, z))
    o = bpy.context.object
    o.data.shape, o.data.size, o.data.size_y = "RECTANGLE", ancho, largo
    o.data.energy, o.data.color = fuerza, color
    mira = o.constraints.new("TRACK_TO")
    bpy.ops.object.empty_add(location=(0, 0, 0))
    mira.target = bpy.context.object
    mira.track_axis, mira.up_axis = "TRACK_NEGATIVE_Z", "UP_Y"


def escena():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = 96
    s.cycles.use_denoising = True
    s.render.film_transparent = True
    s.view_settings.view_transform = "AgX"
    s.world = bpy.data.worlds.new("mundo")
    s.world.use_nodes = True
    fondo = next(n for n in s.world.node_tree.nodes if n.type == "BACKGROUND")
    fondo.inputs[0].default_value = (0.58, 0.58, 0.6, 1)
    fondo.inputs[1].default_value = 0.25
    luz(-4, 3.5, 4.5, 1.2, 4, 420)
    luz(4.5, -2.5, 4, 0.8, 4, 260, (1, 0.93, 0.85))
    luz(0, 5, 2.5, 5, 0.4, 120)


def retratar(centro, ancho, alto, salida):
    """Una foto desde arriba, sin perspectiva."""
    s = bpy.context.scene
    bpy.ops.object.camera_add(location=(*centro, 10))
    s.camera = bpy.context.object
    s.camera.data.type = "ORTHO"
    s.camera.data.ortho_scale = max(ancho, alto)
    s.render.resolution_x = round(ancho * PUNTOS)
    s.render.resolution_y = round(alto * PUNTOS)
    with tempfile.TemporaryDirectory() as carpeta:
        s.render.filepath = f"{carpeta}/foto.png"
        bpy.ops.render.render(write_still=True)
        Image.open(s.render.filepath).save(DESTINO / salida, quality=88, method=6)


def cuerpo():
    escena()
    negro = material("negro", (0.018, 0.018, 0.021), 0.42, 0.3)
    metal = material("metal", (0.62, 0.62, 0.64), 0.28, 1)
    goma = material("goma", (0.012, 0.012, 0.012), 0.7)
    vinilo = material("vinilo", (0.008, 0.008, 0.009), 0.3)
    surcos(vinilo, 14, 0.25)
    plato = material("plato", (0.55, 0.55, 0.57), 0.3, 1)
    surcos(plato, 6, 0.1)
    ex, ey = EJE

    caja(0, 0, -0.5, ANCHO, ALTO, 0.5, negro, 0.14)
    cilindro(ex, ey, 0, 1.66, 0.12, plato, 0.03)
    # Los puntos del borde, que en las tornamesas de verdad marcan la velocidad.
    for i in range(120):
        a = 2 * math.pi * i / 120
        caja(ex + 1.6 * math.cos(a), ey + 1.6 * math.sin(a), 0.118, 0.035, 0.03, 0.008, goma, 0, a)
    cilindro(ex, ey, 0.12, 1.52, 0.03, goma)
    cilindro(ex, ey, 0.15, RADIO, 0.03, vinilo, 0.012)
    cilindro(ex, ey, 0.18, ETIQUETA, 0.004, goma, 0)

    # El brazo se apoya aquí.
    px, py = PIVOTE
    cilindro(px, py, 0, 0.42, 0.06, negro, 0.02)
    cilindro(px, py, 0.06, 0.34, 0.06, metal, 0.02)
    cilindro(px, py, 0.12, 0.24, 0.12, negro, 0.02)
    # Encendido, velocidades y el control de tempo.
    caja(-1.93, -1.43, 0, 0.36, 0.36, 0.05, metal, 0.03)
    caja(-1.55, -1.5, 0, 0.2, 0.12, 0.04, metal, 0.02)
    caja(1.9, -0.75, 0, 0.3, 1.5, 0.012, goma, 0.01)
    caja(1.9, -0.75, 0.012, 0.03, 1.36, 0.006, negro, 0)
    for i in range(11):
        caja(1.79, -1.35 + 0.12 * i, 0.012, 0.05, 0.01, 0.004, metal, 0)
    cilindro(-1.98, 1.42, 0, 0.09, 0.07, metal, 0.02)
    roja = material("roja", (1, 0.05, 0.02), 0.4, 0, 1.5)
    cilindro(-1.98, 1.42, 0.07, 0.035, 0.02, roja, 0.01)
    retratar((0, 0), ANCHO, ALTO, "tornamesa.webp")


def surcos_sueltos():
    """Solo el brillo de los surcos, en blanco transparente."""
    foto = Image.open(DESTINO / "tornamesa.webp").convert("RGB")
    x, y = (ANCHO / 2 + EJE[0]) * PUNTOS, (ALTO / 2 - EJE[1]) * PUNTOS
    r = RADIO * PUNTOS
    brillo = foto.crop((round(x - r), round(y - r), round(x + r), round(y + r))).convert("L")
    brillo = brillo.point(lambda v: max(0, min(200, (v - 26) * 3)))
    forma = Image.new("L", brillo.size, 0)
    lapiz = ImageDraw.Draw(forma)
    lapiz.ellipse((3, 3, 2 * r - 3, 2 * r - 3), fill=255)
    e = ETIQUETA * PUNTOS + 2
    lapiz.ellipse((r - e, r - e, r + e, r + e), fill=0)
    blanco = Image.new("RGBA", brillo.size, (255, 255, 255, 255))
    blanco.putalpha(ImageChops.multiply(brillo, forma))
    blanco.save(DESTINO / "surcos.webp", quality=88, method=6)


def perilla():
    """Lo que se desliza para cambiar la velocidad."""
    escena()
    metal = material("metal", (0.72, 0.72, 0.74), 0.25, 1)
    marca = material("marca", (0.02, 0.02, 0.02), 0.5)
    caja(0, 0, 0.02, 0.36, 0.24, 0.12, metal, 0.04)
    caja(0, 0, 0.14, 0.3, 0.025, 0.004, marca, 0)
    retratar((0, 0), 0.44, 0.32, "perilla.webp")


def brazo():
    """El brazo apunta hacia abajo, con su eje en (0, 0) y la aguja en el extremo."""
    escena()
    metal = material("metal", (0.72, 0.72, 0.74), 0.18, 1)
    negro = material("negro", (0.02, 0.02, 0.022), 0.35, 0.4)
    tubo(
        [(0, 0.5, 0.4), (0, 0, 0.4), (0.0, -0.7, 0.4), (0.13, -1.4, 0.38), (0.05, -2.0, 0.34)],
        0.045,
        metal,
    )
    cilindro(0, 0, 0.26, 0.19, 0.2, negro, 0.03)
    cilindro(0, 0, 0.46, 0.11, 0.03, metal, 0.01)
    # El contrapeso y la cápsula con la aguja.
    for y, radio, m in ((0.42, 0.16, metal), (0.6, 0.2, negro), (0.72, 0.17, metal)):
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=96, radius=radio, depth=0.13, location=(0, y, 0.4), rotation=(math.pi / 2, 0, 0)
        )
        terminar(m, 0.02)
    caja(0.0, -LARGO_BRAZO + 0.17, 0.26, 0.2, 0.46, 0.1, negro, 0.03, -0.18)
    caja(0.14, -LARGO_BRAZO + 0.2, 0.3, 0.16, 0.035, 0.03, metal, 0.01, -0.5)
    retratar((0, -0.95), 0.9, 3.6, "brazo.webp")


cuerpo()
surcos_sueltos()
perilla()
brazo()
