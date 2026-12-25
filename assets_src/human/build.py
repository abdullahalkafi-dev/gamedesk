"""Builds the man or the woman: meshes, skeleton, face shapes, clips, the game file and its textures.
Run: blender -b --factory-startup --python build.py -- sex=m|f [blend=C:/folder/file.blend]"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
ARGS = dict(a.split("=", 1) for a in sys.argv[sys.argv.index("--") + 1:]) if "--" in sys.argv else {}
SEX = ARGS.get("sex", "m")

import spec
spec.use(SEX)

import bmesh
import bpy
import numpy as np
from mathutils import Vector

import body as B
import clips
import clothes as C
import face_parts as F
import hair as HR
import head as H
import identity
import moves
import rig as R
import sdf
from sdf import A, axis, step

GAME = os.path.normpath(os.path.join(HERE, "..", "..", "games", "island", "characters"))
T0 = time.time()
bpy.ops.wm.read_factory_settings(use_empty=True)
SCENE = bpy.context.scene
SCENE.render.fps = 30
CHAR = bpy.data.collections.new("CHAR")
SCENE.collection.children.link(CHAR)
MATS = {}


def log(*a):
    print("BUILD", f"{time.time() - T0:5.1f}s", *a, flush=True)


# ------------------------------------------------------------------ textures the game materials use
def save_picture(name, rgb, alpha=None):
    h, w = rgb.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=alpha is not None, is_data=True)
    a = np.ones((h, w)) if alpha is None else alpha
    im.pixels.foreach_set(np.dstack([rgb, a]).astype(np.float32).ravel())
    im.filepath_raw = os.path.join(GAME, "textures", name + ".png")
    im.file_format = "PNG"
    im.save()


def normal_picture(name, height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, -dy, np.ones_like(dx)])
    save_picture(name, n / np.linalg.norm(n, axis=2, keepdims=True) * .5 + .5)


def smooth_noise(n, cells, seed):
    g = np.random.default_rng(seed).random((cells, cells))
    t = np.arange(n) / n * cells
    i = t.astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)
    a = g[i][:, i] * (1 - f)[None] + g[i][:, (i + 1) % cells] * f[None]
    b = g[(i + 1) % cells][:, i] * (1 - f)[None] + g[(i + 1) % cells][:, (i + 1) % cells] * f[None]
    return a * (1 - f)[:, None] + b * f[:, None]


def pictures():
    os.makedirs(os.path.join(GAME, "textures"), exist_ok=True)
    n = 512
    y, x = np.mgrid[0:n, 0:n] / n
    pores = smooth_noise(n, 128, 1) * .5 + smooth_noise(n, 64, 2) * .5 - .5 * (smooth_noise(n, 170, 3) > .80)
    normal_picture("skin_normal", pores, .9)
    mottle = np.dstack([smooth_noise(n, 9, 11) * .6 + smooth_noise(n, 37, 12) * .4, smooth_noise(n, 23, 13), smooth_noise(n, 150, 14)])
    save_picture("skin_mottle", mottle)
    knit = np.abs(np.sin(np.pi * 64 * x)) ** .7 * (.7 + .3 * np.abs(np.sin(np.pi * 64 * y + np.pi * np.abs(np.sin(np.pi * 64 * x)))))
    normal_picture("knit_normal", knit + .3 * smooth_noise(n, 32, 4), .8)
    twill = (np.sin(2 * np.pi * (64 * x + 64 * y)) * .5 + .5) ** 1.5 * (.75 + .25 * smooth_noise(n, 128, 5))
    normal_picture("twill_normal", twill + .35 * smooth_noise(n, 32, 6), .8)
    lum, cover = F.hair_picture(512)
    save_picture("hair", np.dstack([lum] * 3), cover)
    save_picture("eye", np.clip(F.eye_picture(512), 0, 1) ** (1 / 2.2))


def material(name, painted=True):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    if painted:
        nt = m.node_tree
        va = nt.nodes.new("ShaderNodeVertexColor")
        va.layer_name = "Paint"
        nt.links.new(va.outputs[0], nt.nodes["Principled BSDF"].inputs["Base Color"])
    MATS[name] = m
    return m


# ------------------------------------------------------------------ mesh helpers
class Geo:
    """Points in body metres plus faces, material slot per face."""
    def __init__(self, v, f, mats, slot=None):
        self.v, self.f, self.mats = np.asarray(v, float), [tuple(int(i) for i in q) for q in f], mats
        self.slot = [0] * len(self.f) if slot is None else list(slot)


def to_bm(v, f):
    bm = bmesh.new()
    vs = [bm.verts.new((p[0], -p[1], p[2])) for p in v]
    for q in f:
        try:
            bm.faces.new([vs[i] for i in q])
        except ValueError:
            pass
    bm.normal_update()
    return bm


def from_bm(bm):
    bm.verts.index_update()
    v = np.array([(p.co.x, -p.co.y, p.co.z) for p in bm.verts])
    return v, [tuple(q.index for q in f.verts) for f in bm.faces], [f.material_index for f in bm.faces]


def heal(bm, name):
    """Remove the rare spots where the surface touches itself, and close the small holes again."""
    for _ in range(8):
        bad = [e for e in bm.edges if len(e.link_faces) > 2]
        if bad:
            bmesh.ops.delete(bm, geom=list({v for e in bad for v in e.verts}), context="VERTS")
        loose = [v for v in bm.verts if not v.link_faces]
        if loose:
            bmesh.ops.delete(bm, geom=loose, context="VERTS")
        edge = [e for e in bm.edges if len(e.link_faces) == 1]
        if not edge and not bad:
            break
        bmesh.ops.holes_fill(bm, edges=edge, sides=0)
        big = [f for f in bm.faces if len(f.verts) > 4]
        if big:
            bmesh.ops.triangulate(bm, faces=big)
        dup = [e for e in bm.edges if len(e.link_faces) == 1]
        if dup and not bad:
            bmesh.ops.delete(bm, geom=list({v for e in dup for v in e.verts}), context="VERTS")
    # drop crumbs: keep pieces with a real size
    seen = set()
    for v0 in list(bm.verts):
        if v0 in seen:
            continue
        stack, part = [v0], []
        seen.add(v0)
        while stack:
            v = stack.pop()
            part.append(v)
            for e in v.link_edges:
                o = e.other_vert(v)
                if o not in seen:
                    seen.add(o)
                    stack.append(o)
        if len(part) < 60:
            bmesh.ops.delete(bm, geom=part, context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bad = sum(len(e.link_faces) != 2 for e in bm.edges)
    if bad:
        log("  ! still open", name, bad)
    return bm


def reduce(bm, target, protect=None, symmetric=False):
    """Fewer triangles; points with a high protect value (0..1) keep more detail."""
    me = bpy.data.meshes.new("tmp")
    bm.to_mesh(me)
    ob = bpy.data.objects.new("tmp", me)
    SCENE.collection.objects.link(ob)
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    if tris > target:
        mod = ob.modifiers.new("d", "DECIMATE")
        mod.ratio = target / tris
        mod.use_collapse_triangulate = False
        if symmetric:
            mod.use_symmetry, mod.symmetry_axis = True, "X"
        if protect is not None:
            v = np.empty(len(me.vertices) * 3)
            me.vertices.foreach_get("co", v)
            v = v.reshape(-1, 3) * A([1, -1, 1])
            k = protect(v)
            g = ob.vertex_groups.new(name="keep")
            for lv in range(0, 11):
                ids = np.nonzero(np.round(k * 10) == lv)[0].tolist()
                if ids:
                    g.add(ids, lv / 10, "REPLACE")
            mod.vertex_group, mod.invert_vertex_group, mod.vertex_group_factor = "keep", True, 1.0
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me2 = bpy.data.meshes.new_from_object(ev)
    bm.free()
    out = bmesh.new()
    out.from_mesh(me2)
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    bpy.data.meshes.remove(me2)
    return out


def iron(bm):
    """Flatten the rare tiny triangle that the reduction leaves folded over."""
    for _ in range(4):
        odd = []
        for f in bm.faces:
            near = [g for e in f.edges for g in e.link_faces if g is not f]
            if f.calc_area() < 4e-5 and near and f.normal.dot(sum((g.normal for g in near), Vector())) < -.25 * len(near):
                odd.append(f)
        if not odd:
            break
        for v in {v for f in odd for v in f.verts}:
            v.co = sum((e.other_vert(v).co for e in v.link_edges), Vector()) / len(v.link_edges)
        bm.normal_update()


def open_end(bm, co, no, wanted, depth=.022, inset=.004, inward=None):
    """Cut the solid cloth with a plane (points on the +no side go), then fold the hem inwards and close it deep inside."""
    co, no = Vector((co[0], -co[1], co[2])), Vector((no[0], -no[1], no[2])).normalized()
    faces = [f for f in bm.faces if wanted(f.calc_center_median())]
    geom = faces + list({e for f in faces for e in f.edges}) + list({v for f in faces for v in f.verts})
    way = Vector((inward[0], -inward[1], inward[2])).normalized() if inward is not None else -no
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no, dist=1e-6, clear_outer=False)
    gone = [f for f in bm.faces if wanted(f.calc_center_median()) and (f.calc_center_median() - co).dot(no) > 1e-6]
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    left = {e for e in bm.edges if len(e.link_faces) == 1}
    loops = 0
    while left:
        e = left.pop()
        ring, v = [e.verts[0]], e.verts[1]
        while v is not ring[0]:
            ring.append(v)
            e = next(x for x in v.link_edges if x in left)
            left.discard(e)
            v = e.other_vert(v)
        c = sum((v.co for v in ring), Vector()) / len(ring)
        prev = ring
        for k, (d, i) in enumerate(((-.0015, inset * .75), (.004, inset), (depth, inset + .002))):
            new = []
            for v0 in ring:
                r = v0.co - c
                r -= no * r.dot(no)
                new.append(bm.verts.new(v0.co - r.normalized() * i + way * d))
            for a in range(len(ring)):
                b = (a + 1) % len(ring)
                bm.faces.new((prev[a], prev[b], new[b], new[a]))
            prev = new
        bm.faces.new(prev)
        loops += 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return loops


def make(name, geo, weights, rig, uv=None, paint=None, keys=None, uv2=None, normals=None):
    """geo in body metres. uv2 carries the rest position (x, z) that cloth patterns are drawn with."""
    v = geo.v * A([1, -1, 1])
    me = bpy.data.meshes.new(name)
    me.from_pydata(v.tolist(), [], geo.f)
    for m in geo.mats:
        me.materials.append(material(m))
    me.polygons.foreach_set("material_index", geo.slot)
    me.polygons.foreach_set("use_smooth", [True] * len(geo.f))
    corner = np.array([i for q in geo.f for i in q])
    layer = me.uv_layers.new(name="UVMap")
    if uv is None:                                            # flat maps from the nearest side, 1 unit = 24 cm
        me.update()
        out = []
        for p in me.polygons:
            n = [abs(c) for c in p.normal]
            ax = (1, 2) if n[0] == max(n) else ((0, 2) if n[1] == max(n) else (0, 1))
            out += [(v[i][ax[0]] / .24, v[i][ax[1]] / .24) for i in p.vertices]
        uv = np.array(out)
    else:
        uv = np.asarray(uv)[corner]
    layer.data.foreach_set("uv", uv.astype(np.float32).ravel())
    if uv2 is not None:
        me.uv_layers.new(name="UV2").data.foreach_set("uv", np.asarray(uv2)[corner].astype(np.float32).ravel())
    a = me.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    paint = np.ones((len(v), 3)) if paint is None else paint
    a.data.foreach_set("color", np.c_[np.clip(paint, 0, 1), np.ones(len(v))].astype(np.float32).ravel())
    me.color_attributes.active_color = a
    if normals is not None:
        me.normals_split_custom_set_from_vertices((np.asarray(normals) * A([1, -1, 1])).tolist())
    ob = bpy.data.objects.new(name, me)
    CHAR.objects.link(ob)
    weights = np.round(weights, 4)
    big = weights.argmax(1)
    weights[np.arange(len(v)), big] += 1 - weights.sum(1)            # the rounded shares add up to exactly 1
    for j in np.nonzero(weights.any(0))[0]:
        g = ob.vertex_groups.new(name=R.NAMES[j])
        w = np.round(weights[:, j], 4)
        for val in np.unique(w[w > 0]):
            g.add(np.nonzero(w == val)[0].tolist(), float(val), "REPLACE")
    if keys:
        ob.shape_key_add(name="Basis")
        for k, d in keys.items():
            sk = ob.shape_key_add(name=k)
            sk.data.foreach_set("co", (v + d * A([1, -1, 1])).astype(np.float32).ravel())
            sk.value = 0
    ob.parent = rig
    mod = ob.modifiers.new("Skeleton", "ARMATURE")
    mod.object = rig
    tris = sum(len(q) - 2 for q in geo.f)
    log(f"{name}: {tris} triangles")
    return ob


def merge(*geos):
    v, f, mats, slot, n = [], [], [], [], 0
    for g in geos:
        v.append(g.v)
        f += [tuple(i + n for i in q) for q in g.f]
        for m in g.mats:
            if m not in mats:
                mats.append(m)
        slot += [mats.index(g.mats[s]) for s in g.slot]
        n += len(g.v)
    return Geo(np.concatenate(v), f, mats, slot)


def outward(v, f):
    """Turn closed pieces so their faces look outwards (in Blender's axes)."""
    bm = to_bm(v, f)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.index_update()
    out = [tuple(q.index for q in p.verts) for p in bm.faces]
    bm.free()
    return out


def pair(v, f, slots=None):
    """Left part plus its mirror image."""
    m = v * A([-1, 1, 1])
    return np.concatenate([v, m]), list(f) + [tuple(i + len(v) for i in q[::-1]) for q in f], None if slots is None else list(slots) * 2


def normals_of(v, f):
    n = np.zeros_like(v)
    for q in f:
        p = v[list(q)]
        c = np.cross(p[2] - p[0], p[-1] - p[1]) if len(q) == 4 else np.cross(p[1] - p[0], p[2] - p[0])
        n[list(q)] += c
    return -n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]           # the meshes are wound mirrored here


