"""Genera los modelos de los rastros y del vapor (1 unidad = 1 stud).

Se ejecuta dentro de Blender, después de cargar crear_modelos.py, del que usa las
herramientas. Los rastros miden 6 de radio y la nube 12, como en ComboConfig.
"""
import bpy, math, os, random
import numpy as np
from mathutils import Vector as V, noise

exec(compile(open(r"C:\Users\benja\Mixmancers_arena\models\crear_modelos.py", encoding="utf-8").read(), "crear_modelos.py", "exec"), globals())

# (abajo, medio, arriba) por columna, en sRGB
FX = [
    ((255, 236, 120), (255, 138, 24), (222, 44, 16)),    # 0 llama: clara en la base
    ((22, 17, 26), (54, 40, 46), (112, 78, 70)),         # 1 roca quemada
    ((214, 58, 10), (255, 122, 18), (255, 206, 70)),     # 2 brasa
    ((38, 112, 206), (104, 194, 244), (226, 250, 255)),  # 3 hielo
    ((150, 206, 240), (214, 238, 252), (255, 255, 255)), # 4 nieve
    ((132, 126, 196), (208, 210, 238), (255, 255, 255)), # 5 vapor
    ((255, 255, 255),) * 3,
    ((255, 255, 255),) * 3,
]
LLAMA, ROCA, BRASA, HIELO, NIEVE, VAPOR = range(6)


def fx_image(name="paleta_efectos_256", size=256):
    a = np.ones((size, size, 4), np.float32)
    t = np.linspace(0, 1, size)[:, None]
    cw = size // len(FX)
    for i, (lo, mid, hi) in enumerate(FX):
        lo, mid, hi = (np.array(c) / 255 for c in (lo, mid, hi))
        ramp = np.where(t < .5, lo + (mid - lo) * t * 2, mid + (hi - mid) * (t * 2 - 1))
        a[:, i * cw:(i + 1) * cw, :3] = ramp[:, None, :]
    return save_image(name, a)


class Fx(Piece):
    """Como Piece, pero con la paleta de efectos: `vs` siempre indica el tono."""

    def put(self, pts, col, vs):
        self.f.append(([V(p) for p in pts], col, 0, vs if isinstance(vs, (list, tuple)) else [vs] * len(pts)))

    def build(self, name, mat, smooth=False):
        faces = self.f
        # Piece usa 16 columnas; aquí son 8
        self.f = [(pts, col * 2 + .5, dv, vs) for pts, col, dv, vs in faces]
        ob = super().build(name, mat, smooth)
        self.f = faces
        for uv in ob.data.uv_layers[0].data:
            uv.uv = (uv.uv[0], min(.97, max(.03, uv.uv[1])))
        return ob


def polar(r, a, z=0.0):
    return V((r * math.cos(a), r * math.sin(a), z))


# ---------------------------------------------------------------- fuego
def fuego_suelo():
    """Placas de piedra quemada con grietas entre ellas."""
    p = Fx(41)
    R = p.rnd
    rings = [(.0, 1.5, 1), (1.5, 3.55, 6), (3.55, 5.75, 11)]
    # esquinas compartidas entre placas vecinas, para que las grietas calcen
    for k, (r0, r1, n) in enumerate(rings):
        if n == 1:
            corners = [polar(r1 * R.uniform(.72, .98), i * math.tau / 7 + R.uniform(-.2, .2)) for i in range(7)]
            cells = [corners]
        else:
            cuts_a = [(i + R.uniform(-.2, .2)) * math.tau / n + k * .5 for i in range(n)]
            inner = [r0 * R.uniform(.98, 1.1) for _ in range(n)]
            outer = [r1 * R.uniform(.84, 1.02) for _ in range(n)]
            cells = []
            for i in range(n):
                j = (i + 1) % n
                a0, a1 = cuts_a[i], cuts_a[j] + (math.tau if j == 0 else 0)
                am = (a0 + a1) / 2
                cells.append([polar(inner[i], a0), polar(outer[i], a0), polar(r1 * R.uniform(.92, 1.05), am), polar(outer[j], a1), polar(inner[j], a1)])
        for cell in cells:
            c = sum(cell, V()) / len(cell)
            gap = .17
            low = [q + (c - q).normalized() * gap for q in cell]
            h = R.uniform(.16, .34) * (1.15 - .35 * k)
            tilt = V((R.uniform(-.05, .05), R.uniform(-.05, .05), 0))
            top = [q + (c - q).normalized() * .16 + V((0, 0, h + (q - c).dot(tilt))) for q in low]
            tone = R.uniform(.3, .5)
            p.put(top, ROCA, tone)
            m = len(low)
            for i in range(m):
                j = (i + 1) % m
                # el canto bajo queda encendido por la brasa
                p.put([low[i], low[j], top[j], top[i]], ROCA, [.95, .95, tone + .12, tone + .12])
    return p


