"""Builds the reusable character human_01: meshes, skeleton, shape keys, clips, controls and game files.
Run: blender --background --factory-startup --python characters/human_01/build.py [-- quick]"""
import math, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bmesh
import bpy
import numpy as np
from mathutils import Vector
import body as B
import face_parts as F
import head as H
import rig as R
import sdf
from sdf import A, axis, step

T0 = time.time()
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
bpy.ops.wm.read_factory_settings(use_empty=True)
SCENE = bpy.context.scene
SCENE.render.fps = 30
CHAR = bpy.data.collections.new("CHAR_human_01")
SCENE.collection.children.link(CHAR)

COLORS = {"skin_color": (.56, .300, .190), "hair_color": (.040, .023, .014), "shirt_color": (.030, .115, .190),
          "trouser_color": (.030, .034, .048), "shoe_color": (.62, .61, .58), "suit_color": (.40, .012, .014), "suit_accent": (.72, .71, .68)}


def log(*a):
    print("BUILD", f"{time.time() - T0:5.1f}s", *a)


# ------------------------------------------------------------------ pictures for the materials
def picture(name, arr, data=False):
    h, w = arr.shape[:2]
    im = bpy.data.images.new(name, w, h, is_data=data)              # the color space must be set before the pixels
    im.pixels.foreach_set(np.dstack([arr, np.ones((h, w))]).astype(np.float32).ravel())
    im.update()
    im.pack()
    return im


def normal_picture(name, height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, -dy, np.ones_like(dx)])
    return picture(name, n / np.linalg.norm(n, axis=2, keepdims=True) * .5 + .5, True)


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
    n = 256
    y, x = np.mgrid[0:n, 0:n] / n
    P = {}
    pores = smooth_noise(n, 64, 1) * .5 + smooth_noise(n, 32, 2) * .5 - .5 * (smooth_noise(n, 85, 3) > .80)
    P["pores"] = normal_picture("human_skin_normal", pores, .55)
    knit = np.abs(np.sin(np.pi * 32 * x)) ** .7 * (.7 + .3 * np.abs(np.sin(np.pi * 32 * y + np.pi * 1.0 * np.abs(np.sin(np.pi * 32 * x)))))
    P["knit"] = normal_picture("human_knit_normal", knit + .3 * smooth_noise(n, 16, 4), .8)
    twill = (np.sin(2 * np.pi * (32 * x + 32 * y)) * .5 + .5) ** 1.5 * (.75 + .25 * smooth_noise(n, 64, 5))
    P["twill"] = normal_picture("human_twill_normal", twill + .35 * smooth_noise(n, 16, 6), .8)
    P["hair"] = normal_picture("human_hair_normal", F.hair_picture(n), 3.2)
    P["eye"] = picture("human_eye", np.clip(F.eye_picture(512), 0, 1) ** (1 / 2.2))
    return P


PICS = pictures()
MATS = {}


