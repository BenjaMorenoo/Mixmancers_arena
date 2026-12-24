"""Genera los modelos de los hechizos de la etapa 5 (1 unidad = 1 stud).

Se ejecuta dentro de Blender. Usa las herramientas de crear_efectos.py. Las marcas
miden 6 de radio, como los demás rastros, y el muro calza con las piedras de
WallService: si cambian allá, hay que cambiarlas acá.
"""
exec(compile(open(r"C:\Users\benja\Mixmancers_arena\models\crear_efectos.py", encoding="utf-8").read(), "crear_efectos.py", "exec"), globals())

# (abajo, medio, arriba) por columna, en sRGB
FX_H = [
    ((214, 150, 0), (235, 255, 80), (255, 255, 236)),     # 0 rayo
    ((20, 16, 38), (52, 44, 78), (98, 88, 128)),          # 1 suelo quemado
    ((34, 150, 124), (140, 255, 190), (240, 255, 248)),   # 2 viento
    ((112, 76, 56), (196, 150, 105), (240, 212, 168)),    # 3 piedra
    ((30, 20, 24), (70, 50, 45), (120, 88, 72)),          # 4 grieta
    ((132, 48, 176), (255, 125, 215), (255, 232, 248)),   # 5 astral
    ((64, 140, 40), (150, 214, 60), (226, 250, 130)),      # 6 hoja
    ((178, 100, 30), (255, 190, 70), (255, 240, 176)),    # 7 dorado
]
E_RAYO, E_QUEMA, E_VIENTO, E_PIEDRA, E_GRIETA, E_ASTRAL, E_HOJA, E_ORO = range(8)


def hechizos_image(name="paleta_hechizos_256", size=256):
    a = np.ones((size, size, 4), np.float32)
    t = np.linspace(0, 1, size)[:, None]
    cw = size // len(FX_H)
    for i, cols in enumerate(FX_H):
        lo, mid, hi = (np.array(c) / 255 for c in cols)
        ramp = np.where(t < .5, lo + (mid - lo) * t * 2, mid + (hi - mid) * (t * 2 - 1))
        a[:, i * cw:(i + 1) * cw, :3] = ramp[:, None, :]
    return save_image(name, a)


def cinta(p, path, wide, thin, col, vs, up=None):
    """Tira de sección en rombo. `up(i, d)` da hacia dónde es delgada."""
    path = [V(q) for q in path]
    n = len(path)
    rings = []
    for i, c in enumerate(path):
        d = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        u = V(up(i, d)) if up else V((0, 0, 1))
        u = u - d * u.dot(d)
        if u.length < 1e-4:
            u = frame(d)[0]
        u.normalize()
        s = d.cross(u)
        w, h = max(wide[i], 1e-7), max(thin[i], 1e-7)
        rings.append([c + u * h, c + s * w, c - u * h, c - s * w])
    p.loft(rings, col, col if wide[0] > .01 else None, col if wide[-1] > .01 else None, None, vs)


def veta(p, path, w, h, col, lo, hi):
    """Cresta sobre el piso, sin cara de abajo. Donde el ancho es 0 termina en punta."""
    path = [V(q) for q in path]
    n = len(path)
    rows = []
    for i, c in enumerate(path):
        d = path[min(i + 1, n - 1)] - path[max(i - 1, 0)]
        s = V((-d.y, d.x, 0)).normalized()
        rows.append((c + s * w[i], c + V((0, 0, h[i])), c - s * w[i], w[i] < 1e-4))
    for a, b in zip(rows, rows[1:]):
        for (a0, a1, b0, b1, va, vb) in ((a[1], a[0], b[1], b[0], hi, lo), (a[2], a[1], b[2], b[1], lo, hi)):
            if a[3] and b[3]:
                continue
            if a[3]:
                p.put([a[1], b0, b1], col, [hi, va, vb])
            elif b[3]:
                p.put([a1, a0, b[1]], col, [vb, va, hi])
            else:
                p.put([a1, a0, b0, b1], col, [vb, va, va, vb])


