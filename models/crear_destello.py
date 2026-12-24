"""Genera el teletransporte del destello (1 unidad = 1 stud).

Se ejecuta dentro de Blender. Son dos piezas: la puerta que se cierra donde
estaba el jugador y el sello que se abre a sus pies donde llega. El origen de
las dos es el punto entre los pies.
"""
exec(compile(open(r"C:\Users\benja\Mixmancers_arena\models\crear_hechizos.py", encoding="utf-8").read(), "crear_hechizos.py", "exec"), globals())

# (abajo, medio, arriba) por columna, en sRGB
FX_H = [
    ((92, 30, 190), (176, 96, 255), (244, 226, 255)),     # 0 violeta
    ((14, 8, 40), (44, 20, 104), (112, 52, 214)),         # 1 fondo de la puerta
    ((178, 100, 30), (255, 190, 70), (255, 240, 176)),    # 2 dorado
    ((60, 110, 230), (130, 200, 255), (240, 252, 255)),   # 3 celeste
] * 2
D_VIOLETA, D_FONDO, D_ORO, D_CELESTE = range(4)
ALTO, MEDIO_ANCHO, MEDIO_ALTO = 3.15, 1.85, 2.95


def estrella4(p, c, lado, alto, frente, r, col, grosor=.26, fino=.26):
    """Estrella de cuatro puntas, con volumen por los dos lados."""
    c, lado, alto, frente = V(c), V(lado), V(alto), V(frente)
    ring = []
    for k in range(8):
        q = k * math.pi / 4
        rr = r * (1 if k % 2 == 0 else fino)
        ring.append(c + lado * rr * math.cos(q) + alto * rr * math.sin(q))
    for sgn in (1, -1):
        for k in range(8):
            q = [c + frente * r * grosor * sgn, ring[k], ring[(k + 1) % 8]]
            vs = [.97, .5, .7] if k % 2 == 0 else [.97, .7, .5]
            if (q[1] - q[0]).cross(q[2] - q[0]).dot(frente) * sgn < 0:
                q, vs = [q[0], q[2], q[1]], [vs[0], vs[2], vs[1]]
            p.put(q, col, vs)


def destello_salida():
    """Puerta ovalada, de pie: marco de dos medialunas, espiral y estrella al centro."""
    p = Fx(61)
    X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
    c = V((0, 0, ALTO))
    ov = lambda k, a, y=0.0: c + V((MEDIO_ANCHO * k * math.cos(a), y, MEDIO_ALTO * k * math.sin(a)))
    n = 24
    for sgn in (1, -1):
        for i in range(n):
            a, b = ov(1, i * math.tau / n), ov(1, (i + 1) * math.tau / n)
            q, vs = [c + Y * .05 * sgn, a, b], [.05, .85, .85]
            if (q[1] - q[0]).cross(q[2] - q[0]).dot(Y) * sgn < 0:
                q = [q[0], b, a]
            p.put(q, D_FONDO, vs)
    # marco: dos medialunas que se cruzan arriba y abajo
    m = 13
    for k in range(2):
        a0 = -math.pi / 2 - .35 + k * math.pi
        t = [i / (m - 1) for i in range(m)]
        path = [ov(1.02 + .1 * math.sin(math.pi * s), a0 + (math.pi + .7) * s) for s in t]
        w = [.34 * math.sin(math.pi * s) ** .7 if 0 < i < m - 1 else 0 for i, s in enumerate(t)]
        cinta(p, path, w, [.75 * q for q in w], D_VIOLETA, [.45 + .5 * abs(2 * s - 1) for s in t], lambda i, d: Y)
    # brazos de la espiral, cada vez más claros hacia el centro
    m = 10
    for k in range(5):
        a0 = k * math.tau / 5
        t = [i / (m - 1) for i in range(m)]
        path = [ov(.93 - .77 * s, a0 + 2.5 * s) for s in t]
        w = [.2 * math.sin(math.pi * min(1, .1 + .9 * s)) ** .8 if 0 < i < m - 1 else 0 for i, s in enumerate(t)]
        cinta(p, path, w, [.14 if q else 0 for q in w], D_CELESTE if k % 2 else D_VIOLETA, [.4 + .55 * s for s in t], lambda i, d: Y)
    estrella4(p, c, X, Z, Y, .95, D_ORO)
    for x, z, r in ((2.35, 5.3, .4), (-2.45, 4.5, .3), (2.5, 1.7, .28), (-2.2, 1.1, .38)):
        estrella4(p, (x, 0, z), X, Z, Y, r, D_ORO)
    return p


def destello_llegada():
    """Sello bajo en el piso, para no tapar al jugador, con destellos que salen del borde."""
    p = Fx(62)
    # estrella de ocho puntas finas, con un hueco para los pies
    n = 8
    for i in range(n):
        a = i * math.tau / n
        largo = 3.0 if i % 2 == 0 else 2.2
        path = [polar(.7, a, .03), polar(1.25, a, .03), polar(largo, a, .03)]
        veta(p, path, [0, .3, 0], [.05, .2, .04], D_ORO if i % 2 == 0 else D_CELESTE, .5, .97)
    # tres medialunas que forman el aro
    m = 11
    for k in range(3):
        a0 = k * math.tau / 3
        t = [i / (m - 1) for i in range(m)]
        path = [polar(2.75 + .75 * s, a0 + 2.5 * s, .03) for s in t]
        w = [.34 * math.sin(math.pi * s) ** .7 if 0 < i < m - 1 else 0 for i, s in enumerate(t)]
        veta(p, path, w, [.04 + .7 * q for q in w], D_VIOLETA, .4, .95)
    # destellos inclinados hacia afuera
    for i in range(9):
        a = (i + .5) * math.tau / 9
        h = (1.7, 1.05, 1.35)[i % 3]
        path = [polar(2.95, a, .1), polar(3.1, a + .05, .1 + h * .4), polar(3.5, a + .12, .1 + h)]
        cinta(p, path, [0, .15, 0], [0, .1, 0], D_CELESTE if i % 3 == 1 else D_VIOLETA, [.4, .7, .97], lambda k, d, a=a: polar(1, a))
    return p


DESTELLO = [("destello_salida", destello_salida), ("destello_llegada", destello_llegada)]


def make_destello():
    sc = bpy.data.scenes[0]
    bpy.context.window.scene = sc
    col = bpy.data.collections["Modelos"]
    mat = material("DestelloLuz", hechizos_image("paleta_destello_256"), emit=.8, rough=.9)
    res = []
    for i, (name, fn) in enumerate(DESTELLO):
        ob = fn().build(name, mat)
        col.objects.link(ob)
        ob.location = ((7 + i) * 18, -260, 0)
        ob["limite_tris"] = 700
        bpy.context.view_layer.update()
        ob.data.calc_loop_triangles()
        res.append((name, len(ob.data.loop_triangles), tuple(round(x, 2) for x in ob.dimensions)))
    return res


def vista_destello():
    g = {}
    exec(compile(open(ROOT + r"\crear_vistas_3.py", encoding="utf-8").read(), "crear_vistas_3.py", "exec"), g)
    sc = g["new_scene"]("Vista destello")
    g["put"](sc, "destello_salida", (5.2, 0, 0), 0)
    g["put"](sc, "destello_salida", (.3, 0, 0), 55)
    g["put"](sc, "destello_llegada", (-6, 0, 0), 0)
    g["dummy"](sc, (-6, 0, 0), 20)
    g["shoot"](sc, "19_destello.png", (-.5, 26, 9), (-.5, 0, 2.8), 45, (1800, 900))
    g["limpiar"]()
