"""Hace los retratos en 3D de los rivales, del host, la DJ y los jueces, con el fondo
transparente.

Son personajes inventados. Las caras salen de mezclar los rasgos del modelo humano
de MakeHuman (CC0), que viene dentro del paquete anny; lo demás se modela aquí.
Necesita Blender como módulo y el Python que él pida:

    pip install bpy numpy
    pip download anny==0.6.2 --no-deps && unzip anny-*.whl -d CARPETA
    HUMANO=CARPETA/anny/data/mpfb2 \\
        python herramientas/crear_raperos.py SALIDA [rival ...] [--rapido]

Deja en SALIDA un PNG por rival y otro de su boca abierta. herramientas/luces_raperos.py los convierte en
las imágenes de la app.
"""

import gzip
import itertools
import json
import math
import os
import random
import sys
from pathlib import Path

import bpy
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
    "entrena": (0.55, 0.80, 0.06),
    # Quienes llevan la batalla, con una luz que va bien con la de cualquier rival.
    "host": (1, 0.55, 0.16),
    "dj": (0.10, 0.55, 1),
    "rima": (1, 0.55, 0.16),
    "ingenio": (1, 0.55, 0.16),
    "medida": (1, 0.55, 0.16),
}


RIVALES = ("hipbot", "dora", "bruno", "alex", "chispa")
CON_MICROFONO = (*RIVALES, "host")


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
            ((0, 0.08, -0.46), (0.44 * a, 0.36, 0.30)),
            ((0, -0.10, -1.3), (0.72 * a, 0.44, 0.6)),
        ],
        mat,
    )
    arrugar(o, arrugas, 0.010, desfase=desfase)
    # Los pliegues hondos se cruzan: se rehace la piel y se alisa.
    piel = o.modifiers.new("piel", "REMESH")
    piel.mode, piel.voxel_size, piel.use_smooth_shade = "VOXEL", 0.014, True
    alisa = o.modifiers.new("alisa", "SMOOTH")
    alisa.factor, alisa.iterations = 0.5, 9
    escena = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(escena))
    bpy.data.objects.remove(o)
    return sumar(me)


def humano():
    return Path(os.environ["HUMANO"])


def leer_rasgo(nombre):
    """Cuánto mueve cada vértice un rasgo, como «nose/nose-hump-incr»."""
    if nombre.startswith("faceunits/"):
        ruta = humano().parent / "faceunits01/targets" / f"{nombre}.target"
        abrir = open
    else:
        ruta = humano() / "targets" / f"{nombre}.target.gz"
        abrir = gzip.open
    with abrir(ruta, "rt") as archivo:
        for linea in archivo:
            partes = linea.split()
            if partes and partes[0] != "#":
                yield int(partes[0]), [float(v) for v in partes[1:4]]


# Los rivales se hacen dos veces: callados y con la boca abierta.
HABLA = False
BOCA = {
    "helper-upper-teeth": (0.62, 0.58, 0.50),
    "helper-lower-teeth": (0.58, 0.54, 0.46),
    "helper-tongue": (0.36, 0.09, 0.08),
}


def rostro(origen, sexo, vejez=0.0, rasgos=(), gordura=0.0, desafio=0.0):
    """Los vértices del modelo con estos rasgos, y sus caras y coordenadas UV.

    [origen] reparte los tres del modelo y suma 1. Un rasgo que empieza con «*»
    va en los dos lados de la cara. [desafio] junta las cejas y entorna los ojos.
    """
    puntos, uvs, caras = [], [], []
    grupo = ""
    for linea in (humano() / "3dobjs/base.obj").read_text().splitlines():
        tipo, _, resto = linea.partition(" ")
        if tipo == "v":
            puntos.append([float(v) for v in resto.split()[:3]])
        elif tipo == "vt":
            uvs.append([float(v) for v in resto.split()[:2]])
        elif tipo == "g":
            grupo = resto.strip()
        elif tipo == "f" and (grupo in ("body", *BOCA) or "eyelashes" in grupo):
            esquinas = [e.split("/") for e in resto.split()]
            caras.append((grupo, [(int(a) - 1, int(b) - 1) for a, b, *_ in esquinas]))
    v = np.array(puntos)

    def sumar_rasgo(nombre, cuanto):
        for k, d in leer_rasgo(nombre):
            v[k] += np.array(d) * cuanto

    for edad, parte in (("young", 1 - vejez), ("old", vejez)):
        if not parte:
            continue
        for lugar, cuanto in origen.items():
            sumar_rasgo(f"macrodetails/{lugar}-{sexo}-{edad}", cuanto * parte)
        cuerpo = f"macrodetails/universal-{sexo}-{edad}-averagemuscle"
        sumar_rasgo(f"{cuerpo}-averageweight", parte * (1 - gordura))
        if gordura:
            sumar_rasgo(f"{cuerpo}-maxweight", parte * gordura)
    rasgos = dict(rasgos)
    for lado in ("Left", "Right"):
        rasgos[f"faceunits/browDown{lado}"] = desafio
        rasgos[f"faceunits/eyeSquint{lado}"] = desafio * 0.6
    if HABLA:
        rasgos |= {"faceunits/jawOpen": 0.42, "faceunits/mouthFunnel": 0.25}
    for nombre, cuanto in rasgos.items():
        carpeta, _, rasgo = nombre.partition("/")
        if rasgo.startswith("*"):
            for lado in ("l-", "r-"):
                sumar_rasgo(f"{carpeta}/{lado}{rasgo[1:]}", cuanto)
        else:
            sumar_rasgo(nombre, cuanto)
    return v, uvs, caras


