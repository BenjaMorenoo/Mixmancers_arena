"""Imágenes de revisión. Usa escenas aparte, sin tocar las piezas originales."""
import bpy, math, os
from mathutils import Vector as V

ROOT = r"C:\Users\benja\Mixmancers_arena\models"


def lin(c):
    return tuple(((x / 255 + .055) / 1.055) ** 2.4 for x in c)


def simple(name, c):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*lin(c), 1)
    b.inputs["Roughness"].default_value = .9
    return m


def new_scene(name, bg=(60, 48, 92), floor=(74, 62, 106), strength=.9):
    old = bpy.data.scenes.get(name)
    if old:
        for o in list(old.objects):
            bpy.data.objects.remove(o)
        bpy.data.scenes.remove(old)
    sc = bpy.data.scenes.new(name)
    sc.render.engine = bpy.data.scenes[0].render.engine
    w = bpy.data.worlds.get(name) or bpy.data.worlds.new(name)
    w.use_nodes = True
    b = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    b.inputs[0].default_value = (*lin(bg), 1)
    b.inputs[1].default_value = strength
    sc.world = w
    sc.view_settings.view_transform = "Standard"
    for nm, rot, e, c in (("Sol", (50, 0, 145), 3.2, (255, 236, 214)), ("Relleno", (60, 0, -120), 1.1, (150, 170, 255))):
        l = bpy.data.lights.new(name + nm, "SUN")
        l.energy, l.color, l.angle = e, lin(c), .08
        o = bpy.data.objects.new(name + nm, l)
        o.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(o)
    if floor:
        me = bpy.data.meshes.new(name + "Suelo")
        s = 400
        me.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
        me.materials.append(simple("VistaSuelo", floor))
        sc.collection.objects.link(bpy.data.objects.new(name + "Suelo", me))
    return sc


def put(sc, name, loc=(0, 0, 0), rz=0, rot=None, scale=1):
    o = bpy.data.objects.new("v_" + name, bpy.data.objects[name].data)
    o.location = loc
    o.rotation_euler = rot or (0, 0, math.radians(rz))
    o.scale = (scale,) * 3
    sc.collection.objects.link(o)
    return o


def dummy(sc, loc=(0, 0, 0), rz=0, arm=False):
    """Maniquí de bloques con la altura de un avatar R15 (unos 5 studs)."""
    parts = [((-.5, 0, 1), (.95, .95, 2)), ((.5, 0, 1), (.95, .95, 2)), ((0, 0, 3), (2, 1, 2)), ((-1.5, 0, 3), (.95, .95, 2))]
    parts.append(((1.5, .5, 3.5), (.95, 2, .95)) if arm else ((1.5, 0, 3), (.95, .95, 2)))
    vs, fs = [], []
    for c, s in parts:
        n = len(vs)
        vs += [(c[0] + s[0] / 2 * (1 if i & 1 else -1), c[1] + s[1] / 2 * (1 if i & 2 else -1), c[2] + s[2] / 2 * (1 if i & 4 else -1)) for i in range(8)]
        fs += [[n + k for k in f] for f in ((0, 4, 6, 2), (1, 3, 7, 5), (0, 1, 5, 4), (2, 6, 7, 3), (0, 2, 3, 1), (4, 5, 7, 6))]
    n = len(vs)                          # cabeza redonda
    for z, r in ((4.0, .5), (4.15, .6), (5.05, .6), (5.2, .5)):
        vs += [(r * math.cos(k * math.pi / 6), r * math.sin(k * math.pi / 6), z) for k in range(12)]
    fs += [[n + j * 12 + k, n + j * 12 + (k + 1) % 12, n + j * 12 + 12 + (k + 1) % 12, n + j * 12 + 12 + k] for j in range(3) for k in range(12)]
    fs.append([n + 36 + k for k in range(12)])
    me = bpy.data.meshes.new("Maniqui")
    me.from_pydata(vs, [], fs)
    me.materials.append(simple("VistaManiqui", (196, 190, 206)))
    o = bpy.data.objects.new("Maniqui", me)
    o.location, o.rotation_euler = loc, (0, 0, math.radians(rz))
    sc.collection.objects.link(o)
    return o