def llama(p, base, h, r, lean, turn, n=6):
    """Lengua de fuego: ancha abajo, torcida y terminada en punta."""
    prof = [(0, .62), (.16, 1.0), (.38, .86), (.62, .5), (.83, .2), (1, 0)]
    rings, vs = [], []
    for t, w in prof:
        sway = math.sin(t * 4.2 + turn) * .2 * h * t
        c = base + V((lean.x * t * t * h + math.cos(turn) * sway, lean.y * t * t * h + math.sin(turn) * sway, t * h))
        ring = []
        for i in range(n):
            a = turn + i * math.tau / n + t * 1.1
            k = max(w * r, 1e-7) * (1.18 if i % 2 else .86)
            ring.append(c + V((k * math.cos(a), k * math.sin(a), 0)))
        rings.append(ring)
        vs.append(.04 + .93 * t ** .85)
    p.loft(rings, LLAMA, None, None, None, vs)


def fuego_llamas():
    """Cama de brasas que asoma por las grietas y corona de llamas."""
    p = Fx(42)
    R = p.rnd
    n = 22
    rim = [polar(5.75 * R.uniform(.9, 1.0), i * math.tau / n, .05) for i in range(n)]
    mid = [polar(3.2, i * math.tau / n, .07) for i in range(n)]
    for i in range(n):
        j = (i + 1) % n
        p.put([mid[i], rim[i], rim[j], mid[j]], BRASA, [.7, .12, .12, .7])
        p.put([V((0, 0, .08)), mid[i], mid[j]], BRASA, [.95, .7, .7])
    spots = [(0.4, .6, 3.6, .95), (1.5, 2.5, 2.7, .76), (1.55, 4.5, 3.0, .8)]
    spots += [(R.uniform(2.6, 3.5), i * math.tau / 6 + R.uniform(-.3, .3), R.uniform(1.9, 2.7), R.uniform(.54, .7)) for i in range(6)]
    spots += [(R.uniform(4.5, 5.2), i * math.tau / 9 + R.uniform(-.2, .2), R.uniform(1.1, 1.8), R.uniform(.4, .54)) for i in range(9)]
    for r, a, h, w in spots:
        b = polar(r, a, .06)
        out = polar(1, a) * R.uniform(-.28, .1)
        llama(p, b, h, w, out, R.uniform(0, 6.28))
        # una lengua chica pegada a cada llama
        side = a + R.choice((-1, 1)) * 1.4
        llama(p, b + polar(w * 1.05, side), h * R.uniform(.42, .58), w * .6, polar(.25, side), R.uniform(0, 6.28), 5)
    return p


# ---------------------------------------------------------------- hielo
def hielo():
    """Placa de hielo estrellada, con nieve en el borde y púas hacia afuera."""
    p = Fx(43)
    R = p.rnd
    n = 24
    out, inn, core = [], [], []
    for i in range(n):
        a = i * math.tau / n
        long = i % 4 == 0
        r = (5.95 if long else 5.0 if i % 2 == 0 else 4.15) * R.uniform(.95, 1.0)
        out.append(polar(r, a, .02))
        inn.append(polar(r * (.8 if long else .84), a + R.uniform(-.03, .03), R.uniform(.15, .24)))
        core.append(polar(2.3 * R.uniform(.85, 1.1), a, R.uniform(.1, .2)))
    for i in range(n):
        j = (i + 1) % n
        s = R.uniform(-.1, .1)
        p.put([inn[i], out[i], out[j], inn[j]], NIEVE, [.95, .45, .45, .95])
        # facetas alternadas: parecen fracturas
        p.put([core[i], inn[i], inn[j]], HIELO, [.34 + s, .74 + s, .7 + s])
        p.put([core[i], inn[j], core[j]], HIELO, [.26 - s, .6 - s, .3 - s])
        p.put([V((0, 0, .24)), core[i], core[j]], HIELO, [.6 + s, .22 + s, .26 + s])
    # púas en seis racimos, como los brazos de un copo
    for k in range(6):
        a = k * math.tau / 6
        for r, da, h, w, lean in ((4.1, 0, 1.75, .34, .75), (3.3, .2, 1.15, .25, .35), (3.5, -.21, .95, .22, .5), (4.7, .13, .8, .18, 1.0), (4.6, -.12, .65, .16, 1.0)):
            q = a + da + R.uniform(-.04, .04)
            d = polar(lean, q) + V((0, 0, 1))
            p.crystal(polar(r, q, .02), d, h * R.uniform(.88, 1.12), w, HIELO, 5, .8, .62)
    for a, h, w in ((.4, 1.35, .3), (2.5, 1.05, .26), (4.6, .85, .22)):
        p.crystal(polar(.45, a, .05), polar(.32, a) + V((0, 0, 1)), h, w, HIELO, 5, .8, .62)
    return p


# ---------------------------------------------------------------- vapor
NUBE = 12.0       # radio de la nube
OPACO = .9        # todo lo que está dentro de esta fracción queda tapado
SUELO = -2.0      # el centro de la nube va a 2 studs del piso