def zigzag(R, a, b, n, amp):
    """Puntos quebrados entre a y b, sobre el piso."""
    a, b = V(a), V(b)
    s = V((-(b - a).y, (b - a).x, 0)).normalized()
    pts = [a]
    side = R.choice((-1, 1))
    for i in range(1, n):
        pts.append(a.lerp(b, i / n + R.uniform(-.06, .06)) + s * side * amp * R.uniform(.6, 1))
        side = -side
    return pts + [b]


# ---------------------------------------------------------------- rayo
def rayo():
    """Relámpago quebrado, con la punta adelante y dos ramas."""
    p = Fx(51)
    main = [(0, 3.4, .1), (.42, 2.35, -.28), (-.34, 1.75, .3), (.4, .35, -.12), (-.42, -.2, .3), (.24, -1.7, -.2), (-.14, -2.15, .14), (0, -3.6, 0)]
    cinta(p, main, [0, .2, .3, .34, .4, .4, .42, 0], [0, .12, .18, .2, .24, .24, .26, 0], E_RAYO, [.3, .45, .55, .62, .7, .8, .9, .98], lambda i, d: (0, 0, 1))
    for path, w in (([main[2], (-1.0, 1.9, .55), (-.9, 2.7, .3), (-1.5, 3.3, .7)], .2), ([main[4], (-1.05, .15, -.25), (-.95, 1.0, .05), (-1.45, 1.5, -.3)], .22),
                    ([main[3], (1.0, .75, .3), (.85, 1.5, -.05), (1.35, 2.2, .25)], .2), ([main[5], (.85, -1.2, -.6), (.75, -.55, -.35), (1.15, .0, -.75)], .18)):
        cinta(p, path, [w, w * .9, w * .6, 0], [w * .6, w * .55, w * .4, 0], E_RAYO, [.75, .6, .42, .22])
    return p


def rastro_rayo():
    """Vetas quebradas que salen del impacto, con arcos que saltan del piso."""
    p = Fx(52)
    R = p.rnd
    n = 7
    star = []
    for i in range(n * 2):
        r = R.uniform(4.3, 5.2) if i % 2 == 0 else R.uniform(1.5, 2.1)
        star.append(polar(r, i * math.pi / n, .03))
    for i in range(n * 2):
        p.put([V((0, 0, .06)), star[i], star[(i + 1) % (n * 2)]], E_QUEMA, [.05, .6, .6])
    for i in range(n):                    # centro
        a, b = (i - .5) * math.tau / n, (i + .5) * math.tau / n
        p.put([V((0, 0, .62)), polar(.62, a, .04), polar(.62, b, .04)], E_RAYO, [.98, .5, .5])
    ends = []
    for i in range(n):
        a = i * math.tau / n + R.uniform(-.08, .08)
        path = zigzag(R, polar(.25, a, .06), polar(R.uniform(5.75, 5.95), a, .04), 5, .5)
        veta(p, path, [.3, .27, .23, .19, .14, 0], [.34, .3, .26, .2, .14, .04], E_RAYO, .3, .95)
        ends.append(path)
        for k, side in ((2, 1), (3, -1)):
            b = a + side * R.uniform(.36, .44)
            veta(p, zigzag(R, path[k], polar(4.2 + k * .52, b, .04), 3, .24), [.16, .13, .09, 0], [.2, .16, .1, .04], E_RAYO, .2, .8)
    # arcos eléctricos de pie
    for i, h in ((0, 1.9), (2, 1.5), (5, 1.7)):
        a, b = ends[i][1], ends[(i + 1) % n][3]
        arc = []
        for k in range(6):
            t = k / 5
            q = a.lerp(b, t) + V((R.uniform(-.22, .22), R.uniform(-.22, .22), 0)) * (0 < k < 5)
            q.z = .1 + h * math.sin(t * math.pi) * (1.12 if k % 2 else .82)
            arc.append(q)
        cinta(p, arc, [0, .13, .16, .16, .13, 0], [0, .09, .11, .11, .09, 0], E_RAYO, [.5, .7, .95, .95, .7, .5])
    return p