def shoot(sc, file, eye, target, lens=50, size=(1600, 900)):
    c = bpy.data.cameras.new(sc.name + "Cam")
    c.lens, c.clip_end = lens, 1000
    o = bpy.data.objects.new(sc.name + "Cam", c)
    o.location = eye
    o.rotation_euler = (V(target) - V(eye)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(o)
    sc.camera = o
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = os.path.join(ROOT, "imagenes", file)
    bpy.ops.render.render(write_still=True, scene=sc.name)


# El frente de las piezas es +Y, así que las cámaras miran desde +Y.
def vista_personales():
    sc = new_scene("Vista personales")
    put(sc, "varita_basica", (4.9, 0, .8), rot=(0, math.radians(-18), 0), scale=1.6)
    put(sc, "sombrero_mago", (1.6, 0, .35), 25)
    put(sc, "sombrero_mago", (-2.4, 0, .35), 235)
    put(sc, "capa_corta", (-6.0, 0, 2.3), 200)
    put(sc, "capa_corta", (-9.3, 0, 2.3), 25)
    shoot(sc, "1_varita_sombrero_capa.png", (-2.3, 21, 6), (-2.3, 0, 1.5), 45, (1800, 760))


def vista_hechizos():
    sc = new_scene("Vista hechizos")
    for x, rz, s in ((0, 0, 1), (-8.5, 180, -1), (6.5, -50, 0)):
        root = bpy.data.objects.new("Raiz", None)
        root.location, root.rotation_euler = (x, 0, 0), (0, 0, math.radians(rz))
        sc.collection.objects.link(root)
        obs = [dummy(sc, (0, 0, 0), 0, True), put(sc, "sombrero_mago", (0, 0, 4.75)), put(sc, "capa_corta", (0, -.5, 4.0)),
               put(sc, "varita_basica", (1.5, 1.5, 3.55), rot=(math.radians(-65), 0, 0))]
        if s == 1:
            obs.append(put(sc, "escudo_arcano", (0, .6, 4.0)))
        for o in obs:
            o.parent = root
    put(sc, "lanza_hielo", (12.5, 1, 3.2), 50)
    shoot(sc, "2_puestos_lanza_escudo.png", (4, 31, 7), (1.2, 0, 3.6), 45, (1800, 760))


def vista_modulos():
    sc = new_scene("Vista modulos")
    x = 29
    for n, w in (("muro_8", 8), ("muro_16", 16), ("escalera_8", 8), ("escalera_16", 16)):
        put(sc, n, (x - w / 2, 0, 0))
        x -= w + 3
    put(sc, "piso_8", (22, 15, 0))
    put(sc, "piso_16", (5, 17, 0))
    dummy(sc, (-12, 14, 0), 20)
    shoot(sc, "3_muros_pisos_escaleras.png", (6, 84, 34), (0, 5, 3), 45)


def vista_columnas():
    sc = new_scene("Vista columnas")
    x = 25
    for n, w in (("columna_entera", 5), ("columna_rota", 5), ("arco_entero", 16), ("arco_roto", 16)):
        put(sc, n, (x - w / 2, 0, 0), 12 if "arco" in n else 0)
        x -= w + 2.5
    dummy(sc, (-1, 6, 0), 20)
    shoot(sc, "4_columnas_arcos.png", (4, 72, 20), (0, 0, 7), 45)


def vista_biblioteca():
    sc = new_scene("Vista biblioteca")
    x = 25
    for n, w, y, r in (("estante_entero", 8, 0, 0), ("estante_roto", 8, 0, 0), ("libros_pila", 4.5, 0, 0), ("libro_atril", 4, 0, 0), ("telescopio_entero", 7, 0, 60), ("telescopio_caido", 11, 2, 0)):
        put(sc, n, (x - w / 2, y, 0), r)
        x -= w + 1.6
    dummy(sc, (-6, 7, 0), 20)
    shoot(sc, "5_biblioteca.png", (0, 72, 22), (0, 0, 3.6), 45, (1800, 760))


def vista_cristales():
    sc = new_scene("Vista cristales")
    put(sc, "cristal_chico", (9, 0, 0))
    put(sc, "cristal_mediano", (4, 0, 0))
    put(sc, "cristal_grande", (-3.5, 0, 0))
    dummy(sc, (-10, 0, 0), 20)
    shoot(sc, "6_cristales.png", (0, 30, 9), (0, 0, 3.4), 45)


TODAS = [vista_personales, vista_hechizos, vista_modulos, vista_columnas, vista_biblioteca, vista_cristales]


def vista_detalle():
    """Solo para revisar: partes traseras y cercanas."""
    sc = new_scene("Vista detalle")
    put(sc, "capa_corta", (0, 0, 2.2), 20, scale=1.3)
    put(sc, "capa_corta", (-4, 0, 2.2), 200, scale=1.3)
    put(sc, "estante_entero", (9, -4, 0), 150)
    put(sc, "estante_roto", (19, -4, 0), 210)
    put(sc, "telescopio_caido", (-13, -2, 0), 160)
    put(sc, "libros_pila", (-6.5, -10, 0), 100)
    put(sc, "columna_rota", (3, -14, 0), 180)
    shoot(sc, "_detalle.png", (2, 34, 16), (1.5, 0, 3), 32, (1800, 900))