def material(name, color=(1, 1, 1), rough=.6, normal=None, strength=1.0, image=None, prop=None, painted=False, metal=0, coat=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.diffuse_color = (*color, 1)
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rough, metal
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Base Color"].default_value = (*color, 1)
    if painted:
        va = nt.nodes.new("ShaderNodeVertexColor")
        va.layer_name = "Paint"
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
        mix.inputs[0].default_value = 1
        mix.inputs[6].default_value = (*color, 1)
        mix.name = "COLOR"
        nt.links.new(va.outputs[0], mix.inputs[7])
        nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    if image:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = image
        nt.links.new(t.outputs[0], b.inputs["Base Color"])
    if normal:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = normal
        k = nt.nodes.new("ShaderNodeNormalMap")
        k.inputs[0].default_value = strength
        nt.links.new(t.outputs[0], k.inputs[1])
        nt.links.new(k.outputs[0], b.inputs["Normal"])
    MATS[name] = m
    if prop:
        MATS[name]["color_control"] = prop
    return m


material("SKIN", COLORS["skin_color"], .52, PICS["pores"], .35, prop="skin_color", painted=True)
material("NAIL", (.70, .45, .37), .32)
material("HAIR", COLORS["hair_color"], .76, PICS["hair"], .55, prop="hair_color", painted=True)
material("EYE", (1, 1, 1), .07, image=PICS["eye"])
material("MOUTH", (1, 1, 1), .28, painted=True)
material("SHIRT", COLORS["shirt_color"], .92, PICS["knit"], .6, prop="shirt_color")
material("TROUSERS", COLORS["trouser_color"], .88, PICS["twill"], .7, prop="trouser_color")
material("SHOE", COLORS["shoe_color"], .62, prop="shoe_color")
material("SOLE", (.78, .77, .73), .7)
material("LACE", (.80, .79, .76), .85)
material("SUIT", COLORS["suit_color"], .74, PICS["twill"], .4, prop="suit_color")
material("SUIT_ACCENT", COLORS["suit_accent"], .74, PICS["twill"], .4, prop="suit_accent")
material("GLOVE", (.030, .030, .034), .58, PICS["pores"], .8)
material("HELMET", (.74, .74, .73), .20, coat=.6)
material("HELMET_TRIM", (.020, .020, .022), .55)
material("VISOR", (.012, .014, .018), .05, coat=1.0)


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


def make(name, geo, weights, rig, uv=None, paint=None, keys=None):
    v = geo.v * A([1, -1, 1])
    me = bpy.data.meshes.new(name)
    me.from_pydata(v.tolist(), [], geo.f)
    for m in geo.mats:
        me.materials.append(MATS[m])
    me.polygons.foreach_set("material_index", geo.slot)
    me.polygons.foreach_set("use_smooth", [True] * len(geo.f))
    corner = np.array([i for q in geo.f for i in q])
    layer = me.uv_layers.new(name="UVMap")
    if uv is None:                                            # flat maps from the nearest side, 1 unit = 12 cm
        me.update()
        out = []
        for p in me.polygons:
            n = [abs(c) for c in p.normal]
            ax = (1, 2) if n[0] == max(n) else ((0, 2) if n[1] == max(n) else (0, 1))
            out += [(v[i][ax[0]] / .12, v[i][ax[1]] / .12) for i in p.vertices]
        uv = np.array(out)
    else:
        uv = np.asarray(uv)[corner]
    layer.data.foreach_set("uv", uv.astype(np.float32).ravel())
    if paint is not None:
        a = me.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
        a.data.foreach_set("color", np.c_[np.clip(paint, 0, 1), np.ones(len(v))].astype(np.float32).ravel())
        me.color_attributes.active_color = a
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
    log(f"{name}: {len(v)} points, {tris} triangles")
    return ob


# ------------------------------------------------------------------ the parts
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


def head_object(rig):
    v, f = H.mesh()
    bm = heal(to_bm(v / 1000, f), "head")

    def keep(p):
        q = H.side(p * 1000)
        eye = step(30, 17, sdf.length((q - H.EYE) * A([1, .8, 1.15])))
        mouth = step(40, 22, sdf.length((q - A([0, 84, -68])) * A([.62, .8, 1.25])))
        nose = step(34, 18, sdf.length(q - A([0, 98, -34])))
        ear = step(42, 26, sdf.length(q - A([76, -12, -8])))
        return np.clip(np.maximum.reduce([eye, mouth, nose * .85, ear * .55, .40 * step(5, 45, q[:, 1]) * step(-138, -120, q[:, 2])]), .02, 1)
    bm = heal(reduce(bm, 20500, keep, True), "head")
    v, f, _ = from_bm(bm)
    bm.free()
    mm = v * 1000
    n = len(mm)
    geo = [Geo(mm, f, ["SKIN"])]
    blotch = 1 + B.noise(mm, 1 / 11.0, 7)[:, None] * A([.012, .040, .040])          # skin is never one flat color
    paint, uv = [H.tint(mm) * F.scalp_shade(mm) * blotch], [np.stack([np.arctan2(mm[:, 0], mm[:, 1] + 10) * 90 / 60, mm[:, 2] / 60], 1)]
    weight = [R.head_weights(mm)]
    keys = {k: [fn(mm)] for k, fn in H.SHAPES.items()}

    def more(v, f, mat, w, c=None, t=None, move=None):
        geo.append(Geo(v, outward(v, f), [mat]))
        paint.append(np.ones((len(v), 3)) if c is None else np.broadcast_to(c, (len(v), 3)))
        uv.append(np.zeros((len(v), 2)) if t is None else t)
        weight.append(w)
        for k in keys:
            keys[k].append(0 * v if move is None else move(k, v))
    for s, nm in ((1, "LeftEye"), (-1, "RightEye")):
        ev, ef, eu = F.eyeball(s, 24, 15)
        more(ev, ef, "EYE", R.one_bone(len(ev), nm), t=eu)
    tv, tf, tc = F.teeth(True)
    more(tv, tf, "MOUTH", R.one_bone(len(tv), "Head"), tc)
    down = lambda k, v: H.turn(v, H.JAW_PIVOT, H.JAW_DEG.get(k, 0)) - v
    tv, tf, tc = F.teeth(False)
    more(tv, tf, "MOUTH", R.one_bone(len(tv), "Jaw"), tc, move=down)
    tv, tf = F.tongue()

    def lick(k, v):
        d = down(k, v)
        if k == "viseme_L":
            d = d + H.vec(0 * v[:, 0], 3.0 * step(50, 74, v[:, 1]), 9.5 * step(44, 74, v[:, 1]))
        return d
    more(tv, tf, "MOUTH", R.one_bone(len(tv), "Jaw"), A([.56, .19, .18]), move=lick)
    br, la, ha = F.Part(), F.Part(), F.Part()
    F.brows(br)
    F.lashes(la)
    bm = heal(reduce(heal(to_bm(*F.hair_cap()), "hair"), 3500), "hair")
    cv, cf, _ = from_bm(bm)
    bm.free()
    ha.add(cv, cf, (.76,) * 3, F.hair_uv(cv))
    F.locks(ha)
    br, la, ha = br.done(), la.done(), ha.done()
    more(br["v"], br["f"], "HAIR", R.one_bone(len(br["v"]), "Head"), br["c"], br["uv"], lambda k, v: H.SHAPES[k](br["anchor"]))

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
    more(la["v"], la["f"], "HAIR", R.one_bone(len(la["v"]), "Head"), la["c"], la["uv"], swing)
    g = merge(*geo)
    g.v = g.v / 1000 + B.HEAD_AT
    head = make("BODY_head", g, np.concatenate(weight), rig, np.concatenate(uv), np.concatenate(paint), {k: np.concatenate(d) / 1000 for k, d in keys.items()})
    hv = ha["v"] / 1000 + B.HEAD_AT
    hair = make("HAIR_short", Geo(hv, outward(hv, ha["f"]), ["HAIR"]), R.one_bone(len(hv), "Head"), rig, ha["uv"], ha["c"])
    return head, hair


def pair(v, f, slots=None):
    """Left part plus its mirror image."""
    m = v * A([-1, 1, 1])
    return np.concatenate([v, m]), list(f) + [tuple(i + len(v) for i in q[::-1]) for q in f], None if slots is None else list(slots) * 2


def arm_object(name, mesh, target, mat, rig, extra=None, paint=None):
    v, f = mesh()
    bm = heal(to_bm(v / 1000, f), name)
    bm = heal(reduce(bm, target, lambda p: np.clip(step(B.WRIST - 130, B.WRIST - 10, p[:, 0] * 1000), .06, .72)), name)
    v, f, _ = from_bm(bm)
    bm.free()
    mm = v * 1000
    geos, cols = [Geo(mm, f, [mat])], [paint(mm) if paint else np.ones((len(mm), 3))]
    w = {}
    for n in ("Left", "Right"):
        W = R.Weights(len(mm))
        R.arm_weights(W, mm[:, 0], np.ones(len(mm)), n, mm - A([B.WRIST, 0, 0]))
        w[n] = [W.done()]
    for nv, nf, finger in (extra or []):
        q = nv + A([B.WRIST, 0, 0])
        geos.append(Geo(q, outward(q, nf), ["NAIL"]))
        cols.append(np.ones((len(q), 3)))
        for n in ("Left", "Right"):
            w[n].append(R.one_bone(len(q), n + finger + "Distal"))
    g = merge(*geos)
    left = B.from_arm(g.v)
    lf = outward(left, g.f)
    v2, f2, s2 = pair(left, lf, g.slot)
    return make(name, Geo(v2, f2, g.mats, s2), np.concatenate(w["Left"] + w["Right"]), rig, paint=np.concatenate(cols * 2))


def smooth_shoulders(bm):
    near = [v for v in bm.verts if abs(v.co.x) > .085 and 1.27 < v.co.z < 1.52]
    for _ in range(6):
        bmesh.ops.smooth_vert(bm, verts=near, factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)


def cloth_object(name, fn, box, h, target, mat, rig, cuts, loose=False, keep=None, decorate=None, mats=None):
    v, f = B.cloth_mesh(fn, h, *box)
    bm = heal(to_bm(v, f), name)
    for c in cuts:
        k = open_end(bm, *c[:3], **(c[3] if len(c) > 3 else {}))
        assert k >= 1, (name, "no opening")
    bm = heal(reduce(bm, target, keep, False), name)
    iron(bm)
    if name != "OUTFIT_trousers":
        smooth_shoulders(bm)
    if decorate:
        decorate(bm)
    v, f, s = from_bm(bm)
    bm.free()
    return make(name, Geo(v, f, mats or [mat], s), R.body_weights(v, loose), rig)


def suit_stripes(bm):
    """White side panels on legs and body, and a stripe down each sleeve; cut with clean straight edges."""
    def cut(co, no, faces):
        geom = faces + list({e for f in faces for e in f.edges}) + list({v for f in faces for v in f.verts})
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no, dist=1e-6)
    arm = lambda c, s: B.to_arm(A([[c.x * s, -c.y, c.z]]))[0]

    def in_arm(c, s):
        a = arm(c, s)
        return c.x * s > 0 and a[0] > 40 and a[2] > -90
    for y in (-.028, .022):
        cut(Vector((0, y, 0)), Vector((0, 1, 0)), [f for f in bm.faces if abs(f.calc_center_median().x) > .10 and not in_arm(f.calc_center_median(), 1) and not in_arm(f.calc_center_median(), -1)])
    for z in (1.0125, 1.0575):
        cut(Vector((0, 0, z)), Vector((0, 0, 1)), [f for f in bm.faces if abs(f.calc_center_median().x) < .20 and abs(f.calc_center_median().z - z) < .05])
    for s in (1, -1):
        for w in (-14, 14):
            c0 = B.from_arm(A([[0, w, 0]]))[0]
            cut(Vector((c0[0] * s, -c0[1], c0[2])), Vector((0, 1, 0)), [f for f in bm.faces if in_arm(f.calc_center_median(), s)])
        c0 = B.from_arm(A([[70, 0, 0]]))[0]
        cut(Vector((c0[0] * s, -c0[1], c0[2])), Vector((B.ARM[0] * s, -B.ARM[1], B.ARM[2])), [f for f in bm.faces if in_arm(f.calc_center_median(), s) and arm(f.calc_center_median(), s)[0] < 110])
    for f in bm.faces:
        c = f.calc_center_median()
        for s in (1, -1):
            if in_arm(c, s):
                a = arm(c, s)
                if a[2] > 0 and abs(a[1]) < 14 and a[0] > 70:
                    f.material_index = 1
                break
        else:
            if -.028 < c.y < .022 and abs(c.x) > .10 and c.z < 1.36 and f.normal.x * c.x > 0 and abs(f.normal.x) > .3:
                f.material_index = 1
        if abs(c.z - 1.035) < .0225 and not in_arm(c, 1) and not in_arm(c, -1):
            f.material_index = 1


