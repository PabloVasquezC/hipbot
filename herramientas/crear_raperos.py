"""Hace los retratos en 3D de los rivales, con el fondo transparente.

Son personajes inventados, modelados aquí mismo. Necesita Blender como módulo y
el Python que él pida:

    pip install bpy numpy
    python herramientas/crear_raperos.py SALIDA [rival ...] [--rapido]

Deja un PNG por rival en SALIDA. herramientas/luces_raperos.py los convierte en
las imágenes de la app.
"""

import itertools
import math
import random
import sys

import bpy
import bmesh  # solo existe después de importar bpy
import numpy as np
from mathutils import Matrix, Vector, noise

ANCHO, ALTO = 1170, 1200

# El color de la luz de cada uno, en valores lineales.
LUCES = {
    "hipbot": (1, 0.05, 0.04),
    "dora": (1, 0.07, 0.22),
    "bruno": (0.12, 0.85, 0.35),
    "alex": (1, 0.24, 0.03),
    "chispa": (0.36, 0.16, 1),
    # Lo que acompaña a cada sección.
    "etapas": (1, 0.30, 0.06),
    "aprende": (0.10, 0.75, 0.68),
    "perfil": (0.30, 0.55, 1),
}


RIVALES = ("hipbot", "dora", "bruno", "alex", "chispa")


# Materiales


def material(nombre, color, aspereza=0.6, metal=0, relieve=(), brillo=None, pelusa=0):
    m = bpy.data.materials.new(nombre)
    m.use_nodes = True
    nodos, enlaces = m.node_tree.nodes, m.node_tree.links
    b = next(n for n in nodos if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = aspereza
    b.inputs["Metallic"].default_value = metal
    b.inputs["Sheen Weight"].default_value = pelusa
    if brillo:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = brillo
    previo = None
    for escala, fuerza in relieve:
        textura = nodos.new("ShaderNodeTexNoise")
        textura.inputs["Scale"].default_value = escala
        textura.inputs["Detail"].default_value = 5
        bulto = nodos.new("ShaderNodeBump")
        bulto.inputs["Strength"].default_value = fuerza
        bulto.inputs["Distance"].default_value = 0.02
        lugar = nodos.new("ShaderNodeTexCoord")
        enlaces.new(lugar.outputs["Object"], textura.inputs["Vector"])
        enlaces.new(textura.outputs[0], bulto.inputs["Height"])
        if previo:
            enlaces.new(previo.outputs[0], bulto.inputs["Normal"])
        previo = bulto
    if previo:
        enlaces.new(previo.outputs[0], b.inputs["Normal"])
    return m


def tela(nombre, color, pelusa=0.12):
    return material(nombre, color, 0.85, relieve=[(7, 0.4), (160, 0.25)], pelusa=pelusa)


def material_pelo(color, aspereza=0.35):
    m = bpy.data.materials.new("pelo")
    m.use_nodes = True
    nodos, enlaces = m.node_tree.nodes, m.node_tree.links
    nodos.clear()
    pelo = nodos.new("ShaderNodeBsdfHairPrincipled")
    pelo.parametrization = "COLOR"
    pelo.inputs["Color"].default_value = (*color, 1)
    pelo.inputs["Roughness"].default_value = aspereza
    salida = nodos.new("ShaderNodeOutputMaterial")
    enlaces.new(pelo.outputs[0], salida.inputs[0])
    return m


# Formas


def sumar(datos, nombre="pieza"):
    o = bpy.data.objects.new(nombre, datos)
    bpy.context.scene.collection.objects.link(o)
    return o


def malla(vertices, caras, mat):
    me = bpy.data.meshes.new("malla")
    me.from_pydata(vertices, [], caras)
    me.update()
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = True
    return sumar(me)


def fundir(bolas, mat, detalle=0.03):
    """Une elipsoides, dados como (centro, semiejes), en una sola piel."""
    datos = bpy.data.metaballs.new("bolas")
    datos.resolution = datos.render_resolution = detalle
    datos.threshold = 0.12
    for centro, (x, y, z) in bolas:
        e = datos.elements.new(type="ELLIPSOID")
        e.co, e.radius = centro, 1
        e.size_x, e.size_y, e.size_z = x, y, z
    datos.materials.append(mat)
    o = sumar(datos)
    escena = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(escena))
    bpy.data.objects.remove(o)
    if not me.materials:
        me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = True
    return sumar(me)


def tubo(puntos, radio, mat, cerrado=False):
    c = bpy.data.curves.new("tubo", "CURVE")
    c.dimensions = "3D"
    c.bevel_depth, c.bevel_resolution = radio, 6
    s = c.splines.new("NURBS")
    s.points.add(len(puntos) - 1)
    for q, p in zip(s.points, puntos):
        q.co = (*p, 1)
    s.use_cyclic_u, s.use_endpoint_u, s.order_u = cerrado, not cerrado, 3
    c.materials.append(mat)
    return sumar(c)


