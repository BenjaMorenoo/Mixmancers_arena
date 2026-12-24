"""Genera las varitas, sombreros y capas cosméticas y las islas de fondo (1 unidad = 1 stud).

Se ejecuta dentro de Blender. Usa las herramientas, la paleta y los materiales de
crear_modelos.py, pero no vuelve a crear las piezas anteriores.
"""
import bpy, bmesh, math, os, random
from mathutils import Vector as V, Matrix

exec(compile(open(r"C:\Users\benja\Mixmancers_arena\models\crear_modelos.py", encoding="utf-8").read(), "crear_modelos.py", "exec"), globals())


# ---------------------------------------------------------------- herramientas
def lerp(a, b, t):
    return a + (b - a) * t


def sweep(p, pts, ra, col, n=6, rb=None, ref=(1, 0, 0), cap0=None, cap1=None, vs=None, twist=0.0):
    """Tubo por una línea de puntos; ra y rb son los radios en la dirección ref y en la otra."""
    pts = [V(q) for q in pts]
    m = len(pts)
    rb = rb or ra
    rings = []
    for i, c in enumerate(pts):
        d = (pts[min(i + 1, m - 1)] - pts[max(i - 1, 0)]).normalized()
        r = V(ref(i) if callable(ref) else ref)
        u = (r - d * r.dot(d)).normalized()
        v = d.cross(u)
        a, b = max(ra[i], 1e-7), max(rb[i], 1e-7)
        rings.append([c + u * a * math.cos(t) + v * b * math.sin(t) for t in (twist * i + math.tau * k / n for k in range(n))])
    p.loft(rings, col, cap0, cap1, None, vs or [lerp(.3, .85, i / (m - 1)) for i in range(m)])


def leaf(p, base, d, nrm, L, w, col, v0=.35, v1=.8, thick=.05, droop=0.0, ancho_en=.42):
    """Hoja cerrada con nervio central, 8 triángulos."""
    base, d = V(base), V(d).normalized()
    nrm = V(nrm)
    nrm = (nrm - d * nrm.dot(d)).normalized()
    s = d.cross(nrm)
    tip = base + d * L - nrm * droop * L
    mid = base + d * L * ancho_en
    l, r = mid - s * w / 2, mid + s * w / 2
    f, b = mid + nrm * thick, mid - nrm * thick * .3
    vm = (v0 + v1) / 2
    for a, c in ((base, r), (r, tip), (tip, l), (l, base)):
        for k, sgn in ((f, 1), (b, -1)):
            q = [a, c, k]
            n = (q[1] - q[0]).cross(q[2] - q[0])
            if n.dot(nrm) * sgn < 0:
                q = [c, a, k]
            val = lambda z: v0 if z == base else v1 if z == tip else vm + (.1 if z == f else -.12 if z == b else 0)
            p.face(q, col, 0, [min(.97, val(z)) for z in q])


def star(p, c, nrm, r, col=GOLD, thick=.05, points=5, up=(0, 0, 1), flat=False):
    c, nrm = V(c), V(nrm).normalized()
    u = V(up)
    u = (u - nrm * u.dot(nrm)).normalized()
    s = u.cross(nrm)
    rim = [c + (r if i % 2 == 0 else r * .45) * (u * math.cos(math.pi * i / points) + s * math.sin(math.pi * i / points)) for i in range(points * 2)]
    for sgn in ((1,) if flat else (1, -1)):
        for i in range(points * 2):
            q = [rim[i], rim[(i + 1) % (points * 2)], c + nrm * thick * sgn]
            if (q[1] - q[0]).cross(q[2] - q[0]).dot(nrm) * sgn < 0:
                q[0], q[1] = q[1], q[0]
            p.face(q, col, 0, [.6, .6, .95])


def moon(p, c, nrm, R, w, th, col=GOLD, a0=-215, a1=35, m=12, up=(0, 0, 1)):
    """Luna creciente abierta hacia arriba."""
    c, nrm = V(c), V(nrm).normalized()
    u = V(up)
    u = (u - nrm * u.dot(nrm)).normalized()
    s = u.cross(nrm)
    pts, ra, rb, dirs_ = [], [], [], []
    for i in range(m + 1):
        t = i / m
        a = math.radians(lerp(a0, a1, t))
        o = s * math.cos(a) + u * math.sin(a)
        k = max(.03, math.sin(math.pi * t) ** .75)
        pts.append(c + o * (R - w * k / 2))
        dirs_.append(o)
        ra.append(w * k / 2)
        rb.append(th * (.35 + .65 * k))
    sweep(p, pts, ra, col, 4, rb, lambda i: dirs_[i], col, col, [.6 + .3 * abs(2 * i / m - 1) for i in range(m + 1)])


def torus(p, c, nrm, R, r, col=GOLD, m=14):
    c = V(c)
    u, v, _ = frame(V(nrm))
    d = V(nrm).normalized()
    ring = lambda a: [c + (u * math.cos(a) + v * math.sin(a)) * (R + r * math.cos(b)) + d * r * math.sin(b) for b in (math.tau * k / 4 for k in range(4))]
    rings = [ring(math.tau * i / m) for i in range(m)]
    for i in range(m):
        a, b = rings[i], rings[(i + 1) % m]
        for k in range(4):
            q = [a[k], b[k], b[(k + 1) % 4], a[(k + 1) % 4]]
            p.face(q, col, 0, [.5 + .3 * math.sin(i)] * 4)


def gem(p, c, r, h, col, n=4):
    p.tube(V(c) - V((0, 0, h)), (0, 0, 1), [(0, 0, col), (h, r, col), (2 * h, 0, col)], n, vs=[.3, .6, .95])


# ---------------------------------------------------------------- varitas
def eje(z):
    """El mismo recorrido de la varita básica, para que mango y punta coincidan."""
    return V((.075 * math.sin(z * 3.1), .05 * math.sin(z * 4.3 + 1) - .042, z))