def shoes(rig):
    xs = axis(.050, .182, lambda x: .0055)
    parts = []
    for fn, z1, mat, target in ((B.shoe_sole, .055, "SOLE", 1200), (B.shoe_upper, .140, "SHOE", 1900)):
        v, f = sdf.surface(fn, xs, axis(-.105, .235, lambda x: .0055), axis(-.012, z1, lambda x: .0045), 3)
        bm = heal(to_bm(v, f), mat)
        if mat == "SHOE":
            open_end(bm, A([0, -.026, .098]), A([0, .16, 1]), lambda c: True, depth=.020, inset=.006)
        bm = heal(reduce(bm, target), mat)
        v, f, _ = from_bm(bm)
        parts.append(Geo(v, f, [mat]))
    for v, f in B.shoe_laces():
        parts.append(Geo(v, outward(v, f), ["LACE"]))
    g = merge(*parts)
    v, f, s = pair(g.v, g.f, g.slot)
    return make("OUTFIT_shoes", Geo(v, f, g.mats, s), np.concatenate([R.shoe_weights(g.v, "Left"), R.shoe_weights(g.v, "Right")]), rig)


def helmet(rig):
    v, f = B.helmet_mesh()
    bm = heal(reduce(heal(to_bm(v / 1000, f), "helmet"), 8000), "helmet")
    v, f, _ = from_bm(bm)
    bm.free()
    mid = np.array([v[list(q)].mean(0) for q in f]) * 1000
    dark = B._helmet_outer(H.side(mid)) < -4
    vv, vf = B.visor_mesh()
    g = merge(Geo(v, f, ["HELMET", "HELMET_TRIM"], dark.astype(int)), Geo(vv / 1000, outward(vv, vf), ["VISOR"]))
    g.v = g.v + B.HEAD_AT
    return make("OPTION_helmet", g, R.one_bone(len(g.v), "Head"), rig)