def occlusion(fn, v, n, reach):
    """How open the surface is: 1 in the free, lower in creases and corners. Returned as N x 3 shades."""
    open_ = .5 * np.clip(fn(v + n * reach) / reach, 0, 1) + .5 * np.clip(fn(v + n * reach * 3) / (reach * 3), 0, 1)
    return (.45 + .55 * np.clip(open_ * 1.15, 0, 1))[:, None] * np.ones((1, 3))


# ------------------------------------------------------------------ head
def head_object(rig):
    v, f = H.mesh()
    bm = heal(to_bm(v / 1000, f), "head")

    def keep(p):
        q = H.side(p * 1000)
        eye = step(30, 17, sdf.length((q - H.EYE) * A([1, .8, 1.15])))
        mouth = step(40, 22, sdf.length((q - A([0, 84, -68])) * A([.62, .8, 1.25])))
        nose = step(34, 18, sdf.length(q - A([0, 98, -34])))
        ear = step(42, 26, sdf.length(q - A([76, -12, -8])))
        return np.clip(np.maximum.reduce([eye, mouth, nose * .85, ear * .45, .40 * step(5, 45, q[:, 1]) * step(-138, -120, q[:, 2])]), .02, 1)
    bm = heal(reduce(bm, 11500, keep, True), "head")
    v, f, _ = from_bm(bm)
    bm.free()
    mm = v * 1000
    n = len(mm)
    geo = [Geo(mm, f, ["SKIN"])]
    blotch = 1 + B.noise(mm, 1 / 11.0, 7)[:, None] * A([.012, .040, .040])          # skin is never one flat color
    shade = occlusion(H.shape, mm, normals_of(mm, f), 7.0)
    paint = [H.tint(mm) * HR.scalp_shade(mm) * blotch * (.35 + .65 * shade)]
    uv = [np.stack([np.arctan2(mm[:, 0], mm[:, 1] + 10) * 90 / 60, mm[:, 2] / 60], 1)]
    weight = [R.head_weights(mm)]
    keys = {k: [fn(mm)] for k, fn in H.SHAPES.items()}
    keys.update({"id_" + k: [fn(mm)] for k, fn in identity.FEATURES.items()})

    def more(v, f, mat, w, c=None, t=None, move=None, anchor=None):
        geo.append(Geo(v, f, [mat]))
        paint.append(np.ones((len(v), 3)) if c is None else np.broadcast_to(c, (len(v), 3)))
        uv.append(np.zeros((len(v), 2)) if t is None else t)
        weight.append(w)
        for k in keys:
            if k.startswith("id_"):                                     # lashes and brows ride on the skin, the eyes stay
                at = v if anchor is None else anchor
                keys[k].append(0 * v if mat == "EYE" else identity.FEATURES[k[3:]](at))
            else:
                keys[k].append(0 * v if move is None else move(k, v))
    for s, nm in ((1, "LeftEye"), (-1, "RightEye")):
        ev, ef, eu = F.eyeball(s, 20, 13)
        more(ev, outward(ev, ef), "EYE", R.one_bone(len(ev), nm), t=eu)
    tv, tf, tc = F.teeth(True)
    more(tv, outward(tv, tf), "MOUTH", R.one_bone(len(tv), "Head"), tc)
    down = lambda k, v: H.turn(v, H.JAW_PIVOT, H.JAW_DEG.get(k, 0)) - v
    tv, tf, tc = F.teeth(False)
    more(tv, outward(tv, tf), "MOUTH", R.one_bone(len(tv), "Jaw"), tc, move=down)
    tv, tf = F.tongue()

    def lick(k, v):
        d = down(k, v)
        if k == "viseme_L":
            d = d + H.vec(0 * v[:, 0], 3.0 * step(50, 74, v[:, 1]), 9.5 * step(44, 74, v[:, 1]))
        return d
    more(tv, outward(tv, tf), "MOUTH", R.one_bone(len(tv), "Jaw"), A([.56, .19, .18]), move=lick)
    br, la = F.Part(), F.Part()
    F.brows(br)
    F.lashes(la)
    br, la = br.done(), la.done()
    more(br["v"], br["f"], "BROW", R.one_bone(len(br["v"]), "Head"), br["c"], br["uv"], lambda k, v: H.SHAPES[k](br["anchor"]), br["anchor"])

    def swing(k, v):
        d = 0 * v
        for s, nm in ((1, "Left"), (-1, "Right")):
            am = {"eyeBlink" + nm: (1, 0), "eyeSquint" + nm: (.45, 1), "eyeWide" + nm: (-.22, 0)}.get(k)
            if am:
                on = la["anchor"][:, 0] * s > 0
                t = H.blink(la["anchor"], s, am[0], am[1], angle_only=True)
                q = v - H.EYE * A([s, 1, 1])
                r = np.stack([q[:, 0], q[:, 1] * np.cos(t) - q[:, 2] * np.sin(t), q[:, 1] * np.sin(t) + q[:, 2] * np.cos(t)], 1) - q
                d[on] = r[on]
        return d
    more(la["v"], la["f"], "LASH", R.one_bone(len(la["v"]), "Head"), la["c"], la["uv"], swing, la["anchor"])
    g = merge(*geo)
    g.v = g.v / 1000 + B.HEAD_AT
    make("BODY_head", g, np.concatenate(weight), rig, np.concatenate(uv), np.concatenate(paint), {k: np.concatenate(d) / 1000 for k, d in keys.items()})


