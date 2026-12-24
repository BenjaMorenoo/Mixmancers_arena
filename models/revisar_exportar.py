"""Revisa las piezas, guarda el .blend y exporta un .fbx por pieza."""
import bpy, os, random, math
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

ROOT = r"C:\Users\benja\Mixmancers_arena\models"


def dirs(n=48):
    g = math.pi * (3 - math.sqrt(5))
    return [V((math.cos(i * g) * math.sqrt(1 - z * z), math.sin(i * g) * math.sqrt(1 - z * z), z)) for i in range(n) for z in [1 - 2 * (i + .5) / n]]


def revisar(nombres=None):
    """Sin nombres revisa todas las piezas."""
    D = dirs()
    out = []
    for o in bpy.data.collections["Modelos"].objects:
        if nombres and o.name not in nombres:
            continue
        me = o.data
        me.calc_loop_triangles()
        bvh = BVHTree.FromPolygons([v.co for v in me.vertices], [t.vertices for t in me.loop_triangles])
        hidden, inverted = [], []
        for t in me.loop_triangles:
            a, b, c = (me.vertices[i].co for i in t.vertices)
            n = t.normal
            front = back = 0      # rayos que escapan por cada lado
            for w in ((1 / 3, 1 / 3, 1 / 3), (.8, .1, .1), (.1, .8, .1), (.1, .1, .8)):
                p = a * w[0] + b * w[1] + c * w[2]
                for d in D:
                    s = d.dot(n)
                    if abs(s) < .05:
                        continue
                    if bvh.ray_cast(p + n * (.002 if s > 0 else -.002), d)[0] is None:
                        if s > 0:
                            front += 1
                        else:
                            back += 1
            if front == 0:
                (inverted if back else hidden).append(t.index)
        uv = [l.uv for l in me.uv_layers[0].data]
        out.append(dict(n=o.name, tris=len(me.loop_triangles), lim=o["limite_tris"], ocultas=len(hidden), invertidas=len(inverted),
                        uv=len(me.uv_layers) == 1 and all(0 <= c <= 1 for q in uv for c in q), escala=tuple(o.scale) == (1, 1, 1),
                        degeneradas=sum(t.area < 1e-6 for t in me.loop_triangles), zmin=round(min(v.co.z for v in me.vertices), 3), idx=(hidden + inverted)[:12]))
    return out


def exportar(nombres=None):
    """Sin nombres exporta todas las piezas."""
    sc = bpy.data.scenes[0]
    bpy.context.window.scene = sc
    for o in bpy.data.collections["Modelos"].objects:
        if nombres and o.name not in nombres:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        loc = o.location.copy()
        o.location = (0, 0, 0)
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.fbx(filepath=os.path.join(ROOT, "fbx", o.name + ".fbx"), use_selection=True, object_types={"MESH"}, apply_scale_options="FBX_SCALE_UNITS",
                                 axis_forward="-Z", axis_up="Y", use_triangles=True, mesh_smooth_type="FACE", path_mode="COPY", embed_textures=True, bake_anim=False, add_leaf_bones=False)
        o.location = loc
    bpy.ops.object.select_all(action="DESELECT")
