"""Imágenes de revisión de los hechizos de la etapa 5."""
exec(compile(open(r"C:\Users\benja\Mixmancers_arena\models\crear_vistas.py", encoding="utf-8").read(), "crear_vistas.py", "exec"), globals())


def vista_proyectiles():
    sc = new_scene("Vista proyectiles")
    put(sc, "rayo", (7.5, 0, 3), 60)
    put(sc, "rayo", (3.4, 0, 3), 160)
    put(sc, "rafaga", (-.8, 0, 3), 60)
    put(sc, "rafaga", (-4.8, 0, 3), 10)
    dummy(sc, (-9, 0, 0), 20)
    shoot(sc, "11_rayo_rafaga.png", (-.6, 30, 8), (-.6, 0, 2.7), 45, (1800, 760))


def vista_marcas():
    sc = new_scene("Vista marcas")
    put(sc, "rastro_rayo", (7, 5, 0), 0)
    put(sc, "rastro_rafaga", (-7, 5, 0), 0)
    put(sc, "rastro_hielo", (7, -9, 0), 0)
    put(sc, "rastro_fuego_suelo", (-7, -9, 0), 0)
    put(sc, "rastro_fuego_llamas", (-7, -9, 0), 0)
    dummy(sc, (0, -2, 0), 20)
    shoot(sc, "12_rastros.png", (0, 33, 27), (0, -1.5, 0), 45, (1800, 1200))


def vista_muro():
    sc = new_scene("Vista muro")
    put(sc, "muro_piedra", (7, 0, 4), 12)
    put(sc, "muro_piedra_agrietado", (-7, 0, 4), -12)
    dummy(sc, (0, 5, 0), 20)
    shoot(sc, "13_muro_piedra.png", (0, 36, 11), (0, 0, 3.7), 45, (1800, 760))


def vista_salto():
    sc = new_scene("Vista salto")
    put(sc, "impulso_astral", (4, 0, 0), 0)
    put(sc, "impulso_astral", (-5, 0, 0), 30)
    dummy(sc, (-5, 0, 3.2), 20)
    shoot(sc, "14_salto_astral.png", (-.5, 27, 10), (-.5, 0, 4), 45, (1800, 900))


VISTAS_HECHIZOS = [vista_proyectiles, vista_marcas, vista_muro, vista_salto]


def limpiar():
    """Quita las escenas de revisión y lo que quedó sin uso, para no guardarlo en el .blend."""
    for sc in [s for s in bpy.data.scenes if s.name.startswith("Vista ")]:
        for o in list(sc.objects):
            bpy.data.objects.remove(o)
        w = sc.world
        bpy.data.scenes.remove(sc)
        if w and not w.users:
            bpy.data.worlds.remove(w)
    for group in (bpy.data.meshes, bpy.data.lights, bpy.data.cameras, bpy.data.materials):
        for d in [d for d in group if not d.users]:
            group.remove(d)