def hair_weights(mm):
    """Hair rides on the head; what hangs below the chin goes with the upper body."""
    W = R.Weights(len(mm))
    hd = step(-190, -80, mm[:, 2])
    W.add("Head", hd)
    W.add("UpperChest", 1 - hd)
    return W.done()


def hair_object(rig, name, style):
    cv, cf = style.cap()
    bm = heal(reduce(heal(to_bm(cv, cf), name), 2600), name)
    cv, cf, _ = from_bm(bm)
    bm.free()
    geos = [Geo(cv, cf, ["HAIRCAP"])]
    paint = [np.full((len(cv), 3), .62)]
    uvs = [np.stack([np.arctan2(cv[:, 0], cv[:, 1] + 20) / (2 * np.pi) * 6, sdf.length(cv - A([0, -40, 130])) / 80], 1)]
    normals = [normals_of(cv, cf)]
    if hasattr(style, "knot"):
        centre, radius = style.knot
        kv, kf = sdf.surface(lambda p: sdf.ellipsoid(p, centre, radius), *(axis(c - r - 8, c + r + 8, lambda x: 9.0) for c, r in zip(centre, radius)), 3)
        geos.append(Geo(kv, kf, ["HAIRCAP"]))
        paint.append(np.full((len(kv), 3), .6))
        uvs.append(np.stack([kv[:, 0] / 90, kv[:, 2] / 80], 1))
        normals.append(normals_of(kv, kf))
    v, f, c, uv, nv = style.done()
    geos.append(Geo(v, f, ["HAIR"]))
    paint.append(c)
    uvs.append(uv)
    normals.append(nv)
    g = merge(*geos)
    w = hair_weights(g.v)
    g.v = g.v / 1000 + B.HEAD_AT
    make(name, g, w, rig, np.concatenate(uvs), np.concatenate(paint), normals=np.concatenate(normals))


