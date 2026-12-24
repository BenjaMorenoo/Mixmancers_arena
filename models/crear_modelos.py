"""Genera los modelos básicos de Mixmancers en Blender (1 unidad = 1 stud).

Se ejecuta dentro de Blender. Cada pieza se diseña mirando a -Y y se gira 180 grados
al final, para que su frente quede en -Z dentro de Roblox.
"""
import bpy, bmesh, math, os, random
import numpy as np
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree

ROOT = r"C:\Users\benja\Mixmancers_arena\models"
TEX = os.path.join(ROOT, "texturas")

# ---------------------------------------------------------------- paleta
# (oscuro, claro) por columna, en sRGB
PAL = [
    ((58, 50, 88), (150, 142, 182)),   # 0 piedra
    ((74, 64, 104), (186, 176, 208)),  # 1 piedra clara
    ((40, 34, 66), (110, 100, 146)),   # 2 piedra oscura
    ((34, 62, 74), (112, 168, 142)),   # 3 musgo
    ((58, 32, 34), (176, 112, 70)),    # 4 madera
    ((36, 20, 30), (112, 66, 52)),     # 5 madera oscura
    ((134, 72, 30), (255, 214, 104)),  # 6 dorado
    ((52, 24, 104), (142, 82, 214)),   # 7 tela violeta
    ((26, 18, 60), (72, 52, 132)),     # 8 tela índigo
    ((96, 22, 48), (222, 82, 80)),     # 9 rojo
    ((20, 66, 66), (74, 174, 132)),    # 10 verde
    ((26, 48, 112), (84, 146, 226)),   # 11 azul
    ((168, 128, 108), (250, 236, 200)),# 12 papel
    ((36, 128, 190), (178, 248, 255)), # 13 cristal cian
    ((112, 40, 176), (240, 156, 255)), # 14 cristal violeta
    ((178, 60, 24), (255, 178, 72)),   # 15 naranja
]
STONE, STONE_L, STONE_D, MOSS, WOOD, WOOD_D, GOLD, VIOLET, INDIGO, RED, GREEN, BLUE, PAPER, CYAN, PINK, ORANGE = range(16)


def save_image(name, arr):
    h, w = arr.shape[:2]
    old = bpy.data.images.get(name)
    if old:
        bpy.data.images.remove(old)
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels.foreach_set(arr.astype(np.float32).ravel())
    img.filepath_raw = os.path.join(TEX, name + ".png")
    img.file_format = "PNG"
    img.save()
    return img


def palette_image(name, size):
    a = np.ones((size, size, 4), np.float32)
    t = np.linspace(0, 1, size)[:, None]
    cw = size // 16
    for i, (d, l) in enumerate(PAL):
        a[:, i * cw:(i + 1) * cw, :3] = ((np.array(d) * (1 - t) + np.array(l) * t) / 255)[:, None, :]
    return save_image(name, a)


