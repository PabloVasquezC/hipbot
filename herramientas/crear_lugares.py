"""Hace en 3D los lugares donde ocurren las batallas.

Son lugares inventados. Necesita lo mismo que crear_raperos.py, menos el modelo humano:

    pip install bpy numpy pillow
    python herramientas/crear_lugares.py SALIDA [lugar ...] [--rapido]

Deja un PNG por lugar en SALIDA y, si no es --rapido, su imagen en assets/escena.
El rival va adelante y en el centro: ahí el fondo queda despejado. El color de cada
rival lo pone la app, así que las luces de aquí son casi neutras.
"""

import math
import random
import sys
from pathlib import Path

import bpy
import bmesh  # bpy tiene que ir antes
from mathutils import Vector

ANCHO, ALTO = 1000, 860
TIBIA = (1, 0.62, 0.32)
FRIA = (0.55, 0.75, 1)


def material(color, aspereza=0.7, metal=0.0, brillo=0.0, grano=0.0, escala=6):
    m = bpy.data.materials.new("m")
    m.use_nodes = True
    nodos, enlaces = m.node_tree.nodes, m.node_tree.links
    b = next(n for n in nodos if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = aspereza
    b.inputs["Metallic"].default_value = metal
    if brillo:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = brillo
    if grano:
        ruido = nodos.new("ShaderNodeTexNoise")
        ruido.inputs["Scale"].default_value = escala
        ruido.inputs["Detail"].default_value = 8
        lugar = nodos.new("ShaderNodeTexCoord")
        enlaces.new(lugar.outputs["Object"], ruido.inputs["Vector"])
        rampa = nodos.new("ShaderNodeValToRGB")
        a, z = rampa.color_ramp.elements
        a.position, z.position = 0.35, 0.65
        a.color = (*(v * (1 - grano) for v in color), 1)
        z.color = (*color, 1)
        enlaces.new(ruido.outputs[0], rampa.inputs[0])
        enlaces.new(rampa.outputs[0], b.inputs["Base Color"])
        bulto = nodos.new("ShaderNodeBump")
        bulto.inputs["Strength"].default_value = 0.25
        enlaces.new(ruido.outputs[0], bulto.inputs["Height"])
        enlaces.new(bulto.outputs[0], b.inputs["Normal"])
    return m


def caja(desde, hasta, mat, borde=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.object
    o.location = [(a + b) / 2 for a, b in zip(desde, hasta)]
    o.scale = [abs(b - a) for a, b in zip(desde, hasta)]
    bpy.ops.object.transform_apply(location=False, scale=True)
    o.data.materials.append(mat)
    if borde:
        b = o.modifiers.new("borde", "BEVEL")
        b.width, b.segments = borde, 3
    return o


def barra(a, b, radio, mat):
    a, b = Vector(a), Vector(b)
    bpy.ops.mesh.primitive_cylinder_add(radius=radio, depth=(b - a).length, vertices=20)
    o = bpy.context.object
    o.location = (a + b) / 2
    o.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    o.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return o


def bola(centro, radio, mat):
    """Todas comparten la malla de su material: así caben miles."""
    nombre = f"bola-{mat.name}"
    me = bpy.data.meshes.get(nombre)
    if me is None:
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=1)
        me = bpy.data.meshes.new(nombre)
        bm.to_mesh(me)
        bm.free()
        for p in me.polygons:
            p.use_smooth = True
        me.materials.append(mat)
    # Con el nombre repetido, Blender busca uno libre y cada bola tarda más.
    o = bpy.data.objects.new(f"bola-{len(bpy.data.objects)}", me)
    bpy.context.scene.collection.objects.link(o)
    o.location, o.scale = centro, (radio,) * 3
    return o


def luz(desde, hacia, potencia, color, lado=0.5, tipo="AREA", abre=60):
    datos = bpy.data.lights.new("luz", tipo)
    datos.energy, datos.color = potencia, color
    if tipo == "AREA":
        datos.size = lado
    else:
        datos.shadow_soft_size = lado
    if tipo == "SPOT":
        datos.spot_size, datos.spot_blend = math.radians(abre), 0.6
    o = bpy.data.objects.new("luz", datos)
    bpy.context.scene.collection.objects.link(o)
    o.location = desde
    giro = Vector(hacia) - Vector(desde)
    o.rotation_euler = giro.to_track_quat("-Z", "Y").to_euler()


def edificio(azar, x, y, ancho, alto, encendidas, fondo=6.0):
    """Un bloque con ventanas; [encendidas] es la parte que tiene luz."""
    caja((x, y, -6), (x + ancho, y + fondo, alto), material((0.035, 0.036, 0.042), 0.9))
    tibias = [material(c, brillo=f) for c, f in ((TIBIA, 2.2), (TIBIA, 1.0), (FRIA, 1.2))]
    apagada = material((0.012, 0.013, 0.017), 0.2)
    paso = 0.62
    for i in range(int(ancho / paso)):
        for j in range(int((alto + 5) / 0.8)):
            u, z = x + 0.14 + i * paso, alto - 0.75 - j * 0.8
            vidrio = azar.choice(tibias) if azar.random() < encendidas else apagada
            caja((u, y - 0.02, z), (u + 0.34, y + 0.02, z + 0.46), vidrio)


def persona(x, y, z, mat, mano=0):
    """Una silueta con la cabeza a la altura [z]. [mano] es el lado que levanta."""
    bola((x, y, z), 0.115, mat).scale = (0.10, 0.11, 0.135)
    barra((x, y, z - 0.05), (x, y, z - 0.22), 0.055, mat)
    # Hombros redondos y el cuerpo hasta el suelo.
    barra((x - 0.15, y, z - 0.29), (x + 0.15, y, z - 0.29), 0.085, mat)
    for lado in (-1, 1):
        bola((x + lado * 0.155, y, z - 0.295), 0.09, mat)
        if lado != mano:
            barra((x + lado * 0.20, y, z - 0.30), (x + lado * 0.23, y, z - 0.85), 0.05, mat)
    barra((x, y, z - 0.25), (x, y, z - 1.5), 0.17, mat)
    if mano:
        codo = (x + mano * 0.31, y, z - 0.12)
        barra((x + mano * 0.19, y, z - 0.30), codo, 0.05, mat)
        barra(codo, (x + mano * 0.25, y, z + 0.24), 0.04, mat)
        bola((x + mano * 0.25, y, z + 0.28), 0.06, mat)


def publico(azar, y, z, cuantos, ancho=5.0, manos=0.25):
    """Gente a contraluz."""
    oscuro = material((0.014, 0.014, 0.017), 0.9)
    for i in range(cuantos):
        x = -ancho + 2 * ancho * (i + azar.uniform(0.1, 0.9)) / cuantos
        mano = azar.choice((-1, 1)) if azar.random() < manos else 0
        persona(x, y + azar.uniform(-0.3, 0.3), z + azar.uniform(-0.1, 0.1), oscuro, mano)


def haz(desde, hacia, abre, color, fuerza):
    """El rayo de un foco en el humo: un cono que apenas brilla."""
    m = bpy.data.materials.new("haz")
    m.use_nodes = True
    nodos, enlaces = m.node_tree.nodes, m.node_tree.links
    nodos.clear()
    brillo = nodos.new("ShaderNodeEmission")
    brillo.inputs[0].default_value = (*color, 1)
    # Se apaga hacia los bordes y a lo lejos.
    canto = nodos.new("ShaderNodeLayerWeight")
    canto.inputs[0].default_value = 0.5
    lugar = nodos.new("ShaderNodeTexCoord")
    partes = nodos.new("ShaderNodeSeparateXYZ")
    enlaces.new(lugar.outputs["Generated"], partes.inputs[0])
    de_frente = nodos.new("ShaderNodeMath")
    de_frente.operation, de_frente.inputs[0].default_value = "SUBTRACT", 1
    enlaces.new(canto.outputs["Facing"], de_frente.inputs[1])
    suave = nodos.new("ShaderNodeMath")
    suave.operation, suave.inputs[1].default_value = "POWER", 2.5
    enlaces.new(de_frente.outputs[0], suave.inputs[0])
    cerca = nodos.new("ShaderNodeMath")
    cerca.operation, cerca.inputs[1].default_value = "POWER", 2
    enlaces.new(partes.outputs[2], cerca.inputs[0])
    junto = nodos.new("ShaderNodeMath")
    junto.operation = "MULTIPLY"
    enlaces.new(suave.outputs[0], junto.inputs[0])
    enlaces.new(cerca.outputs[0], junto.inputs[1])
    total = nodos.new("ShaderNodeMath")
    total.operation, total.inputs[1].default_value = "MULTIPLY", fuerza
    enlaces.new(junto.outputs[0], total.inputs[0])
    enlaces.new(total.outputs[0], brillo.inputs[1])
    claro = nodos.new("ShaderNodeBsdfTransparent")
    suma = nodos.new("ShaderNodeAddShader")
    enlaces.new(brillo.outputs[0], suma.inputs[0])
    enlaces.new(claro.outputs[0], suma.inputs[1])
    salida = nodos.new("ShaderNodeOutputMaterial")
    enlaces.new(suma.outputs[0], salida.inputs[0])
    a, b = Vector(desde), Vector(hacia)
    bpy.ops.mesh.primitive_cone_add(
        radius1=abre, radius2=0.05, depth=(b - a).length, vertices=64, end_fill_type="NOTHING"
    )
    o = bpy.context.object
    o.location = (a + b) / 2
    o.rotation_euler = (a - b).to_track_quat("Z", "Y").to_euler()
    o.data.materials.append(m)
    o.visible_shadow = o.visible_diffuse = o.visible_glossy = False
    bpy.ops.object.shade_smooth()


# Los lugares


def plaza(azar):
    """Una plaza de noche: faroles, árboles y la ronda de gente."""
    caja((-20, -6, -1.9), (20, 40, -1.7), material((0.10, 0.095, 0.09), 0.45, grano=0.5))
    negro = material((0.02, 0.022, 0.024), 0.4, 0.6)
    foco = material(TIBIA, brillo=22)
    for x, y in ((-1.95, 4.2), (2.15, 5.0), (-4.2, 10), (4.4, 11)):
        barra((x, y, -1.8), (x, y, 1.75), 0.055, negro)
        barra((x, y, 1.72), (x, y, 1.80), 0.16, negro)
        bola((x, y, 1.97), 0.17, foco)
        luz((x, y - 0.3, 1.9), (x, y, -2), 280, TIBIA, 0.2, "POINT")
    for x, ancho, alto in ((-13, 5, 5), (-7.5, 4, 3.6), (-3, 5, 4.6), (2.5, 4, 3.8), (7, 6, 5.5)):
        edificio(azar, x, 20, ancho, alto, 0.3)
    publico(azar, 3.0, -0.30, 11, 3.2, 0.3)
    publico(azar, 4.0, -0.18, 12, 4.0, 0.2)
    tronco = material((0.05, 0.032, 0.02), 0.9, grano=0.5)
    hojas = material((0.035, 0.07, 0.022), 0.8, grano=0.6, escala=9)
    arboles = ((-3.5, 6.5, 1.5), (3.7, 7.5, 1.7), (-0.9, 14, 2.0), (6.5, 13, 2.2), (-7, 13, 2.2))
    for x, y, _ in arboles:
        barra((x, y, -1.8), (x, y, 1.6), 0.13, tronco)
    # Las hojas van al final: con miles de objetos, cada pieza nueva tarda más.
    for x, y, r in arboles:
        for _ in range(1500):
            a, b = azar.uniform(0, 6.28), azar.uniform(-1, 1)
            k = r * azar.uniform(0.3, 1.0) * (1 - 0.35 * b * b)
            bulto = 1 + 0.25 * math.sin(3 * a + x) * math.cos(4 * b)
            o = bola(
                (
                    x + k * bulto * math.cos(a),
                    y + k * bulto * math.sin(a) * 0.8,
                    2.5 + r * b * 0.62 * bulto,
                ),
                1,
                hojas,
            )
            t = azar.uniform(0.06, 0.12)
            o.scale = (t, t * 0.7, t * 0.25)
            o.rotation_euler = [azar.uniform(-1.2, 1.2) for _ in range(3)]


def azotea(azar):
    """Una azotea con la ciudad encendida atrás."""
    caja((-20, -6, -1.9), (20, 6.2, -1.7), material((0.075, 0.072, 0.075), 0.4, grano=0.5))
    muro = material((0.13, 0.10, 0.085), 0.9, grano=0.4)
    caja((-20, 6, -1.8), (20, 6.3, -0.72), muro, 0.02)
    for x in (-7.5, -4, 3.9, 8):
        edificio(azar, x, 13 + azar.uniform(0, 2), 3.1, azar.uniform(1.6, 2.9), 0.42)
    for i in range(13):
        x = -15 + i * 2.35
        edificio(azar, x, 24 + azar.uniform(0, 5), 2.1, azar.uniform(1.5, 5.2), 0.40)
    # El estanque de agua sobre sus patas.
    madera = material((0.15, 0.085, 0.05), 0.85, grano=0.5, escala=3)
    fierro = material((0.03, 0.03, 0.033), 0.5, 0.6)
    x, y = 2.75, 7.6
    barra((x, y, 0.95), (x, y, 2.25), 0.72, madera)
    bpy.ops.mesh.primitive_cone_add(radius1=0.82, depth=0.5, location=(x, y, 2.5))
    bpy.context.object.data.materials.append(fierro)
    for z in (1.15, 1.6, 2.05):
        barra((x, y, z), (x, y, z + 0.04), 0.735, fierro)
    for a in (-1, 1):
        for b in (-1, 1):
            barra((x + a * 0.5, y + b * 0.5, -1.8), (x + a * 0.5, y + b * 0.5, 0.95), 0.045, fierro)
        barra((x - 0.5, y - 0.5, 0.1 * a), (x + 0.5, y - 0.5, 0.45 - 0.1 * a), 0.025, fierro)
    luz((1.2, 5.4, 0.4), (x, y, 1.7), 90, TIBIA, 0.3)
    # Una guirnalda de ampolletas.
    ampolleta = material(TIBIA, brillo=26)
    cable = material((0.01, 0.01, 0.01), 0.8)
    for (x0, z0), (x1, z1), y in (((-3.4, 1.95), (1.9, 2.1), 3.8), ((-3.2, 1.45), (3.2, 1.5), 5.6)):
        antes = None
        for k in range(15):
            t = k / 14
            p = (x0 + (x1 - x0) * t, y, z0 + (z1 - z0) * t - 1.3 * t * (1 - t))
            if antes:
                barra(antes, p, 0.008, cable)
            bola((p[0], p[1], p[2] - 0.05), 0.040, ampolleta)
            antes = p
        luz(((x0 + x1) / 2, y, 1.6), (0, y, -2), 60, TIBIA, 1.5, "POINT")
    publico(azar, 4.9, -0.45, 9, 3.4, 0.2)


def anden(azar):
    """El andén de un metro, con el tren detenido."""
    azulejo = material((0.34, 0.35, 0.33), 0.22)
    junta = material((0.05, 0.05, 0.05), 0.9)
    piso = material((0.13, 0.13, 0.135), 0.25, grano=0.4)
    caja((-3.4, -6, -1.9), (1.5, 30, -1.7), piso)
    caja((1.42, -6, -1.7), (1.5, 30, -1.685), material((0.75, 0.5, 0.05), 0.6))
    caja((-3.6, -6, -2), (-3.45, 30, 3), junta)
    for j in range(62):
        for i in range(13):
            y, z = j * 0.46 + 0.5 - (i % 2) * 0.23, -1.68 + i * 0.25
            caja((-3.46, y, z), (-3.42, y + 0.44, z + 0.235), azulejo)
    caja((-3.6, -6, 2.35), (4.5, 30, 2.6), material((0.10, 0.10, 0.105), 0.9))
    caja((-3.6, 29, -2), (4.5, 30, 3), junta)
    # El tren.
    lata = material((0.42, 0.43, 0.45), 0.28, 0.85)
    franja = material((0.08, 0.085, 0.09), 0.3, 0.4)
    dentro = material((1, 0.90, 0.74), brillo=3.2)
    caja((1.75, 0.5, -1.55), (4, 30, 1.75), lata, 0.12)
    caja((1.73, 0.5, -0.75), (1.76, 30, -0.55), franja)
    for j in range(13):
        y = 1.2 + j * 2.2
        caja((1.735, y, -0.30), (1.755, y + 1.05, 0.85), dentro, 0.004)
        caja((1.725, y + 0.50, -0.30), (1.74, y + 0.54, 0.85), lata)
        caja((1.735, y + 1.30, -1.40), (1.752, y + 1.95, 1.05), franja)
        caja((1.72, y + 1.40, -0.30), (1.745, y + 1.58, 0.80), dentro)
        caja((1.72, y + 1.67, -0.30), (1.745, y + 1.85, 0.80), dentro)
    columna = material((0.19, 0.19, 0.20), 0.5, grano=0.3)
    for y in (4.5, 9.5, 14.5, 19.5):
        caja((-2.5, y, -1.8), (-2.1, y + 0.4, 2.4), columna, 0.04)
    tubo = material((0.95, 0.97, 1), brillo=14)
    for j in range(8):
        y = 2 + j * 3.2
        caja((-1.15, y, 2.28), (-0.95, y + 1.9, 2.33), tubo)
        luz((-1.05, y + 0.9, 2.2), (-1.05, y + 0.9, -2), 42, (0.93, 0.97, 1), 0.9)
    for x, y in ((-2.75, 6.6), (-1.75, 8.6), (0.9, 7.4), (0.2, 11)):
        persona(x, y, -0.25, material((0.02, 0.02, 0.024), 0.9))


def arena(azar):
    """Un recinto lleno, con focos en la estructura del techo."""
    caja((-20, -6, -1.9), (20, 40, -1.7), material((0.05, 0.05, 0.055), 0.25))
    fierro = material((0.16, 0.16, 0.17), 0.4, 0.8)
    for y, z in ((6, 2.05), (10, 2.9)):
        for dy, dz in ((0, 0), (0.35, 0), (0, 0.35), (0.35, 0.35)):
            barra((-9, y + dy, z + dz), (9, y + dy, z + dz), 0.03, fierro)
        for k in range(44):
            x = -9 + k * 0.42
            sube = k % 2
            barra((x, y, z + 0.35 * sube), (x + 0.42, y, z + 0.35 * (1 - sube)), 0.016, fierro)
        foco = material((1, 0.95, 0.88), brillo=40)
        for k in range(9):
            x = -5.2 + k * 1.3
            barra((x, y - 0.02, z - 0.06), (x, y + 0.12, z - 0.34), 0.11, fierro)
            bola((x, y - 0.03, z - 0.30), 0.075, foco)
            fin = (x * 1.25 + (k % 2 - 0.5) * 1.6, y + 5, -1.7)
            luz((x, y - 0.1, z - 0.4), fin, 900, (1, 0.94, 0.86), 0.1, "SPOT", 30)
            haz((x, y, z - 0.3), fin, 0.75, (1, 0.94, 0.86), 0.34)
    # Las graderías suben llenas de gente, con algunos teléfonos encendidos.
    grada = material((0.055, 0.055, 0.062), 0.8)
    gente = [material((v, v * 0.9, v * 0.85), 0.9) for v in (0.06, 0.12, 0.22, 0.35)]
    celular = material((0.85, 0.93, 1), brillo=18)
    for fila in range(13):
        y, z = 13 + fila * 0.9, -1.35 + fila * 0.42
        caja((-14, y, z - 1), (14, y + 0.9, z - 0.3), grada)
        for k in range(58):
            x = -13 + k * 0.45 + azar.uniform(-0.1, 0.1)
            m = azar.choice(gente)
            bola((x, y + 0.3, z), 1, m).scale = (0.17, 0.12, 0.28)
            bola((x, y + 0.3, z + 0.38), 1, m).scale = (0.085, 0.09, 0.115)
            if azar.random() < 0.06:
                bola((x + 0.1, y + 0.1, z + 0.52), 0.032, celular)
    publico(azar, 4.4, -0.55, 14, 4.2, 0.45)
    publico(azar, 6.5, -0.45, 18, 5.5, 0.4)


LUGARES = {"plaza": plaza, "azotea": azotea, "anden": anden, "arena": arena}


def fotografiar(nombre, salida, rapido):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    escena = bpy.context.scene
    LUGARES[nombre](random.Random(7))
    mundo = bpy.data.worlds.new("noche")
    mundo.use_nodes = True
    fondo = mundo.node_tree.nodes["Background"]
    # Adentro no hay cielo.
    noche = (0.014, 0.018, 0.032) if nombre in ("plaza", "azotea") else (0.008,) * 3
    fondo.inputs[0].default_value = (*noche, 1)
    escena.world = mundo

    camara = bpy.data.cameras.new("camara")
    camara.lens = 30
    camara.dof.use_dof = True
    camara.dof.focus_distance, camara.dof.aperture_fstop = 9, 1.6
    o = bpy.data.objects.new("camara", camara)
    escena.collection.objects.link(o)
    o.location = (0, -2.6, -0.1)
    o.rotation_euler = (Vector((0, 10, 0.55)) - o.location).to_track_quat("-Z", "Y").to_euler()
    escena.camera = o

    r = escena.render
    r.engine = "CYCLES"
    r.resolution_x, r.resolution_y = ANCHO, ALTO
    r.resolution_percentage = 50 if rapido else 100
    r.filepath = f"{salida}/{nombre}.png"
    escena.cycles.device = "CPU"
    escena.cycles.samples = 24 if rapido else 40
    escena.cycles.use_denoising = True
    escena.cycles.max_bounces = 4
    escena.view_settings.view_transform = "AgX"
    bpy.ops.render.render(write_still=True)
    if not rapido:
        from PIL import Image

        destino = Path(__file__).parent.parent / "assets/escena" / f"lugar_{nombre}.webp"
        Image.open(r.filepath).convert("RGB").save(destino, quality=74, method=6)


if __name__ == "__main__":
    salida, *cuales = [a for a in sys.argv[1:] if a != "--rapido"]
    for cual in cuales or LUGARES:
        fotografiar(cual, salida, "--rapido" in sys.argv)