# ------------------------------------------------------------------ skin below the head
def arm_object(name, target, rig, start):
    """Bare arms with hands from start millimetres below the shoulder."""
    v, f = sdf.surface(lambda p: sdf.smax(B.arm_hand(p), start - p[..., 0], 4),
                       axis(start - 23, 742, sdf.fine([(550, 740, 3.3)], 12, .09)), axis(-64, 92, sdf.fine([(-46, 74, 2.7)], 6, .3)),
                       axis(-66, 66, sdf.fine([(-32, 14, 2.8)], 6, .22)), 4)
    bm = heal(to_bm(v / 1000, f), name)
    bm = heal(reduce(bm, target, lambda p: np.clip(step(B.WRIST - 130, B.WRIST - 10, p[:, 0] * 1000), .06, .72)), name)
    v, f, _ = from_bm(bm)
    bm.free()
    mm = v * 1000
    shade = occlusion(B.arm_hand, mm, normals_of(mm, f), 6.0)
    geos, cols = [Geo(mm, f, ["SKIN"])], [B.arm_tint(mm) * (.4 + .6 * shade)]
    w = {}
    for n in ("Left", "Right"):
        W = R.Weights(len(mm))
        R.arm_weights(W, mm[:, 0], np.ones(len(mm)), n, mm - A([B.WRIST, 0, 0]))
        w[n] = [W.done()]
    for nv, nf, finger in B.nails():
        q = nv + A([B.WRIST, 0, 0])
        geos.append(Geo(q, outward(q, nf), ["NAIL"]))
        cols.append(np.ones((len(q), 3)))
        for n in ("Left", "Right"):
            w[n].append(R.one_bone(len(q), n + finger + "Distal"))
    g = merge(*geos)
    left = B.from_arm(g.v)
    lf = outward(left, g.f)
    v2, f2, s2 = pair(left, lf, g.slot)
    make(name, Geo(v2, f2, g.mats, s2), np.concatenate(w["Left"] + w["Right"]), rig, paint=np.concatenate(cols * 2))