TOP = eje(1.62)
PUNTA = TOP + V((0, 0, .56))


def cristal_punta(p, col, r=.13):
    p.tube(PUNTA - V((0, 0, .5)), (0, 0, 1), [(0, .035, col), (.17, r, col), (.24, r, col), (.5, 0, col)], 6, vs=[.15, .5, .7, .97])


def anillo(p, z, r, h=.1, col=GOLD, n=8, c=None):
    p.tube((c or eje(z)) + V((0, 0, -h / 2)), (0, 0, 1), [(0, r * .8, col), (h / 2, r, col), (h, r * .8, col)], n, col, col, vs=[.35, .8, .95])


def vara(p, r0, r1, cols, n=15, sides=8, bump=0.0, z1=1.62, twist=0.0):
    zs = [lerp(-.42, z1, i / (n - 1)) for i in range(n)]
    sweep(p, [eje(z) for z in zs], [lerp(r0, r1, i / (n - 1)) + bump * (1 if i % 2 else -1) for i in range(n)], [cols(z) for z in zs[:-1]], sides,
          cap0=cols(-.4), vs=[.3 + .5 * i / (n - 1) + (.1 if i % 2 else 0) for i in range(n)], twist=twist)


def varita_luna():
    p = Piece(201)
    vara(p, .1, .055, lambda z: VIOLET if z < .3 else INDIGO)
    for z, r in ((.36, .14), (.62, .1), (1.28, .09)):
        anillo(p, z, r)
    anillo(p, -.42, .13)
    c = TOP + V((0, 0, .27))
    moon(p, c, (0, -1, 0), .36, .19, .07)
    cristal_punta(p, PINK, .115)
    star(p, eje(.95) + V((0, -.085, 0)), (0, -1, 0), .1, thick=.04)
    star(p, eje(.95) + V((0, .085, 0)), (0, 1, 0), .1, thick=.04)
    return p


def varita_brasa():
    p = Piece(202)
    vara(p, .12, .075, lambda z: WOOD_D if z < .3 else STONE_D, n=13, sides=6, bump=.014, twist=.22)
    for z in (.5, .82, 1.14):
        anillo(p, z, .165 - z * .035, .08, ORANGE, 8)
    anillo(p, .32, .15, .12)
    anillo(p, -.42, .15, .1)
    anillo(p, 1.6, .13, .12, GOLD, 8, TOP)
    n = 6
    for k in range(n):                      # lenguas de fuego alrededor del cristal
        a = math.tau * k / n + .3
        o = V((math.cos(a), math.sin(a), 0))
        s = V((-math.sin(a), math.cos(a), 0))
        h = .52 if k % 2 == 0 else .36
        out = .27 if k % 2 == 0 else .33
        prof = [(.06, 0, .05), (out * .8, h * .28, .075), (out, h * .58, .055), (out * .82, h * .84, .028), (out * 1.02, h, .002)]
        pts = [TOP + o * r + s * .1 * (z / h) + V((0, 0, z)) for r, z, _ in prof]
        sweep(p, pts, [w * .55 for *_, w in prof], [RED, RED, ORANGE, ORANGE], 4, [w * 1.15 for *_, w in prof], tuple(o), None, ORANGE, [.35, .7, .5, .75, .97])
    cristal_punta(p, ORANGE)
    return p


def varita_raiz():
    p = Piece(203)
    vara(p, .1, .06, lambda z: WOOD_D if z < .3 else WOOD, n=13, bump=.01)
    # raíz enroscada
    m = 22
    zs = [lerp(-.36, 1.5, i / m) for i in range(m + 1)]
    fr = [i * .52 for i in range(m + 1)]
    r = [lerp(.115, .07, i / m) for i in range(m + 1)]
    sweep(p, [eje(z) + V((math.cos(a) * q, math.sin(a) * q, 0)) for z, a, q in zip(zs, fr, r)], [.012] + [.036] * (m - 1) + [.02], MOSS, 5,
          cap0=MOSS, cap1=MOSS, vs=[.4 + .25 * math.sin(i) for i in range(m + 1)])
    # ramas que sujetan el cristal
    for k, (a, h, out) in enumerate(((.3, .56, .3), (1.6, .45, .27), (2.95, .5, .32))):
        o = V((math.cos(a), math.sin(a), 0))
        prof = [(0, -.1, .055), (out * .7, .08, .045), (out, .26, .034), (out * .8, .42 * h / .5, .022), (out * 1.1, h - .03, .005)]
        pts = [TOP + o * q + V((0, 0, z)) for q, z, _ in prof]
        sweep(p, pts, [w for *_, w in prof], WOOD, 5, ref=tuple(o), cap1=WOOD, vs=[.4, .5, .6, .7, .85])
        leaf(p, pts[2], o + V((0, 0, .5)), V((0, 0, 1)) - o * .3, .24, .13, GREEN, .45, .9, .03)
    # ramita lateral con hojas
    b = eje(.95)
    d = V((.85, -.3, .75)).normalized()
    sweep(p, [b, b + d * .2, b + d * .34 + V((0, 0, .06))], [.04, .026, .006], WOOD, 5, ref=(0, 1, 0), cap1=WOOD)
    for t, q in ((.2, V((.6, -.9, .3))), (.27, V((.5, .8, .4))), (.36, V((.7, -.1, .8)))):
        leaf(p, b + d * t, q, V((-.3, 0, 1)), .24, .14, GREEN if t != .27 else MOSS, .5, .95, .03)
    anillo(p, -.42, .13, .1, WOOD_D)
    cristal_punta(p, GREEN)
    return p