# ---------------------------------------------------------------- ráfaga
def rafaga():
    """Remolino de medialunas que giran alrededor de la dirección de vuelo."""
    p = Fx(53)

    def media(a0, giro, r0, r1, y0, y1, w, n, tone):
        path, wide, thin = [], [], []
        for i in range(n):
            t = i / (n - 1)
            a = a0 + giro * t
            r = r0 + (r1 - r0) * math.sin(t * math.pi * .75)
            path.append(V((r * math.cos(a), y0 + (y1 - y0) * t, r * math.sin(a))))
            k = math.sin(t * math.pi) ** .7 if 0 < i < n - 1 else 0
            wide.append(w * k)
            thin.append(w * .22 * k)
        cinta(p, path, wide, thin, E_VIENTO, [tone + (.95 - tone) * i / (n - 1) for i in range(n)], lambda i, d: (path[i].x, 0, path[i].z))

    for k in range(3):
        a = k * math.tau / 3
        media(a, 3.3, .75, 1.45, 1.3, -1.15, .44, 9, .3)
        media(a + 1.0, 2.6, .3, .72, 2.3, -1.6, .26, 7, .5)
    return p


def rastro_rafaga():
    """Espiral de viento sobre el piso, con un remolino chico al centro y hojas."""
    p = Fx(54)
    R = p.rnd
    for k in range(5):
        a0 = k * math.tau / 5
        n = 9
        path = [polar(1.1 + 4.75 * (i / (n - 1)) ** .85, a0 + 2.1 * i / (n - 1), .03) for i in range(n)]
        w = [.62 * math.sin(math.pi * min(1, .12 + .88 * i / (n - 1))) ** .8 for i in range(n)]
        w[0], w[-1] = 0, 0
        veta(p, path, w, [.05 + .75 * q for q in w], E_VIENTO, .22, .9)
        # trazo corto entre brazos, sobre el borde
        m = [polar(5.75 + .1 * math.sin(i), a0 + 2.45 + i * .16, .03) for i in range(5)]
        veta(p, m, [0, .16, .2, .14, 0], [.04, .16, .2, .14, .04], E_VIENTO, .4, .95)
    # remolino: cinta en hélice que se abre hacia arriba
    n = 15
    path = [polar(.3 + .75 * i / (n - 1), i * .84, .12 + 2.3 * i / (n - 1)) for i in range(n)]
    w = [.24 * math.sin(math.pi * i / (n - 1)) ** .5 if 0 < i < n - 1 else 0 for i in range(n)]
    cinta(p, path, w, [q * .3 for q in w], E_VIENTO, [.35 + .6 * i / (n - 1) for i in range(n)], lambda i, d: (path[i].x, path[i].y, 0))
    for i in range(7):
        c = polar(R.uniform(2.0, 4.9), i * math.tau / 7 + .3, R.uniform(.7, 1.5))
        a = i * math.tau / 7 + 2 + R.uniform(-.4, .4)
        d = polar(.62, a, R.uniform(-.15, .3))
        s = polar(.27, a + math.pi / 2, R.uniform(-.1, .1))
        cinta(p, [c - d, c, c + d], [0, s.length, 0], [0, .05, 0], E_HOJA, [.3, .6, .9], lambda i, q, s=s: s.cross(q))
    return p


# ---------------------------------------------------------------- muro
MURO = V((12, 2, 8))                      # ancho, fondo, alto
PIEDRAS = [(.18, .82), (.22, 1), (.2, .9), (.22, .97), (.18, .78)]
HUNDIDO = 1.5