def leg_weights(v):
    w = R.body_weights(v)
    foot = step(.115, .06, v[:, 2])
    for n, s in (("Left", 1), ("Right", -1)):
        on = v[:, 0] * s > 0
        w[on] = w[on] * (1 - foot[on])[:, None] + R.shoe_weights(v[on], n) * foot[on][:, None]
    return w


def leg_object(name, top, target, rig):
    v, f = sdf.surface(B.bare_leg, axis(0, .25, lambda x: .0065, True), axis(-.13, .23, lambda x: .0060), axis(-.015, .66, lambda z: .0045 if z < .09 else .012), 3)
    bm = heal(to_bm(v, f), name)
    open_end(bm, A([0, 0, top]), A([0, 0, 1]), lambda c: True, depth=.02)
    bm = heal(reduce(bm, target, lambda p: np.clip(step(.11, .05, p[:, 2]), .1, .8)), name)
    v, f, _ = from_bm(bm)
    bm.free()
    paint = occlusion(B.bare_leg, v, normals_of(v, f), .008)
    make(name, Geo(v, f, ["SKIN"]), leg_weights(v), rig, paint=paint)


# ------------------------------------------------------------------ clothes
def smooth_shoulders(bm):
    near = [v for v in bm.verts if abs(v.co.x) > .085 and 1.27 < v.co.z < 1.52]
    for _ in range(6):
        bmesh.ops.smooth_vert(bm, verts=near, factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)