def rejilla(filas, columnas, cerrada):
    n = columnas if cerrada else columnas - 1
    return [
        (
            i * columnas + j,
            i * columnas + (j + 1) % columnas,
            (i + 1) * columnas + (j + 1) % columnas,
            (i + 1) * columnas + j,
        )
        for i in range(filas - 1)
        for j in range(n)
    ]


def torno(perfil, mat, matriz=Matrix(), n=64):
    vertices = [
        (r * math.cos(2 * math.pi * j / n), r * math.sin(2 * math.pi * j / n), z)
        for r, z in perfil
        for j in range(n)
    ]
    o = malla(vertices, rejilla(len(perfil), n, True), mat)
    o.matrix_world = matriz
    o.modifiers.new("cantos", "EDGE_SPLIT")
    return o


def arruga(p, k, desfase=0):
    """Pliegues de tela: crestas suaves, unas grandes y otras finas."""
    p = p + Vector((desfase, 0, 0))
    q = Vector(
        (
            p.x * 1.6 * k + noise.noise(p * 2.3) * 0.9,
            p.y * 1.5 * k,
            p.z * 2.6 * k + abs(p.x) * 1.6 * k,
        )
    )
    fina = Vector((p.x * 4 * k - p.z * 2 * k, p.y * 3 * k, p.z * 5 * k))
    a = 1 - math.sqrt(noise.noise(q) ** 2 + 0.012) * 2.2
    b = 1 - math.sqrt(noise.noise(fina) ** 2 + 0.02) * 2.2
    return max(a, 0) ** 2, max(b, 0) ** 2


def arrugar(o, grande, fina, k=1.0, desfase=0):
    normales = [v.normal.copy() for v in o.data.vertices]
    for v, n in zip(o.data.vertices, normales):
        a, b = arruga(v.co, k, desfase)
        v.co += n * (a * grande + b * fina - grande * 0.4)


def pelos(hebras, radio, mat):
    """[hebras]: lista de curvas, todas con la misma cantidad de puntos."""
    a = np.array(hebras, dtype="float32")
    cuantas, puntos, _ = a.shape
    h = bpy.data.hair_curves.new("pelo")
    h.add_curves([puntos] * cuantas)
    h.points.foreach_set("position", a.ravel())
    grosor = radio * np.linspace(1, 0.35, puntos)
    h.points.foreach_set("radius", np.tile(grosor, cuantas).astype("float32"))
    h.materials.append(mat)
    return sumar(h)


def sembrar(o, cuantas, cabe, azar):
    """Puntos con su normal sobre [o], donde [cabe] diga que sí."""
    caras = [p for p in o.data.polygons if cabe(p.center) and p.area > 0]
    elegidas = azar.choices(caras, [p.area for p in caras], k=cuantas)
    for p in elegidas:
        vs = [o.data.vertices[i] for i in p.vertices]
        w = [azar.random() + 1e-3 for _ in vs]
        s = sum(w)
        yield (
            sum((v.co * x / s for v, x in zip(vs, w)), Vector()),
            p.normal.copy(),
        )


# Partes del cuerpo


def torso(mat, ancho=1.0, desfase=0, arrugas=0.092):
    a = ancho
    o = fundir(
        [
            ((0, 0, -0.98), (0.86 * a, 0.46, 0.86)),
            ((-0.46 * a, 0.03, -0.60), (0.46 * a, 0.38, 0.34)),
            ((0.46 * a, 0.03, -0.60), (0.46 * a, 0.38, 0.34)),
            ((-0.76 * a, 0.02, -0.78), (0.34, 0.34, 0.38)),
            ((0.76 * a, 0.02, -0.78), (0.34, 0.34, 0.38)),
            ((-0.90 * a, 0, -1.3), (0.30, 0.34, 0.7)),
            ((0.90 * a, 0, -1.3), (0.30, 0.34, 0.7)),
            ((0, 0.05, -0.36), (0.46 * a, 0.38, 0.34)),
            ((0, -0.10, -1.3), (0.72 * a, 0.44, 0.6)),
        ],
        mat,
    )
    arrugar(o, arrugas, 0.010, desfase=desfase)
    return o


def cabeza(mat, fina=1.0):
    f = fina
    return fundir(
        [
            ((0, 0.02, 0.30), (0.33 * f, 0.38, 0.39)),
            ((0, -0.10, 0.04), (0.24 * f, 0.27, 0.25)),
            ((0, -0.285, 0.185), (0.062, 0.12, 0.13)),
            ((0, -0.315, 0.135), (0.075, 0.09, 0.05)),
            ((0, -0.23, 0.335), (0.25 * f, 0.10, 0.06)),
            ((-0.15 * f, -0.19, 0.16), (0.10, 0.10, 0.10)),
            ((0.15 * f, -0.19, 0.16), (0.10, 0.10, 0.10)),
            ((0, -0.268, 0.045), (0.105, 0.075, 0.035)),
            ((0, -0.262, 0.005), (0.09, 0.075, 0.035)),
            ((0, -0.23, -0.095), (0.12 * f, 0.10, 0.08)),
            ((-0.31 * f, 0.03, 0.2), (0.045, 0.09, 0.11)),
            ((0.31 * f, 0.03, 0.2), (0.045, 0.09, 0.11)),
            ((0, 0.04, -0.25), (0.19 * f, 0.19, 0.34)),
        ],
        mat,
        0.018,
    )