def shield_image(name, size=512):
    """Disco con anillos y runas propias; esquina inferior izquierda dorada para el borde."""
    y, x = np.mgrid[0:size, 0:size]
    px, py = (x + .5) / size * 2 - 1, (y + .5) / size * 2 - 1
    r = np.hypot(px, py) / 0.98
    ink = np.zeros((size, size))
    aa = 3.0 / size

    def stroke(dist, w):
        np.maximum(ink, np.clip((w - dist) / aa + .5, 0, 1), out=ink)

    def seg(a, b, w):
        ax, ay, bx, by = *a, *b
        dx, dy = bx - ax, by - ay
        t = np.clip(((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy), 0, 1)
        stroke(np.hypot(px - ax - t * dx, py - ay - t * dy), w)

    for rad, w in ((.94, .012), (.72, .014), (.46, .014)):
        stroke(np.abs(r - rad), w)
    # estrella central de 8 puntas {8/3}
    p8 = [(.43 * math.cos(i * math.pi / 4), .43 * math.sin(i * math.pi / 4)) for i in range(8)]
    for i in range(8):
        seg(p8[i], p8[(i + 3) % 8], .009)
    # signos inventados: rombos, puntas y horquillas simétricas, sin letras reales
    glyphs = [
        [((-.6, .1), (0, .9)), ((0, .9), (.6, .1)), ((-.6, -.6), (0, .2)), ((0, .2), (.6, -.6)), ((0, -.9), (0, -.5))],
        [((-.55, 0), (0, .7)), ((0, .7), (.55, 0)), ((.55, 0), (0, -.7)), ((0, -.7), (-.55, 0)), ((0, .7), (0, 1.1)), ((0, -.7), (0, -1.1))],
        [((0, -1), (0, .1)), ((0, .1), (-.65, .8)), ((0, .1), (.65, .8)), ((-.45, -.7), (.45, -.7)), ((0, .75), (0, 1))],
    ]
    for k in range(12):
        ang = k * math.pi / 6
        c, s = math.cos(ang), math.sin(ang)
        tr = lambda q: (c * (.578 + q[1] * .085) - s * q[0] * .085, s * (.578 + q[1] * .085) + c * q[0] * .085)
        for a, b in glyphs[k % 3]:
            seg(tr(a), tr(b), .011)
    out = np.zeros((size, size, 4), np.float32)
    glow = np.clip(r, 0, 1) ** 2
    base = np.array([1.0, .72, .25])
    out[..., :3] = base * (1 - ink[..., None]) + np.array([1, .96, .72]) * ink[..., None]
    out[..., 3] = np.maximum(.16 + .26 * glow, ink * .95)
    out[r > 1.0] = (1, .72, .25, 1)
    k = size // 12
    out[:k, :k] = (1, .8, .34, 1)
    return save_image(name, out)


# ---------------------------------------------------------------- materiales
def material(name, image=None, color=None, alpha=False, emit=0.0, rough=.75):
    m = bpy.data.materials.get(name)
    if m:
        bpy.data.materials.remove(m)
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Roughness"].default_value = rough
    if image:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = image
        nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
        if alpha:
            nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
        if emit:
            nt.links.new(t.outputs["Color"], b.inputs["Emission Color"])
    if color:
        lin = [((c / 255 + .055) / 1.055) ** 2.4 for c in color]
        b.inputs["Base Color"].default_value = (*lin, 1)
        b.inputs["Emission Color"].default_value = (*lin, 1)
        m.diffuse_color = (*lin, 1)
    b.inputs["Emission Strength"].default_value = emit
    m.use_backface_culling = not alpha
    return m


# ---------------------------------------------------------------- constructor de mallas
def frame(d):
    d = d.normalized()
    u = d.cross(V((0, 0, 1)))
    if u.length < 1e-3:
        u = V((1, 0, 0))
    u.normalize()
    return u, d.cross(u), d


FACES = {"-x": (0, 4, 6, 2), "+x": (1, 3, 7, 5), "-y": (0, 1, 5, 4), "+y": (2, 6, 7, 3), "-z": (0, 2, 3, 1), "+z": (4, 5, 7, 6)}


class Piece:
    def __init__(self, seed=1, vrange=(.22, .74)):
        self.f = []          # (puntos, columna, dv, vs)
        self.rnd = random.Random(seed)
        self.vrange = vrange
        self.xf = Matrix.Identity(4)

    def face(self, pts, col, dv=0.0, vs=None):
        self.f.append(([self.xf @ V(p) for p in pts], col, dv, vs))

    def jit(self, a=.06):
        return self.rnd.uniform(-a, a)

    # hexaedro; modos: 'p' panel biselado, 'f' plano, None cara oculta
    def hexa(self, c, col, modes="p", b=.15, d=.12, jitter=.06, **kw):
        c = [V(p) for p in c]
        cen = sum(c, V()) / 8
        j = self.jit(jitter)
        for key, idx in FACES.items():
            mode = kw.get({"-x": "xn", "+x": "xp", "-y": "yn", "+y": "yp", "-z": "zn", "+z": "zp"}[key], modes)
            if not mode:
                continue
            q = [c[i] for i in idx]
            n = (q[2] - q[0]).cross(q[3] - q[1]).normalized()
            if n.dot(sum(q, V()) / 4 - cen) < 0:
                q.reverse()
                n = -n
            if mode == "f":
                self.face(q, col, j)
                continue
            bb = min(b, .3 * min((q[i] - q[i - 1]).length for i in range(4)))
            inn = [q[i] + bb * (q[(i + 1) % 4] - q[i]).normalized() + bb * (q[i - 1] - q[i]).normalized() + n * d for i in range(4)]
            self.face(inn, col, j)
            for i in range(4):
                k = (i + 1) % 4
                s = [q[i], q[k], inn[k], inn[i]]
                sn = (s[2] - s[0]).cross(s[3] - s[1]).normalized()
                w = (self.xf.to_3x3() @ sn).z
                self.face(s, col, j + (.16 if w > .3 else -.14 if w < -.3 else .05))

    def box(self, lo, hi, col, modes="p", **kw):
        self.hexa([(hi[0] if i & 1 else lo[0], hi[1] if i & 2 else lo[1], hi[2] if i & 4 else lo[2]) for i in range(8)], col, modes, **kw)

    def rubble(self, p, s, col=STONE):
        r = self.rnd
        a = r.uniform(0, 3)
        c = []
        for i in range(8):
            x, y = (1 if i & 1 else -1) * s * r.uniform(.4, .6), (1 if i & 2 else -1) * s * r.uniform(.4, .6)
            z = s * r.uniform(.5, .85) if i & 4 else 0
            k = .75 if i & 4 else 1
            c.append((p[0] + k * (x * math.cos(a) - y * math.sin(a)), p[1] + k * (x * math.sin(a) + y * math.cos(a)), p[2] + z))
        self.hexa(c, col, "f", zn=None)

    # anillos con giro antihorario respecto al avance
    def loft(self, rings, cols, cap0=None, cap1=None, dvs=None, vs=None):
        n = len(rings[0])
        for k in range(len(rings) - 1):
            a, b = rings[k], rings[k + 1]
            col = cols[k] if isinstance(cols, (list, tuple)) else cols
            dv = dvs[k] if dvs else 0
            for i in range(n):
                q = (i + 1) % n
                v4 = (vs[k], vs[k], vs[k + 1], vs[k + 1]) if vs else None
                pts = [a[i], a[q], b[q], b[i]]
                if (V(b[q]) - V(b[i])).length < 1e-5:
                    pts, v4 = pts[:3], v4[:3] if v4 else None
                elif (V(a[q]) - V(a[i])).length < 1e-5:
                    pts, v4 = [a[i], b[q], b[i]], (v4[0], v4[2], v4[3]) if v4 else None
                self.face(pts, col, dv, v4)
        if cap0 is not None:
            self.face(list(reversed(rings[0])), cap0, 0, [vs[0]] * n if vs else None)
        if cap1 is not None:
            self.face(list(rings[-1]), cap1, 0, [vs[-1]] * n if vs else None)

    def ring(self, c, d, r, n, twist=0.0):
        u, v, _ = frame(V(d))
        return [V(c) + r * (math.cos(twist + 2 * math.pi * i / n) * u + math.sin(twist + 2 * math.pi * i / n) * v) for i in range(n)]

    def tube(self, p, d, prof, n, cap0=None, cap1=None, twist=0.0, vs=None):
        """prof: [(distancia, radio, columna de la banda siguiente)]"""
        p, d = V(p), V(d).normalized()
        self.loft([self.ring(p + d * t, d, max(r, 1e-7), n, twist) for t, r, _ in prof], [c for *_, c in prof], cap0, cap1, None, vs)

    def crystal(self, p, d, h, r, col=PINK, n=6, base=.75, shoulder=.68, tail=None):
        d = V(d).normalized()
        off = self.rnd.uniform(0, 1)
        prof = [(0, r * base, col), (h * shoulder, r, col), (h, 0, col)]
        vs = [.2, .62, .97]
        if tail:
            prof, vs = [(-tail, 0, col)] + prof, [.12] + [.3, .62, .97]
        self.tube(p, d, prof, n, twist=off, vs=vs)

    def settle(self, start):
        """Apoya en z = 0 las caras agregadas desde el índice start."""
        dz = min(q.z for f in self.f[start:] for q in f[0])
        for f in self.f[start:]:
            for q in f[0]:
                q.z -= dz

    def build(self, name, mat, smooth=False, uvs=None):
        zs = [p.z for f in self.f for p in f[0]]
        z0, h = min(zs), max(max(zs) - min(zs), 1e-6)
        rot = Matrix.Rotation(math.pi, 4, "Z")
        verts, index, faces, uvl = [], {}, [], []
        lo, hi = self.vrange
        for pts, col, dv, vs in self.f:
            ids = []
            for i, p in enumerate(pts):
                q = rot @ p
                key = (round(q.x, 4), round(q.y, 4), round(q.z, 4))
                if key not in index:
                    index[key] = len(verts)
                    verts.append(q)
                ids.append(index[key])
            if len(set(ids)) < 3 or len(set(ids)) != len(ids):
                raise RuntimeError(f"{name}: cara degenerada {pts}")
            faces.append(ids)
            for i, p in enumerate(pts):
                if isinstance(col, tuple):
                    uvl.append(vs[i])
                else:
                    v = vs[i] if vs else lo + (hi - lo) * (p.z - z0) / h + dv
                    uvl.append(((col + .5) / 16, min(.97, max(.03, v))))
        old = bpy.data.objects.get(name)
        if old:
            bpy.data.objects.remove(old)
        om = bpy.data.meshes.get(name)
        if om:
            bpy.data.meshes.remove(om)
        me = bpy.data.meshes.new(name)
        me.from_pydata(verts, [], faces)
        layer = me.uv_layers.new(name="UVMap")
        for i, uv in enumerate(uvl):
            layer.data[i].uv = uv
        me.materials.append(mat)
        for poly in me.polygons:
            poly.use_smooth = smooth
        me.validate()
        ob = bpy.data.objects.new(name, me)
        return ob


# ---------------------------------------------------------------- piezas personales
TIP = {}


def varita():
    p = Piece(3)
    L0, L1 = -.42, 1.62
    n = 17
    rings, vs = [], []
    path = lambda z: V((.075 * math.sin(z * 3.1), .05 * math.sin(z * 4.3 + 1) - .042, z))
    for i in range(n):
        t = i / (n - 1)
        z = L0 + (L1 - L0) * t
        r = .105 * (1 - t) + .05 * t + (.014 if i % 3 == 0 else -.006)
        c = path(z)
        rings.append([c + V((r * (1 + .14 * math.cos(3 * a + t * 9)) * math.cos(a), r * (1 + .14 * math.cos(3 * a + t * 9)) * math.sin(a), 0))
                      for a in (2 * math.pi * k / 8 + t * 2.2 for k in range(8))])
        vs.append(.25 + .6 * t + (.12 if i % 3 == 0 else 0))
    p.loft(rings, [WOOD_D if 2 <= i <= 6 else WOOD for i in range(n - 1)], WOOD, None, None, vs)
    for z, r in ((-.42, .15), (.36, .128)):      # pomo y virola dorados
        p.tube(path(z) + V((0, 0, -.05)), (0, 0, 1), [(0, r * .8, GOLD), (.05, r, GOLD), (.1, r * .8, GOLD)], 8, GOLD, GOLD, vs=[.35, .8, .95])
    top = path(L1)
    p.tube(top + V((0, 0, -.06)), (0, 0, 1), [(0, .06, GOLD), (.06, .1, GOLD), (.12, .085, GOLD)], 8, GOLD, GOLD, vs=[.35, .8, .95])
    for k in range(3):                            # garras
        a = 2 * math.pi * k / 3
        o = V((math.cos(a), math.sin(a), 0))
        s = V((-math.sin(a), math.cos(a), 0))
        rs = []
        for rad, z, w in ((.06, .0, .036), (.17, .13, .034), (.175, .27, .024), (.12, .37, .006)):
            c = top + o * rad + V((0, 0, z))
            rs.append([c + o * w, c + s * w, c - o * w, c - s * w])
        p.loft(rs, GOLD, None, GOLD, None, [.3, .5, .75, .95])
    p.tube(top + V((0, 0, .06)), (0, 0, 1), [(0, .035, CYAN), (.17, .13, CYAN), (.24, .13, CYAN), (.5, 0, CYAN)], 6, None, None, vs=[.15, .5, .7, .97])
    tip = top + V((0, 0, .56))
    # giro de 180 grados y paso a ejes de Roblox (x, z, -y)
    TIP["v"] = (-tip.x, tip.z, tip.y)
    return p


def sombrero():
    p = Piece(5)
    n = 18
    A = [2 * math.pi * k / n for k in range(n)]

    def rim(r, dz, oval=1.0):
        return [V((r * math.cos(a), r * oval * math.sin(a), dz + (r - .66) ** 1.4 * (.16 * math.cos(2 * a) - .1 + .05 * math.sin(3 * a)))) if r > .67
                else V((r * math.cos(a), r * oval * math.sin(a), dz)) for a in A]

    # ala superior, canto dorado, ala inferior e interior
    rows = [rim(.5, .5), rim(.76, .05), rim(1.14, -.06), rim(1.62, -.05), rim(1.68, .0), rim(1.62, .05), rim(1.14, .05), rim(.86, .05)]
    rows = [[V((q.x, q.y, q.z)) for q in r] for r in rows]
    cols = [INDIGO, INDIGO, INDIGO, GOLD, GOLD, VIOLET, VIOLET]
    vs = [.1, .25, .4, .6, .85, .55, .42, .3]
    # recorrido de dentro hacia fuera por abajo: invierte el giro del techo interior
    p.loft(rows, cols, INDIGO, None, None, vs)
    # cono con punta doblada
    spine = [((0, 0, .05), .86, 0), ((0, 0, .34), .85, 0), ((0, 0, .36), .8, 0), ((0, .03, .78), .64, .1), ((0, .1, .86), .57, .14), ((.02, .16, 1.28), .37, .3),
             ((.04, .26, 1.4), .37, .5), ((.08, .5, 1.72), .24, .95), ((.12, .66, 1.76), .235, 1.35), ((.2, 1.0, 1.72), .11, 1.8), ((.26, 1.24, 1.5), 1e-7, 2.2)]
    rings = []
    for c, r, tilt in spine:
        m = Matrix.Rotation(-tilt, 3, "X")
        rings.append([V(c) + m @ V((r * math.cos(a), r * math.sin(a), 0)) for a in A])
    p.loft(rings, [GOLD, GOLD] + [VIOLET] * 8, None, None, None, [.45, .7, .5, .55, .38, .62, .48, .72, .55, .8, .95])
    # hebilla de cristal al frente
    p.hexa([(-.17, -.89, .02), (.17, -.89, .02), (-.17, -.73, .02), (.17, -.73, .02), (-.17, -.88, .38), (.17, -.88, .38), (-.17, -.73, .38), (.17, -.73, .38)], GOLD, "f", yp=None, yn="p", b=.05, d=.03, jitter=0)
    p.tube((0, -.92, .2), (0, -1, 0), [(0, .1, CYAN), (.08, 0, CYAN)], 6, vs=[.5, .95])
    return p


def capa():
    p = Piece(7)
    nx, nz = 18, 9
    H = 2.0

    def pt(i, k, off):
        s, t = i / nx * 2 - 1, k / nz
        w = .92 + .36 * t
        fold = .1 * t ** .8 * math.cos(s * 9.5)
        y = .1 + .34 * t ** 1.3 + fold - .42 * abs(s) ** 2.6 * (1 - .55 * t)
        z = -H * t + (.09 * math.cos(s * 9.5) * t ** 3) - .1 * abs(s) ** 3 * (1 - t)
        return V((s * w, y + off, z))

    out = [[pt(i, k, .06) for i in range(nx + 1)] for k in range(nz + 1)]
    inn = [[pt(i, k, 0) for i in range(nx + 1)] for k in range(nz + 1)]
    sh = lambda i, k: .74 - .42 * k / nz + .13 * math.cos((i / nx * 2 - 1) * 9.5) * min(1, k / 3)
    for k in range(nz):
        for i in range(nx):
            trim = k == nz - 1 or i in (0, nx - 1)
            c = GOLD if trim else VIOLET
            add = .15 if trim else 0
            p.face([out[k][i + 1], out[k][i], out[k + 1][i], out[k + 1][i + 1]][::-1], c, 0,
                   [sh(i + 1, k + 1) + add, sh(i, k + 1) + add, sh(i, k) + add, sh(i + 1, k) + add])
            p.face([inn[k][i], inn[k + 1][i], inn[k + 1][i + 1], inn[k][i + 1]], INDIGO, 0, [.6 - .4 * k / nz, .6 - .4 * (k + 1) / nz, .6 - .4 * (k + 1) / nz, .6 - .4 * k / nz])
    for i in range(nx):
        p.face([inn[nz][i], out[nz][i], out[nz][i + 1], inn[nz][i + 1]], GOLD, 0, [.4] * 4)
        p.face([inn[0][i], inn[0][i + 1], out[0][i + 1], out[0][i]], GOLD, 0, [.8] * 4)
    for k in range(nz):
        p.face([inn[k][0], out[k][0], out[k + 1][0], inn[k + 1][0]], GOLD, 0, [.7] * 4)
        p.face([inn[k][nx], inn[k + 1][nx], out[k + 1][nx], out[k][nx]], GOLD, 0, [.7] * 4)
    # cuello levantado: tira con grosor
    m = 12
    prof = []
    for i in range(m + 1):
        a = math.pi * (i / m)            # semicírculo por detrás del cuello
        cx, cy = -math.cos(a), math.sin(a)
        hgt = .2 + .22 * abs(math.cos(a)) ** 1.5
        f = 1.22
        prof.append((V((cx * .56, cy * .36 - .2, -.06)), V((cx * .56 * f, cy * .36 * f - .2, hgt)), V((cx * .63 * f, cy * .43 * f - .2, hgt)), V((cx * .64, cy * .44 - .2, -.06))))
    for i in range(m):
        a, b = prof[i], prof[i + 1]
        p.face([a[0], b[0], b[1], a[1]], INDIGO, 0, [.7, .7, .3, .3])
        p.face([a[1], b[1], b[2], a[2]], GOLD, 0, [.85] * 4)
        p.face([a[2], b[2], b[3], a[3]], VIOLET, 0, [.4, .4, .85, .85])
        p.face([a[3], b[3], b[0], a[0]], VIOLET, 0, [.2] * 4)
    p.face(list(prof[0])[::-1], GOLD, 0, [.7] * 4)
    p.face(list(prof[m]), GOLD, 0, [.7] * 4)
    for s in (-1, 1):                    # broches
        c = V((s * .6, -.25, -.0))
        p.tube(c + V((0, .06, 0)), (0, -1, 0), [(0, .12, GOLD), (.09, .12, GOLD), (.12, .08, GOLD)], 8, GOLD, None, vs=[.4, .7, .95])
        p.tube(c + V((0, -.06, 0)), (0, -1, 0), [(0, .08, CYAN), (.07, 0, CYAN)], 8, vs=[.5, .95])
    return p


def lanza():
    p = Piece(11)
    p.tube((0, 2.25, 0), (0, -1, 0), [(0, .04, CYAN), (.55, .2, CYAN), (1.35, .33, CYAN), (2.3, .23, CYAN), (4.5, 0, CYAN)], 6, CYAN, vs=[.1, .3, .5, .7, .97])
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        o = V((math.cos(a), 0, math.sin(a)))
        L = 1.3 if k % 2 else 1.0
        p.tube(V((0, .95, 0)) + o * .2, o * .3 + V((0, 1, 0)), [(0, .13, CYAN), (.4, .12, CYAN), (L, 0, CYAN)], 4, None, vs=[.4, .6, .95])
    return p


def escudo():
    p = Piece(13)
    n, m, R = 20, 6, 3.85
    uv = lambda a, t: (.5 + .49 * t * math.cos(a), .5 + .49 * t * math.sin(a))
    pos = lambda a, t: V((R * math.sin(t * math.pi / 2) * math.cos(a), -R * math.cos(t * math.pi / 2), R * math.sin(t * math.pi / 2) * math.sin(a)))
    A = [2 * math.pi * k / n for k in range(n + 1)]
    for k in range(n):
        a, b = A[k], A[k + 1]
        am = (a + b) / 2
        p.face([pos(0, 0), pos(a, 1 / m), pos(b % (2 * math.pi), 1 / m)], (0,), 0, [(.5, .5), uv(a, 1 / m), uv(b, 1 / m)])
        for j in range(1, m):
            t, s = j / m, (j + 1) / m
            p.face([pos(a, t), pos(a, s), pos(b, s), pos(b, t)], (0,), 0, [uv(a, t), uv(a, s), uv(b, s), uv(b, t)])
    # borde dorado
    c4 = [(4.0, 0), (3.85, .15), (3.7, 0), (3.85, -.15)]
    q = [(.01, .01), (.06, .01), (.06, .06), (.01, .06)]
    for k in range(n):
        for j in range(4):
            r0, y0 = c4[j]
            r1, y1 = c4[(j + 1) % 4]
            g = lambda r, y, a: V((r * math.cos(a), y, r * math.sin(a)))
            p.face([g(r0, y0, A[k]), g(r1, y1, A[k]), g(r1, y1, A[k + 1]), g(r0, y0, A[k + 1])], (0,), 0, q)
    return p


# ---------------------------------------------------------------- arena
def stone(p):
    return p.rnd.choices([STONE, STONE_L, STONE_D], [6, 2, 2])[0]


def cuts(p, w, row, size=4.0):
    xs = [0.0]
    x = size / 2 if row % 2 else size
    while x < w - .5:
        xs.append(x + p.rnd.uniform(-.35, .35))
        x += size
    return xs + [w]


def muro(w):
    p = Piece(20 + w)
    for r in range(4):
        xs = cuts(p, w, r)
        for i in range(len(xs) - 1):
            a, b = xs[i] - w / 2, xs[i + 1] - w / 2
            p.box((a, -.78, r * 2), (b, .78, r * 2 + 2), stone(p), "p", b=.2, d=p.rnd.choice([.12, .17, .22]), zp="f" if r == 3 else None, zn="f" if r == 0 else None,
                  xn="f" if i == 0 else None, xp="f" if i == len(xs) - 2 else None)
    return p


def piso(w):
    p = Piece(40 + w, (.3, .55))
    rows = w // 4
    for r in range(rows):
        xs = cuts(p, w, r, 5.0)
        for i in range(len(xs) - 1):
            p.box((xs[i] - w / 2, r * 4 - w / 2, 0), (xs[i + 1] - w / 2, r * 4 + 4 - w / 2, .84), stone(p), None, b=.2, d=.16, zp="p",
                  yn="f" if r == 0 else None, yp="f" if r == rows - 1 else None, xn="f" if i == 0 else None, xp="f" if i == len(xs) - 2 else None)
    h = w / 2
    p.face([(-h, -h, 0), (-h, h, 0), (h, h, 0), (h, -h, 0)], STONE_D)
    return p


def escalera(w):
    p = Piece(60 + w)
    h = w / 2
    d = .14
    for s in range(8):
        xs = cuts(p, w, s, 4.0 if w == 8 else 6.0)
        z0, z1 = (s - d if s else 0), s + 1 - d
        for i in range(len(xs) - 1):
            p.box((xs[i] - h, s - 4, z0), (xs[i + 1] - h, s - 3, z1), stone(p), None, b=.12, d=d, zp="p", yn="f")
        for sx in (-1, 1):
            y1 = min(s - 3, 3.9)
            q = [(sx * h, s - 4, 0), (sx * h, y1, 0), (sx * h, y1, z1), (sx * h, s - 4, z1)]
            p.face(q if sx > 0 else q[::-1], STONE_D)
    for r in range(4):                    # respaldo de ladrillos
        xs = cuts(p, w, r, 4.0 if w == 8 else 8.0)
        top = 8 - d if r == 3 else r * 2 + 2
        for i in range(len(xs) - 1):
            p.box((xs[i] - h, 3, r * 2), (xs[i + 1] - h, 3.9, top), stone(p), None, b=.2, d=.1, yp="p")
    p.face([(-h, -4, 0), (-h, 3.9, 0), (h, 3.9, 0), (h, -4, 0)], STONE_D)
    return p


def column_profile(top):
    return [q for q in [(1.1, 2.15, STONE_L), (1.5, 2.15, STONE_L), (1.75, 1.75, GOLD), (2.05, 1.75, GOLD), (2.2, 1.55, STONE), (5.7, 1.5, STONE_D), (5.85, 1.38, STONE_D), (6.0, 1.5, STONE_L),
                        (9.7, 1.43, STONE_D), (9.85, 1.31, STONE_D), (10.0, 1.43, STONE), (13.4, 1.36, GOLD), (13.55, 1.6, GOLD), (13.85, 1.6, STONE_L), (14.8, 2.15, STONE_L), (15, 2.15, STONE_L)] if q[0] <= top]


def columna(rota):
    p = Piece(80 + rota)
    p.box((-2.35, -2.35, 0), (2.35, 2.35, .96), STONE, "p", b=.2, d=.14, zn="f")
    if not rota:
        p.tube((0, 0, 0), (0, 0, 1), column_profile(99), 12)
        p.box((-2.35, -2.35, 15), (2.35, 2.35, 15.86), STONE, "p", b=.2, d=.14, zn="f")
        return p
    prof = column_profile(6.0)
    p.tube((0, 0, 0), (0, 0, 1), prof, 12)
    A = [2 * math.pi * k / 12 for k in range(12)]
    base = p.ring((0, 0, 6), (0, 0, 1), 1.5, 12)
    hs = [9.4, 9.1, 8.2, 8.5, 7.4, 7.0, 7.7, 7.2, 8.0, 8.9, 8.6, 9.8]
    jag = [V((q.x * .97, q.y * .97, h)) for q, h in zip(base, hs)]
    inn = [V((q.x * .5, q.y * .5, h * .55 + 3.1 + p.jit(.3))) for q, h in zip(base, hs)]
    p.loft([base, jag, inn], [STONE_L, STONE_D], None, STONE_D, [0, .22])
    p.crystal((.35, .2, 7.2), (.25, .1, 1), 2.6, .42)
    p.crystal((-.3, -.3, 7.0), (-.45, -.35, 1), 1.6, .3)
    for q, s in (((1.95, -1.9), .8), ((-1.9, -1.95), .6), ((1.75, 1.9), .65)):
        p.rubble((q[0], q[1], 1.1), s, STONE_L)
    return p


def pier(p, sx, broken=False):
    m = lambda a, b: (min(sx * a, sx * b), max(sx * a, sx * b))
    x0, x1 = m(5.14, 7.86)
    p.box((x0, -1.36, 0), (x1, 1.36, .96), STONE_D, "p", b=.18, d=.14, zn="f")
    x0, x1 = m(5.4, 7.6)
    lv = [1.1, 3.1, 5.0, 7.0]
    for i in range(3):
        if broken and i == 2:
            break
        c = [(x1 if k & 1 else x0, 1.1 if k & 2 else -1.1, lv[i + 1] if k & 4 else lv[i]) for k in range(8)]
        last = broken and i == 1
        if last:
            for k, h in ((4, 5.6), (5, 3.9), (6, 4.9), (7, 4.3)):
                c[k] = (c[k][0], c[k][1], h)
        p.hexa(c, [STONE, STONE_L, STONE][i], "p", b=.2, d=.12, zn=None, zp="f" if last else None)
    if not broken:
        x0, x1 = m(5.12, 7.88)
        p.box((x0, -1.36, 7.1), (x1, 1.36, 7.88), GOLD, "p", b=.16, d=.12, zn="f")


def voussoir(p, a0, a1, r0, r1, dep, col, **kw):
    c = []
    for i in range(8):
        r, a = (r1 if i & 1 else r0), (a1 if i & 4 else a0)
        c.append((r * math.cos(a), dep if i & 2 else -dep, 8 + r * math.sin(a)))
    p.hexa(c, col, None, b=.2, d=.14, **{"xn": "f", "xp": "f", "yn": "p", "yp": "p", **kw})


def arco(rota):
    p = Piece(100 + rota)
    pier(p, -1)
    pier(p, 1, rota)
    n = 9
    st = math.pi / n
    for k in range(n):
        if rota and k < 5:
            continue
        a0, a1 = k * st, (k + 1) * st
        if k == 4:
            voussoir(p, a0 - .02, a1 + .02, 4.85, 7.95, 1.32, GOLD, zn="f", zp="f")
        else:
            voussoir(p, a0, a1, 5.2, 7.5, 1.1, [STONE_L, STONE][k % 2], zn="p" if rota and k == 5 else None)
    if rota:
        p.xf = Matrix.Translation((4.1, -.2, 0)) @ Matrix.Rotation(.5, 4, "Z") @ Matrix.Translation((-6.3, 0, -8))
        voussoir(p, 0, st, 5.2, 7.5, 1.1, STONE_L, zn=None, zp="p")
        p.xf = Matrix.Identity(4)
        for q, s in (((2.2, -1.4), .9), ((6.6, -2.0), .8), ((1.9, 1.0), .6), ((-3.9, -1.1), .6)):
            p.rubble((q[0], q[1], 0), s, STONE)
        p.crystal((6.6, 0, 4.3), (.15, -.1, 1), 2.6, .45)
        p.crystal((6.0, .45, 4.4), (-.4, .2, 1), 1.6, .3)
        p.crystal((7.1, -.4, 4.0), (.5, -.3, 1), 1.5, .28)
    return p


# ---------------------------------------------------------------- biblioteca
BOOKS = [RED, GREEN, BLUE, VIOLET, ORANGE, INDIGO, RED, BLUE]


def shelf_books(p, x0, x1, z, hmax, y0=-.95, y1=.85, skip=.12):
    r = p.rnd
    x = x0
    items = []
    while x < x1 - .32:
        w = min(r.uniform(.36, .72), x1 - x)
        items.append(None if r.random() < skip else (x, x + w, r.uniform(.68, .96) * hmax, y0 + r.choice([0, .1, .2, .32]), r.choice(BOOKS)))
        x += w
    for i, b in enumerate(items):
        if not b:
            continue
        a, c, h, y, col = b
        j = p.jit(.1)
        zb = [z, z + h * .68, z + h * .8, z + h]
        for k in range(3):
            p.face([(a, y, zb[k]), (c, y, zb[k]), (c, y, zb[k + 1]), (a, y, zb[k + 1])], GOLD if k == 1 else col, j + .05)
        p.face([(a, y, z + h), (c, y, z + h), (c, y1, z + h), (a, y1, z + h)], PAPER, .1)
        for nb, xx, sgn in ((items[i - 1] if i else 0, a, -1), (items[i + 1] if i + 1 < len(items) else 0, c, 1)):
            if nb == 0 and i in (0, len(items) - 1) and (i == 0) == (sgn < 0) and i == 0:
                continue                 # pegado al costado del estante
            if nb and nb[2] >= h and nb[3] <= y:
                continue                 # tapado por el vecino
            q = [(xx, y, z), (xx, y1, z), (xx, y1, z + h), (xx, y, z + h)]
            p.face(q if sgn > 0 else q[::-1], col, j - .08)


def board(p, x0, x1, y0, y1, z0, z1, **kw):
    p.box((x0, y0, z0), (x1, y1, z1), WOOD, None, **{"yn": "f", "zn": "f", "zp": "f", **kw})


def loose_book(p, c, rz, size, col, tilt=0.0, ry=0.0):
    """Libro cerrado: tapas, lomo y hojas."""
    w, d, h = size
    old = p.xf
    p.xf = old @ Matrix.Translation(c) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(tilt, 4, "X") @ Matrix.Rotation(ry, 4, "Y")
    t = h * .16
    p.box((-w / 2, -d / 2, 0), (w / 2, d / 2, t), col, "f")
    p.box((-w / 2, -d / 2, h - t), (w / 2, d / 2, h), col, "f")
    p.box((-w / 2, -d / 2, t), (-w / 2 + t, d / 2, h - t), GOLD, "f", zn=None, zp=None, xp=None)
    k = w * .06
    p.box((-w / 2 + t, -d / 2 + k, t), (w / 2 - k, d / 2 - k, h - t), PAPER, "f", zn=None, zp=None, xn=None)
    p.xf = old


def estante(roto):
    p = Piece(120 + roto, (.3, .72))
    F, B = -1.2, 1.2
    p.box((-3.9, -1.15, 0), (3.9, 1.15, .7), WOOD_D, "p", b=.15, d=.1, zn="f", zp="f")
    zs = [.7, 3.0, 5.25, 7.4]
    if not roto:
        for s in (-1, 1):
            a, b = sorted((s * 3.4, s * 3.9))
            p.box((a, F, .7), (b, B, 9.3), WOOD_D, "f", zn=None, zp=None, **{("xp" if s > 0 else "xn"): "p"}, b=.25, d=.1)
        p.box((-3.88, -1.13, 9.3), (3.88, 1.13, 9.9), WOOD, "p", b=.15, d=.12, zn="f")
        p.tube((0, -1.2, 9.6), (0, -1, 0), [(0, .42, GOLD), (.14, .34, GOLD)], 8, None, GOLD)
        for a, b in ((-3.4, 0), (0, 3.4)):
            p.box((a, .95, .7), (b, 1.1, 9.3), WOOD, None, yp="p", yn="f", b=.3, d=.08)
        for i, z in enumerate(zs):
            if i:
                board(p, -3.4, 3.4, -1.05, .95, z - .25, z)
            nxt = (zs + [9.55])[i + 1] - .25
            shelf_books(p, -3.4, 3.4, z, nxt - z - .12)
        return p
    # costados quebrados a distinta altura
    for s, hs in ((-1, (8.9, 8.2, 9.3, 8.0)), (1, (4.4, 5.3, 5.0, 5.9))):
        a, b = sorted((s * 3.4, s * 3.9))
        c = [(b if k & 1 else a, B if k & 2 else F, hs[k - 4] if k & 4 else .7) for k in range(8)]
        p.hexa(c, WOOD_D, "f", zn=None)
    tops = [(-3.4, 8.4), (-2.0, 7.6), (-1.1, 8.0), (.2, 6.3), (1.3, 6.6), (2.3, 5.2), (3.4, 5.4)]
    for (a, ha), (b, hb) in zip(tops, tops[1:]):
        c = [(b if k & 1 else a, 1.18 if k & 2 else .95, (hb if k & 1 else ha) if k & 4 else .7) for k in range(8)]
        p.hexa(c, WOOD, None, yn="f", yp="f", zp="f")
    shelf_books(p, -3.4, 3.4, .7, 2.0, skip=.25)
    board(p, -3.4, 3.4, -1.05, .95, 2.75, 3.0)
    shelf_books(p, -3.4, 1.6, 3.0, 1.9, skip=.3)
    c = [(-3.4, -1.05, 5.0), (.2, -1.05, 5.0), (-3.4, .95, 5.0), (-.5, .95, 5.0), (-3.4, -1.05, 5.25), (-.1, -1.05, 5.25), (-3.4, .95, 5.25), (-.7, .95, 5.25)]
    p.hexa(c, WOOD, "f", xn=None, yp=None)
    shelf_books(p, -3.4, -1.0, 5.25, 1.8, skip=.1)
    # tabla caída apoyada y libros en el suelo
    p.xf = Matrix.Translation((1.9, -1.95, .06)) @ Matrix.Rotation(.12, 4, "Z") @ Matrix.Rotation(-.32, 4, "X")
    p.box((-.2, -.12, 0), (1.3, .12, 4.0), WOOD, "f")
    p.xf = Matrix.Identity(4)
    loose_book(p, (-1.6, -2.2, 0), .5, (1.1, 1.5, .4), RED)
    loose_book(p, (-1.4, -2.1, .4), -.3, (1.0, 1.35, .35), BLUE)
    loose_book(p, (-3.1, -1.9, 0), 1.2, (1.0, 1.4, .38), GREEN)
    return p


def libros_pila():
    p = Piece(140, (.4, .7))
    z = 0
    for i, (w, d, h, col, r) in enumerate(((3.0, 3.9, .8, VIOLET, .1), (2.8, 3.6, .65, RED, -.25), (2.6, 3.4, .75, BLUE, .3), (2.3, 3.1, .55, GREEN, -.05), (2.1, 2.7, .6, ORANGE, .45))):
        loose_book(p, (p.jit(.12), p.jit(.12), z), r, (w, d, h), col)
        z += h
    k = len(p.f)
    loose_book(p, (2.35, -.1, 0), 0, (2.6, 3.0, .55), INDIGO, 0, -1.9)  # apoyado al costado
    p.settle(k)
    p.crystal((0, 0, z), (.1, 0, 1), 1.1, .3, CYAN)
    return p


def libro_atril():
    p = Piece(141)
    p.box((-1.35, -1.35, 0), (1.35, 1.35, .5), STONE, "p", b=.15, d=.12, zn="f")
    p.tube((0, 0, 0), (0, 0, 1), [(.62, .95, STONE_L), (.95, .6, STONE), (2.5, .5, GOLD), (2.6, .66, GOLD), (2.8, .66, STONE_L), (3.2, .95, STONE_L)], 8, None, STONE_D)
    p.xf = Matrix.Translation((0, 0, 3.35)) @ Matrix.Rotation(.42, 4, "X")
    p.box((-1.9, -1.35, -.05), (1.9, 1.35, .16), WOOD_D, "p", b=.12, d=.07)
    p.box((-1.8, -1.42, .23), (1.8, -1.22, .42), GOLD, "f", zn=None)
    # tapas y hojas curvas
    p.box((-1.75, -1.15, .23), (1.75, 1.2, .33), VIOLET, "f", zn=None)
    xs = [0, .2, .55, 1.0, 1.62]
    hs = [.38, .62, .7, .62, .45]
    for s in (-1, 1):
        for i in range(4):
            q = [(s * xs[i], -1.05, hs[i]), (s * xs[i + 1], -1.05, hs[i + 1]), (s * xs[i + 1], 1.1, hs[i + 1]), (s * xs[i], 1.1, hs[i])]
            p.face(q if s > 0 else q[::-1], PAPER, .12 - .1 * (i == 0))
            for y, f in ((-1.05, 1), (1.1, -1)):
                e = [(s * xs[i], y, .33), (s * xs[i + 1], y, .33), (s * xs[i + 1], y, hs[i + 1]), (s * xs[i], y, hs[i])]
                p.face(e if s * f > 0 else e[::-1], PAPER, -.22)
        e = [(s * 1.62, -1.05, .33), (s * 1.62, 1.1, .33), (s * 1.62, 1.1, .45), (s * 1.62, -1.05, .45)]
        p.face(e if s > 0 else e[::-1], PAPER, -.22)
        # dibujo dorado: rombo en cada página, sobre la hoja
        z = .675
        e = [(s * .78, -.5, z + .01), (s * .99, .02, .64), (s * .78, .54, z + .01), (s * .57, .02, .715)]
        p.face(e if s > 0 else e[::-1], [RED, BLUE][s > 0], 0)
    p.xf = Matrix.Identity(4)
    return p


def scope(p, L=1.0):
    """Tubo del telescopio a lo largo de -Y local, con centro en el eje de giro."""
    d = (0, -1, 0)
    prof = [(-4.4, .3, GOLD), (-4.0, .34, GOLD), (-3.9, .22, WOOD_D), (-3.3, .22, GOLD), (-3.25, .5, GOLD), (-2.95, .5, VIOLET), (-2.9, .43, VIOLET), (-.9, .5, GOLD), (-.85, .62, GOLD),
            (-.5, .62, GOLD), (-.45, .56, VIOLET), (2.0, .68, GOLD), (2.05, .82, GOLD), (2.4, .82, GOLD), (2.45, .74, VIOLET), (4.3, .86, GOLD), (4.35, 1.04, GOLD), (4.85, 1.04, GOLD), (4.85, .84, WOOD_D), (4.6, .8, CYAN)]
    p.tube((0, 0, 0), d, prof, 12, CYAN, CYAN)


def telescopio(caido):
    p = Piece(150 + caido, (.28, .8))
    legs = (.5, .5 + 2 * math.pi / 3, .5 + 4 * math.pi / 3)

    def tripod(which):
        for k, a in enumerate(legs):
            if k not in which:
                continue
            o = V((math.cos(a), math.sin(a), 0))
            s = V((-math.sin(a), math.cos(a), 0))
            rs = []
            for r, z, w in ((2.75, 0, .2), (2.55, .35, .27), (.35, 4.3, .2)):
                c = o * r + V((0, 0, z))
                rs.append([c + o * w - s * w, c + o * w + s * w, c - o * w + s * w, c - o * w - s * w])
            p.loft(rs, [GOLD, WOOD], GOLD, None)
        p.tube((0, 0, 3.9), (0, 0, 1), [(0, .3, GOLD), (.15, .72, GOLD), (.6, .72, GOLD), (.75, .4, WOOD_D), (1.0, .4, GOLD)], 8, GOLD, GOLD)

    def fork():
        p.box((-.95, -.3, 4.9), (.95, .3, 5.2), GOLD, "f")
        for s in (-1, 1):
            a, b = sorted((s * .7, s * .95))
            p.box((a, -.3, 5.2), (b, .3, 6.7), GOLD, "f", zn=None)

    if not caido:
        tripod((0, 1, 2))
        fork()
        p.xf = Matrix.Translation((0, 0, 6.3)) @ Matrix.Rotation(-.6, 4, "X")
        scope(p)
        p.xf = Matrix.Identity(4)
        return p
    # trípode volcado y tubo en el suelo
    p.xf = Matrix.Translation((-.6, 4.9, 0)) @ Matrix.Rotation(.25, 4, "Z") @ Matrix.Rotation(1.43, 4, "X") @ Matrix.Rotation(-1.0236, 4, "Z")
    tripod((0, 2))
    p.settle(0)
    k = len(p.f)
    p.xf = Matrix.Translation((.3, -1.6, .98)) @ Matrix.Rotation(1.15, 4, "Z") @ Matrix.Rotation(.025, 4, "X")
    scope(p)
    p.settle(k)
    p.xf = Matrix.Identity(4)
    # pata rota y vidrios
    p.xf = Matrix.Translation((-3.0, 1.2, .2)) @ Matrix.Rotation(.9, 4, "Z")
    p.box((-1.6, -.2, -.2), (1.5, .2, .2), WOOD, "f", xp="p")
    p.xf = Matrix.Identity(4)
    for q, h, d in (((4.9, -4.5), .7, (.6, -.2, .7)), ((5.5, -3.6), .5, (-.4, -.5, .8)), ((5.9, -4.6), .45, (.3, .5, .7))):
        p.crystal((q[0], q[1], -.02), d, h, .2, CYAN, 4)
    return p


# ---------------------------------------------------------------- cristales
def cristal(k):
    p = Piece(170 + k)
    sets = [
        [((0, 0), (.08, .05, 1), 2.6, .55), ((.55, -.2), (.7, -.3, 1), 1.1, .3), ((-.45, .25), (-.6, .4, 1), .9, .26)],
        [((0, 0), (-.1, .05, 1), 4.6, .8), ((.8, -.25), (.45, -.2, 1), 3.0, .55), ((-.8, .1), (-.55, .1, 1), 2.4, .5), ((.15, -.8), (.1, -.75, 1), 1.7, .4), ((.1, .8), (.1, .7, 1), 1.9, .42)],
        [((0, 0), (.06, 0, 1), 8.0, 1.25), ((1.35, -.3), (.35, -.12, 1), 5.4, .85), ((-1.35, .2), (-.38, .08, 1), 4.6, .8), ((.3, 1.3), (.1, .5, 1), 3.8, .7), ((-.4, -1.3), (-.12, -.55, 1), 3.2, .65),
         ((1.7, -1.3), (.7, -.55, 1), 2.0, .42), ((-1.8, -1.0), (-.75, -.45, 1), 1.8, .4), ((-1.4, 1.4), (-.6, .6, 1), 2.2, .45)],
    ][k]
    for (x, y), d, h, r in sets:
        dd = V(d).normalized()
        # base horizontal en z = 0
        n = 6
        u, v, w = frame(dd)
        tw = p.rnd.uniform(0, 1)
        base = [V((x + r * .8 * math.cos(tw + 2 * math.pi * i / n), y + r * .8 * math.sin(tw + 2 * math.pi * i / n), 0)) for i in range(n)]
        c = V((x, y, 0)) + dd * h * .7
        # hombro alineado con la base para no torcer las caras
        mid = [c + r * (b - V((x, y, 0))).normalized() + V((0, 0, p.jit(.05) * h)) - dd * 0 for b in base]
        tip = V((x, y, 0)) + dd * h + V((p.jit(.2) * r, p.jit(.2) * r, 0))
        p.loft([base, mid, [tip] * n], PINK, None, None, None, [.2, .65, .97])
    return p


# ---------------------------------------------------------------- caras ocultas
def prune(ob):
    """Borra las caras desde las que ningún rayo llega al exterior."""
    me = ob.data
    # con triángulos: las caras de 4 lados no planas se taparían a sí mismas
    me.calc_loop_triangles()
    bvh = BVHTree.FromPolygons([v.co for v in me.vertices], [t.vertices for t in me.loop_triangles])
    g = math.pi * (3 - math.sqrt(5))
    D = [V((math.cos(i * g) * math.sqrt(1 - z * z), math.sin(i * g) * math.sqrt(1 - z * z), z)) for i in range(120) for z in [1 - 2 * (i + .5) / 120]]
    seen = set()
    W = [(i / 6, j / 6, (6 - i - j) / 6) for i in range(1, 5) for j in range(1, 6 - i)] + [(.96, .02, .02), (.02, .96, .02), (.02, .02, .96)]
    for t in me.loop_triangles:
        if t.polygon_index in seen:
            continue
        a, b, c = (me.vertices[i].co for i in t.vertices)
        if any(d.dot(t.normal) > .03 and bvh.ray_cast(a * w[0] + b * w[1] + c * w[2] + t.normal * .002, d)[0] is None for w in W for d in D):
            seen.add(t.polygon_index)
    bm = bmesh.new()
    bm.from_mesh(me)
    dead = [f for f in bm.faces if f.index not in seen]
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(me)
    bm.free()


# ---------------------------------------------------------------- todo
def make_all():
    for d in ("fbx", "texturas", "imagenes"):
        os.makedirs(os.path.join(ROOT, d), exist_ok=True)
    M = {
        "arena": material("Arena", palette_image("paleta_arena_1024", 1024)),
        "varita": material("Varita", palette_image("paleta_varita_256", 256), rough=.5),
        "ropa": material("Cosmeticos", palette_image("paleta_cosmeticos_512", 512)),
        "escudo": material("Escudo", shield_image("escudo_runas_512"), alpha=True, emit=.6, rough=.3),
        "hielo": material("Hielo", color=(140, 226, 255), emit=.35, rough=.15),
        "c1": material("CristalCian", color=(92, 214, 255), emit=.35, rough=.2),
        "c2": material("CristalVioleta", color=(176, 96, 255), emit=.35, rough=.2),
        "c3": material("CristalRosa", color=(255, 110, 214), emit=.35, rough=.2),
    }
    defs = [
        ("varita_basica", varita(), "varita", 800), ("sombrero_mago", sombrero(), "ropa", 1500), ("capa_corta", capa(), "ropa", 2000),
        ("lanza_hielo", lanza(), "hielo", 300), ("escudo_arcano", escudo(), "escudo", 500),
        ("muro_8", muro(8), "arena", 500), ("muro_16", muro(16), "arena", 500), ("piso_8", piso(8), "arena", 500), ("piso_16", piso(16), "arena", 500),
        ("escalera_8", escalera(8), "arena", 500), ("escalera_16", escalera(16), "arena", 500),
        ("columna_entera", columna(0), "arena", 1000), ("columna_rota", columna(1), "arena", 1000), ("arco_entero", arco(0), "arena", 1000), ("arco_roto", arco(1), "arena", 1000),
        ("estante_entero", estante(0), "arena", 1500), ("estante_roto", estante(1), "arena", 1500), ("libros_pila", libros_pila(), "arena", 1500), ("libro_atril", libro_atril(), "arena", 1500),
        ("telescopio_entero", telescopio(0), "arena", 1500), ("telescopio_caido", telescopio(1), "arena", 1500),
        ("cristal_chico", cristal(0), "c1", 300), ("cristal_mediano", cristal(1), "c2", 300), ("cristal_grande", cristal(2), "c3", 300),
    ]
    sc = bpy.context.scene
    col = bpy.data.collections.get("Modelos") or bpy.data.collections.new("Modelos")
    if col.name not in sc.collection.children:
        sc.collection.children.link(col)
    res = []
    for name, p, mat, lim in defs:
        ob = p.build(name, M[mat], smooth=name == "escudo_arcano")
        col.objects.link(ob)
        prune(ob)
        ob["limite_tris"] = lim
        me = ob.data
        me.calc_loop_triangles()
        res.append((name, len(me.loop_triangles), lim, tuple(round(x, 2) for x in ob.dimensions)))
    return res