def varita_astrolabio():
    p = Piece(204)
    prof = [(-.45, .09, GOLD), (-.38, .14, GOLD), (-.31, .1, WOOD_D), (.27, .09, GOLD), (.29, .14, GOLD), (.4, .14, GOLD), (.42, .1, BLUE), (.84, .092, GOLD), (.86, .118, GOLD), (.94, .118, GOLD), (.96, .078, BLUE),
            (1.32, .07, GOLD), (1.34, .095, GOLD), (1.42, .095, GOLD), (1.44, .055, GOLD), (1.62, .045, GOLD), (1.7, .08, GOLD)]
    n = 10
    rings, vs = [], []
    for i, (z, r, _) in enumerate(prof):
        c = eje(z) if z < 1.62 else TOP + V((0, 0, z - 1.62))
        rings.append([c + V((r * math.cos(a), r * math.sin(a), 0)) for a in (math.tau * k / n for k in range(n))])
        vs.append(.35 + .3 * (z + .45) / 2.1 + (.25 if i % 2 else 0))
    p.loft(rings, [c for *_, c in prof], GOLD, GOLD, None, vs)
    c = PUNTA - V((0, 0, .29))
    torus(p, c, (.25, 1, .1), .27, .024)
    torus(p, c, (1, -.35, .45), .235, .022)
    torus(p, c, (.1, -.2, 1), .325, .024)
    for a, col in ((.6, RED), (2.9, CYAN), (4.6, PINK)):      # planetas
        u, v, _ = frame(V((.1, -.2, 1)))
        gem(p, c + .325 * (u * math.cos(a) + v * math.sin(a)), .06, .06, col, 5)
    cristal_punta(p, CYAN, .1)
    return p


# ---------------------------------------------------------------- sombreros
def base_sombrero(p, R, wave, spine, cols, svs, brim_top, brim_low, trim, axis="X", sgn=-1, n=18):
    """Mismo hueco interior y mismo origen que sombrero_mago."""
    A = [math.tau * k / n for k in range(n)]
    rim = lambda r, dz: [V((r * math.cos(a), r * math.sin(a), dz + (max(r, .66) - .66) ** 1.4 * wave(a))) for a in A]
    mid = lerp(.7, R, .5)
    p.loft([rim(.42, .5), rim(.64, .05), rim(mid, -.06), rim(R - .06, -.05), rim(R, 0), rim(R - .06, .05), rim(mid, .05), rim(.74, .05)],
           [brim_low] * 3 + [trim] * 2 + [brim_top] * 2, brim_low, None, None, [.1, .25, .4, .6, .85, .55, .42, .3])
    rings = []
    for c, r, tilt in spine:
        m = Matrix.Rotation(sgn * tilt, 3, axis)
        rings.append([V(c) + m @ V((r * math.cos(a), r * math.sin(a), 0)) for a in A])
    p.loft(rings, cols, None, None, None, svs)


def sombrero_bosque():
    p = Piece(211)
    spine = [((0, 0, .05), .74, 0), ((0, 0, .3), .73, 0), ((0, 0, .32), .69, 0), ((.02, 0, .68), .63, .06), ((.03, 0, .74), .56, .1), ((.1, 0, 1.06), .5, .25), ((.14, 0, 1.12), .43, .35),
             ((.36, 0, 1.4), .33, .8), ((.44, 0, 1.44), .28, 1.0), ((.72, .02, 1.44), .19, 1.6), ((.95, .04, 1.24), .1, 2.2), ((1.04, .06, .98), 1e-7, 2.7)]
    base_sombrero(p, 1.8, lambda a: -.1 - .2 * math.cos(2 * a) + .05 * math.sin(3 * a), spine, [WOOD_D, WOOD_D] + [GREEN] * 9, [.5, .85, .4, .55, .35, .62, .42, .68, .5, .78, .85, .95], GREEN, WOOD_D, WOOD, "Y", 1)
    # pluma al costado, hacia atrás
    b = V((-.7, -.1, .2))
    pts = [b, b + V((-.12, .18, .4)), b + V((-.24, .5, .78)), b + V((-.3, .92, 1.0)), b + V((-.28, 1.3, 1.02))]
    sweep(p, pts, [.03, .15, .19, .14, .004], [PAPER, ORANGE, ORANGE, RED], 4, [.02, .03, .03, .025, .004], lambda i: (0, -.75, .65), None, RED, [.6, .6, .85, .8, .6])
    # hojas sobre la cinta
    for a, d, col in ((-2.75, (-.35, -.6, .7), MOSS), (-2.55, (.2, -.7, .55), GREEN), (-2.95, (-.8, -.1, .5), GREEN)):
        o = V((math.cos(a), math.sin(a), 0))
        leaf(p, o * .72 + V((0, 0, .16)), V(d), o, .46, .25, col, .55, .97, .05)
    # hongos sobre el ala
    for x, y, s in ((.72, -.72, 1), (.98, -.5, .68), (.5, -.98, .55)):
        r = math.hypot(x, y)
        a = math.atan2(y, x)
        z = .05 + (r - .66) ** 1.4 * (-.1 - .2 * math.cos(2 * a) + .05 * math.sin(3 * a))
        p.tube((x, y, z - .06), (.08, -.05, 1), [(0, .075 * s, PAPER), (.06 + .22 * s, .06 * s, RED), (.05 + .2 * s, .2 * s, RED), (.06 + .32 * s, .15 * s, RED), (.06 + .4 * s, 0, RED)], 7, vs=[.4, .75, .35, .75, .97])
    return p