def capucha(mat, frente=0.66, ancho=0.43, alto=0.52):
    """Un capuz puesto. [frente] es cuánto se abre, en radianes."""
    n, m = 200, 110
    vertices = []
    for i in range(m + 1):
        th = frente + (2.62 - frente) * i / m
        for j in range(n):
            a = 2 * math.pi * j / n
            x = math.sin(th) * math.cos(a)
            z = math.sin(th) * math.sin(a)
            y = -math.cos(th)
            px, py, pz = x * ancho, y * 0.52 + 0.05, z * alto + 0.24
            if z < 0:
                px *= 1 - 0.35 * z
                pz += 0.12 * z
            grande, fina = arruga(Vector((px * 1.7, py * 2.2, pz * 1.1)), 1)
            r = 1 + grande * 0.105 + fina * 0.012 - 0.035
            vertices.append((px * r, py * r, (pz - 0.24) * r + 0.24))
    o = malla(vertices, rejilla(m + 1, n, True), mat)
    grosor = o.modifiers.new("grosor", "SOLIDIFY")
    grosor.thickness, grosor.offset = 0.045, 0
    o.modifiers.new("borde", "BEVEL").width = 0.012
    o.modifiers.new("suave", "SUBSURF").render_levels = 1
    return o


def cuello(mat, radio=0.30, alto=0.16, z=-0.30, grueso=0.10):
    """El capuz caído, o el cuello de un abrigo."""
    n, m = 160, 40
    vertices = []
    for i in range(m):
        b = 2 * math.pi * i / m
        for j in range(n):
            a = 2 * math.pi * j / n
            r = radio + grueso * math.cos(b)
            abre = 1 + 0.12 * math.sin(a)
            p = Vector(
                (
                    r * math.cos(a) * 1.12,
                    r * math.sin(a) * abre,
                    z + alto * math.sin(b) + 0.14 * math.sin(a),
                )
            )
            g, f = arruga(p * 1.6, 1.2, 3)
            vertices.append(p * (1 + g * 0.10 + f * 0.012))
    caras = rejilla(m, n, True) + [
        ((m - 1) * n + j, (m - 1) * n + (j + 1) % n, (j + 1) % n, j) for j in range(n)
    ]
    return malla(vertices, caras, mat)


def visera(mat, z=0.43, largo=0.30, ancho=0.29, y=-0.22):
    vertices = []
    for i in range(13):
        for j in range(41):
            a, r = math.pi * j / 40, i / 12
            x = ancho * math.cos(a) * (1 + 0.06 * r)
            vertices.append(
                (
                    x,
                    y - (0.10 + largo * r) * math.sin(a),
                    z - 0.11 * r * math.sin(a) - 0.5 * x * x,
                )
            )
    o = malla(vertices, rejilla(13, 41, False), mat)
    o.modifiers.new("grosor", "SOLIDIFY").thickness = 0.022


def lentes(vidrio, marco, z=0.245, radio=0.105, alto=0.078, y=-0.345, sep=0.118):
    for lado in (-1, 1):
        borde, vertices = [], []
        for i in range(10):
            for j in range(48):
                a, r = 2 * math.pi * j / 48, i / 9
                # Un cuadrado de esquinas redondas.
                k = (abs(math.cos(a)) ** 3.2 + abs(math.sin(a)) ** 3.2) ** (-1 / 3.2)
                x = lado * sep + radio * r * k * math.cos(a)
                p = (x, y + 1.1 * x * x + 0.02 * r * r, z + alto * r * k * math.sin(a))
                vertices.append(p)
                if i == 9:
                    borde.append(p)
        malla(vertices, rejilla(10, 48, True), vidrio)
        tubo(borde, 0.011, marco, True)
        x = lado * (sep + radio)
        tubo(
            [
                (x, y + 1.1 * x * x, z + 0.03),
                (lado * 0.31, -0.12, z + 0.03),
                (lado * 0.32, 0.04, z),
            ],
            0.010,
            marco,
        )
    tubo(
        [(-0.03, y, z + 0.02), (0, y - 0.012, z + 0.03), (0.03, y, z + 0.02)],
        0.010,
        marco,
    )


def al_frente(o, x, z):
    toca, lugar, _, _ = o.ray_cast(Vector((x, -4, z)), Vector((0, 1, 0)))
    return lugar.y if toca else -0.4