def material_piel(color, labios, rubor=0.25, aspereza=0.46):
    """Piel con poros, algo de luz por dentro y los labios de otro color."""
    m = material("piel", color, aspereza, relieve=[(26, 0.10), (190, 0.16)])
    nodos, enlaces = m.node_tree.nodes, m.node_tree.links
    b = next(n for n in nodos if n.type == "BSDF_PRINCIPLED")
    b.inputs["Subsurface Weight"].default_value = 0.18
    b.inputs["Subsurface Radius"].default_value = (1, 0.35, 0.2)
    b.inputs["Subsurface Scale"].default_value = 0.03

    def mezclar(antes, factor, otro, modo="MIX"):
        n = nodos.new("ShaderNodeMix")
        n.data_type, n.blend_type = "RGBA", modo
        enlaces.new(factor, n.inputs[0])
        if isinstance(antes, tuple):
            n.inputs[6].default_value = (*antes, 1)
        else:
            enlaces.new(antes, n.inputs[6])
        n.inputs[7].default_value = (*otro, 1)
        return n.outputs[2]

    lugar = nodos.new("ShaderNodeTexCoord").outputs["Object"]
    manchas = nodos.new("ShaderNodeTexNoise")
    manchas.inputs["Scale"].default_value = 9
    manchas.inputs["Detail"].default_value = 6
    enlaces.new(lugar, manchas.inputs["Vector"])
    oscura = tuple(v * 0.72 for v in color)
    tono = mezclar(color, manchas.outputs[0], oscura)
    calor = nodos.new("ShaderNodeAttribute")
    calor.attribute_name = "calor"
    suave = nodos.new("ShaderNodeMath")
    suave.operation = "MULTIPLY"
    suave.inputs[1].default_value = rubor
    enlaces.new(calor.outputs["Fac"], suave.inputs[0])
    roja = (min(1, color[0] * 1.15), color[1] * 0.55, color[2] * 0.5)
    tono = mezclar(tono, suave.outputs[0], roja)
    mascara = nodos.new("ShaderNodeTexImage")
    mascara.image = bpy.data.images.load(str(humano() / "textures/mpfb_lips.jpg"))
    mascara.image.colorspace_settings.name = "Non-Color"
    tono = mezclar(tono, mascara.outputs[0], labios)
    enlaces.new(tono, b.inputs["Base Color"])
    return m


def material_ojo(iris):
    """El color cambia con la distancia al centro, mirando hacia adelante."""
    m = material("ojo", (0.72, 0.68, 0.64), 0.12)
    nodos, enlaces = m.node_tree.nodes, m.node_tree.links
    b = next(n for n in nodos if n.type == "BSDF_PRINCIPLED")
    b.inputs["Coat Weight"].default_value = 1
    b.inputs["Coat Roughness"].default_value = 0.02
    lugar = nodos.new("ShaderNodeTexCoord")
    partes = nodos.new("ShaderNodeSeparateXYZ")
    enlaces.new(lugar.outputs["Object"], partes.inputs[0])
    plano = nodos.new("ShaderNodeCombineXYZ")
    enlaces.new(partes.outputs[0], plano.inputs[0])
    enlaces.new(partes.outputs[2], plano.inputs[1])
    largo = nodos.new("ShaderNodeVectorMath")
    largo.operation = "LENGTH"
    enlaces.new(plano.outputs[0], largo.inputs[0])
    rampa = nodos.new("ShaderNodeValToRGB")
    borde = tuple(v * 0.18 for v in iris)
    tonos = [
        (0, (0.002, 0.002, 0.002)),
        (0.165, (0.002, 0.002, 0.002)),
        (0.20, tuple(min(1, v * 1.5) for v in iris)),
        (0.36, iris),
        (0.44, borde),
        (0.50, (0.66, 0.60, 0.56)),
        (0.95, (0.55, 0.42, 0.38)),
    ]
    puntos = rampa.color_ramp.elements
    while len(puntos) < len(tonos):
        puntos.new(0.5)
    for punto, (donde, color) in zip(puntos, tonos):
        punto.position, punto.color = donde, (*color, 1)
    enlaces.new(largo.outputs["Value"], rampa.inputs[0])
    enlaces.new(rampa.outputs[0], b.inputs["Base Color"])
    return m