def esfera(sub):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
    bm.verts.ensure_lookup_table()
    vs = [v.co.normalized() for v in bm.verts]
    fs = [[v.index for v in f.verts] for f in bm.faces]
    bm.free()
    return vs, fs


def cumulo(p, centro, globos, base, sub, radio, piso, aplasta=1.0):
    """Superficie que envuelve los globos. Los pliegues quedan oscuros y lo que sobresale, claro."""
    dirs, faces = esfera(sub)
    pts, tone = [], []
    for d in dirs:
        best, second = base, base
        for c, s in globos:
            b = d.dot(c)
            disc = b * b - c.length_squared + s * s
            if disc > 0:
                r = b + math.sqrt(disc)
                if r > best:
                    best, second = r, best
                elif r > second:
                    second = r
        q = d * best * radio
        q.z = max(q.z * aplasta, piso - .3)
        pliegue = min(1, (best - second) / .07)
        alto = min(1, max(0, (q.z - piso) / (radio * 1.1 - piso)))
        pts.append(centro + q)
        tone.append(.1 + .3 * alto + .3 * max(0, d.z) + .3 * pliegue)
    for f in faces:
        if not all(pts[i].z <= centro.z + piso - .29 for i in f):
            p.put([pts[i] for i in f], VAPOR, [tone[i] for i in f])


def globo(el, az, size, reach):
    d = V((math.cos(el) * math.cos(az), math.cos(el) * math.sin(az), math.sin(el)))
    return d * (reach - size), size


def nube():
    """Cúmulo de globos de varios tamaños sobre una esfera que nunca deja huecos."""
    p = Fx(44)
    R = p.rnd
    g = []
    # pisos de globos, cada vez más chicos hacia arriba
    for el, n, s0, s1, r0, r1 in ((.0, 11, .26, .36, 1.05, 1.16), (.34, 10, .24, .36, 1.02, 1.14), (.72, 8, .24, .36, 1.0, 1.13), (1.12, 5, .24, .34, 1.02, 1.14)):
        o = R.uniform(0, 6)
        for i in range(n):
            g.append(globo(el + R.uniform(-.1, .1), o + (i + R.uniform(-.25, .25)) * math.tau / n, R.uniform(s0, s1), R.uniform(r0, r1)))
    g.append(globo(1.5, 0, .34, 1.18))
    # bultos chicos que rompen las formas redondas
    for i in range(46):
        g.append(globo(math.asin(R.uniform(-.05, .97)), i * 2.4, R.uniform(.11, .19), R.uniform(1.03, 1.15)))
    cumulo(p, V((0, 0, 0)), g, OPACO, 6, NUBE, SUELO)
    return p


def volutas():
    """Nubecitas bajas que giran alrededor de la nube y la apoyan en el piso."""
    p = Fx(45)
    R = p.rnd
    n = 9
    for i in range(n):
        az = (i + R.uniform(-.25, .25)) * math.tau / n
        r = R.uniform(2.2, 3.4)
        c = polar(NUBE * R.uniform(1.0, 1.08), az, SUELO + r * .3)
        g = [globo(R.uniform(-.1, .9), k * 2.4 + az, R.uniform(.4, .62), R.uniform(.9, 1.15)) for k in range(8)]
        cumulo(p, c, g, .6, 4, r, -r * .3, .8)
    return p


def reducir(ob, tris):
    me = ob.data
    me.calc_loop_triangles()
    mod = ob.modifiers.new("Reducir", "DECIMATE")
    mod.ratio = min(1, tris / len(me.loop_triangles))
    bpy.context.view_layer.objects.active = ob
    with bpy.context.temp_override(object=ob, active_object=ob):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def make_effects():
    sc = bpy.data.scenes[0]
    bpy.context.window.scene = sc
    col = bpy.data.collections["Modelos"]
    img = fx_image()
    luz = material("EfectoLuz", img, emit=1.0, rough=.9)
    mate = material("EfectoMate", img, emit=.12, rough=.6)
    res = []
    y = -90
    for i, (name, piece, mat, smooth, lim) in enumerate([
        ("rastro_fuego_suelo", fuego_suelo(), mate, False, 600),
        ("rastro_fuego_llamas", fuego_llamas(), luz, False, 2200),
        ("rastro_hielo", hielo(), mate, False, 1500),
        ("nube_vapor", nube(), mate, True, 6000),
        ("nube_volutas", volutas(), mate, True, 3000),
    ]):
        ob = piece.build(name, mat, smooth)
        col.objects.link(ob)
        if name == "nube_vapor":
            reducir(ob, 5600)
        elif name == "nube_volutas":
            reducir(ob, 2700)
        ob.location = (i * 32, y, 0)
        ob["limite_tris"] = lim
        ob.data.calc_loop_triangles()
        res.append((name, len(ob.data.loop_triangles), lim, tuple(round(x, 2) for x in ob.dimensions)))
    return res