def sombrero_astral():
    p = Piece(212)
    spine = [((0, 0, .05), .74, 0), ((0, 0, .26), .72, 0), ((0, 0, .28), .67, 0), ((0, .0, .8), .52, 0), ((0, .02, 1.3), .39, .06), ((0, .02, 1.33), .43, .06), ((0, .03, 1.42), .43, .1), ((0, .04, 1.45), .35, .12),
             ((0, .16, 1.88), .25, .5), ((0, .42, 2.2), .19, 1.1), ((0, .76, 2.27), .145, 1.75), ((0, 1.02, 2.08), .11, 2.6), ((0, 1.0, 1.82), .075, 3.5), ((0, .82, 1.74), 1e-7, 4.3)]
    base_sombrero(p, 1.6, lambda a: .24 * math.cos(2 * a) + .04, spine, [GOLD, GOLD, INDIGO, INDIGO, GOLD, GOLD, GOLD] + [INDIGO] * 6, [.45, .75, .5, .7, .85, .5, .9, .6, .75, .85, .9, .93, .95, .97], INDIGO, BLUE, GOLD)
    # luna al frente y estrellas en el cono
    moon(p, (0, -.66, .62), (0, -1, .28), .22, .12, .05, m=10)
    star(p, (0, -.63, .68), (0, -1, .28), .085, CYAN, .05)
    for a, z, r in ((.25, .75, .13), (1.35, .95, .11), (2.7, .72, .13), (4.2, 1.1, .09), (5.3, 1.12, .1), (1.9, .55, .09)):
        q = lerp(.67, .39, (z - .28) / 1.02)
        o = V((math.cos(a), math.sin(a), .27))
        star(p, V((math.cos(a) * q, math.sin(a) * q + .01, z)), o, r, GOLD, .045)
    # estrella que cuelga de la punta enroscada
    c = V((0, .82, 1.74))
    sweep(p, [c + V((0, 0, .03)), c + V((0, 0, -.12))], [.014, .014], GOLD, 4)
    star(p, c + V((0, 0, -.27)), (.8, .6, 0), .18, GOLD, .06)
    return p


# ---------------------------------------------------------------- capas
class Capa:
    """Misma caída y mismo origen (la nuca) que capa_corta."""

    def __init__(self, p, largo, ancho=(.92, 1.28), freq=9.5, fold=.1, nx=18, nz=9):
        self.p, self.H, self.w, self.q, self.fold, self.nx, self.nz = p, largo, ancho, freq, fold, nx, nz

    def at(self, s, t, off=0.0):
        w = lerp(*self.w, t)
        y = .1 + .34 * t ** 1.3 + self.fold * t ** .8 * math.cos(s * self.q) - .42 * abs(s) ** 2.6 * (1 - .55 * t)
        return V((s * w, y + off, -self.H(s) * t - .1 * abs(s) ** 3 * (1 - t)))

    def normal(self, s, t):
        a = self.at(min(1, s + .05), t) - self.at(max(-1, s - .05), t)
        b = self.at(s, min(1, t + .05)) - self.at(s, max(0, t - .05))
        n = a.cross(b).normalized()
        return n if n.y > 0 else -n

    def tela(self, outer, inner, trim, borde=True):
        p, nx, nz = self.p, self.nx, self.nz
        S = [i / nx * 2 - 1 for i in range(nx + 1)]
        out = [[self.at(s, k / nz, .06) for s in S] for k in range(nz + 1)]
        inn = [[self.at(s, k / nz) for s in S] for k in range(nz + 1)]
        sh = lambda i, k: .78 - .4 * k / nz + .13 * math.cos(S[i] * self.q) * min(1, k / 3)
        for k in range(nz):
            iv, iw = .6 - .4 * k / nz, .6 - .4 * (k + 1) / nz
            for i in range(nx):
                t = borde and (k == nz - 1 or i in (0, nx - 1))
                add = .15 if t else 0
                p.face([out[k + 1][i + 1], out[k + 1][i], out[k][i], out[k][i + 1]], trim if t else outer, 0, [min(.97, z + add) for z in (sh(i + 1, k + 1), sh(i, k + 1), sh(i, k), sh(i + 1, k))])
                p.face([inn[k][i], inn[k + 1][i], inn[k + 1][i + 1], inn[k][i + 1]], inner, 0, [iv, iw, iw, iv])
            p.face([inn[k][0], out[k][0], out[k + 1][0], inn[k + 1][0]], trim, 0, [.7] * 4)
            p.face([inn[k][nx], inn[k + 1][nx], out[k + 1][nx], out[k][nx]], trim, 0, [.7] * 4)
        for i in range(nx):
            p.face([inn[nz][i], out[nz][i], out[nz][i + 1], inn[nz][i + 1]], trim, 0, [.4] * 4)
            p.face([inn[0][i], inn[0][i + 1], out[0][i + 1], out[0][i]], trim, 0, [.8] * 4)

    def cuello(self, alto, outer, inner, trim, m=12, f=1.22):
        p = self.p
        prof = []
        for i in range(m + 1):
            a = math.pi * i / m
            cx, cy, h = -math.cos(a), math.sin(a), alto(abs(math.cos(a)))
            prof.append((V((cx * .56, cy * .36 - .2, -.06)), V((cx * .56 * f, cy * .36 * f - .2, h)), V((cx * .63 * f, cy * .43 * f - .2, h)), V((cx * .64, cy * .44 - .2, -.06))))
        for a, b in zip(prof, prof[1:]):
            p.face([a[0], b[0], b[1], a[1]], inner, 0, [.7, .7, .3, .3])
            p.face([a[1], b[1], b[2], a[2]], trim, 0, [.85] * 4)
            p.face([a[2], b[2], b[3], a[3]], outer, 0, [.4, .4, .85, .85])
            p.face([a[3], b[3], b[0], a[0]], outer, 0, [.2] * 4)
        p.face(list(prof[0])[::-1], trim, 0, [.7] * 4)
        p.face(list(prof[m]), trim, 0, [.7] * 4)