def cadena(cuerpo, mat, ancho=0.36, largo=0.52, eslabon=0.034, z=-0.44):
    n = 400
    camino = []
    for k in range(n):
        t = -1 + 2 * k / (n - 1)
        x = ancho * t * (1 - 0.12 * (1 - t * t))
        zz = z - largo * (1 - abs(t) ** 2.3)
        camino.append(Vector((x, al_frente(cuerpo, x, zz) - 0.035, zz)))
    # La cadena cuelga: no entra en los pliegues.
    for _ in range(12):
        ys = [p.y for p in camino]
        for k in range(1, n - 1):
            camino[k].y = min(ys[k], (ys[k - 1] + ys[k + 1]) / 2)
    d = [0]
    for a, b in itertools.pairwise(camino):
        d.append(d[-1] + (b - a).length)
    paso, s, i = eslabon * 1.38, 0, 0
    while s < d[-1] - 0.01:
        while d[i + 1] < s:
            i += 1
        p = camino[i].lerp(camino[i + 1], (s - d[i]) / (d[i + 1] - d[i]))
        tan = (camino[min(i + 3, n - 1)] - camino[max(i - 3, 0)]).normalized()
        frente = Vector((0, -1, 0))
        frente = (frente - tan * frente.dot(tan)).normalized()
        giro = Matrix((tan, frente.cross(tan), frente)).transposed().to_4x4()
        bpy.ops.mesh.primitive_torus_add(
            major_radius=eslabon,
            minor_radius=eslabon * 0.37,
            major_segments=28,
            minor_segments=12,
        )
        o = bpy.context.object
        o.data.materials.append(mat)
        for q in o.data.polygons:
            q.use_smooth = True
        o.matrix_world = (
            Matrix.Translation(p)
            @ giro
            @ Matrix.Rotation(0.5, 4, "X")
            @ Matrix.Diagonal((1.15, 0.82, 0.8, 1))
        )
        s += paso
    return camino[n // 2]


def cordones(cuerpo, metal):
    hilo = material("cordon", (0.5, 0.5, 0.5), 0.7)
    for lado in (-1, 1):
        puntos = []
        for k in range(11):
            z = -0.42 - 0.05 * k
            x = lado * (0.17 + 0.03 * math.sin(k * 0.5))
            puntos.append((x, al_frente(cuerpo, lado * 0.17, z) - 0.02, z))
        tubo(puntos, 0.014, hilo)
        x, y, z = puntos[-1]
        tubo([(x, y, z + 0.01), (x, y, z - 0.07)], 0.019, metal)


def microfono(acero, negro, m=None):
    """En su pie frente al rival, o donde diga [m]."""
    suelto = m is not None
    eje = Vector((-0.30, 0.42, 0.80)).normalized()
    m = m or (
        Matrix.Translation((0.27, -0.80, -0.40))
        @ eje.to_track_quat("Z", "Y").to_matrix().to_4x4()
        @ Matrix.Scale(0.82, 4)
    )
    torno(
        [
            (0, -1.2),
            (0.055, -1.2),
            (0.06, -1.0),
            (0.075, -0.45),
            (0.092, -0.14),
            (0.098, -0.12),
        ],
        negro,
        m,
    )
    torno(
        [
            (0.098, -0.12),
            (0.122, -0.115),
            (0.125, -0.10),
            (0.125, -0.02),
            (0.118, -0.015),
        ],
        acero,
        m,
    )
    torno(
        [
            (0, 0.195),
            (0.05, 0.18),
            (0.08, 0.15),
            (0.092, 0.09),
            (0.092, 0),
            (0.09, -0.02),
        ],
        negro,
        m,
    )
    n1, n2 = 46, 22
    vertices, caras = [], []
    for i in range(n2 + 1):
        z = -0.015 + 0.245 * i / n2
        r = 0.121 * math.sqrt(max(0, 1 - max(0, (z - 0.09) / 0.142) ** 2.2))
        for j in range(n1):
            a = 2 * math.pi * (j + 0.5 * (i % 2)) / n1
            vertices.append(
                (max(r, 0.004) * math.cos(a), max(r, 0.004) * math.sin(a), z)
            )
    for a, b, d, c in rejilla(n2 + 1, n1, True):
        caras += (
            [(a, b, c), (b, d, c)] if (a // n1) % 2 == 0 else [(a, b, d), (a, d, c)]
        )
    o = malla(vertices, caras, acero)
    o.matrix_world = m
    alambre = o.modifiers.new("alambre", "WIREFRAME")
    alambre.thickness, alambre.use_even_offset = 0.006, False
    if suelto:
        return
    pie = m @ Vector((0, 0, -0.75))
    x, y = pie.x + 0.02, pie.y - 0.05
    tubo([(pie.x, pie.y - 0.02, pie.z), (x, y, -1.6), (x, y, -3)], 0.03, acero)


# Los rivales

ORO = ((0.95, 0.58, 0.16), 0.17, 1)
ACERO = ((0.6, 0.6, 0.62), 0.22, 1)


def alex(azar):
    ropa = tela("buzo", (0.018, 0.018, 0.021))
    cuerpo = torso(ropa)
    cabeza(material("piel", (0.035, 0.018, 0.012), 0.5, relieve=[(90, 0.12)]))
    capucha(ropa)
    visera(tela("visera", (0.02, 0.02, 0.022)))
    fundir([((0, 0.02, 0.47), (0.36, 0.40, 0.30))], ropa)
    acero = material("acero", *ACERO)
    cordones(cuerpo, acero)
    cadena(cuerpo, material("oro", *ORO))


def hipbot(azar):
    ropa = tela("campera", (0.022, 0.021, 0.020))
    cuerpo = torso(ropa, desfase=5)
    cuello(ropa, 0.33, 0.13, -0.34, 0.13)
    casco = material(
        "casco", (0.30, 0.29, 0.28), 0.38, 1, relieve=[(5, 0.12), (60, 0.10)]
    )
    negro = material("negro", (0.006, 0.006, 0.007), 0.08)
    acero = material("acero", *ACERO)
    # Una cabeza de metal: superelipsoide, casi una caja.
    n, m = 128, 72
    vertices = []

    def pot(x, e):
        return math.copysign(abs(x) ** e, x)

    for i in range(m + 1):
        u = -math.pi / 2 + math.pi * i / m
        for j in range(n):
            a = 2 * math.pi * j / n
            z = pot(math.sin(u), 0.42)
            mengua = 1 - 0.13 * max(0, -z)
            vertices.append(
                (
                    0.355 * mengua * pot(math.cos(u), 0.42) * pot(math.cos(a), 0.45),
                    0.37 * mengua * pot(math.cos(u), 0.42) * pot(math.sin(a), 0.45),
                    0.24 + 0.43 * z,
                )
            )
    malla(vertices, rejilla(m + 1, n, True), casco)
    torno(
        [(0.24, -0.6), (0.23, -0.45), (0.24, -0.35), (0.23, -0.25), (0.24, -0.1)], negro
    )

    def placa(x, z, ancho, alto, y, mat, redondo=0.03):
        bpy.ops.mesh.primitive_cube_add(size=1)
        o = bpy.context.object
        o.scale = (ancho, 0.05, alto)
        o.location = (x, y, z)
        bpy.ops.object.transform_apply(scale=True)
        o.data.materials.append(mat)
        b = o.modifiers.new("borde", "BEVEL")
        b.width, b.segments = redondo, 5

    # Los ojos, dos conos de parlante con el aro encendido.
    luz = material("ojos", (1, 0.42, 0.05), brillo=2.6)
    for lado in (-1, 1):
        giro = Matrix.Translation((lado * 0.155, -0.345, 0.34)) @ Matrix.Rotation(
            math.pi / 2, 4, "X"
        )
        torno([(0.128, 0), (0.128, 0.035), (0.112, 0.045), (0.104, 0.03)], acero, giro)
        torno(
            [(0.104, 0.03), (0.092, 0.036), (0.05, 0.012), (0.045, 0.012)], negro, giro
        )
        torno(
            [(0.068, 0.028), (0.074, 0.036), (0.080, 0.036), (0.084, 0.034)], luz, giro
        )
        torno([(0.045, 0.012), (0.035, 0.028), (0.0, 0.034)], negro, giro)
    # La boca, una rejilla de parlante.
    for k in range(5):
        placa(0, 0.115 - 0.042 * k, 0.36 - 0.012 * k, 0.019, -0.342, negro, 0.007)
    for lado in (-1, 1):
        giro = Matrix.Translation((lado * 0.335, 0.02, 0.24)) @ Matrix.Rotation(
            lado * math.pi / 2, 4, "Y"
        )
        torno(
            [(0, 0.09), (0.09, 0.09), (0.13, 0.075), (0.15, 0.03), (0.15, 0)],
            negro,
            giro,
        )
        torno([(0.15, 0.0), (0.158, 0.02), (0.158, 0.035), (0.146, 0.045)], acero, giro)
    arco = [
        (0.43 * math.cos(a), 0.02, 0.27 + 0.50 * math.sin(a))
        for a in np.linspace(0, math.pi, 30)
    ]
    tubo(arco, 0.028, negro)
    cadena(cuerpo, material("oro", *ORO), eslabon=0.044, largo=0.46)


def dora(azar):
    abrigo = tela("abrigo", (0.03, 0.008, 0.013))
    torso(abrigo, 0.80, 9, 0.05)
    piel = material("piel", (0.13, 0.055, 0.03), 0.36, relieve=[(90, 0.08)])
    cara = cabeza(piel, 0.90)
    # El afro: rizos cortos que salen de una esfera.
    base = fundir(
        [((0, 0.16, 0.44), (0.52, 0.46, 0.50))],
        material("base", (0.004, 0.003, 0.003), 0.9),
    )
    centro = Vector((0, 0.16, 0.42))
    hebras = []

    def fuera_de_la_cara(p):
        return p.y > -0.16 or p.z > 0.50 or abs(p.x) > 0.27

    for p, normal in sembrar(base, 42000, fuera_de_la_cara, azar):
        dir_ = (p - centro).normalized()
        a = dir_.orthogonal().normalized()
        b = dir_.cross(a)
        largo, r, f = (
            azar.uniform(0.10, 0.21),
            azar.uniform(0.010, 0.020),
            azar.uniform(0, 6.28),
        )
        hebras.append(
            [
                p
                + dir_ * largo * t
                + (a * math.cos(f + 15 * t) + b * math.sin(f + 15 * t))
                * r
                * min(1, 3 * t)
                for t in np.linspace(0, 1, 14)
            ]
        )
    pelos(hebras, 0.0016, material_pelo((0.012, 0.007, 0.005)))
    oro = material("oro", *ORO)
    lentes(
        material("vidrio", (0.004, 0.003, 0.004), 0.05), oro, radio=0.115, alto=0.088
    )
    for lado in (-1, 1):
        aro = [
            (
                lado * 0.315 + 0.02 * math.sin(a),
                -0.02 + 0.03 * math.sin(a),
                0.0 + 0.115 * math.cos(a),
            )
            for a in np.linspace(0, 2 * math.pi, 40, endpoint=False)
        ]
        tubo(aro, 0.012, oro, True)
    # Cuello de piel sintética.
    base = cuello(abrigo, 0.40, 0.14, -0.50, 0.15)
    hebras = []
    for p, normal in sembrar(base, 26000, lambda p: True, azar):
        cae = Vector((azar.gauss(0, 0.35), azar.gauss(0, 0.35), azar.gauss(-0.45, 0.3)))
        largo = azar.uniform(0.09, 0.17)
        hebras.append(
            [p + normal * largo * t + cae * largo * t * t for t in np.linspace(0, 1, 6)]
        )
    pelos(hebras, 0.0019, material_pelo((0.018, 0.010, 0.012), 0.4))
    return cara


def bruno(azar):
    abrigo = tela("abrigo", (0.020, 0.024, 0.021))
    cuerpo = torso(abrigo, 1.04, 14, 0.07)
    cuello(abrigo, 0.32, 0.17, -0.36, 0.09)
    piel = material("piel", (0.16, 0.075, 0.042), 0.45, relieve=[(60, 0.2)])
    cara = cabeza(piel, 1.04)
    lana = tela("boina", (0.016, 0.018, 0.017), 0.25)
    boina = fundir(
        [
            ((0, 0.06, 0.56), (0.47, 0.50, 0.20)),
            ((0, 0.02, 0.48), (0.38, 0.41, 0.16)),
            ((0, -0.24, 0.50), (0.34, 0.24, 0.12)),
        ],
        lana,
    )
    arrugar(boina, 0.035, 0.006, 1.4, 20)
    visera(lana, 0.43, 0.16, 0.30, -0.26)
    acero = material("acero", *ACERO)
    lentes(
        material("vidrio", (0.004, 0.004, 0.004), 0.05),
        acero,
        z=0.25,
        radio=0.105,
        alto=0.072,
    )

    def barba(p):
        bajo = p.z < 0.12 and p.z > -0.16 and p.y < 0.0
        boca = abs(p.x) < 0.085 and -0.01 < p.z < 0.055 and p.y < -0.2
        return bajo and abs(p.x) < 0.29 and not boca

    hebras = []
    for p, normal in sembrar(cara, 17000, barba, azar):
        largo = azar.uniform(0.05, 0.09) * (1.25 if p.z < -0.02 else 0.7)
        cae = Vector(
            (azar.gauss(0, 0.25), azar.gauss(-0.05, 0.2), -1.15 + azar.gauss(0, 0.2))
        )
        riza = azar.uniform(0, 6.28)
        hebras.append(
            [
                p
                + normal * largo * t * 0.75
                + cae * largo * t * t
                + Vector((math.sin(riza + 7 * t), math.cos(riza + 7 * t), 0))
                * 0.006
                * t
                for t in np.linspace(0, 1, 9)
            ]
        )
    pelos(hebras, 0.0020, material_pelo((0.13, 0.12, 0.115), 0.45))
    oro = material("oro", *ORO)
    punta = cadena(cuerpo, oro, eslabon=0.038, largo=0.50)
    # Una medalla lisa.
    giro = Matrix.Translation(punta + Vector((0, -0.03, -0.13))) @ Matrix.Rotation(
        math.pi / 2, 4, "X"
    )
    torno(
        [
            (0, 0.02),
            (0.085, 0.02),
            (0.09, 0.034),
            (0.112, 0.034),
            (0.118, 0.015),
            (0.112, -0.01),
            (0, -0.01),
        ],
        oro,
        giro,
    )


def chispa(azar):
    campera = material(
        "cuero", (0.012, 0.011, 0.015), 0.33, relieve=[(9, 0.35), (70, 0.2)]
    )
    cuerpo = torso(campera, 0.80, 23, 0.085)
    cuello(campera, 0.33, 0.16, -0.38, 0.08)
    piel = material("piel", (0.17, 0.08, 0.052), 0.42, relieve=[(90, 0.08)])
    cara = cabeza(piel, 0.90)
    # Un pañuelo que tapa de la nariz para abajo.
    trapo = tela("panuelo", (0.010, 0.010, 0.012))
    funda = cabeza(trapo, 0.93)
    funda.data = funda.data.copy()
    bm = bmesh.new()
    bm.from_mesh(funda.data)
    for _ in range(14):
        bmesh.ops.smooth_vert(
            bm,
            verts=bm.verts,
            factor=0.5,
            use_axis_x=True,
            use_axis_y=True,
            use_axis_z=True,
        )
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * 0.040
    sobra = [
        f
        for f in bm.faces
        if f.calc_center_median().z > 0.17 - 0.25 * f.calc_center_median().y - 0.06
    ]
    bmesh.ops.delete(bm, geom=sobra, context="FACES")
    bm.to_mesh(funda.data)
    bm.free()
    funda.data.update()
    arrugar(funda, 0.022, 0.006, 2.2, 31)
    funda.modifiers.new("grosor", "SOLIDIFY").thickness = 0.012
    acero = material("acero", *ACERO)
    lentes(
        material("vidrio", (0.02, 0.008, 0.05), 0.04),
        acero,
        z=0.265,
        radio=0.112,
        alto=0.085,
        y=-0.37,
    )
    # Pelo corto, parado y revuelto.
    mechones = [
        (
            Vector((azar.gauss(0, 1), azar.gauss(0, 1), azar.gauss(0, 1))).normalized(),
            azar.uniform(0.75, 1.3),
        )
        for _ in range(95)
    ]
    centro = Vector((0, 0.05, 0.30))
    hebras = []

    def cuero_cabelludo(p):
        return p.z > 0.43 or (p.y > 0.02 and p.z > 0.33)

    for p, normal in sembrar(cara, 30000, cuero_cabelludo, azar):
        d = (p - centro).normalized()
        guia, cuanto = max(mechones, key=lambda m: m[0].dot(d))
        sale = (d * 0.35 + guia * 0.45 + Vector((0.22, -0.28, 0.55))).normalized()
        largo = (
            (0.09 + 0.17 * min(1, max(0, (p.z - 0.36) / 0.16)))
            * cuanto
            * azar.uniform(0.75, 1)
        )
        junta = (centro + guia * 0.40 - p) * 0.20
        gira = Vector((azar.gauss(0, 1), azar.gauss(0, 1), azar.gauss(0, 1))) * 0.010
        hebras.append(
            [
                p
                + (normal * (1 - t) + sale * t) * largo * t
                + junta * t * t
                + gira * t
                - Vector((0, 0.05, 0.07)) * t**3
                for t in np.linspace(0, 1, 10)
            ]
        )
    pelos(hebras, 0.0017, material_pelo((0.33, 0.018, 0.010), 0.3))
    cadena(cuerpo, acero, ancho=0.30, eslabon=0.024, largo=0.34, z=-0.46)


# Los objetos de las secciones


def etapas(azar):
    """Una copa."""
    oro = material("oro", (0.95, 0.58, 0.16), 0.2, 1, relieve=[(12, 0.03)])
    base = Matrix.Translation((0, 0, -0.1))
    torno(
        [
            (0, -0.05),
            (0.06, -0.04),
            (0.20, 0.02),
            (0.33, 0.16),
            (0.40, 0.36),
            (0.42, 0.62),
            (0.44, 0.64),
            (0.44, 0.66),
            (0.405, 0.66),
            (0.38, 0.36),
            (0.30, 0.18),
            (0, 0.05),
        ],
        oro,
        base,
        96,
    )
    torno(
        [
            (0.06, -0.04),
            (0.045, -0.12),
            (0.08, -0.17),
            (0.045, -0.22),
            (0.05, -0.34),
            (0.12, -0.42),
            (0.22, -0.46),
            (0.22, -0.49),
            (0, -0.49),
        ],
        oro,
        base,
        96,
    )
    torno(
        [(0, -0.49), (0.26, -0.49), (0.27, -0.50), (0.27, -0.74), (0, -0.74)],
        material("negro", (0.01, 0.01, 0.011), 0.2),
        base,
        96,
    )
    for lado in (-1, 1):
        tubo(
            [
                (lado * x, 0, z)
                for x, z in [
                    (0.38, 0.42),
                    (0.50, 0.50),
                    (0.64, 0.46),
                    (0.68, 0.30),
                    (0.58, 0.14),
                    (0.44, 0.06),
                    (0.30, 0.05),
                ]
            ],
            0.028,
            oro,
        )


def aprende(azar):
    """Un micrófono de cerca."""
    microfono(
        material("acero", *ACERO),
        material("mango", (0.012, 0.012, 0.013), 0.38),
        Matrix.Translation((0.05, 0, 0.32))
        @ Matrix.Rotation(-0.45, 4, "Y")
        @ Matrix.Rotation(-0.25, 4, "X")
        @ Matrix.Scale(2.7, 4),
    )


def perfil(azar):
    """Unos audífonos."""
    negro = material("negro", (0.012, 0.012, 0.013), 0.3)
    cuero = material("cuero", (0.010, 0.010, 0.011), 0.5, relieve=[(40, 0.3)])
    acero = material("acero", *ACERO)
    gira = Matrix.Rotation(0.55, 4, "Z") @ Matrix.Rotation(-0.12, 4, "X")
    for lado in (-1, 1):
        giro = (
            gira
            @ Matrix.Translation((lado * 0.50, 0, -0.32))
            @ Matrix.Rotation(lado * math.pi / 2, 4, "Y")
            @ Matrix.Diagonal((1.2, 1, 1, 1))
        )
        torno(
            [(0, 0.13), (0.16, 0.13), (0.24, 0.10), (0.27, 0.04), (0.27, 0)],
            negro,
            giro,
            96,
        )
        torno(
            [(0.165, 0.128), (0.17, 0.142), (0.185, 0.142), (0.19, 0.124)],
            acero,
            giro,
            96,
        )
        torno(
            [
                (0.27, 0),
                (0.29, -0.03),
                (0.28, -0.10),
                (0.22, -0.13),
                (0.15, -0.10),
                (0.14, -0.04),
                (0, -0.03),
            ],
            cuero,
            giro,
            96,
        )
        tubo(
            [
                gira @ Vector((lado * 0.55, 0, -0.30)),
                gira @ Vector((lado * 0.60, 0, 0.0)),
                gira @ Vector((lado * 0.57, 0, 0.2)),
            ],
            0.022,
            acero,
        )
    for radio, grueso, mat in ((0.60, 0.045, negro), (0.56, 0.055, cuero)):
        tubo(
            [
                gira
                @ Vector((radio * math.cos(a), 0, 0.10 + 1.0 * radio * math.sin(a)))
                for a in np.linspace(0.05, math.pi - 0.05, 40)
            ],
            grueso,
            mat,
        )


# La foto


def luz(desde, hacia, lado, potencia, color):
    datos = bpy.data.lights.new("luz", "AREA")
    datos.energy, datos.size, datos.color = potencia, lado, color
    o = sumar(datos)
    o.location = desde
    o.rotation_euler = (
        (Vector(hacia) - Vector(desde)).to_track_quat("-Z", "Y").to_euler()
    )


def fotografiar(nombre, salida, rapido):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    escena = bpy.context.scene
    globals()[nombre](random.Random(7))
    if nombre in RIVALES:
        microfono(
            material("acero", *ACERO), material("mango", (0.012, 0.012, 0.013), 0.38)
        )

    color = LUCES[nombre]
    tibia = tuple(0.35 + 0.65 * v for v in color)
    luz((-2.3, 1.9, 1.6), (0, 0, 0), 0.6, 300, (1, 0.95, 0.9))
    luz((2.4, 1.7, 0.9), (0, 0, -0.2), 0.7, 420, color)
    luz((-1.7, -2.6, 1.9), (0, 0, -0.1), 0.7, 26, (1, 0.92, 0.85))
    luz((1.6, -2.2, -0.6), (0.2, -0.6, -0.4), 0.8, 5, tibia)
    mundo = bpy.data.worlds.new("noche")
    mundo.use_nodes = True
    mundo.node_tree.nodes["Background"].inputs[0].default_value = (
        0.01,
        0.011,
        0.014,
        1,
    )
    escena.world = mundo

    camara = bpy.data.cameras.new("camara")
    camara.lens = 92
    camara.dof.use_dof = True
    camara.dof.focus_distance, camara.dof.aperture_fstop = 5.75, 2.8
    o = sumar(camara)
    o.location = (0.12, -6.2, -0.02)
    o.rotation_euler = (
        (Vector((0, 0, -0.13)) - o.location).to_track_quat("-Z", "Y").to_euler()
    )
    escena.camera = o

    r = escena.render
    r.engine = "CYCLES"
    r.film_transparent = True
    r.resolution_x, r.resolution_y = ANCHO, ALTO
    r.resolution_percentage = 40 if rapido else 100
    r.image_settings.color_mode = "RGBA"
    r.filepath = f"{salida}/{nombre}.png"
    escena.cycles.device = "CPU"
    escena.cycles.samples = 24 if rapido else 64
    escena.cycles.use_denoising = True
    escena.cycles.max_bounces = 5
    escena.view_settings.view_transform = "AgX"
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    salida, *quienes = [a for a in sys.argv[1:] if a != "--rapido"]
    for quien in quienes or LUCES:
        fotografiar(quien, salida, "--rapido" in sys.argv)
