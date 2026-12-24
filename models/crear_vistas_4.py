"""Imágenes de revisión de los puntos de aparición, la pizarra, los muñecos y los adornos."""
exec(compile(open(r"C:\Users\benja\Mixmancers_arena\models\crear_vistas_3.py", encoding="utf-8").read(), "crear_vistas_3.py", "exec"), globals())


def vista_pedidos():
    sc = new_scene("Vista pedidos")
    put(sc, "pizarra", (0, -9, 4))
    me = bpy.data.meshes.new("Pizarron")
    me.from_pydata([(-12, -9, 5), (12, -9, 5), (12, -9, 13), (-12, -9, 13)], [], [(0, 3, 2, 1)])
    me.materials.append(simple("VistaPizarron", (30, 44, 52)))
    sc.collection.objects.link(bpy.data.objects.new("Pizarron", me))
    put(sc, "muneco_practica", (6, 2, 0), 10)
    put(sc, "muneco_practica", (-6, 2, 0), -25)
    put(sc, "circulo_aparicion", (0, 6, 0))
    put(sc, "circulo_aparicion", (8.5, 9, 0))
    dummy(sc, (0, 6, .3), 20)
    shoot(sc, "15_aparicion_pizarra_munecos.png", (4, 42, 15), (0, -2, 7.2), 42, (1800, 1100))


def vista_adornos():
    sc = new_scene("Vista adornos")
    x = 15
    for name, w in (("farol", 3), ("estandarte", 6), ("ventanal", 8.5), ("enredadera", 5), ("caldero", 4), ("mesa_alquimia", 7)):
        put(sc, name, (x - w / 2, 0, 0))
        x -= w
    put(sc, "alfombra", (7, 11, 0))
    put(sc, "hongos", (-3, 9, 0))
    put(sc, "planetario", (-11, 9, 0))
    dummy(sc, (-5.5, 9, 0), 20)
    shoot(sc, "16_adornos.png", (0, 42, 17), (-1, 2, 4), 38, (1800, 1000))


def vista_tienda():
    sc = new_scene("Vista tienda")
    put(sc, "puesto_tienda", (0, 0, 0))
    put(sc, "maniqui", (0, 0, 1))
    put(sc, "sombrero_mago", (0, 0, 6.3))
    put(sc, "maniqui", (8, 0, 0), 150)
    put(sc, "tejado", (-9, 0, 0))
    put(sc, "sombrero_mago", (6, 5, .3), 30, scale=1.3)
    shoot(sc, "17_tienda_tejado.png", (0, 30, 10), (-.5, 0, 6.2), 42, (1800, 1100))


def vista_isla():
    sc = new_scene("Vista isla", floor=None)
    put(sc, "isla_lobby", (0, 0, 0))
    me = bpy.data.meshes.new("Sala")
    x, y, h = 34, 32, 18
    me.from_pydata([(sx * x, sy * y, z) for z in (0, h) for sy in (-1, 1) for sx in (-1, 1)], [], [(0, 1, 5, 4), (1, 3, 7, 5), (3, 2, 6, 7), (2, 0, 4, 6)])
    me.materials.append(simple("VistaManiqui", (196, 190, 206)))
    sc.collection.objects.link(bpy.data.objects.new("Sala", me))
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(sc, "tejado", (sx * 32, sy * 30, 18), scale=1.3)
    shoot(sc, "18_isla_lobby.png", (90, 190, 40), (0, 0, -4), 42, (1600, 1000))


VISTAS_AMBIENTE = [vista_pedidos, vista_adornos, vista_tienda, vista_isla]