def capa_astral():
    p = Piece(221)
    # dos colas en punta con un corte al centro
    c = Capa(p, lambda s: 1.3 + .78 * max(0, 1 - abs(abs(s) - .56) / .56) ** .9 - .05 * abs(s), (.92, 1.34), 6.5, .08, 20, 10)
    c.tela(INDIGO, BLUE, GOLD)
    c.cuello(lambda k: .2 + .4 * k ** 4, INDIGO, BLUE, GOLD, 12, 1.3)
    luna = c.at(0, .5, .1)
    moon(p, luna, c.normal(0, .5), .34, .17, .05, up=(.25, 0, 1))
    star(p, luna + V((.04, .02, .06)), c.normal(0, .5), .12, CYAN, .05)
    for s, t, r in ((-.6, .22, .11), (.55, .3, .13), (-.62, .55, .14), (.6, .62, .1), (-.42, .8, .1), (.42, .84, .12), (.12, .14, .08)):
        star(p, c.at(s, t, .075), c.normal(s, t), r, GOLD, .045)
    for s in (-1, 1):                    # broches de estrella
        q = V((s * .6, -.27, 0))
        star(p, q, (0, -1, 0), .19, GOLD, .08)
        p.tube(q + V((0, -.05, 0)), (0, -1, 0), [(0, .07, CYAN), (.08, 0, CYAN)], 6, vs=[.5, .95])
    return p


def capa_bosque():
    p = Piece(222)
    c = Capa(p, lambda s: 1.62, (.9, 1.2), 7, .06, 12, 6)
    c.tela(WOOD_D, WOOD_D, WOOD_D, False)
    rows = [(.78, 7, [RED, ORANGE], .62), (.61, 6, [ORANGE, RED], .62), (.44, 7, [MOSS, ORANGE], .6), (.27, 6, [GREEN, MOSS], .58), (.1, 7, [GREEN, MOSS], .56), (-.02, 6, [GREEN, GREEN], .5)]
    for j, (t, n, cols, L) in enumerate(rows):       # de abajo hacia arriba, como tejas
        for i in range(n):
            s = lerp(-.88, .88, i / (n - 1)) if n == 7 else lerp(-.74, .74, i / (n - 1))
            t = max(t, 0)
            nr = c.normal(s, t)
            b = c.at(s, t, .085 + .012 * (i % 2) + .008 * j)
            d = c.at(s, min(1, t + .1)) - c.at(s, t)
            d = (d.normalized() + V((s * .18 + p.jit(.07), .16, 0))).normalized()
            L2 = min(L * p.rnd.uniform(.94, 1.1), (b.z + 2.05) / max(.3, -d.z))
            leaf(p, b, d, nr, L2, .43, cols[(i + j) % 2] if p.rnd.random() < .85 else cols[0], .36 + p.jit(.06), .88, .055, .02, .5)
    c.cuello(lambda k: .12 + .1 * k, MOSS, WOOD_D, MOSS, 10)
    for i in range(7):                    # hojas paradas en el cuello
        a = math.pi * (i + .0) / 6
        o = V((-math.cos(a), math.sin(a) * .8, 0))
        leaf(p, V((-math.cos(a) * .66, math.sin(a) * .47 - .2, .0)), V((0, 0, 1)) + o * .45, o, .5 if i in (0, 6) else .4, .32, [GREEN, MOSS][i % 2], .45, .92, .05)
    for s in (-1, 1):                    # broches de bellota
        q = V((s * .6, -.26, .02))
        p.tube(q + V((0, 0, .1)), (0, 0, -1), [(0, .06, WOOD), (.03, .13, WOOD), (.1, .13, ORANGE), (.2, .1, ORANGE), (.3, 0, ORANGE)], 7, WOOD, vs=[.8, .7, .5, .75, .95])
    return p


# ---------------------------------------------------------------- islas
def merge(p, src, M):
    """Agrega otra pieza ya construida, con sus tonos."""
    zs = [q.z for f in src.f for q in f[0]]
    z0, h = min(zs), max(zs) - min(zs)
    lo, hi = src.vrange
    for pts, col, dv, vs in src.f:
        p.f.append(([M @ q for q in pts], col, 0, vs or [min(.97, max(.03, lo + (hi - lo) * (q.z - z0) / h + dv)) for q in pts]))