def cloth_uv2(v):
    return np.stack([v[:, 0] + np.where(v[:, 1] > -.015, 0.0, 10.0), v[:, 2]], 1)


def long_weights(v):
    """A long tunic hangs from the hips and is carried along by the thighs without tearing apart in the middle."""
    w = R.body_weights(v)
    low = step(1.04, .90, v[:, 2]) * step(.30, .24, np.abs(v[:, 0]))
    W = R.Weights(len(v))
    thigh = step(1.0, .74, v[:, 2])
    left = step(-.11, .11, v[:, 0])
    W.add("Hips", 1 - thigh)
    W.add("LeftUpperLeg", thigh * left)
    W.add("RightUpperLeg", thigh * (1 - left))
    return w * (1 - low)[:, None] + W.w * low[:, None]


def cloth_object(name, fn, box, target, mat, rig, cuts=(), h=.0105, keep=None, weights=None, smooth=True):
    v, f = sdf.surface(fn, axis(0, box[0], lambda x: h, True), axis(box[1], box[2], lambda x: h), axis(box[3], box[4], lambda x: h), 3)
    bm = heal(to_bm(v, f), name)
    for c in cuts:
        assert open_end(bm, *c[:3], **(c[3] if len(c) > 3 else {})) >= 1, (name, "no opening")
    bm = heal(reduce(bm, target, keep, False), name)
    iron(bm)
    if smooth:
        smooth_shoulders(bm)
    v, f, _ = from_bm(bm)
    bm.free()
    w = weights(v) if weights else R.body_weights(v)
    make(name, Geo(v, f, [mat]), w, rig, paint=occlusion(fn, v, normals_of(v, f), .012), uv2=cloth_uv2(v))