def skeleton_body(rig):
    v, f = B.cloth_mesh(B.base_body, .0105, .38, -.21, .25, -.02, 1.62)
    bm = heal(reduce(heal(to_bm(v, f), "body"), 13000, symmetric=True), "body")
    v, f, _ = from_bm(bm)
    q = B.sided(v)
    shorts = step(1.012, 1.006, q[:, 2]) * step(.70, .706, q[:, 2])
    paint = np.ones((len(v), 3)) * (1 - shorts)[:, None] + A([.07, .09, .13]) * shorts[:, None]
    w = R.body_weights(v)
    foot = step(.115, .06, v[:, 2])
    for n, s in (("Left", 1), ("Right", -1)):
        on = v[:, 0] * s > 0
        w[on] = w[on] * (1 - foot[on])[:, None] + R.shoe_weights(v[on], n) * foot[on][:, None]
    return make("BODY_base", Geo(v, f, ["SKIN"]), w, rig, paint=paint)


def main():
    rig = R.build()
    SCENE.collection.objects.unlink(rig)
    CHAR.objects.link(rig)
    log("skeleton", len(R.NAMES), "bones")
    parts = {}
    parts["head"], parts["hair"] = head_object(rig)
    parts["arms"] = arm_object("BODY_arms", B.arm_mesh, 5700, "SKIN", rig, B.nails(), B.arm_tint)
    both = lambda c: True
    by_neck = lambda cut: lambda v: .02 + .6 * step(.030, .012, np.abs((v - cut[0]) @ cut[1])) * step(.13, .10, np.abs(v[:, 0])) * (v[:, 2] > 1.45)

    def sleeve(a):
        p = B.from_arm(A([[a, 0, 0]]))[0]
        near = lambda s: lambda c: (Vector((p[0] * s, -p[1], p[2])) - c).length < .125
        return [(p, B.ARM, near(1)), (p * A([-1, 1, 1]), B.ARM * A([-1, 1, 1]), near(-1))]
    near_neck = lambda c: abs(c.x) < .115 and c.z > 1.45
    neck_hem = {"inset": .0035, "depth": .020, "inward": (0, -.12, -1)}
    parts["shirt"] = cloth_object("OUTFIT_shirt", B.shirt, (.42, -.21, .21, .74, 1.70), .0105, 8400, "SHIRT", rig,
                                  [(*B.NECK_CUT, near_neck, neck_hem), (A([0, 0, .885]), A([0, 0, -1]), lambda c: abs(c.x) < .26 and c.z < 1.0, {"depth": .03})] + sleeve(188), loose=True, keep=by_neck(B.NECK_CUT))
    parts["trousers"] = cloth_object("OUTFIT_trousers", B.trousers, (.27, -.21, .20, .0, 1.07), .0105, 8200, "TROUSERS", rig,
                                     [(A([0, 0, .047]), A([0, 0, -1]), both)])
    parts["shoes"] = shoes(rig)
    if "quick" not in ARGS:
        parts["suit"] = cloth_object("OPTION_racing_suit", B.suit, (.64, -.21, .21, .0, 1.72), .0105, 15000, "SUIT", rig,
                                     [(*B.SUIT_NECK_CUT, near_neck, neck_hem), (A([0, 0, .060]), A([0, 0, -1]), lambda c: c.z < .3)] + sleeve(518),
                                     keep=by_neck(B.SUIT_NECK_CUT), decorate=suit_stripes, mats=["SUIT", "SUIT_ACCENT"])
        parts["gloves"] = arm_object("OPTION_gloves", B.glove_mesh, 4200, "GLOVE", rig)
        parts["helmet"] = helmet(rig)
        parts["base"] = skeleton_body(rig)
    return rig, parts


RIG, PARTS = main()
import finish
finish.run(RIG, PARTS, CHAR, COLORS, MATS, ARGS, log)