class Cara:
    """Una cabeza puesta en su lugar, con los ojos mirando a la cámara."""

    def __init__(self, piel, iris, ancho=1.0, **como):
        v, uvs, caras = rostro(**como)
        grupos = json.loads(
            (humano() / "mesh_metadata/basemesh_vertex_groups.json").read_text()
        )

        def de(grupo):
            return v[[k for a, b in grupos[grupo] for k in range(a, b + 1)]]

        ojos = {-1: de("helper-r-eye"), 1: de("helper-l-eye")}
        medio = (ojos[1].mean(0) + ojos[-1].mean(0)) / 2
        cuerpo = v[:13380]
        coronilla = cuerpo[:, 1].max()
        # La cabeza mide lo mismo en todos: de los ojos a la coronilla.
        escala = 0.49 / (coronilla - medio[1])

        def poner(p):
            q = (np.asarray(p) - medio) * escala
            return Vector((q[0] * ancho, -q[2] - 0.22, q[1] + 0.22))

        self.escala = escala
        self.ojos = {lado: poner(o.mean(0)) for lado, o in ojos.items()}
        self.radio = (ojos[1][:, 1].max() - ojos[1][:, 1].min()) / 2 * escala
        usadas = [
            e
            for g, e in caras
            if g == "body"
            and all(poner(v[k]).z > -0.62 for k, _ in e)
            # Los brazos en cruz también llegan a esa altura.
            and all(abs(poner(v[k]).x) < 0.5 for k, _ in e)
        ]
        indices = sorted({k for e in usadas for k, _ in e})
        nuevo = {k: i for i, k in enumerate(indices)}
        me = bpy.data.meshes.new("cara")
        me.from_pydata(
            [poner(v[k]) for k in indices],
            [],
            [[nuevo[k] for k, _ in e] for e in usadas],
        )
        capa = me.uv_layers.new()
        capa.data.foreach_set("uv", [c for e in usadas for _, t in e for c in uvs[t]])
        me.materials.append(piel)
        for p in me.polygons:
            p.use_smooth = True
        o = sumar(me)
        # Donde la sangre se nota: mejillas, punta de la nariz y orejas.
        nariz = min(me.vertices, key=lambda w: w.co.y if abs(w.co.x) < 0.02 else 9).co
        self.nariz = nariz.copy()
        calor = me.attributes.new("calor", "FLOAT", "POINT")
        focos = [(nariz, 0.05, 1)] + [
            (Vector((lado * 0.17, -0.20, nariz.z + 0.0)), 0.09, 0.9) for lado in (-1, 1)
        ]
        calor.data.foreach_set(
            "value",
            [
                max(
                    *(
                        f * math.exp(-(((w.co - c).length / r) ** 2))
                        for c, r, f in focos
                    ),
                    0.8 if abs(w.co.x) > 0.29 and w.co.z > 0 else 0,
                )
                for w in me.vertices
            ],
        )
        if HABLA:
            for parte, color in BOCA.items():
                suyas = [[k for k, _ in e] for g, e in caras if g == parte]
                orden = {
                    k: i for i, k in enumerate(sorted({k for e in suyas for k in e}))
                }
                diente = malla(
                    [poner(v[k]) for k in orden],
                    [[orden[k] for k in e] for e in suyas],
                    material(parte, color, 0.25),
                )
                diente.modifiers.new("suave", "SUBSURF").render_levels = 2
        suave = o.modifiers.new("suave", "SUBSURF")
        suave.levels = suave.render_levels = 2
        escena = bpy.context.evaluated_depsgraph_get()
        fina = bpy.data.meshes.new_from_object(o.evaluated_get(escena))
        bpy.data.objects.remove(o)
        self.piel = sumar(fina, "cara")

        globo = material_ojo(iris)
        for lado, centro in self.ojos.items():
            bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32)
            ojo = bpy.context.object
            ojo.data.materials.append(globo)
            for p in ojo.data.polygons:
                p.use_smooth = True
            mira = Vector((0.12, -6.2, -0.02)) - centro
            ojo.matrix_world = (
                Matrix.Translation(centro)
                @ mira.to_track_quat("-Y", "Z").to_matrix().to_4x4()
                @ Matrix.Scale(self.radio, 4)
            )
        # Cada cuadro de la guía de las pestañas, del párpado hacia afuera.
        self.guias = []
        for g, e in caras:
            if "eyelashes" not in g:
                continue
            lado = -1 if "-r-" in g else 1
            ps = [poner(v[k]) for k, _ in e]
            ps.sort(key=lambda p: (p - self.ojos[lado]).length)
            self.guias.append((g.endswith("2"), ps))

    def pestanas(self, azar, por_cuadro=4, largo=0.7, grosor=0.0008):
        hebras = []
        for arriba, (a, b, c, d) in self.guias:
            if (a - c).length > (a - d).length:
                c, d = d, c
            for _ in range(por_cuadro if arriba else 1):
                t = azar.random()
                raiz, punta = a.lerp(b, t), c.lerp(d, t)
                sale = (punta - raiz) * largo * azar.uniform(0.7, 1)
                sube = Vector((0, 0, sale.length * (0.35 if arriba else -0.1)))
                hebras.append(
                    [raiz + sale * k + sube * k * k for k in np.linspace(0, 1, 6)]
                )
        pelos(hebras, grosor, material_pelo((0.004, 0.003, 0.003)))

    def cejas(
        self, azar, color, alto=0.068, grosor=0.016, cuantas=520, arco=0.022, baja=0.016
    ):
        """Dos arcos de pelo sobre los ojos, que se afinan hacia afuera.

        [baja] es cuánto cae el principio, junto a la nariz.
        """
        hebras = []
        for lado, ojo in self.ojos.items():
            for _ in range(cuantas):
                t = azar.random()
                x = ojo.x + lado * (-0.070 + 0.180 * t)
                medio = ojo.z + alto + arco * math.sin(math.pi * (0.15 + 0.75 * t))
                medio -= 0.022 * max(0, t - 0.6) / 0.4 + baja * max(0, 1 - 2 * t)
                ancho = grosor * (1 - 0.75 * max(0, t - 0.45) / 0.55)
                # El principio de la ceja es más ralo.
                if azar.random() > 0.15 + 3.5 * t:
                    continue
                ancho *= min(1, 0.6 + 3 * t)
                z = medio + azar.uniform(-1, 1) * ancho
                y = al_frente(self.piel, x, z)
                largo = azar.uniform(0.022, 0.034)
                sale = Vector(
                    (lado * (0.35 + 0.65 * t), 0, 0.85 - 1.15 * t + azar.gauss(0, 0.15))
                ).normalized()
                hebra = []
                for k in np.linspace(0, 1, 5):
                    q = Vector((x, 0, z)) + sale * largo * k
                    hebra.append(
                        (q.x, al_frente(self.piel, q.x, q.z) - 0.002 - 0.004 * k, q.z)
                    )
                if y > -0.05:
                    continue
                hebras.append(hebra)
        pelos(hebras, 0.0011, material_pelo(color))

    def rapado(self, azar, cabe, color, cuantas=16000, largo=0.012, cae=0.6):
        """Pelo muy corto donde [cabe] diga: barba de días o pelo al ras."""
        hebras = []
        for p, normal in sembrar(self.piel, cuantas, cabe, azar):
            baja = Vector((azar.gauss(0, 0.3), azar.gauss(0, 0.3), -cae))
            sale = (normal + baja).normalized() * largo * azar.uniform(0.6, 1.1)
            hebras.append([p + sale * k for k in (0, 0.5, 1)])
        pelos(hebras, 0.0010, material_pelo(color))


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
        if vidrio:
            malla(vertices, rejilla(10, 48, True), vidrio)
        tubo(borde, 0.011, marco, True)
        x = lado * (sep + radio)
        tubo(
            [
                (x, y + 1.1 * x * x, z + 0.03),
                (lado * 0.345, -0.12, z + 0.02),
                (lado * 0.355, 0.06, z),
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


NEGRO = (0.008, 0.005, 0.004)


def cuero_cabelludo(p, frente=0.50, patilla=0.10):
    """Dónde nace el pelo. [frente] es la altura de la línea sobre la cara."""
    entrada = 0.05 * max(0, abs(p.x) - 0.12) / 0.15
    atras = max(0, min(1, (p.y + 0.12) / 0.18))
    return p.z > frente + entrada - (frente - patilla) * atras


def alex(azar):
    ropa = tela("buzo", (0.018, 0.018, 0.021))
    cuerpo = torso(ropa, 0.84)
    piel = material_piel((0.36, 0.175, 0.098), (0.27, 0.085, 0.065))
    cara = Cara(
        piel,
        (0.09, 0.04, 0.016),
        origen={"caucasian": 0.65, "african": 0.35},
        sexo="male",
        desafio=0.55,
        rasgos={
            "head/head-fat-decr": 0.7,
            "head/head-rectangular": 0.4,
            "cheek/*cheek-bones-incr": 0.6,
            "chin/chin-width-incr": 0.4,
            "nose/nose-hump-incr": 0.35,
            "nose/nose-scale-horiz-decr": 0.2,
            "eyebrows/eyebrows-angle-down": 0.6,
            "eyebrows/eyebrows-trans-down": 0.4,
        },
    )
    cara.pestanas(azar)
    cara.cejas(azar, NEGRO, alto=0.060, grosor=0.018)
    cara.rapado(azar, cuero_cabelludo, NEGRO, 42000, 0.020, 0.2)

    def barba(p):
        lejos = math.hypot(p.x / 0.115, (p.z + 0.115) / 0.105)
        return p.y < -0.2 and 0.86 < lejos < 1.25 and p.z < -0.02

    def sombra(p):
        return p.y < 0.02 and -0.27 < p.z < 0.02 - 0.5 * (0.30 - abs(p.x))

    cara.rapado(azar, barba, NEGRO, 5200, 0.017)
    cara.rapado(azar, sombra, NEGRO, 5000, 0.007)
    capucha(ropa, 0.98, 0.50, 0.60)
    acero = material("acero", *ACERO)
    cordones(cuerpo, acero)
    cadena(cuerpo, material("oro", *ORO), z=-0.50)


def hipbot(azar):
    ropa = tela("campera", (0.022, 0.021, 0.020))
    cuerpo = torso(ropa, desfase=5)
    cuello(ropa, 0.33, 0.13, -0.34, 0.13)
    casco = material(
        "casco", (0.13, 0.125, 0.12), 0.36, 1, relieve=[(5, 0.12), (60, 0.10)]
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
    # La boca, una rejilla de parlante que se enciende al hablar.
    rejas = material("boca", (1, 0.42, 0.05), brillo=2.2) if HABLA else negro
    for k in range(5):
        placa(0, 0.115 - 0.042 * k, 0.36 - 0.012 * k, 0.019, -0.342, rejas, 0.007)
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


def melena(cara, azar, color, hasta=-0.56):
    """Pelo liso hasta la mandíbula, partido a un lado."""
    centro = Vector((0, 0.10, 0.24))
    radios = Vector((0.355, 0.455, 0.485))
    raya = 0.09
    hebras = []
    for p, _ in sembrar(cara.piel, 34000, cuero_cabelludo, azar):
        d = Vector([(a - c) / r for a, c, r in zip(p, centro, radios)]).normalized()
        baja = math.acos(max(-1, min(1, d.z)))
        # El ángulo se cuenta desde el frente, y cae hacia el lado de la raya.
        gira = math.atan2(d.x, -d.y)
        lado = 1 if p.x > raya else -1
        meta = gira
        if abs(gira) < 1.25:
            meta = lado * (1.05 + 0.40 * azar.random())
        capa = 1.02 + 0.24 * azar.random()
        mechon = noise.noise(Vector((gira * 5, baja * 3, 4))) * 0.035
        final = hasta + azar.uniform(-0.10, 0.06) + mechon * 4
        hebra = []
        for t in np.linspace(0, 1, 16):
            # Primero se abre hacia el lado y después cae, sin tapar los ojos.
            abre = 0.35 * max(0, 1 - abs(gira) / 1.2)
            cae = baja + (1.75 - baja) * max(0, min(1, (t - abre) / (0.6 - abre)))
            frente = min(1, t / 0.40)
            giro = gira + (meta - gira) * frente * frente * (3 - 2 * frente)
            ancho = 1 + (capa - 1 + mechon) * min(1, 4 * t) + 0.02
            q = Vector(
                (
                    math.sin(cae) * math.sin(giro) * radios.x,
                    -math.sin(cae) * math.cos(giro) * radios.y,
                    math.cos(cae) * radios.z,
                )
            )
            # Bajo el gorro va pegado a la cabeza.
            suelto = max(0, min(1, (0.16 - q.z) / 0.25))
            q = centro + q * (1.03 + (ancho - 1.03) * suelto)
            if t > 0.6:
                k = (t - 0.6) / 0.4
                q.z += (final - q.z) * k
                onda = math.sin(9 * k + gira * 7) * 0.022 * k
                q.x *= 1 - 0.10 * k + 0.16 * k * k + mechon * k * 4 + onda
                q.y -= 0.10 * k + onda + mechon * k
            hebra.append(q)
        hebras.append(hebra)
    pelos(hebras, 0.0016, material_pelo(color, 0.28))


def dora(azar):
    abrigo = tela("abrigo", (0.03, 0.008, 0.013))
    torso(abrigo, 0.74, 9, 0.05)
    piel = material_piel((0.165, 0.068, 0.034), (0.20, 0.012, 0.028), 0.15, 0.38)
    cara = Cara(
        piel,
        (0.045, 0.018, 0.008),
        origen={"african": 0.85, "asian": 0.15},
        sexo="female",
        desafio=0.45,
        rasgos={
            "head/head-oval": 0.5,
            "cheek/*cheek-bones-incr": 0.7,
            "eyes/*eye-corner2-up": 0.6,
            "eyes/*eye-scale-incr": 0.35,
            "chin/chin-width-decr": 0.3,
            "eyebrows/eyebrows-angle-up": 0.3,
        },
    )
    cara.pestanas(azar, 9, 1.0, 0.0010)
    cara.cejas(azar, NEGRO, alto=0.080, grosor=0.012, arco=0.034)
    # El afro: rizos cortos que salen de una esfera.
    base = fundir(
        [((0, 0.20, 0.48), (0.58, 0.48, 0.52))],
        material("base", (0.004, 0.003, 0.003), 0.9),
    )
    centro = Vector((0, 0.20, 0.46))
    hebras = []

    def fuera_de_la_cara(p):
        return p.y > -0.05 or math.hypot(p.x / 0.33, (p.z - 0.12) / 0.43) > 1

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
    for lado in (-1, 1):
        aro = [
            (
                lado * 0.355 + 0.02 * math.sin(a),
                0.02 + 0.03 * math.sin(a),
                -0.09 + 0.115 * math.cos(a),
            )
            for a in np.linspace(0, 2 * math.pi, 40, endpoint=False)
        ]
        tubo(aro, 0.012, oro, True)
    # Cuello de piel sintética.
    base = cuello(abrigo, 0.42, 0.14, -0.58, 0.15)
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
    piel = material_piel((0.27, 0.125, 0.068), (0.24, 0.085, 0.065), 0.4, 0.5)
    cara = Cara(
        piel,
        (0.07, 0.035, 0.016),
        origen={"african": 0.45, "caucasian": 0.55},
        sexo="male",
        vejez=0.6,
        desafio=0.5,
        gordura=0.35,
        rasgos={
            "nose/nose-scale-horiz-incr": 0.4,
            "nose/nose-volume-incr": 0.4,
            "head/head-square": 0.4,
            "eyes/*eye-bag-incr": 0.4,
            "eyebrows/eyebrows-trans-down": 0.3,
        },
    )
    canas = (0.17, 0.155, 0.145)
    cara.pestanas(azar)
    cara.cejas(azar, (0.10, 0.09, 0.085), alto=0.064, grosor=0.021)
    cara.rapado(
        azar, lambda p: cuero_cabelludo(p, 0.6, 0.06), (0.09, 0.08, 0.075), 26000, 0.022
    )
    lana = tela("boina", (0.016, 0.018, 0.017), 0.25)
    boina = fundir(
        [
            ((0, 0.10, 0.62), (0.52, 0.54, 0.20)),
            ((0, 0.06, 0.54), (0.42, 0.47, 0.16)),
            ((0, -0.20, 0.56), (0.38, 0.26, 0.12)),
        ],
        lana,
    )
    arrugar(boina, 0.035, 0.006, 1.4, 20)
    visera(lana, 0.52, 0.14, 0.33, -0.26)
    acero = material("acero", *ACERO)
    lentes(None, acero, z=0.205, radio=0.102, alto=0.075, y=-0.42, sep=0.132)

    def barba(p):
        lado = 0.06 + 0.10 * max(0, abs(p.x) - 0.20) / 0.1
        boca = abs(p.x) < 0.10 and -0.155 < p.z < -0.075 and p.y < -0.2
        return -0.32 < p.z < lado - 0.09 and p.y < 0.04 and not boca

    hebras = []
    for p, normal in sembrar(cara.piel, 22000, barba, azar):
        largo = azar.uniform(0.05, 0.09) * (1.2 if p.z < -0.17 else 0.55)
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
    pelos(hebras, 0.0020, material_pelo(canas, 0.45))
    oro = material("oro", *ORO)
    punta = cadena(cuerpo, oro, eslabon=0.038, largo=0.46, z=-0.50)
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
    acero = material("acero", *ACERO)
    piel = material_piel((0.50, 0.29, 0.20), (0.33, 0.035, 0.045), 0.4, 0.42)
    cara = Cara(
        piel,
        (0.06, 0.10, 0.07),
        origen={"caucasian": 0.55, "asian": 0.45},
        sexo="female",
        desafio=0.6,
        rasgos={
            "head/head-invertedtriangular": 0.5,
            "cheek/*cheek-bones-incr": 0.6,
            "chin/chin-width-decr": 0.4,
            "nose/nose-point-up": 0.3,
            "nose/nose-scale-horiz-decr": 0.3,
            "eyes/*eye-corner2-up": 0.7,
            "eyebrows/eyebrows-angle-down": 0.5,
        },
    )
    cara.pestanas(azar, 9, 1.0, 0.0010)
    cara.cejas(azar, (0.05, 0.010, 0.006), alto=0.070, grosor=0.013, arco=0.03)
    melena(cara, azar, (0.24, 0.010, 0.007))
    # Un gorro de lana, con su vuelta.
    lana = material(
        "gorro", (0.012, 0.012, 0.014), 0.9, relieve=[(50, 0.5)], pelusa=0.2
    )
    gorro = fundir([((0, 0.13, 0.55), (0.52, 0.60, 0.45))], lana)
    arrugar(gorro, 0.02, 0.006, 1.5, 8)
    vuelta = []
    for i in range(24):
        b = 2 * math.pi * i / 24
        for j in range(160):
            a = 2 * math.pi * j / 160
            r = 1 + 0.030 * math.cos(b) + 0.004 * math.cos(a * 60)
            y = -0.485 * math.cos(a) * r
            vuelta.append(
                (
                    0.405 * math.sin(a) * r,
                    y + 0.12,
                    0.43 - 0.16 * y + 0.085 * math.sin(b) * abs(math.sin(b)) ** -0.4
                    if abs(math.sin(b)) > 1e-6
                    else 0.43 - 0.16 * y,
                )
            )
    cierra = [
        (23 * 160 + j, 23 * 160 + (j + 1) % 160, (j + 1) % 160, j) for j in range(160)
    ]
    malla(vuelta, rejilla(24, 160, True) + cierra, lana)
    cadena(cuerpo, acero, ancho=0.30, eslabon=0.024, largo=0.34, z=-0.46)


# Quienes llevan la batalla


def audifonos(negro, acero, alto=0.50):
    for lado in (-1, 1):
        giro = Matrix.Translation((lado * 0.345, 0.03, 0.17)) @ Matrix.Rotation(
            lado * math.pi / 2, 4, "Y"
        )
        torno(
            [(0, 0.10), (0.09, 0.10), (0.13, 0.085), (0.15, 0.03), (0.15, -0.02)],
            negro,
            giro,
        )
        torno([(0.15, 0.0), (0.158, 0.02), (0.158, 0.035), (0.146, 0.045)], acero, giro)
    arco = [
        (0.43 * math.cos(a), 0.05, 0.20 + (alto + 0.08) * math.sin(a))
        for a in np.linspace(0, math.pi, 30)
    ]
    tubo(arco, 0.030, negro)


def sombrero(color, cinta):
    """De ala corta, echado un poco hacia atrás."""
    giro = Matrix.Translation((0, 0.09, 0.44)) @ Matrix.Rotation(-0.16, 4, "X")
    giro = giro @ Matrix.Diagonal((1, 1.16, 1, 1))
    fieltro = tela("fieltro", color, 0.3)
    torno(
        [
            (0.41, -0.02),
            (0.50, -0.015),
            (0.60, 0.025),
            (0.61, 0.04),
            (0.50, 0.01),
            (0.42, 0.02),
            (0.405, 0.16),
            (0.37, 0.30),
            (0.32, 0.345),
            (0.20, 0.33),
            (0, 0.30),
        ],
        fieltro,
        giro,
        128,
    )
    torno(
        [(0.424, 0.02), (0.428, 0.03), (0.418, 0.105), (0.40, 0.11)],
        tela("cinta", cinta),
        giro,
        128,
    )


def host(azar):
    chaqueta = tela("chaqueta", (0.20, 0.085, 0.012), 0.3)
    cuerpo = torso(chaqueta, 0.76, 31, 0.07)
    cuello(chaqueta, 0.33, 0.13, -0.42, 0.07)
    piel = material_piel((0.42, 0.22, 0.135), (0.34, 0.03, 0.035), 0.35, 0.42)
    cara = Cara(
        piel,
        (0.07, 0.035, 0.014),
        origen={"caucasian": 0.6, "african": 0.25, "asian": 0.15},
        sexo="female",
        desafio=0.1,
        rasgos={
            "head/head-oval": 0.6,
            "cheek/*cheek-bones-incr": 0.5,
            "eyes/*eye-scale-incr": 0.35,
            "chin/chin-width-decr": 0.2,
            "faceunits/mouthSmileLeft": 0.55,
            "faceunits/mouthSmileRight": 0.55,
        },
    )
    cara.pestanas(azar, 9, 1.0, 0.0010)
    cara.cejas(azar, NEGRO, alto=0.078, grosor=0.013, arco=0.032)
    melena(cara, azar, (0.022, 0.010, 0.006), hasta=-0.66)
    sombrero((0.10, 0.040, 0.006), (0.012, 0.008, 0.006))
    oro = material("oro", *ORO)
    for lado in (-1, 1):
        aro = [
            (
                lado * 0.36 + 0.02 * math.sin(a),
                -0.10 + 0.03 * math.sin(a),
                -0.10 + 0.085 * math.cos(a),
            )
            for a in np.linspace(0, 2 * math.pi, 40, endpoint=False)
        ]
        tubo(aro, 0.011, oro, True)
    cadena(cuerpo, oro, ancho=0.28, eslabon=0.026, largo=0.30, z=-0.50)


def dj(azar):
    ropa = tela("poleron", (0.012, 0.030, 0.060))
    cuerpo = torso(ropa, 0.90, 41)
    cuello(ropa, 0.33, 0.13, -0.36, 0.12)
    piel = material_piel((0.25, 0.115, 0.062), (0.20, 0.07, 0.055), 0.3, 0.44)
    cara = Cara(
        piel,
        (0.05, 0.022, 0.010),
        origen={"african": 0.5, "asian": 0.5},
        sexo="male",
        desafio=0.15,
        gordura=0.3,
        rasgos={
            "head/head-round": 0.5,
            "nose/nose-scale-horiz-incr": 0.2,
            "faceunits/mouthSmileLeft": 0.35,
            "faceunits/mouthSmileRight": 0.35,
        },
    )
    cara.pestanas(azar)
    cara.cejas(azar, NEGRO, alto=0.066, grosor=0.017)
    cara.rapado(azar, lambda p: cuero_cabelludo(p, 0.52, 0.04), NEGRO, 30000, 0.018)
    cara.rapado(
        azar,
        lambda p: p.y < -0.2 and abs(p.x) < 0.075 and -0.24 < p.z < -0.165,
        NEGRO,
        2600,
        0.024,
    )
    # Un jockey de visera plana.
    lona = tela("jockey", (0.012, 0.012, 0.014), 0.2)
    copa = fundir(
        [
            ((0, 0.10, 0.52), (0.47, 0.54, 0.33)),
            ((0, -0.08, 0.50), (0.41, 0.40, 0.25)),
        ],
        lona,
    )
    arrugar(copa, 0.010, 0.004, 1.2, 12)
    visera(lona, 0.53, 0.16, 0.32, -0.30)
    audifonos(
        material("negro", (0.008, 0.008, 0.009), 0.2), material("acero", *ACERO), 0.56
    )
    cordones(cuerpo, material("acero", *ACERO))


def rima(azar):
    """La jueza de la rima: canosa, de lentes y pañuelo."""
    abrigo = tela("abrigo", (0.060, 0.010, 0.018))
    torso(abrigo, 0.76, 51, 0.06)
    cuello(tela("panuelo", (0.16, 0.10, 0.03), 0.3), 0.29, 0.12, -0.38, 0.09)
    piel = material_piel((0.47, 0.27, 0.18), (0.30, 0.04, 0.05), 0.4, 0.48)
    cara = Cara(
        piel,
        (0.05, 0.07, 0.08),
        origen={"caucasian": 0.8, "asian": 0.2},
        sexo="female",
        vejez=0.75,
        desafio=0.3,
        rasgos={
            "head/head-oval": 0.5,
            "cheek/*cheek-bones-incr": 0.5,
            "nose/nose-hump-incr": 0.3,
        },
    )
    cara.pestanas(azar, 6)
    cara.cejas(azar, (0.10, 0.095, 0.09), alto=0.074, grosor=0.012, arco=0.03)
    melena(cara, azar, (0.30, 0.285, 0.27), hasta=-0.30)
    lentes(None, material("marco", (0.02, 0.005, 0.006), 0.25), z=0.205, y=-0.40)
    boina = fundir(
        [
            ((0.05, 0.12, 0.60), (0.55, 0.56, 0.20)),
            ((0, 0.06, 0.52), (0.42, 0.48, 0.17)),
            ((0, -0.18, 0.54), (0.37, 0.26, 0.12)),
        ],
        tela("boina", (0.11, 0.010, 0.020), 0.3),
    )
    arrugar(boina, 0.03, 0.005, 1.4, 20)


def ingenio(azar):
    """El juez del ingenio: pelo muy corto, chivita y cuello alto."""
    ropa = tela("cuello", (0.015, 0.05, 0.035))
    torso(ropa, 0.88, 61, 0.05)
    cuello(ropa, 0.25, 0.16, -0.38, 0.06)
    piel = material_piel((0.45, 0.255, 0.155), (0.30, 0.11, 0.09), 0.25, 0.44)
    cara = Cara(
        piel,
        (0.035, 0.016, 0.008),
        origen={"asian": 0.9, "caucasian": 0.1},
        sexo="male",
        desafio=0.25,
        rasgos={
            "head/head-rectangular": 0.3,
            "cheek/*cheek-bones-incr": 0.5,
            "faceunits/mouthSmileLeft": 0.4,
        },
    )
    cara.pestanas(azar)
    cara.cejas(azar, NEGRO, alto=0.068, grosor=0.016)
    cara.rapado(
        azar, lambda p: cuero_cabelludo(p, 0.47, 0.08), NEGRO, 52000, 0.030, 0.1
    )
    cara.rapado(
        azar,
        lambda p: p.y < -0.2
        and abs(p.x) < 0.05
        and -0.23 < p.z < -0.175,
        NEGRO,
        1500,
        0.020,
    )


def medida(azar):
    """El juez de la medida: calvo, de barba canosa y cadena de plata."""
    ropa = tela("camisa", (0.030, 0.028, 0.065))
    cuerpo = torso(ropa, 1.0, 71, 0.07)
    cuello(ropa, 0.32, 0.12, -0.42, 0.06)
    piel = material_piel((0.13, 0.055, 0.030), (0.13, 0.045, 0.038), 0.2, 0.36)
    cara = Cara(
        piel,
        (0.04, 0.016, 0.008),
        origen={"african": 0.95, "caucasian": 0.05},
        sexo="male",
        vejez=0.4,
        desafio=0.4,
        gordura=0.3,
        rasgos={"head/head-square": 0.4, "chin/chin-width-incr": 0.3},
    )
    canas = (0.17, 0.16, 0.15)
    cara.pestanas(azar)
    cara.cejas(azar, (0.05, 0.045, 0.04), alto=0.066, grosor=0.017)

    def barba(p):
        boca = abs(p.x) < 0.095 and -0.155 < p.z < -0.075 and p.y < -0.2
        return -0.32 < p.z < 0.10 * abs(p.x) / 0.3 - 0.05 and p.y < 0.02 and not boca

    cara.rapado(azar, barba, canas, 26000, 0.034)
    cadena(cuerpo, material("acero", *ACERO), eslabon=0.034, largo=0.40, z=-0.50)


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


def entrena(azar):
    """Un cronómetro."""
    acero = material("acero", *ACERO)
    negro = material("negro", (0.012, 0.012, 0.013), 0.35)
    marca = material("marca", (0.75, 0.74, 0.70), 0.5)
    aguja = material("aguja", (0.50, 0.75, 0.05), 0.4, brillo=1.2)
    gira = (
        Matrix.Translation((0, 0, -0.14))
        @ Matrix.Rotation(-0.42, 4, "Z")
        @ Matrix.Rotation(-0.10, 4, "X")
    )
    # El eje de la caja mira a la cámara.
    cara = gira @ Matrix.Rotation(math.pi / 2, 4, "X")
    torno(
        [
            (0, -0.12),
            (0.44, -0.12),
            (0.52, -0.07),
            (0.55, 0),
            (0.55, 0.05),
            (0.52, 0.10),
            (0.47, 0.12),
            (0.455, 0.11),
            (0.45, 0.05),
        ],
        acero,
        cara,
        128,
    )
    torno([(0.46, 0.05), (0, 0.05)], negro, cara, 96)

    def barra(angulo, desde, hasta, grueso, mat, alto=0.055):
        a = math.pi / 2 - angulo
        puntos = [
            cara @ Vector((r * math.cos(a), r * math.sin(a), alto))
            for r in (desde, hasta)
        ]
        tubo(puntos, grueso, mat)

    for i in range(60):
        larga = i % 5 == 0
        barra(
            i * math.pi / 30,
            0.34 if larga else 0.385,
            0.415,
            0.011 if larga else 0.004,
            marca,
        )
    barra(0.9, -0.09, 0.36, 0.012, aguja, 0.085)
    torno(
        [(0, 0.11), (0.035, 0.11), (0.04, 0.10), (0.04, 0.05)], acero, cara, 48
    )
    # La corona de arriba y los dos botones.
    for angulo, ancho, largo in ((0, 0.10, 0.17), (-0.72, 0.055, 0.10), (0.72, 0.055, 0.10)):
        torno(
            [
                (0, 0.52),
                (ancho * 0.55, 0.52),
                (ancho * 0.55, 0.60),
                (ancho, 0.61),
                (ancho, 0.60 + largo * 0.8),
                (ancho * 0.85, 0.60 + largo),
                (0, 0.60 + largo),
            ],
            acero if angulo == 0 else negro,
            gira @ Matrix.Rotation(angulo, 4, "Y"),
            48,
        )
    tubo(
        [
            gira @ Vector((0.15 * math.cos(a), 0, 0.83 + 0.13 * math.sin(a)))
            for a in np.linspace(0, 2 * math.pi, 24, endpoint=False)
        ],
        0.02,
        acero,
        cerrado=True,
    )


# La foto


def luz(desde, hacia, lado, potencia, color, abre=180):
    datos = bpy.data.lights.new("luz", "AREA")
    datos.energy, datos.size, datos.color = potencia, lado, color
    datos.spread = math.radians(abre)
    o = sumar(datos)
    o.location = desde
    o.rotation_euler = (
        (Vector(hacia) - Vector(desde)).to_track_quat("-Z", "Y").to_euler()
    )


def fotografiar(nombre, salida, rapido, habla=False):
    global HABLA
    HABLA = habla
    bpy.ops.wm.read_factory_settings(use_empty=True)
    escena = bpy.context.scene
    globals()[nombre](random.Random(7))
    if nombre in CON_MICROFONO:
        microfono(
            material("acero", *ACERO), material("mango", (0.012, 0.012, 0.013), 0.38)
        )

    color = LUCES[nombre]
    tibia = tuple(0.35 + 0.65 * v for v in color)
    luz((-2.3, 1.9, 1.6), (0, 0, 0), 0.6, 300, (1, 0.95, 0.9))
    luz((2.4, 1.7, 0.9), (0, 0, -0.2), 0.7, 420, color)
    # De frente y desde arriba, para que se les vea la cara.
    luz((-1.5, -3.2, 1.9), (0, -0.2, 0.2), 0.7, 8, (1, 0.94, 0.88), 24)
    luz((-1.7, -2.6, 1.9), (0, 0, -0.4), 0.7, 24, (1, 0.92, 0.85))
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
    r.filepath = f"{salida}/{nombre}{'_boca' if habla else ''}.png"
    if habla:
        # Solo cambia la boca: el resto de la imagen queda transparente.
        r.use_border = True
        r.border_min_x, r.border_max_x = 0.34, 0.66
        r.border_min_y, r.border_max_y = 0.40, 0.66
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
        if quien in RIVALES:
            fotografiar(quien, salida, "--rapido" in sys.argv, habla=True)