def garments(rig):
    near_neck = lambda c: abs(c.x) < .115 and c.z > 1.45
    neck = (*C.NECK_CUT, near_neck, {"inset": .0035, "depth": .020, "inward": (0, -.12, -1)})
    by_neck = lambda v: .02 + .6 * step(.030, .012, np.abs((v - C.NECK_CUT[0]) @ C.NECK_CUT[1])) * step(.13, .10, np.abs(v[:, 0])) * (v[:, 2] > 1.45)

    def sleeves(a):
        p = B.from_arm(A([[a, 0, 0]]))[0]
        near = lambda s: lambda c: (Vector((p[0] * s, -p[1], p[2])) - c).length < .14
        return [(p, B.ARM, near(1)), (p * A([-1, 1, 1]), B.ARM * A([-1, 1, 1]), near(-1))]

    def bottom(z, depth=.03):
        return (A([0, 0, z]), A([0, 0, -1]), lambda c: abs(c.x) < .30 and c.z < z + .12, {"depth": depth})
    loose = lambda v: R.body_weights(v, True)
    arms = (.66, -.21, .21)
    cloth_object("TOP_tshirt", C.tshirt, (.42, -.21, .21, .74, 1.70), 5200, "TOP", rig, [neck, bottom(.885)] + sleeves(188), keep=by_neck, weights=loose)
    cloth_object("TOP_rashguard", C.rashguard, (*arms, .82, 1.70), 6000, "TOP", rig, [neck, bottom(.915)] + sleeves(492), keep=by_neck)
    if SEX == "m":
        cloth_object("TOP_panjabi", C.panjabi, (*arms, .42, 1.70), 7800, "TOP", rig, [neck, bottom(.505)] + sleeves(500), keep=by_neck, weights=long_weights)
    else:
        cloth_object("TOP_kameez", C.kameez, (*arms, .42, 1.70), 7800, "TOP", rig, [neck, bottom(.525)] + sleeves(420), keep=by_neck, weights=long_weights)
    cloth_object("TOP_happi", C.happi, (.62, -.22, .22, .64, 1.70), 6800, "TOP", rig, [neck, bottom(.735)] + sleeves(330), weights=long_weights)
    cloth_object("TOP_vest", C.vest, (.30, -.21, .21, .98, 1.56), 3600, "VEST", rig, smooth=False)
    ankle = lambda z: [(A([0, 0, z]), A([0, 0, -1]), lambda c: c.z < z + .12)]
    legs = (.27, -.21, .20)
    cloth_object("BOTTOM_trousers", C.trousers, (*legs, .0, 1.07), 4600, "BOTTOM", rig, ankle(.047), smooth=False)
    cloth_object("BOTTOM_cargo", C.cargo, (*legs, .0, 1.07), 4800, "BOTTOM", rig, ankle(.135), smooth=False)
    cloth_object("BOTTOM_swim", C.swim_shorts, (*legs, .0, 1.07), 3000, "BOTTOM", rig, ankle(.445), smooth=False)
    if SEX == "f":
        cloth_object("BOTTOM_salwar", C.salwar, (.30, -.23, .22, .0, 1.07), 4600, "BOTTOM", rig, ankle(.082), smooth=False)


def footwear(rig, name, pieces, extra=()):
    """pieces: (form, lowest, highest, material, triangles, opening height or None) for the left foot."""
    xs = axis(.045, .19, lambda x: .0055)
    parts = []
    for fn, z0, z1, mat, target, hole in pieces:
        v, f = sdf.surface(fn, xs, axis(-.11, .235, lambda x: .0055), axis(z0, z1, lambda x: .0045), 3)
        bm = heal(to_bm(v, f), name)
        if hole:
            open_end(bm, A([0, -.022, hole]), A([0, .12, 1]), lambda c: c.z > hole - .03, depth=.02, inset=.006)
        bm = heal(reduce(bm, target), name)
        v, f, _ = from_bm(bm)
        bm.free()
        parts.append(Geo(v, f, [mat]))
    for v, f in extra:
        parts.append(Geo(v, outward(v, f), ["LACE"]))
    g = merge(*parts)
    v, f, s = pair(g.v, g.f, g.slot)
    make(name, Geo(v, f, g.mats, s), np.concatenate([R.shoe_weights(g.v, "Left"), R.shoe_weights(g.v, "Right")]), rig)


def cap(rig):
    v, f = sdf.surface(C.cap_form, axis(0, 100, lambda x: 4.4, True), axis(-128, 172, lambda x: 4.4), axis(28, 148, lambda x: 3.0), 4)
    bm = heal(reduce(heal(to_bm(v / 1000, f), "cap"), 2400), "cap")
    v, f, _ = from_bm(bm)
    bm.free()
    paint = occlusion(C.cap_form, v * 1000, normals_of(v, f), 6.0)
    v = v + B.HEAD_AT
    make("CAP", Geo(v, f, ["CAP"]), R.one_bone(len(v), "Head"), rig, paint=paint, uv2=cloth_uv2(v))