def muro_piedra(roto=False):
    """Cinco piedras que salen del piso. El origen es el centro del muro, como en WallService."""
    p = Fx(55)
    R = p.rnd
    base = -MURO.z / 2
    x = MURO.x / 2                        # al construir se gira: así la primera queda en -X
    tops = []
    for i, (fw, fh) in enumerate(PIEDRAS):
        w, h = fw * MURO.x, fh * MURO.z
        cx = x - w / 2
        x -= w
        dep = (MURO.y - (0 if i % 2 else .4)) / 2      # impares del juego, más delgadas
        hw = w / 2
        ch = .26
        tone = R.uniform(-.05, .05) - (.13 if roto else 0)

        def ring(z, kx, ky, tilt=0.0, off=0.0):
            a, b = hw * kx, dep * ky
            c = min(ch, a * .45)
            pts = [(-a + c, -b), (a - c, -b), (a, -b + c), (a, b - c), (a - c, b), (-a + c, b), (-a, b - c), (-a, -b + c)]
            return [V((cx + off + q[0], q[1], z + tilt * q[0])) for q in pts]
        top = base + h
        lean = R.uniform(-.09, .09) * (2.2 if roto else 1)
        # cada piedra son dos bloques con una junta; arriba termina desgastada hacia un lado
        k = 1.3 if roto else .75
        kx = R.uniform(.45, .6) if roto else R.uniform(.62, .78)
        off = R.choice((-1, 1)) * hw * (1 - kx) * R.uniform(.35, .85)
        zj = base + h * (.36 if i % 2 else .52)
        tj = R.uniform(-.12, .12)
        rings = [ring(base - HUNDIDO, 1, 1), ring(zj - .16, 1, 1, tj), ring(zj, .92, .86, tj), ring(zj + .16, 1, 1, tj),
                 ring(top - k, 1, 1, lean), ring(top - .1, kx, .66, lean, off)]
        p.loft(rings, E_PIEDRA, None, E_PIEDRA, None, [.12 + tone, .5 + tone, .2 + tone, .42 + tone, .62 + tone, .86 + tone])
        tops.append((cx, top - k, dep, hw, zj))
        # sello dorado en ambas caras; en la rota ya se cayeron
        if not roto:
            zc = (zj + top - k) / 2
            for f in (1, -1):
                y = -f * dep
                c = V((cx, y - f * .1, zc))
                q = [V((cx - f * .4, y - f * .004, zc)), V((cx, y - f * .004, zc - .62)), V((cx + f * .4, y - f * .004, zc)), V((cx, y - f * .004, zc + .62))]
                for k in range(4):
                    p.put([c, q[k], q[(k + 1) % 4]], E_ORO, [.8, .35 + .1 * k, .35 + .1 * k])
    # escombros al pie
    for i in range(10 if roto else 6):
        f = 1 if i % 2 else -1
        q = (R.uniform(-5.6, 5.6), f * R.uniform(1.1, 1.5), base - .05)
        sz = R.uniform(.5, .95) * (1.15 if roto else .85)
        a, zz = R.uniform(0, 3), sz * R.uniform(.5, .8)
        lo = [V(q) + polar(sz * R.uniform(.45, .62), a + k * math.pi / 2) for k in range(4)]
        hi = V(q) + V((R.uniform(-.1, .1), R.uniform(-.1, .1), zz))
        t = R.uniform(.35, .6) - (.12 if roto else 0)
        for k in range(4):
            p.put([lo[k], lo[(k + 1) % 4], hi], E_PIEDRA, [t - .1, t - .1, t + .22])
    if roto:
        for f in (1, -1):
            for i, (cx, z1, dep, hw, zj) in enumerate(tops):
                # unas bajan desde arriba y otras suben desde el piso
                z0, z1 = (base + R.uniform(.4, 2.2), z1 - .05) if i % 2 == (f > 0) else (z1 - R.uniform(.2, 1.4), base + .05)
                grieta(p, R, cx, z1, z0, dep, hw, f, R.choice((-1, 1)))
    return p


def grieta(p, R, cx, z1, z0, dep, hw, f, side):
    """Quiebre oscuro que cruza la cara de una piedra, ancho en z1 y en punta en z0, con dos ramas."""
    y = -f * (dep + .015)
    lim = hw - .32
    n = 5
    ts = [0, .16, .42, .55, .83, 1]
    # avanza en diagonal, con quiebres desparejos
    xs = [cx + side * lim * q for q in (-.75, -.2 + R.uniform(-.15, .15), -.45 + R.uniform(-.2, .2), .3 + R.uniform(-.2, .2), .1 + R.uniform(-.2, .2), .7)]
    zs = [z1 + (z0 - z1) * t for t in ts]
    ws = [.24, .2, .17, .15, .09, 0]

    def quad(a, b, wa, wb):
        q = [V((a[0] - wa, y, a[1])), V((b[0] - wb, y, b[1])), V((b[0] + wb, y, b[1])), V((a[0] + wa, y, a[1]))]
        if wb == 0:
            q = [q[0], q[1], q[3]]
        if (f < 0) != (b[1] > a[1]):
            q.reverse()
        p.put(q, E_GRIETA, .12)
    for k in range(n):
        quad((xs[k], zs[k]), (xs[k + 1], zs[k + 1]), ws[k], ws[k + 1])
    down = 1 if z0 < z1 else -1
    for k, s in ((1, 1), (3, -1)):
        quad((xs[k], zs[k]), (cx + side * s * lim * R.uniform(.7, .98), zs[k] - down * R.uniform(.5, 1.1)), .1, 0)


