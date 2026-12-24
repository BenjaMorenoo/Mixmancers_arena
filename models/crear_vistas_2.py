"""Imágenes de revisión de los cosméticos y las islas."""
exec(compile(open(r"C:\Users\benja\Mixmancers_arena\models\crear_vistas.py", encoding="utf-8").read(), "crear_vistas.py", "exec"), globals())


def vista_varitas():
    sc = new_scene("Vista varitas")
    for i, n in enumerate(("varita_basica", "varita_luna", "varita_brasa", "varita_raiz", "varita_astrolabio")):
        put(sc, n, (3.6 - i * 1.8, 0, .5), 15)
    shoot(sc, "7_varitas.png", (0, 11, 2.6), (0, 0, 1.35), 45, (1800, 900))


def vista_ropa():
    sc = new_scene("Vista ropa")
    x = 7.6
    for n, rz in (("sombrero_bosque", 25), ("sombrero_bosque", 215), ("sombrero_astral", 25), ("sombrero_astral", 250)):
        put(sc, n, (x, -4, .5), rz)
        x -= 5
    x = 7.6
    for n, rz in (("capa_bosque", 200), ("capa_bosque", 25), ("capa_astral", 200), ("capa_astral", 25)):
        put(sc, n, (x, 5, 2.2), rz)
        x -= 5
    shoot(sc, "8_sombreros_capas.png", (0, 27, 15), (0, .8, .9), 45, (1800, 1100))


def vista_puestos():
    sc = new_scene("Vista puestos")
    sets = [("sombrero_bosque", "capa_bosque", "varita_raiz"), ("sombrero_astral", "capa_astral", "varita_luna")]
    for i, (h, c, w) in enumerate(sets):
        for j, rz in enumerate((-35, 160)):
            root = bpy.data.objects.new("Raiz", None)
            root.location, root.rotation_euler = (9 - i * 12 - j * 6, 0, 0), (0, 0, math.radians(rz))
            sc.collection.objects.link(root)
            for o in (dummy(sc, (0, 0, 0), 0, True), put(sc, h, (0, 0, 4.75)), put(sc, c, (0, -.5, 4.0)), put(sc, w, (1.5, 1.5, 3.55), rot=(math.radians(-65), 0, 0))):
                o.parent = root
    shoot(sc, "9_conjuntos_puestos.png", (0, 31, 8), (0, 0, 3.4), 45, (1800, 800))


def vista_islas():
    sc = new_scene("Vista islas", bg=(74, 52, 120), floor=None, strength=1.0)
    put(sc, "isla_grande", (-28, 0, 0), 20)
    put(sc, "isla_mediana", (40, 10, 4), -10)
    put(sc, "isla_chica", (86, 20, -4), 0)
    dummy(sc, (-28, 28, -.5), 0)
    shoot(sc, "10_islas.png", (28, 225, 68), (26, 0, -6), 45, (1800, 900))


def vista_detalle_2():
    """Solo para revisar: partes traseras."""
    sc = new_scene("Vista detalle", bg=(74, 52, 120), floor=None, strength=1.0)
    put(sc, "isla_grande", (0, 0, 0), 190)
    put(sc, "isla_mediana", (75, 0, 0), 170)
    put(sc, "capa_bosque", (-38, 60, 30), 180, scale=7)
    put(sc, "capa_bosque", (-60, 60, 30), 0, scale=7)
    put(sc, "sombrero_bosque", (-50, 60, -14), 120, scale=6)
    shoot(sc, "_detalle.png", (15, 225, 60), (10, 0, 2), 45, (1800, 900))


NUEVAS_VISTAS = [vista_varitas, vista_ropa, vista_puestos, vista_islas]