def orna(rig):
    """A long scarf laid over the kameez: each point of its path is pushed out onto the cloth."""
    pts, wide = C.orna_path()
    t = np.linspace(0, len(pts) - 1, 70)
    i = np.minimum(t.astype(int), len(pts) - 2)
    u = (t - i)[:, None]
    p0, p1, p2, p3 = (pts[np.clip(i + k, 0, len(pts) - 1)] for k in (-1, 0, 1, 2))
    path = .5 * (2 * p1 + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u ** 2 + (3 * p1 - p0 - 3 * p2 + p3) * u ** 3)
    w = np.interp(t, np.arange(len(pts)), wide)
    fn = C.kameez

    def normal(p):
        g = np.stack([fn(p + d) - fn(p - d) for d in np.eye(3) * .004], 1)
        return g / np.maximum(np.linalg.norm(g, axis=1), 1e-9)[:, None]

    def project(p, off):
        for _ in range(14):
            p = p - normal(p) * np.clip(fn(p) - off, -.03, .03)[:, None]
        return p
    path = project(path, .016)
    tangent = np.gradient(path, axis=0)
    across = np.cross(tangent, normal(path))
    across /= np.maximum(np.linalg.norm(across, axis=1), 1e-9)[:, None]
    for _ in range(3):
        across[1:-1] = (across[:-2] + across[1:-1] * 2 + across[2:]) / 4
    m = 9
    rows = []
    for k in range(m):
        s = k / (m - 1) - .5
        q = path + across * (w * s)[:, None]
        rows.append(project(q, .014 + .007 * np.sin(k * 2.4 + t * 1.3) ** 2))
    v = np.stack(rows, 1).reshape(-1, 3)
    f = [(a * m + b, a * m + b + 1, (a + 1) * m + b + 1, (a + 1) * m + b) for a in range(len(t) - 1) for b in range(m - 1)]
    uv2 = np.stack([np.tile(np.linspace(0, 1, m), len(t)), np.repeat(t / (len(pts) - 1), m)], 1)
    make("ORNA", Geo(v, f, ["ORNA"]), R.body_weights(v), rig, uv=uv2 * A([1.0, 8.0]), uv2=uv2)


def export(rig):
    os.makedirs(os.path.join(GAME, "models"), exist_ok=True)
    path = os.path.join(GAME, "models", f"human_{SEX}.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False, export_animations=True,
                              export_animation_mode="ACTIONS", export_force_sampling=True, export_frame_range=False, export_optimize_animation_size=True,
                              export_anim_slide_to_zero=True, export_skins=True, export_def_bones=True, export_influence_nb=4, export_morph=True,
                              export_morph_normal=True, export_morph_tangent=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_image_format="NONE",
                              export_extras=False, export_cameras=False, export_lights=False, export_morph_animation=False, export_texcoords=True)
    log(f"game file {path}: {os.path.getsize(path) / 1e6:.1f} MB")


def main():
    pictures()
    rig = R.build()
    SCENE.collection.objects.unlink(rig)
    CHAR.objects.link(rig)
    head_object(rig)
    for name, style in HR.STYLES[SEX].items():
        hair_object(rig, "HAIR_" + name, style())
    arm_object("BODY_arms", 2500, rig, 118)
    arm_object("BODY_hands", 1600, rig, 400)
    leg_object("BODY_legs", .57, 2400, rig)
    leg_object("BODY_feet", .13, 1800, rig)
    garments(rig)
    footwear(rig, "SHOES_sneaker", [(C.shoe_sole, -.012, .055, "SOLE", 700, None), (C.shoe_upper, -.012, .140, "SHOE", 1200, .098)], C.shoe_laces())
    footwear(rig, "SHOES_boot", [(C.boot_sole, -.012, .048, "SOLE", 900, None), (C.boot, .0, .215, "BOOT", 1600, .172)])
    footwear(rig, "SHOES_sandal", [(C.sandal_sole, -.016, .032, "SOLE", 600, None), (C.sandal_straps, -.005, .11, "STRAP", 1100, None)])
    cap(rig)
    if SEX == "f":
        orna(rig)
    clips.build(rig, moves.CLIPS, log)
    if "blend" in ARGS:
        bpy.ops.wm.save_as_mainfile(filepath=ARGS["blend"], compress=True)
    export(rig)


main()