# ---------------------------------------------------------------- salto astral
def impulso_astral():
    """Estrella en el piso y estelas que suben. El origen es el punto entre los pies."""
    p = Fx(56)
    n = 8
    pts = []
    for i in range(n * 2):
        r = (3.5 if i % 4 == 0 else 2.7) if i % 2 == 0 else 1.25
        pts.append(polar(r, i * math.pi / n, .03))
    for i in range(n * 2):
        p.put([V((0, 0, .32)), pts[i], pts[(i + 1) % (n * 2)]], E_ASTRAL, [.95, .3, .55] if i % 2 == 0 else [.95, .4, .25])
    # estelas curvas, altas y bajas alternadas
    for i in range(n):
        a = (i + .5) * math.tau / n
        h = 4.9 if i % 2 else 3.2
        m = 6
        path = [polar(1.35 + .85 * math.sin(k / (m - 1) * 2.2), a + .55 * k / (m - 1), .1 + h * k / (m - 1)) for k in range(m)]
        cinta(p, path, [0, .26, .3, .22, .12, 0], [0, .1, .12, .09, .05, 0], E_ASTRAL, [.2, .4, .6, .78, .9, .98], lambda k, d, path=path: (path[k].x, path[k].y, 0))
    # estrellas de cuatro puntas
    for i, (r, z, s) in enumerate(((2.5, 2.0, .46), (2.75, 3.3, .36), (2.3, 4.5, .42), (2.7, 1.4, .34), (1.3, 5.3, .4))):
        a = i * 2.4
        c, o, t = polar(r, a, z), polar(1, a), polar(1, a + math.pi / 2)
        ring = []
        for k in range(8):
            q = k * math.pi / 4
            rr = s * (1 if k % 2 == 0 else .34)
            ring.append(c + t * rr * math.cos(q) + V((0, 0, rr * math.sin(q))))
        for k in range(8):
            j = (k + 1) % 8
            p.put([c + o * s * .28, ring[k], ring[j]], E_ORO, [.95, .5, .6])
            p.put([c - o * s * .28, ring[j], ring[k]], E_ORO, [.95, .6, .5])
    return p


HECHIZOS = [
    ("rayo", rayo, "luz"), ("rastro_rayo", rastro_rayo, "luz"),
    ("rafaga", rafaga, "luz"), ("rastro_rafaga", rastro_rafaga, "mate"),
    ("muro_piedra", muro_piedra, "mate"), ("muro_piedra_agrietado", lambda: muro_piedra(True), "mate"),
    ("impulso_astral", impulso_astral, "luz"),
]


def make_spells():
    sc = bpy.data.scenes[0]
    bpy.context.window.scene = sc
    col = bpy.data.collections["Modelos"]
    img = hechizos_image()
    mats = {"luz": material("HechizoLuz", img, emit=.8, rough=.9), "mate": material("HechizoMate", img, emit=.1, rough=.8)}
    res = []
    for i, (name, fn, m) in enumerate(HECHIZOS):
        ob = fn().build(name, mats[m])
        col.objects.link(ob)
        ob.location = (i * 18, -260, 0)
        ob["limite_tris"] = 500
        bpy.context.view_layer.update()
        ob.data.calc_loop_triangles()
        r = max(math.hypot(v.co.x, v.co.y) for v in ob.data.vertices)
        res.append((name, len(ob.data.loop_triangles), tuple(round(x, 2) for x in ob.dimensions), "radio", round(r, 2)))
    return res
