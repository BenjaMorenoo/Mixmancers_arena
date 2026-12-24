"""Genera los puntos de aparición, el marco de la pizarra, los muñecos de práctica y
los adornos del lobby y la arena (1 unidad = 1 stud).

Se ejecuta dentro de Blender. Usa las herramientas de crear_cosmeticos_islas.py y la
paleta de la arena, sin volver a crear las piezas anteriores.
"""
exec(compile(open(r"C:\Users\benja\Mixmancers_arena\models\crear_cosmeticos_islas.py", encoding="utf-8").read(), "crear_cosmeticos_islas.py", "exec"), globals())

UP = (0, 0, 1)
FRENTE = (0, -1, 0)


def disco(p, c, nrm, r, h, col, n=16, v=(.45, .7)):
    p.tube(c, nrm, [(0, r, col), (h, r, col)], n, None, col, vs=list(v))


def bola(p, c, r, tono, sub=2):
    """Esfera; tono recibe la altura de -1 a 1 y devuelve (columna, tono)."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
    for f in bm.faces:
        col, v = tono(f.calc_center_median().z)
        p.face([V(c) + q.co * r for q in f.verts], col, 0, [min(.95, max(.08, v + .12 * q.co.z)) for q in f.verts])
    bm.free()


# ---------------------------------------------------------------- lo que pidió Benja
def circulo_aparicion():
    """Tarima rúnica de 6 studs, casi plana."""
    p = Piece(301)
    p.tube((0, 0, 0), UP, [(0, 3.0, STONE), (.2, 3.0, STONE_L), (.3, 2.88, STONE_L), (.3, 2.62, GOLD), (.36, 2.56, GOLD), (.36, 2.36, GOLD), (.26, 2.3, INDIGO), (.26, 1.05, GOLD), (.32, 1.0, GOLD), (.32, .86, VIOLET), (.26, .82, VIOLET)], 24,
           None, VIOLET, vs=[.3, .55, .75, .8, .9, .8, .5, .75, .9, .9, .7])
    for k in range(8):                      # rayos de la estrella, entre los dos anillos
        a = math.tau * k / 8
        o, s = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        L = 2.22 if k % 2 == 0 else 1.75
        m = o * 1.3 + V((0, 0, .36))
        for q in ([o * 1.05 - s * .02 + V((0, 0, .27)), o * 1.3 - s * .26 + V((0, 0, .27)), m], [o * 1.3 - s * .26 + V((0, 0, .27)), o * L + V((0, 0, .28)), m],
                  [o * L + V((0, 0, .28)), o * 1.3 + s * .26 + V((0, 0, .27)), m], [o * 1.3 + s * .26 + V((0, 0, .27)), o * 1.05 + s * .02 + V((0, 0, .27)), m]):
            if (q[1] - q[0]).cross(q[2] - q[0]).z < 0:
                q[0], q[1] = q[1], q[0]
            p.face(q, CYAN if k % 2 == 0 else PINK, 0, [.75, .75, .96])
        a += math.tau / 16
        gem(p, (2.75 * math.cos(a), 2.75 * math.sin(a), .33), .13, .16, CYAN)
    star(p, (0, 0, .27), UP, .72, CYAN, .12, 4, (0, 1, 0), True)
    return p


def pizarra():
    """Marco para la tabla de líderes. El hueco mide 24 x 8 y su centro queda en z = 5."""
    p = Piece(302, (.35, .75))
    z0, z1 = 1.0, 9.0
    for s in (-1, 1):
        a, b = sorted((s * 11.9, s * 13.0))
        p.box((a, -.55, z0), (b, .4, z1), WOOD_D, "p", b=.18, d=.12, zn=None, zp=None)
        a, b = sorted((s * 11.75, s * 11.95))
        p.box((a, -.66, z0), (b, .3, z1), GOLD, "f", zn=None, zp=None)
        for z in (.45, 9.55):               # esquinas con gema
            p.box((s * 12.45 - .85, -.75, z - .85), (s * 12.45 + .85, .42, z + .85), GOLD, "p", b=.25, d=.15)
            p.tube((s * 12.45, -.85, z), FRENTE, [(0, .48, CYAN), (.35, 0, CYAN)], 6, vs=[.45, .95])
    for a, b in ((-11.7, 0), (0, 11.7)):
        p.box((a, -.55, 8.9), (b, .4, 10.0), WOOD_D, "p", b=.18, d=.12, xn=None, xp=None)
        p.box((a, -.55, 0), (b, .4, 1.1), WOOD_D, "p", b=.18, d=.12, xn=None, xp=None)
    p.box((-11.8, -.66, 8.85), (11.8, .3, 9.03), GOLD, "f", xn=None, xp=None)
    p.box((-11.8, -.66, .97), (11.8, .3, 1.15), GOLD, "f", xn=None, xp=None)
    p.box((-9, -1.25, .62), (9, -.5, .86), WOOD, "p", b=.08, d=.05)          # repisa de las tizas
    for x, w, col in ((-6.5, .8, PAPER), (-5.3, .6, CYAN), (6.0, .9, PAPER), (7.1, .5, PINK)):
        p.tube((x, -1.0, .98), (1, .12, 0), [(0, .1, col), (w, .1, col)], 6, col, col, vs=[.7, .85])
    # remate: copa entre alas y estrella
    p.box((-2.6, -.6, 9.9), (2.6, .35, 10.6), WOOD_D, "p", b=.15, d=.1)
    p.tube((0, -.25, 10.6), UP, [(0, .75, GOLD), (.2, .75, GOLD), (.35, .25, GOLD), (.75, .2, GOLD), (.95, .55, GOLD), (1.35, .95, GOLD), (2.1, 1.08, GOLD), (2.25, 1.15, GOLD), (2.25, .95, WOOD_D), (1.7, .7, WOOD_D)], 12,
           None, WOOD_D, vs=[.4, .7, .6, .5, .6, .7, .85, .95, .5, .3])
    for s in (-1, 1):
        sweep(p, [(s * .8, -.25, 12.5), (s * 1.55, -.25, 12.6), (s * 1.65, -.25, 11.9), (s * .8, -.25, 11.6)], [.1] * 4, GOLD, 5, ref=(0, 1, 0), vs=[.8, .9, .7, .5])
        for k in range(5):                  # hojas de laurel
            leaf(p, (s * (1.6 + k * 1.35), -.35, 9.98 + .06 * (k % 2)), (s * 1.0, -.1, .75 - .1 * k), FRENTE, 1.7, .7, GOLD, .5, .92, .12)
    star(p, (0, -1.3, 12.15), FRENTE, .5, RED, .14)
    return p


def muneco_practica():
    """Espantapájaros con diana: se entiende que es para golpearlo."""
    p = Piece(303)
    p.box((-1.5, -1.0, 0), (1.5, 1.0, .35), WOOD_D, "p", b=.15, d=.08, zn="f")
    p.tube((0, 0, .3), UP, [(0, .3, WOOD), (1.4, .26, WOOD)], 7, vs=[.35, .55])
    for s in (-1, 1):
        p.tube((s * 1.15, 0, .35), (-s * .75, 0, 1), [(0, .14, WOOD_D), (1.4, .12, WOOD_D)], 5, vs=[.4, .6])
    # paja que asoma por abajo y saco del cuerpo
    for k in range(10):
        a = math.tau * k / 10
        leaf(p, (.6 * math.cos(a), .5 * math.sin(a), 1.75), (.55 * math.cos(a), .55 * math.sin(a), -1), (math.cos(a), math.sin(a), 0), .85, .42, GOLD, .7, .45, .06)
    E = 12
    prof = [(1.5, .55, .5), (1.75, 1.0, .5), (2.5, 1.2, .55), (3.3, 1.22, .62), (3.95, 1.0, .7), (4.35, .5, .72)]
    p.loft([[V((r * math.cos(math.tau * i / E), r * .72 * math.sin(math.tau * i / E), z)) for i in range(E)] for z, r, _ in prof], PAPER, PAPER, PAPER, None, [.2, .34, .44, .52, .56, .5])
    p.loft([[V((r * math.cos(math.tau * i / E), r * .72 * math.sin(math.tau * i / E), z)) for i in range(E)] for z, r in ((1.95, 1.1), (1.98, 1.2), (2.2, 1.25), (2.23, 1.15))], WOOD_D, None, None, None, [.5, .7, .8, .6])
    # brazos: un palo con mangas y paja
    p.tube((-2.0, 0, 3.65), (1, 0, 0), [(0, .15, WOOD), (4.0, .15, WOOD)], 6, WOOD, WOOD, vs=[.6, .6])
    for s in (-1, 1):
        p.tube((s * .8, 0, 3.65), (s, 0, 0), [(0, .5, VIOLET), (.75, .42, GOLD), (.9, .46, GOLD)], 8, None, WOOD_D, vs=[.5, .6, .85])
        for k in range(6):
            a = math.tau * k / 6
            leaf(p, (s * 1.62, .2 * math.cos(a), 3.65 + .2 * math.sin(a)), (s, .5 * math.cos(a), .5 * math.sin(a)), (0, math.cos(a), math.sin(a)), .55, .26, GOLD, .5, .9, .04)
    # diana en el pecho
    for r, d, col, v in ((1.0, .0, RED, .7), (.74, .06, PAPER, .9), (.48, .12, RED, .75), (.22, .18, GOLD, .95)):
        p.tube((0, -.8 - d, 3.0), FRENTE, [(0, r, col), (.1, r, col)], 16, None, col, vs=[v - .25, v])
    # cabeza de saco, cara cosida y sombrero viejo
    p.tube((0, 0, 4.2), UP, [(0, .45, GOLD), (.2, .55, GOLD), (.3, .42, PAPER), (.55, .72, PAPER), (1.0, .8, PAPER), (1.4, .62, PAPER)], 10, None, PAPER, vs=[.5, .8, .35, .5, .58, .6])
    for s in (-1, 1):
        for t in (-1, 1):
            c, d = V((s * .3, -.79, 5.22)), V((.7, 0, .7 * t))
            sweep(p, [c - d * .17, c + d * .17], [.045] * 2, WOOD_D, 4, ref=(0, 1, 0), cap0=WOOD_D, cap1=WOOD_D, vs=[.15, .15])
    sweep(p, [(-.32, -.76, 4.9), (0, -.82, 4.82), (.32, -.76, 4.9)], [.04] * 3, WOOD_D, 4, ref=(0, 1, 0), cap0=WOOD_D, cap1=WOOD_D, vs=[.15] * 3)
    sweep(p, [(0, 0, 5.45), (0, 0, 5.55), (0, .02, 5.56), (0, .02, 5.85), (.12, .05, 6.4), (.42, .1, 6.85), (.85, .1, 6.95)], [1.25, 1.25, .78, .72, .48, .25, .02], [INDIGO, INDIGO, GOLD, INDIGO, INDIGO, INDIGO], 12, cap0=INDIGO,
          vs=[.35, .6, .55, .7, .7, .8, .9])
    return p


# ---------------------------------------------------------------- adornos
def farol():
    p = Piece(304)
    p.box((-.6, -.6, 0), (.6, .6, .5), STONE, "p", b=.12, d=.08, zn="f")
    p.tube((0, 0, .5), UP, [(0, .3, GOLD), (.2, .3, GOLD), (.25, .17, WOOD_D), (3.2, .14, GOLD), (3.25, .22, GOLD), (3.45, .22, GOLD), (3.5, .14, WOOD_D), (6.2, .11, WOOD_D)], 6, None, GOLD, vs=[.4, .7, .4, .6, .7, .9, .5, .7])
    sweep(p, [(0, 0, 6.3), (0, -.25, 7.0), (0, -.9, 7.25), (0, -1.35, 6.9)], [.11, .1, .09, .06], GOLD, 5, ref=(1, 0, 0), cap1=GOLD, vs=[.5, .7, .9, .7])
    c = V((0, -1.35, 0))
    p.tube(c + V((0, 0, 6.2)), UP, [(0, .52, GOLD), (.12, .52, GOLD), (.55, .1, GOLD), (.75, .06, GOLD)], 6, GOLD, GOLD, vs=[.5, .7, .95, .9])
    p.tube(c + V((0, 0, 4.95)), UP, [(0, .2, GOLD), (.15, .46, GOLD), (.27, .46, GOLD)], 6, GOLD, GOLD, vs=[.4, .6, .8])
    for k in range(3):
        a = math.tau * k / 3 + .5
        q = c + V((.4 * math.cos(a), .4 * math.sin(a), 5.2))
        p.tube(q, UP, [(0, .04, GOLD), (1.02, .04, GOLD)], 4, vs=[.6, .8])
    p.tube(c + V((0, 0, 5.2)), UP, [(0, .08, CYAN), (.35, .28, CYAN), (.62, .28, CYAN), (.98, 0, CYAN)], 6, vs=[.6, .85, .95, .97])
    return p


def estandarte():
    """Tela de 4 x 8 colgada de una barra; la espalda va contra el muro."""
    p = Piece(305)
    p.tube((-2.4, -.35, 8.6), (1, 0, 0), [(0, .13, GOLD), (4.8, .13, GOLD)], 6, GOLD, GOLD, vs=[.8, .8])
    for s in (-1, 1):
        gem(p, (s * 2.5, -.35, 8.6), .26, .3, CYAN)
        p.box((s * 1.6 - .12, -.35, 8.48), (s * 1.6 + .12, 0, 8.72), GOLD, "f")
    xs = [-2, -1.7, -.85, 0, .85, 1.7, 2]
    zs = [8.6, 7.4, 5.8, 4.2, 2.6]
    onda = lambda x, z: -.35 - .1 * math.sin(x * 2.6 + z * .5) * (8.8 - z) / 6
    fin = lambda x: .5 + 1.5 * (1 - abs(x) / 2)       # termina en dos puntas
    filas = [[V((x, onda(x, z), z)) for x in xs] for z in zs] + [[V((x, onda(x, fin(x)), fin(x))) for x in xs]]
    for r in range(len(filas) - 1):
        for i in range(6):
            q = [filas[r + 1][i], filas[r + 1][i + 1], filas[r][i + 1], filas[r][i]]
            col = GOLD if i in (0, 5) else VIOLET
            v = .62 + .1 * math.sin(xs[i] * 2.6)
            p.face(q, col, 0, [v - .12, v - .12, v, v])
    moon(p, (0, -.52, 5.6), FRENTE, 1.05, .5, .07)
    star(p, (0, -.52, 5.95), FRENTE, .45, GOLD, .07, flat=True)
    star(p, (0, -.52, 3.4), FRENTE, .35, CYAN, .07, 4, flat=True)
    return p


def alfombra():
    p = Piece(306)
    for hx, hy, z, col, v in ((7, 5, .08, GOLD, .7), (6.6, 4.6, .11, INDIGO, .7), (5.7, 3.7, .14, GOLD, .8), (5.5, 3.5, .17, VIOLET, .55)):
        c = [V((x, y, z)) for x, y in ((-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy))]
        p.face(c, col, 0, [v] * 4)
        for i in range(4):
            a, b = c[i], c[(i + 1) % 4]
            p.face([V((a.x, a.y, 0 if z < .1 else z - .03)), V((b.x, b.y, 0 if z < .1 else z - .03)), b, a], col, 0, [v - .2] * 4)
    disco(p, (0, 0, .17), UP, 2.7, .03, GOLD, 20, (.7, .85))
    disco(p, (0, 0, .2), UP, 2.45, .03, INDIGO, 20, (.6, .7))
    star(p, (0, 0, .23), UP, 2.2, GOLD, .05, 8, (0, 1, 0), True)
    for x in (-4.3, 4.3):
        star(p, (x, 0, .17), UP, .9, CYAN, .05, 4, (0, 1, 0), True)
    for s in (-1, 1):                       # flecos
        for k in range(12):
            y = -4.6 + k * .836
            p.face([(s * 7, y - .2 * s, .05), (s * 7.5, y, .03), (s * 7, y + .2 * s, .05)], PAPER, 0, [.6, .8, .6])
    return p


def frasco(p, x, y, z, r, col, alto=1.0):
    p.tube((x, y, z), UP, [(0, r * .7, col), (r * .5, r, col), (r * 1.2, r * .8, col), (r * 1.7, r * .3, PAPER), (r * (1.9 + alto), r * .3, PAPER), (r * (2.0 + alto), r * .42, WOOD), (r * (2.35 + alto), r * .32, WOOD)], 8, None, WOOD, vs=[.4, .7, .92, .8, .9, .6, .7])


def mesa_alquimia():
    p = Piece(307)
    p.box((-3, -1.25, 2.55), (3, 1.25, 2.9), WOOD, "p", b=.12, d=.07, zp="f")
    for x in (-2.55, 2.55):
        for y in (-.85, .85):
            p.box((x - .22, y - .22, 0), (x + .22, y + .22, 2.55), WOOD_D, "f", zn=None, zp=None)
        p.box((x - .1, -.65, .7), (x + .1, .65, 1.0), WOOD_D, "f", yn=None, yp=None)
    p.box((-2.35, -.12, .72), (2.35, .12, .98), WOOD_D, "f", xn=None, xp=None)
    frasco(p, -2.3, .4, 2.9, .42, CYAN)
    frasco(p, -1.45, .65, 2.9, .3, PINK, 1.6)
    frasco(p, -1.75, -.45, 2.9, .28, ORANGE)
    frasco(p, 2.35, .55, 2.9, .36, GREEN, .6)
    loose_book(p, (.1, -.1, 2.9), .2, (1.5, 1.15, .3), RED)
    loose_book(p, (.15, -.05, 3.2), -.35, (1.3, 1.0, .26), BLUE)
    p.tube((1.35, .75, 2.9), UP, [(0, .3, GOLD), (.08, .3, GOLD), (.1, .13, PAPER), (.75, .12, PAPER)], 7, None, PAPER, vs=[.6, .8, .7, .9])
    p.tube((1.35, .75, 3.62), UP, [(0, .04, ORANGE), (.13, .09, ORANGE), (.36, 0, ORANGE)], 5, vs=[.7, .9, .97])
    p.tube((1.0, -.75, 3.05), (1, .15, 0), [(0, .15, PAPER), (1.5, .15, PAPER)], 7, WOOD, WOOD, vs=[.75, .85])
    return p


def caldero():
    p = Piece(308)
    for k in range(3):
        a = math.tau * k / 3 + .3
        p.tube((1.0 * math.cos(a), 1.0 * math.sin(a), .8), (.35 * math.cos(a), .35 * math.sin(a), -1), [(0, .2, STONE_D), (.75, .12, STONE_D)], 5, None, STONE_D, vs=[.4, .3])
    p.tube((0, 0, .45), UP, [(0, .5, STONE_D), (.2, 1.05, STONE_D), (.8, 1.45, STONE_D), (1.4, 1.35, STONE_D), (1.75, 1.15, GOLD), (1.85, 1.4, GOLD), (2.05, 1.4, GOLD), (2.05, 1.12, GREEN), (1.95, 1.1, GREEN)], 12, STONE_D, GREEN, vs=[.2, .3, .45, .5, .55, .7, .85, .7, .85])
    for x, y, r in ((.35, .2, .3), (-.45, -.2, .22), (-.1, .55, .17), (.45, -.45, .15)):
        p.tube((x, y, 2.38), UP, [(0, r, GREEN), (r * .7, r * .75, GREEN), (r, 0, GREEN)], 7, vs=[.8, .92, .97])
    for k in range(5):                      # leños
        a = math.tau * k / 5
        d = V((math.cos(a), math.sin(a), 0))
        p.tube(d * 1.35 + V((0, 0, .16)), -d + V((0, 0, .12)), [(0, .16, WOOD), (1.1, .14, WOOD)], 5, PAPER, WOOD_D, vs=[.4, .3])
    return p


def planetario():
    """Sistema de anillos y planetas que flota; el centro queda en z = 4."""
    p = Piece(309)
    c = V((0, 0, 4))
    bola(p, c, 1.05, lambda z: (GOLD, .78), 1)
    for k in range(8):
        a = math.tau * k / 8
        o = V((math.cos(a), 0, math.sin(a)))
        p.tube(c + o * 1.0, o, [(0, .22, ORANGE), (.65, 0, ORANGE)], 4, vs=[.6, .95])
    for R, n, w, planetas in ((2.1, (.35, .1, 1), .06, ((.4, .32, CYAN),)), (3.0, (-.3, .25, 1), .07, ((2.2, .45, RED), (5.0, .22, PAPER))), (3.9, (.12, -.4, 1), .08, ((3.9, .55, VIOLET), (1.0, .36, GREEN)))):
        torus(p, c, n, R, w, GOLD, 24)
        u, v, _ = frame(V(n))
        for a, r, col in planetas:
            q = c + (u * math.cos(a) + v * math.sin(a)) * R
            bola(p, q, r, lambda z, col=col: (col, .6 + .1 * z), 1)
            if col == VIOLET:
                torus(p, q, (.4, .2, 1), .85, .07, PINK, 12)
    return p


def hongos():
    """Mata baja de hongos y hojas; no llega a tapar a nadie."""
    p = Piece(310)
    for x, y, h, r, col in ((0, 0, 1.25, .62, CYAN), (.75, .3, .8, .42, PINK), (-.55, .45, .65, .36, CYAN), (.3, -.65, .5, .3, PINK)):
        p.tube((x, y, 0), (x * .12, y * .12, 1), [(0, r * .32, PAPER), (h * .75, r * .22, PAPER)], 6, vs=[.35, .7])
        p.tube((x * 1.1, y * 1.1, h * .66), (x * .15, y * .15, 1), [(0, r * .5, col), (.02, r, col), (r * .45, r * .78, col), (r * .8, 0, col)], 8, PAPER, None, vs=[.4, .5, .8, .97])
    for k in range(9):
        a = math.tau * k / 9 + p.jit(.2)
        o = V((math.cos(a), math.sin(a), 0))
        leaf(p, o * .45, o + V((0, 0, .9)), V((0, 0, 1)) - o * .6, .95 + p.jit(.2), .3, GREEN if k % 3 else MOSS, .3, .85, .04, .15)
    return p


def enredadera():
    """Hiedra que cuelga pegada a un muro: 4 de ancho, 6 de alto. El borde de arriba es z = 6."""
    p = Piece(311)
    r = p.rnd
    for x, L in ((-1.6, 3.4), (-.9, 5.6), (-.1, 4.2), (.7, 5.9), (1.5, 3.0)):
        m = 5
        pts = [V((x + .22 * math.sin(i * 1.3 + x * 3), -.1 - .04 * (i % 2), 6 - L * i / m)) for i in range(m + 1)]
        sweep(p, pts, [.07] * m + [.02], WOOD_D, 3, ref=(1, 0, 0), vs=[.5] * (m + 1))
        k = int(L * 1.7)
        for i in range(k):
            t = (i + .4) / k * m
            j = min(m - 1, int(t))
            b = pts[j].lerp(pts[j + 1], t - j)
            s = 1 if i % 2 else -1
            leaf(p, b + V((0, -.06, 0)), (s * r.uniform(.7, 1.1), -.25, r.uniform(-.9, -.3)), (0, -1, .35), r.uniform(.6, .85), .5, r.choice([GREEN, GREEN, MOSS]), .3, r.uniform(.65, .9), .06)
    for x, z in ((-1.1, 4.4), (.5, 3.3), (1.3, 4.9), (-.3, 5.3)):
        star(p, (x, -.32, z), FRENTE, .26, PINK, .08, 5, flat=True)
    return p


def ventanal():
    """Ventana en arco con vitral de noche: 7 de ancho, 11 de alto. La espalda va contra el muro."""
    p = Piece(312, (.35, .72))
    R, zc = 2.7, 7.3
    p.box((-3.6, -.9, 0), (3.6, 0, .8), STONE_L, "p", b=.15, d=.1, yp=None)
    borde = [V((-R, 0, .8)), V((-R, 0, 3.0)), V((-R, 0, 5.2))] + [V((R * math.cos(a), 0, zc + R * 1.05 * math.sin(a))) for a in (math.pi - math.pi * k / 12 for k in range(13))] + [V((R, 0, 5.2)), V((R, 0, 3.0)), V((R, 0, .8))]
    cen = V((0, 0, 5))
    fuera = []
    for q in borde:
        o = V((1 if q.x > 0 else -1, 0, 0)) if q.z < zc else (q - V((0, 0, zc))).normalized()
        fuera.append(q + o * .75)
    for i in range(len(borde) - 1):         # dovelas del marco
        a, b, c, d = borde[i], borde[i + 1], fuera[i], fuera[i + 1]
        col = [STONE, STONE_L][i % 2]
        f = V((0, -.7, 0))
        j = .5 + p.jit(.06)
        for q, ref in (([a + f, b + f, d + f, c + f], None), ([a, b, b + f, a + f], 1), ([c, d, d + f, c + f], -1)):
            n = (q[1] - q[0]).cross(q[2] - q[0])
            want = V(FRENTE) if ref is None else (cen - (a + b) / 2) * ref
            p.face(q if n.dot(want) > 0 else q[::-1], col, 0, [j + (.1 if ref is None else -.12)] * 4)
    g = V((0, -.2, 0))                      # vidrio: franjas, más claras abajo
    for i in range(9):
        a, b, c, d = borde[i], borde[i + 1], borde[-1 - i], borde[-2 - i]
        if i == 8:
            p.face([a + g, c + g, b + g], INDIGO, 0, [.55] * 3)
            break
        col = PINK if i == 0 else VIOLET if i < 3 else INDIGO
        v = [.35, .5, .3, .75, .7, .65, .6, .55][i]
        p.face([a + g, c + g, d + g, b + g], col, 0, [v + .08, v + .08, v, v])
    for x in (-1, 1):                       # plomos
        p.box((x - .07, -.34, .8), (x + .07, -.2, zc + 2.5), GOLD, "f", yp=None, zn=None)
    for z in (3.0, 5.2, 7.3):
        p.box((-R, -.32, z - .07), (R, -.2, z + .07), GOLD, "f", yp=None, xn=None, xp=None)
    moon(p, (0, -.42, 7.4), FRENTE, 1.25, .55, .08)
    for x, z, r, col in ((0, 7.8, .42, GOLD), (-1.8, 6.2, .3, CYAN), (1.85, 6.6, .24, GOLD), (1.7, 4.2, .3, CYAN), (-1.75, 4.0, .22, GOLD), (0, 5.6, .24, CYAN), (.1, 2.0, .3, GOLD)):
        star(p, (x, -.4, z), FRENTE, r, col, .06, 4 if col == CYAN else 5, flat=True)
    return p


def planeta():
    """Planeta con anillo para el cielo, de 20 de diámetro. El centro queda en z = 0."""
    p = Piece(313)
    franjas = [(VIOLET, .45), (PINK, .4), (VIOLET, .7), (INDIGO, .8), (PINK, .55), (VIOLET, .55), (INDIGO, .6)]
    bola(p, (0, 0, 0), 10, lambda z: franjas[min(6, int((z + 1) * 3.5))], 4)
    u, v, d = frame(V((.35, .2, 1)))
    n = 40
    for r0, r1, col, t in ((13, 15.4, GOLD, .75), (15.9, 17.6, PINK, .7)):
        for k in range(n):
            a, b = math.tau * k / n, math.tau * (k + 1) / n
            P = lambda r, q: (u * math.cos(q) + v * math.sin(q)) * r
            for s in (.12, -.12):
                q = [P(r0, a) + d * s, P(r1, a) + d * s, P(r1, b) + d * s, P(r0, b) + d * s]
                if (q[1] - q[0]).cross(q[2] - q[0]).dot(d) * s < 0:
                    q.reverse()
                p.face(q, col, 0, [t] * 4)
    return p


# ---------------------------------------------------------------- segunda tanda
def ovalos(p, filas, col, c0=None, c1=None, n=10):
    """Cuerpo de secciones ovaladas: (x, y, z, radio en x, radio en y, tono)."""
    cols = col if isinstance(col, list) else [col] * (len(filas) - 1)
    p.loft([[V((x + a * math.cos(math.tau * i / n), y + b * math.sin(math.tau * i / n), z)) for i in range(n)] for x, y, z, a, b, _ in filas], cols, c0, c1, None, [f[5] for f in filas])


def miembro(p, a, b, r0, r1, col=WOOD):
    """Tramo torneado entre dos articulaciones."""
    a, b = V(a), V(b)
    L = (b - a).length
    p.tube(a, b - a, [(0, r0 * .6, col), (L * .15, r0, col), (L * .8, r1, col), (L, r1 * .65, col)], 8, col, col, vs=[.6, .85, .8, .6])


def maniqui():
    """Maniquí articulado de madera, en la postura del maniquí de la tienda. Los pies quedan en z = 0."""
    p = Piece(314)
    M = .82
    ovalos(p, [(0, 0, 2.62, .5, .3, .6), (0, 0, 2.8, .62, .38, .75), (0, 0, 3.5, .9, .46, M), (0, 0, 4.05, .96, .44, .88), (0, 0, 4.28, .6, .32, .92)], WOOD, WOOD, WOOD, 12)
    ovalos(p, [(0, 0, 2.05, .42, .3, .6), (0, 0, 2.2, .86, .42, .75), (0, 0, 2.5, .82, .42, M), (0, 0, 2.62, .55, .32, .8)], WOOD, WOOD, None, 12)
    p.tube((0, 0, 4.22), UP, [(0, .24, GOLD), (.12, .24, GOLD)], 8, vs=[.6, .85])
    ovalos(p, [(0, 0, 4.3, .22, .22, .65), (0, -.03, 4.46, .44, .46, .8), (0, -.02, 4.85, .56, .57, .85), (0, 0, 5.2, .5, .52, .92), (0, 0, 5.42, .24, .26, .95)], WOOD, WOOD, WOOD, 12)
    for s in (-1, 1):
        x = s * .5
        for c, r in (((x, 0, 2.15), .3), ((x, 0, 1.28), .27), ((x, 0, .34), .2)):
            bola(p, c, r, lambda z: (GOLD, .72), 1)
        miembro(p, (x, 0, 2.1), (x, 0, 1.35), .42, .33)
        miembro(p, (x, 0, 1.22), (x, 0, .36), .36, .24)
        ovalos(p, [(x, -.1, 0, .3, .46, .5), (x, -.1, .14, .32, .48, .8), (x, 0, .32, .2, .26, .85)], WOOD, WOOD, WOOD, 8)
        bola(p, (s * 1.32, 0, 4.0), .34, lambda z: (GOLD, .72), 1)
    # brazo de la varita (su derecha) hacia delante; el otro cuelga
    for hombro, codo, mano in (((-1.36, .02, 3.98), (-1.6, -.2, 3.32), (-1.67, -1.02, 3.32)), ((1.36, 0, 3.98), (1.55, 0, 3.3), (1.64, 0, 2.6))):
        miembro(p, hombro, codo, .3, .25)
        bola(p, codo, .25, lambda z: (GOLD, .72), 1)
        miembro(p, codo, mano, .27, .2)
        d = (V(mano) - V(codo)).normalized()
        bola(p, V(mano) + d * .12, .25, lambda z: (WOOD, M), 1)
    return p


def puesto_tienda():
    """Puesto con toldo. El maniquí va al centro, sobre la tarima, a 1 stud del piso; las barras van detrás para no taparlo."""
    p = Piece(315)
    p.box((-3.5, -3.5, 0), (3.5, 3.5, .7), STONE, "p", b=.2, d=.1, zn=None, zp="f")
    p.box((-3.3, -3.3, .7), (3.3, 3.3, .9), GOLD, "f", zn=None)
    p.tube((0, 0, .9), UP, [(0, 2.6, INDIGO), (.06, 2.6, INDIGO), (.06, 2.35, GOLD), (.09, 2.3, GOLD), (.09, 2.15, INDIGO), (.06, 2.1, INDIGO)], 24, None, INDIGO, vs=[.5, .6, .8, .9, .8, .65])
    for k in range(8):
        a = math.tau * k / 8 + .39
        star(p, (1.75 * math.cos(a), 1.75 * math.sin(a), .96), UP, .24, GOLD if k % 2 else CYAN, .03, 4, (0, 1, 0), True)
    # telón del fondo
    for s in (-1, 1):
        p.tube((s * 3.2, 3.1, .9), UP, [(0, .26, GOLD), (.3, .26, GOLD), (.35, .16, WOOD_D), (10.0, .14, GOLD), (10.2, .26, GOLD), (10.4, .26, GOLD)], 7, None, GOLD, vs=[.5, .8, .5, .7, .8, .9])
        gem(p, (s * 3.2, 3.1, 11.65), .24, .36, CYAN, 6)
    n = 15
    xs = [-3.05 + 6.1 * i / n for i in range(n + 1)]
    for i in range(n):
        f = lambda k: 3.1 + (.13 if k % 2 else -.13)
        v = .5 if i % 2 else .7
        for z0, z1, col in ((1.0, 1.5, GOLD), (1.5, 10.3, VIOLET)):
            q = [(xs[i], f(i), z0), (xs[i + 1], f(i + 1), z0), (xs[i + 1], f(i + 1), z1), (xs[i], f(i), z1)]
            p.face(q, col, 0, [v - .15, v - .15, v, v])
            p.face(q[::-1], INDIGO, 0, [.4] * 4)
    for x, z, q in ((-2.2, 8.3, .42), (2.2, 8.3, .42), (-1.5, 6.4, .26), (1.5, 6.4, .26), (-2.4, 4.7, .3), (2.4, 4.7, .3)):
        star(p, (x, 2.85, z), FRENTE, q, GOLD, .07, flat=True)
    # toldo a rayas, inclinado hacia delante, con ondas en el borde
    m = 8
    for i in range(m):
        a, b = -3.7 + 7.4 * i / m, -3.7 + 7.4 * (i + 1) / m
        col = GOLD if i % 2 else VIOLET
        t = [(a, .2, 10.15), (b, .2, 10.15), (b, 3.4, 11.15), (a, 3.4, 11.15)]
        p.face(t, col, 0, [.6, .6, .8, .8])
        p.face([V(q) - V((0, 0, .1)) for q in t[::-1]], INDIGO, 0, [.45] * 4)
        c = (a + b) / 2
        for q in ([(a, .2, 10.15), (a, .2, 9.7), (c, .2, 9.35), (b, .2, 9.7), (b, .2, 10.15)],):
            p.face(q, col, 0, [.6, .5, .45, .5, .6])
            p.face([V(w) + V((0, .06, 0)) for w in q[::-1]], INDIGO, 0, [.4] * 5)
    for s in (-1, 1):                      # brazos que sujetan el toldo
        p.tube((s * 3.2, 3.0, 9.0), (0, -2.7, 1.05), [(0, .08, GOLD), (2.9, .08, GOLD)], 5, vs=[.6, .8])
        # cojines con mercancía a los lados
        p.box((s * 2.75 - .5, 1.7, .9), (s * 2.75 + .5, 2.7, 2.6), WOOD_D, "p", b=.1, d=.06, zn=None)
        p.box((s * 2.75 - .42, 1.78, 2.66), (s * 2.75 + .42, 2.62, 2.86), RED, "p", b=.12, d=.1, zn=None)
    p.crystal((-2.75, 2.2, 2.9), (.1, 0, 1), .9, .24, CYAN)
    p.crystal((-2.55, 2.0, 2.9), (.6, -.4, 1), .5, .14, PINK)
    frasco(p, 2.6, 2.3, 2.96, .26, PINK, .8)
    frasco(p, 2.95, 2.0, 2.96, .2, GREEN, .8)
    return p


def tejado():
    """Techo de torre para las esquinas del lobby; se apoya sobre el muro."""
    p = Piece(316)
    p.tube((0, 0, 0), UP, [(0, 3.4, STONE_L), (.9, 3.4, STONE), (1.0, 3.1, STONE), (3.0, 3.1, GOLD), (3.1, 3.5, GOLD), (3.4, 4.3, GOLD), (3.65, 4.3, VIOLET), (4.9, 3.2, INDIGO), (5.05, 3.2, VIOLET), (7.6, 1.9, INDIGO), (7.75, 1.9, VIOLET), (12.2, .15, GOLD)], 10, STONE_D, GOLD,
           vs=[.45, .6, .5, .65, .6, .7, .9, .45, .5, .55, .6, .65, .85][:12])
    for k in range(5):
        a = math.tau * (k * 2 + .5) / 10
        o = V((math.cos(a), math.sin(a), 0))
        s = V((-math.sin(a), math.cos(a), 0))
        c = o * 3.0 + V((0, 0, 1.2))
        q = [c - s * .42, c + s * .42, c + s * .42 + V((0, 0, 1.0)), c + V((0, 0, 1.5)), c - s * .42 + V((0, 0, 1.0))]
        p.face(q, ORANGE, 0, [.8, .8, .95, .97, .95])
    p.tube((0, 0, 12.1), UP, [(0, .09, GOLD), (2.6, .06, GOLD)], 5, None, GOLD, vs=[.6, .9])
    bola(p, (0, 0, 12.5), .38, lambda z: (GOLD, .75), 1)
    for y, r in ((-.03, 1), (.03, -1)):
        q = [(.05, y, 14.6), (.05, y, 13.4), (2.1, y, 14.0)]
        p.face(q if r > 0 else q[::-1], PINK, 0, [.7, .6, .9])
    return p


def isla_lobby():
    """Isla que sostiene la academia. El pasto queda en z = 0; la sala ocupa 68 x 64 al centro."""
    p = Piece(317)
    isla(p, 60, 50, 34, .76)
    colgantes(p, 58, 50, 9)
    flotantes(p, 58, 7, -26, -2)
    for a, h in ((.15, 13), (.95, 10), (2.2, 14), (3.0, 10), (3.9, 13), (5.5, 11)):
        r = 48 if abs(math.cos(a)) > .5 and abs(math.sin(a)) > .5 else 44
        arbol(p, r * math.cos(a), r * math.sin(a), h, a)
    for a, s, col in ((.55, 6, CYAN), (2.6, 7, PINK), (4.4, 6, CYAN), (5.0, 5, PINK)):
        cristales(p, 46 * math.cos(a), 46 * math.sin(a), s, col)
    for a, z, col in ((.5, -14, PINK), (1.9, -18, CYAN), (3.3, -13, PINK), (4.6, -17, CYAN), (5.6, -14, PINK)):
        p.crystal((38 * math.cos(a), 38 * math.sin(a), z), (math.cos(a), math.sin(a), -.8), 16, 2.8, col)
    return p


AMBIENTE = [
    ("circulo_aparicion", circulo_aparicion, 900), ("pizarra", pizarra, 1500), ("muneco_practica", muneco_practica, 1500),
    ("farol", farol, 500), ("estandarte", estandarte, 500), ("alfombra", alfombra, 400), ("mesa_alquimia", mesa_alquimia, 1000), ("caldero", caldero, 700),
    ("planetario", planetario, 1500), ("hongos", hongos, 400), ("enredadera", enredadera, 700), ("ventanal", ventanal, 600), ("planeta", planeta, 1700),
    ("maniqui", maniqui, 2000), ("puesto_tienda", puesto_tienda, 1400), ("tejado", tejado, 500), ("isla_lobby", isla_lobby, 5000),
]


def make_ambiente(nombres=None):
    col = bpy.data.collections["Modelos"]
    res = []
    x = 0
    for name, fn, lim in AMBIENTE:
        if nombres and name not in nombres:
            continue
        p = fn()
        fijar(p)
        ob = p.build(name, bpy.data.materials["Arena"])
        col.objects.link(ob)
        if name not in ("planeta", "isla_lobby"):
            prune(ob)
        ob["limite_tris"] = lim
        bpy.context.view_layer.update()
        ob.location = (x + ob.dimensions.x / 2, 60, 0)
        x += ob.dimensions.x + 4
        ob.data.calc_loop_triangles()
        res.append((name, len(ob.data.loop_triangles), lim, tuple(round(q, 2) for q in ob.dimensions)))
    return res