def at(x, y, z=0.0, rz=0.0, s=1.0, rx=0.0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(rx, 4, "X") @ Matrix.Scale(s, 4)


def isla(p, R, depth, n, plano=.6):
    """Cuerpo de roca con pasto arriba. La superficie queda en z = 0."""
    r = p.rnd
    f1, f2, f3 = (r.uniform(0, 6) for _ in range(3))
    A = [-math.tau * k / n for k in range(n)]
    rho = [R * (1 + .12 * math.sin(2 * a + f1) + .08 * math.sin(3 * a + f2) + .04 * math.sin(7 * a + f3)) for a in A]
    off = V((r.uniform(-.1, .1) * R, r.uniform(-.1, .1) * R, 0))
    # (fracción del radio, altura, columna siguiente, tono, desorden)
    H = depth
    prof = [(0, 0, MOSS, .74, 0), (plano * .55, 0, MOSS, .74, .03), (plano, 0, MOSS, .7, .03), (.86, -.012 * R, MOSS, .64, .04), (1.0, -.05 * R, MOSS, .5, .015), (1.0, -.1 * R, STONE_D, .24, .03),
            (.93, -.11 * R, STONE_L, .5, .02), (.9, -.2 * H, STONE, .56, .05), (.8, -.27 * H, STONE_D, .5, .05), (.82, -.33 * H, STONE, .5, .06), (.62, -.47 * H, STONE_L, .44, .07), (.5, -.58 * H, STONE_D, .4, .07),
            (.5, -.63 * H, STONE, .42, .07), (.3, -.78 * H, STONE, .36, .06), (.16, -.9 * H, STONE_D, .3, .04), (0, -H, 0, .15, 0)]
    rings = []
    for fr, z, _, _, j in prof:
        t = min(1, max(0, -z / H))
        ring = []
        for a, q in zip(A, rho):
            rr = lerp(q, R, t * .5) * fr * (1 + r.uniform(-j, j) * 1.4)
            zz = z + (r.uniform(-1, 1) * .035 * H if 7 <= len(rings) < 14 else 0)
            ring.append(V((rr * math.cos(a), rr * math.sin(a), zz)) + off * t ** 1.5)
        rings.append(ring)
    for k in range(len(prof) - 1):
        a, b = rings[k], rings[k + 1]
        va, vb, col = prof[k][3], prof[k + 1][3], prof[k][2]
        for i in range(n):
            q = (i + 1) % n
            j = r.uniform(-.06, .06)
            c = STONE_L if col == STONE and r.random() < .2 else col
            if k == 0:
                p.face([a[0], b[q], b[i]], c, 0, [va, vb, vb])
            elif k == len(prof) - 2:
                p.face([a[i], a[q], b[0]], c, 0, [va + j, va + j, vb + j])
            else:
                # dos triángulos, para que la roca se vea tallada
                vv = [va + j, va + j, vb + j, vb + j]
                if k < 6:
                    p.face([a[i], a[q], b[q], b[i]], c, 0, vv)
                else:
                    p.face([a[i], a[q], b[q]], c, 0, [va + j, va + j, vb + j])
                    p.face([a[i], b[q], b[i]], c, 0, [va + j + .05, vb + j + .05, vb + j + .05])
    return rho


def colgantes(p, R, H, k):
    """Puntas de roca por debajo."""
    r = p.rnd
    for i in range(k):
        a = i * 2.4 + r.uniform(-.3, .3)
        q = R * r.uniform(.3, .58)
        L = H * r.uniform(.3, .46)
        w = R * r.uniform(.12, .19)
        o = V((math.cos(a), math.sin(a), 0))
        p.tube(o * q + V((0, 0, -.42 * H)), V((o.x * .12, o.y * .12, -1)), [(0, w * 1.15, STONE), (L * .45, w * .8, STONE_D), (L * .55, w * .62, STONE), (L, 0, STONE)], 7, vs=[.5, .4, .42, .2], twist=r.uniform(0, 1))


def flotantes(p, R, k, z0, z1):
    """Rocas sueltas alrededor."""
    r = p.rnd
    for i in range(k):
        a = i * math.tau / k + r.uniform(-.3, .3)
        c = V((math.cos(a), math.sin(a), 0)) * R * r.uniform(1.2, 1.38) + V((0, 0, r.uniform(z0, z1)))
        s = R * r.uniform(.05, .11)
        p.tube(c, (r.uniform(-.2, .2), r.uniform(-.2, .2), 1), [(-s * 1.5, 0, STONE_D), (-s * .3, s * .8, STONE), (s * .4, s, MOSS if s > R * .08 else STONE_L), (s * .6, s * .8, MOSS)], 6, None, MOSS if s > R * .08 else STONE_L, vs=[.2, .45, .6, .62])


def copa(p, c, r, col):
    """Bola de follaje irregular."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1)
    for v in bm.verts:
        v.co *= p.rnd.uniform(.88, 1.1)
        v.co = V((v.co.x * r, v.co.y * r, v.co.z * r * .72)) + V(c)
    for f in bm.faces:
        j = p.jit(.05)
        p.face([v.co.copy() for v in f.verts], col, 0, [min(.95, max(.1, .5 + .34 * (v.co.z - c[2]) / (r * .72) + j)) for v in f.verts])
    bm.free()


def arbol(p, x, y, h, rz=0.0, col=PINK):
    """Árbol torcido de copas planas."""
    m = at(x, y, 0, rz, h / 10)
    n0 = len(p.f)
    sweep(p, [(0, 0, -.6), (.1, 0, 1.2), (.7, .1, 3.2), (.5, .2, 5.2), (1.2, .1, 7.4)], [1.15, .75, .55, .46, .3], WOOD_D, 7, vs=[.3, .5, .6, .7, .8])
    sweep(p, [(.6, .15, 4.0), (-1.0, .3, 5.4), (-2.3, .2, 6.3)], [.36, .28, .16], WOOD_D, 5, ref=(0, 1, 0), vs=[.55, .65, .75])
    sweep(p, [(.6, .2, 5.4), (1.9, -.9, 6.2), (2.9, -1.5, 6.7)], [.3, .22, .14], WOOD_D, 5, ref=(0, 1, 0), vs=[.6, .7, .8])
    copa(p, (1.1, .1, 8.4), 2.7, col)
    copa(p, (-2.5, .2, 6.9), 1.9, col)
    copa(p, (3.2, -1.6, 7.2), 1.7, col)
    for f in p.f[n0:]:
        for i, q in enumerate(f[0]):
            f[0][i] = m @ q


def cristales(p, x, y, s, col, k=4):
    for i in range(k):
        a = i * 2.2 + x
        o = V((math.cos(a), math.sin(a), 0))
        d = V((0, 0, 1)) + o * (.12 if i == 0 else .55)
        p.crystal(V((x, y, -.3)) + o * (0 if i == 0 else s * .22), d, s * (1 if i == 0 else p.rnd.uniform(.4, .65)), s * (.17 if i == 0 else .11), col)


def losas(p, pts):
    for x, y, s in pts:
        a = p.rnd.uniform(0, 3)
        c = [(x + s * (q * math.cos(a) - w * math.sin(a)), y + s * (q * math.sin(a) + w * math.cos(a)), z) for z in (-.2, .22) for w in (-.5, .5) for q in (-.6, .6)]
        p.hexa(c, p.rnd.choice([STONE, STONE_L]), "f", zn=None)


def fijar(p):
    """Convierte los tonos que dependen de la altura en tonos fijos por pieza."""
    for i, (pts, col, dv, vs) in enumerate(p.f):
        if vs is None:
            z = [q.z for q in pts]
            p.f[i] = (pts, col, 0, [min(.95, max(.05, .45 + .16 * (q - min(z)) / max(1e-6, max(z) - min(z)) + dv)) for q in z])


def isla_chica():
    p = Piece(231)
    isla(p, 13, 18, 22)
    colgantes(p, 13, 18, 5)
    flotantes(p, 13, 4, -10, -2)
    arbol(p, -2.5, 1.5, 11, .4)
    merge(p, columna(1), at(5.2, -3.2, -.1, .3, .72))
    cristales(p, 3.4, 5.6, 4.2, CYAN)
    losas(p, ((1.2, -4.2, 2), (-1.4, -5.6, 1.7), (3, -7, 1.6)))
    for a, z in ((1.0, -5), (3.6, -6.5)):
        p.crystal((8.3 * math.cos(a), 8.3 * math.sin(a), z), (math.cos(a), math.sin(a), -.7), 5, .9, CYAN)
    fijar(p)
    return p


def isla_mediana():
    p = Piece(232)
    isla(p, 22, 27, 30)
    colgantes(p, 22, 27, 7)
    flotantes(p, 22, 6, -14, 0)
    merge(p, arco(1), at(-1, 1, -.1, .15, 1.15))
    merge(p, columna(0), at(-13, -3, -.1, .2, .85))
    merge(p, columna(1), at(12.5, -4.5, -.1, 2, .9))
    arbol(p, 10, 8, 13, 2.2)
    cristales(p, -9, 8.5, 6.5, PINK, 5)
    cristales(p, 3, -11.5, 3.6, PINK, 3)
    losas(p, ((-.5, -3, 2.6), (.6, -6, 2.3), (-1.2, -9, 2.5), (.2, 5, 2.4), (1.4, 8.4, 2.2)))
    for x, y, s in ((-6, -9, 1.8), (8, -9, 1.5), (-12, 3, 1.4)):
        p.rubble((x, y, -.1), s)
    for a, z in ((.6, -8), (2.9, -10), (4.6, -7)):
        p.crystal((14.5 * math.cos(a), 14.5 * math.sin(a), z), (math.cos(a), math.sin(a), -.8), 8, 1.4, PINK)
    fijar(p)
    return p


def observatorio(p, cx, cy):
    """Torre redonda con media cúpula; el resto se derrumbó."""
    n = 20
    R, Ri = 10.0, 9.0
    C = V((cx, cy, 0))
    P = lambda r, a, z: C + V((r * math.cos(a), r * math.sin(a), z))
    A = [math.tau * k / n for k in range(n + 1)]
    top = [11.0] * 21
    # el frente (-Y, segmentos 11 a 19) está roto; la puerta queda en los segmentos 14 y 15
    for k, h in zip(range(11, 20), (9.6, 7.8, 8.6, 6.4, 5.2, 4.4, 5.8, 7.6, 9.2)):
        top[k] = h
    top[20] = top[0]
    puerta = (14, 15)

    def cara(q, ref, col, vs, hacia=1):
        nn = (q[1] - q[0]).cross(q[2] - q[0])
        if nn.dot(sum(q, V()) / len(q) - ref) * hacia < 0:
            q, vs = q[::-1], vs[::-1]
        p.face(q, col, 0, vs)

    for k in range(n):
        a, b = A[k], A[k + 1]
        j = p.jit(.05)
        if k in puerta:
            continue
        eje_ = C + V((0, 0, 4))
        ht0, ht1 = top[k], top[k + 1]
        zs = [(-.3, R + .7), (1.0, R + .7), (1.3, R)]
        mid = [(5.0, R)]
        for (z0, r0), (z1, r1) in zip(zs, zs[1:]):
            q = [P(r0, a, z0), P(r0, b, z0), P(r1, b, z1), P(r1, a, z1)]
            cara(q, V((cx, cy, z0 - 3 if z1 - z0 < .5 else z0)), STONE_D, [.45 + j, .45 + j, .6 + j, .6 + j])
        m0, m1 = min(5.0, ht0 * .6), min(5.0, ht1 * .6)
        cara([P(R, a, 1.3), P(R, b, 1.3), P(R, b, m1), P(R, a, m0)], eje_, STONE if k % 2 else STONE_L, [.42 + j, .42 + j, .55 + j, .55 + j])
        cara([P(R, a, m0), P(R, b, m1), P(R, b, ht1), P(R, a, ht0)], eje_, STONE_L if k % 3 == 0 else STONE, [.5 + j, .5 + j, .68 + j, .68 + j])
        cara([P(Ri, a, 0), P(Ri, b, 0), P(Ri, b, ht1), P(Ri, a, ht0)], eje_, STONE_D, [.35, .35, .6, .6], -1)
        cara([P(R, a, ht0), P(R, b, ht1), P(Ri, b, ht1), P(Ri, a, ht0)], C + V((0, 0, -50)), STONE_L, [.7] * 4)
    for k, s in ((14, 1), (16, -1)):      # jambas de la puerta
        a = A[k]
        q = [P(Ri, a, -.3), P(R + .7, a, -.3), P(R + .7, a, 1.0), P(R, a, 1.3), P(R, a, top[k]), P(Ri, a, top[k])]
        cara(q, P(9.5, a - s * .1, 3), GOLD, [.6] * 6)
    # cornisa dorada y cúpula sobre la parte entera (segmentos 0 a 10)
    for k in range(0, 10):
        a, b = A[k], A[k + 1]
        pr = [(R, 10.4), (R + .6, 10.7), (R + .6, 11.3), (R - .3, 11.5)]
        for (r0, z0), (r1, z1) in zip(pr, pr[1:]):
            cara([P(r0, a, z0), P(r0, b, z0), P(r1, b, z1), P(r1, a, z1)], C + V((0, 0, 11)) + V((math.cos((a + b) / 2), math.sin((a + b) / 2), 0)) * 9.8, GOLD, [.5, .5, .85, .85])
    for a, k in ((A[0], -1), (A[10], 1)):
        q = [P(R, a, 10.4), P(R + .6, a, 10.7), P(R + .6, a, 11.3), P(R - .3, a, 11.5)]
        cara(q, P(R, a - k * .1, 11), GOLD, [.6] * 4)
    m = 6
    D, Di = 9.6, 8.9
    S = lambda r, a, t: C + V((r * math.cos(t) * math.cos(a), r * math.cos(t) * math.sin(a), 11.3 + r * math.sin(t)))
    T = [math.pi / 2 * i / m for i in range(m)] + [math.pi / 2 * .97]
    fin = [(0, 10), (0, 10), (1, 10), (1, 9), (2, 9), (3, 8)]      # segmentos que quedan en cada piso
    vivo = lambda k, i: 0 <= i < m and fin[i][0] <= k < fin[i][1]
    cen = C + V((0, 0, 11.3))
    for i in range(m):
        for k in range(*fin[i]):
            a, b, t, u = A[k], A[k + 1], T[i], T[i + 1]
            col = GOLD if k % 3 == 2 else VIOLET
            v0, v1 = .4 + .08 * i, .48 + .08 * i
            cara([S(D, a, t), S(D, b, t), S(D, b, u), S(D, a, u)], cen, col, [v0, v0, v1, v1])
            cara([S(Di, a, t), S(Di, b, t), S(Di, b, u), S(Di, a, u)], cen, INDIGO, [v0, v0, v1, v1], -1)
            med = S(9.2, (a + b) / 2, (t + u) / 2)
            if not vivo(k - 1, i):
                cara([S(D, a, t), S(D, a, u), S(Di, a, u), S(Di, a, t)], med, GOLD, [.7] * 4)
            if not vivo(k + 1, i):
                cara([S(D, b, t), S(D, b, u), S(Di, b, u), S(Di, b, t)], med, GOLD, [.7] * 4)
            if not vivo(k, i + 1):
                cara([S(D, a, u), S(D, b, u), S(Di, b, u), S(Di, a, u)], med, GOLD, [.8] * 4)
    # piso interior y telescopio asomando
    p.tube(C + V((0, 0, -.1)), (0, 0, 1), [(0, 8.95, STONE_L), (.35, 8.95, STONE_L)], 20, None, STONE_L, vs=[.4, .55])
    p.tube(C + V((0, 0, .25)), (0, 0, 1), [(0, 3.6, GOLD), (3.2, 3.2, GOLD)], 8, None, STONE, vs=[.4, .7])
    merge(p, telescopio(0), Matrix.Translation(C + V((0, 0, 3.45))) @ Matrix.Rotation(.1, 4, "Z") @ Matrix.Scale(1.25, 4))


def isla_grande():
    p = Piece(233)
    isla(p, 31, 36, 32, .7)
    colgantes(p, 31, 36, 9)
    flotantes(p, 31, 7, -18, 2)
    observatorio(p, 1, 5)
    merge(p, columna(0), at(-14.5, -11, -.1, .2, .8))
    merge(p, columna(1), at(-5.5, -17, -.1, .9, .8))
    arbol(p, 19, -5, 14, 1.0)
    cristales(p, 12, -15, 7.5, PINK, 5)
    cristales(p, -19, 3, 6, CYAN, 4)
    losas(p, ((.6, -8.6, 3), (-.6, -12, 2.8), (1.2, -15.4, 3), (0, -19, 2.8)))
    for x, y, s in ((5, -9.5, 2.4), (8.5, -8, 1.7), (-6, -9, 2.0), (-9, -7.5, 1.4), (4, -13, 1.3)):
        p.rubble((x, y, -.1), s, p.rnd.choice([STONE, STONE_L]))
    for a, z, col in ((.5, -11, PINK), (2.2, -14, CYAN), (4.0, -10, PINK), (5.3, -15, CYAN)):
        p.crystal((20 * math.cos(a), 20 * math.sin(a), z), (math.cos(a), math.sin(a), -.8), 11, 1.9, col)
    fijar(p)
    return p


# ---------------------------------------------------------------- todo
NUEVAS = [
    ("varita_luna", varita_luna, "Varita", 1500), ("varita_brasa", varita_brasa, "Varita", 1500), ("varita_raiz", varita_raiz, "Varita", 1500), ("varita_astrolabio", varita_astrolabio, "Varita", 1500),
    ("sombrero_bosque", sombrero_bosque, "Cosmeticos", 1500), ("sombrero_astral", sombrero_astral, "Cosmeticos", 1500),
    ("capa_bosque", capa_bosque, "Cosmeticos", 2000), ("capa_astral", capa_astral, "Cosmeticos", 2000),
    ("isla_chica", isla_chica, "Arena", 4000), ("isla_mediana", isla_mediana, "Arena", 4000), ("isla_grande", isla_grande, "Arena", 4000),
]


def make_new():
    col = bpy.data.collections["Modelos"]
    res = []
    x = 0
    for name, fn, mat, lim in NUEVAS:
        ob = fn().build(name, bpy.data.materials[mat])
        col.objects.link(ob)
        prune(ob)
        ob["limite_tris"] = lim
        bpy.context.view_layer.update()
        isla_ = name.startswith("isla")
        ob.location = (x + ob.dimensions.x / 2, -190 if isla_ else -125, 0)
        x += ob.dimensions.x + (12 if isla_ else 3)
        if name == "capa_astral":
            x = 0
        ob.data.calc_loop_triangles()
        res.append((name, len(ob.data.loop_triangles), lim, tuple(round(q, 2) for q in ob.dimensions)))
    return res
