"""Builds the man or the woman: meshes, skeleton, face shapes, clips, the game file and its textures.
Run: blender -b --factory-startup --python build.py -- sex=m|f [only=arms] [blend=C:/folder/file.blend]"""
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
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

import body as B
import clothes as C
import eyes as E
import mh
import people
import sdf
import tactical as T
from sdf import A, axis, step

FEMALE = SEX == "f"
CHARS = [mh.character(FEMALE, race, {**people.NEUTRAL, **features}) for race, features in people.FACES[SEX]]
MADE_UP = people.MADE_UP.get(SEX)
CHARS = [mh.slim(v + mh.expression(FEMALE, people.MADE_UP_LOOK), .07, .12, .15) if k == MADE_UP else v + mh.expression(FEMALE, people.SMILE)
         for k, v in enumerate(CHARS)]
# the skeleton takes its finger bones from the first character, so they are measured before it is imported
B.FINGERS.update({name: (points, None) for name, points in mh.Body(CHARS[0]).fingers().items()})

import clips
import fp_arms
import moves
import rig as R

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


def load_picture(name):
    """A picture of makehuman/ as rows x columns x RGBA, 0..1."""
    im = bpy.data.images.load(mh.path(name))
    w, h = im.size
    px = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(px)
    bpy.data.images.remove(im)
    return px.reshape(h, w, 4)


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
    plain = np.abs(np.sin(np.pi * 64 * x)) ** .5 * (np.floor(64 * x + 64 * y) % 2) + np.abs(np.sin(np.pi * 64 * y)) ** .5 * (np.floor(64 * x + 64 * y + 1) % 2)
    normal_picture("plain_normal", plain + .5 * smooth_noise(n, 48, 8), .8)
    save_picture("eye", np.clip(E.eye_picture(512), 0, 1) ** (1 / 2.2))
    # skin as its difference from the middle tone (0.72 means "the tone itself"), so one picture serves every tone
    skin = load_picture(f"skin_{SEX}.jpg")[..., :3]
    save_picture("skin_" + SEX, np.clip(skin / np.median(skin.reshape(-1, 3), axis=0) * .72, 0, 1))
    for name in [f"eyebrows/{people.BROWS[SEX]}", f"eyelashes/{people.LASHES[SEX]}"]:
        px = load_picture(f"{name}/{name.split('/')[1]}.png")
        thicker = 2.2 if name.startswith("eyebrows") else 1.3              # fine strands fade away at a distance
        save_picture(name.split("/")[1], px[..., :3], np.clip(px[..., 3] * thicker, 0, 1))
    for style, name in people.HAIR[SEX].items():
        px = load_picture(f"hair/{name}/{name}.png")
        light = px[..., :3] @ A([.3, .6, .1])
        solid = px[..., 3] > .5
        light = np.where(px[..., 3] > .1, light / light[solid].mean() * .45, .45)          # one brightness for every dye
        save_picture("hair_" + style, np.dstack([np.clip(light, 0, 1)] * 3), px[..., 3])
    save_picture("hair_high_pony", *T.hair_picture())
    teeth = load_picture("teeth/teeth_base/teeth_base.png")
    save_picture("teeth", 1.0 - (1.0 - teeth[..., :3]) * .5)      # dark gaps would make them look like a saw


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
    elif len(uv) != len(corner):                              # one place per point; otherwise one per face corner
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


# ------------------------------------------------------------------ the fitted characters
W = mh.weights(R.NAMES)
BODIES = [mh.Body(v) for v in CHARS]
FITS = [mh.Fit(b, R.BONES, R.NAMES) for b in BODIES]
FITTED = [fit(v, W) for fit, v in zip(FITS, CHARS)]
OBJ_UV, GROUPS = mh.base()[1], mh.base()[2]
SKIN_FACES = [f for f, _ in GROUPS["body"]]
SKIN_UV = [t for _, t in GROUPS["body"]]
BONE_OF = np.array(R.NAMES)[W.argmax(1)]
ARM_BONES = ("UpperArm", "LowerArm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little")
LEG_BONES = ("Leg", "Foot", "Toes")
EYE_POINTS = {"Left": slice(14598, 14670), "Right": slice(14670, 14742)}
for side_, ids in EYE_POINTS.items():
    centre = FITTED[0][ids].mean(0)
    R.BONES[side_ + "Eye"] = (centre, centre + A([0, .03, 0]), "Head")


class Surface:
    """A closed or open skin that cloth and hair must stay outside of."""

    def __init__(self, v, f):
        self.tree = BVHTree.FromPolygons([Vector(p) for p in v], [list(q) for q in f])

    def push(self, v, faces, ease, only=None, reach=.05):
        """Points of a mesh nearer to the skin than ease (or under it) move out, with their neighbours."""
        shift = np.zeros_like(v)
        for i, p in enumerate(v):
            if only is not None and not only[i]:
                continue
            at, normal, _, distance = self.tree.find_nearest(Vector(p), reach)
            if at is None:
                continue
            out = -A(normal)                          # body positions are mirrored, so face normals point inwards
            height = (p - A(at)) @ out
            if height < ease:
                shift[i] = out * (ease - height)
        pairs = np.array([(q[i], q[(i + 1) % len(q)]) for q in faces for i in range(len(q))])
        pairs = np.concatenate([pairs, pairs[:, ::-1]])
        count = np.maximum(np.bincount(pairs[:, 0], minlength=len(v)), 1)[:, None]
        for _ in range(4):
            near = np.stack([np.bincount(pairs[:, 0], shift[pairs[:, 1], k], len(v)) for k in range(3)], 1) / count
            stronger = (sdf.length(shift) >= sdf.length(near))[:, None]
            shift = np.where(stronger, shift, near)
        return v + shift

    def hug(self, v, ease, near, keep=.35):
        """Draws the points marked near that stand off the skin closer to it, so collars lie on the neck."""
        v = v.copy()
        for i in np.nonzero(near)[0]:
            at, normal, _, _ = self.tree.find_nearest(Vector(v[i]), .06)
            if at is None:
                continue
            height = (v[i] - A(at)) @ -A(normal)
            if height > ease:
                v[i] += A(normal) * (height - ease) * (1 - keep) * step(1.455, 1.49, v[i, 2])
        return v


SKIN = Surface(FITTED[0], SKIN_FACES)


def part(wanted):
    """The skin faces that wanted(points of the face) accepts: point ids, faces and one map position per corner."""
    picked = [k for k, f in enumerate(SKIN_FACES) if wanted(list(f))]
    ids = np.unique([i for k in picked for i in SKIN_FACES[k]])
    at = {int(i): n for n, i in enumerate(ids)}
    faces = [tuple(at[i] for i in SKIN_FACES[k]) for k in picked]
    uv = np.concatenate([OBJ_UV[list(SKIN_UV[k])] for k in picked])
    return ids, faces, uv


def has_bone(f, names):
    return sum(any(n in BONE_OF[i] for n in names) for i in f) * 2 > len(f)


def blend(a, b, t):
    return a * (1 - t)[:, None] + b * t[:, None]


# ------------------------------------------------------------------ head
def shapes():
    """Offsets on the whole MakeHuman mesh (its own space) for every face shape of the game."""
    x = CHARS[0][:, 0]
    out = {}
    for name, (units, half) in people.EXPRESSIONS.items():
        d = mh.expression(FEMALE, units) if units else np.zeros_like(CHARS[0])
        if half:
            d = d * (step(-.12, .12, x) if half == "l" else step(.12, -.12, x))[:, None]
        out[name] = d
    return out


def turn_of(a, b):
    """The rigid move (rotation, offset) that takes points a closest to points b."""
    ca, cb = a.mean(0), b.mean(0)
    u, _, vt = np.linalg.svd((a - ca).T @ (b - cb))
    u[:, -1] *= np.sign(np.linalg.det(u @ vt))
    rot = (u @ vt).T
    return rot, cb - rot @ ca


def thin(v, f, uv, target):
    """Fewer triangles for a mesh with map positions per corner."""
    me = bpy.data.meshes.new("tmp")
    me.from_pydata(v.tolist(), [], f)
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", uv.astype(np.float32).ravel())
    ob = bpy.data.objects.new("tmp", me)
    SCENE.collection.objects.link(ob)
    mod = ob.modifiers.new("d", "DECIMATE")
    mod.ratio = min(target / sum(len(q) - 2 for q in f), 1)
    mod.use_collapse_triangulate = True
    out = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    v2 = np.array([p.co for p in out.vertices])
    f2 = [tuple(p.vertices) for p in out.polygons]
    uv2 = np.array([out.uv_layers[0].data[i].uv for p in out.polygons for i in p.loop_indices])
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    bpy.data.meshes.remove(out)
    return v2, f2, uv2


class Pieces:
    """Gathers the pieces of one mesh with their shapes."""

    def __init__(self, names):
        self.geo, self.uv, self.weights, self.paint, self.places = [], [], [], [], []
        self.keys = {n: [] for n in names}

    def add(self, v, f, mat, uv, weights, keys, paint=None, places=None):
        self.places.append(np.full((len(v), 2), .3) if places is None else places)
        self.paint.append(np.ones((len(v), 3)) if paint is None else paint)
        self.geo.append(Geo(v, f, [mat]))
        self.uv.append(uv)
        self.weights.append(weights)
        for name, list_ in self.keys.items():
            list_.append(keys.get(name, np.zeros_like(v)))

    def make(self, name, rig, normals=None):
        make(name, merge(*self.geo), np.concatenate(self.weights), rig, np.concatenate(self.uv), np.concatenate(self.paint), keys={k: np.concatenate(d) for k, d in self.keys.items()},
             uv2=np.concatenate(self.places))


def accessory_keys(acc, rest, moves_):
    """Expression shapes and the other faces for a mesh that rides on the skin."""
    w = acc.carried(W)
    base_points = acc.points(CHARS[0])
    keys = {n: FITS[0].offset(acc.points(CHARS[0] + d) - base_points, w) for n, d in moves_.items()}
    keys.update({f"id_{k}": FITS[k](acc.points(CHARS[k]), w) - rest for k in range(1, len(CHARS))})
    return keys


def blush(v):
    """Where the blood shows through the skin: cheeks, the tip of the nose and the ears."""
    eye = FITTED[0][EYE_POINTS["Left"]].mean(0)
    side = np.abs(v[:, 0])

    def spot(x, z, wide, high):
        return np.exp(-((side - x) / wide) ** 2 - ((v[:, 2] - z) / high) ** 2)
    front = step(eye[1] - .035, eye[1] - .005, v[:, 1])
    red = .55 * spot(.045, eye[2] - .042, .018, .016) * front + .8 * spot(0, eye[2] - .045, .012, .012) * front
    red += .8 * step(.068, .076, side) * spot(.08, eye[2] - .018, .03, .03)
    return 1.0 - np.clip(red, 0, 1)[:, None] * A([.01, .13, .12])


def made_up_shape(folder, at):
    """How the made-up face wears a brow or lash mesh, as moves of its points at: a flatter brow, lashes drawn out into a wing."""
    d = np.zeros_like(at)
    eye = FITTED[MADE_UP][EYE_POINTS["Left"]].mean(0)
    for side in (1, -1):
        mine = at[:, 0] * side > 0
        x = at[mine, 0] * side
        if folder.startswith("eyebrows"):
            curve = np.polyval(np.polyfit(x, at[mine, 2], 2), x)
            thinner = .2 + .4 * step(.022, .052, x)                               # towards the outer ends
            d[mine, 2] = (curve.mean() - curve) * .45 + (curve - at[mine, 2]) * thinner - .0024
        else:
            wing = step(eye[0] + .002, eye[0] + .016, x) * step(eye[2] - .004, eye[2] + .001, at[mine, 2])
            d[mine, 0] = .0022 * wing * side
            d[mine, 2] = .0020 * wing
            d[mine, 1] = .0006 * step(eye[2], eye[2] + .004, at[mine, 2])
    return d


def face_places(v):
    """Where the points of the face lie on the made-up face: across, and up from its eyes. The shader paints by these."""
    at = v[:, [0, 2]] - [0, FITTED[MADE_UP][EYE_POINTS["Left"]].mean(0)[2]]
    at[v[:, 1] < FITTED[MADE_UP][EYE_POINTS["Left"]].mean(0)[1] - .045] = (.3, .3)       # not the back of the head
    return at


def head_object(rig):
    moves_ = shapes()
    ident = [f"id_{k}" for k in range(1, len(CHARS))]
    pieces = Pieces(list(moves_) + ident)
    v0 = FITTED[0]

    def wanted(f):
        x, _, z = v0[f].mean(0)
        return not has_bone(f, ARM_BONES + LEG_BONES) and (z > 1.50 or (z > 1.33 and abs(x) < .125))
    ids, faces, uv = part(wanted)
    v = v0[ids]
    weights = blend(R.body_weights(v), W[ids], step(1.45, 1.53, v[:, 2]))
    keys = {n: FITS[0].offset(d[ids], W[ids]) for n, d in moves_.items()}
    keys.update({f"id_{k}": FITTED[k][ids] - v for k in range(1, len(CHARS))})
    places = None if MADE_UP is None else face_places(FITTED[MADE_UP][ids])
    pieces.add(v, faces, "SKIN", uv, weights, keys, blush(v), places)

    for name, ids_ in EYE_POINTS.items():
        centres = [f[ids_].mean(0) for f in FITTED]
        radius = np.ptp(v0[ids_], axis=0).max() / 2
        ev, ef, eu = E.eyeball()
        ev = centres[0] + ev * (radius / E.R)
        corner = np.concatenate([eu[list(q)] for q in ef])
        pieces.add(ev, outward(ev, ef), "EYE", corner, R.one_bone(len(ev), name + "Eye"), {f"id_{k}": np.tile(centres[k] - centres[0], (len(ev), 1)) for k in range(1, len(CHARS))})

    for folder, mat in (("eyebrows/" + people.BROWS[SEX], "BROW"), ("eyelashes/" + people.LASHES[SEX], "LASH"), ("tongue/tongue01", "TONGUE")):
        acc = mh.Accessory(folder, folder.split("/")[1])
        rest = FITS[0](acc.points(CHARS[0]), acc.carried(W))
        keys = accessory_keys(acc, rest, moves_)
        if MADE_UP is not None and mat != "TONGUE":
            keys[f"id_{MADE_UP}"] = keys[f"id_{MADE_UP}"] + made_up_shape(folder, rest + keys[f"id_{MADE_UP}"])
        pieces.add(rest, [f for f, _ in acc.faces], mat, np.concatenate([acc.uv[list(t)] for _, t in acc.faces]), R.one_bone(len(rest), "Head"), keys)

    acc = mh.Accessory("teeth/teeth_base", "teeth_base")
    rest = FITS[0](acc.points(CHARS[0]), acc.carried(W))
    faces = [f for f, _ in acc.faces]
    uv = np.concatenate([acc.uv[list(t)] for _, t in acc.faces])
    lower = (acc.refs[:, 0] >= 14992) & (acc.refs[:, 0] < 15060)           # which arch each point is bound to
    jaw_points = slice(14992, 15060)
    start = v0[jaw_points]
    turns = {n: turn_of(start, start + FITS[0].offset(d[jaw_points], W[jaw_points])) for n, d in moves_.items()}
    rest = rest - A([0, .0025, 0])                        # a little deeper, so no tooth peeks through closed lips
    for low in (False, True):
        keep = [k for k, f in enumerate(faces) if lower[f[0]] == low]
        used = np.unique([i for k in keep for i in faces[k]])
        at = {int(i): n for n, i in enumerate(used)}
        sizes = np.cumsum([0] + [len(f) for f in faces])
        tv, tf, tu = thin(rest[used], [tuple(at[i] for i in faces[k]) for k in keep], np.concatenate([uv[sizes[k]:sizes[k + 1]] for k in keep]), 900)
        keys = {f"id_{k}": np.tile(FITTED[k][jaw_points].mean(0) - start.mean(0), (len(tv), 1)) for k in range(1, len(CHARS))}
        if MADE_UP is not None:
            keys[f"id_{MADE_UP}"] = keys[f"id_{MADE_UP}"] - [0, .0065, 0]      # its unsmiling lips need the teeth further in
        if low:
            keys.update({n: tv @ rot.T + off - tv for n, (rot, off) in turns.items()})
        pieces.add(tv, tf, "TEETH", tu, R.one_bone(len(tv), "Head"), keys)
    pieces.make("BODY_head", rig)


def hair_object(rig, style, name):
    acc = mh.Accessory("hair/" + name, name)
    w = acc.carried(W)
    fitted = [fit(acc.points(v), w) for fit, v in zip(FITS, CHARS)]
    faces = [f for f, _ in acc.faces]
    rest = SKIN.push(fitted[0], faces, .016, only=fitted[0][:, 2] < 1.50)         # hanging hair lies on the clothes
    brow = FITTED[0][EYE_POINTS["Left"]].mean(0)[2] + .032
    front = step(.035, .065, rest[:, 1]) * step(.085, .060, np.abs(rest[:, 0]))
    rest[:, 2] += front * np.maximum(brow - rest[:, 2], 0) * .9                    # no fringe over the eyes
    keys = {f"id_{k}": fitted[k] - fitted[0] for k in range(1, len(CHARS))}
    W_ = R.Weights(len(rest))
    head = step(1.46, 1.57, rest[:, 2])
    W_.add("Head", head)
    W_.add("UpperChest", 1 - head)
    # uv2 carries the rest place (forward, height), so the game can hide what a cap or hat covers
    make("HAIR_" + style, Geo(rest, faces, ["HAIR_" + style]), W_.done(), rig, np.concatenate([acc.uv[list(t)] for _, t in acc.faces]), keys=keys,
         uv2=rest[:, 1:3])


def high_pony_object(rig):
    """Our own hair: a scalp cap, ribbons for the tail, fringe and locks, and a red tie."""
    ids, faces, _ = part(lambda f: not has_bone(f, ARM_BONES + LEG_BONES) and FITTED[0][f].mean(0)[2] > 1.55)
    skin_v = FITTED[0][ids]
    n = normals_of(skin_v, faces)
    top = skin_v[:, 2].max()
    crown = skin_v[skin_v[:, 2] > top - .10]
    centre = A([0, (crown[:, 1].max() + crown[:, 1].min()) / 2, top - .095])
    (v, f, uv), (ring, ring_f) = T.high_pony(skin_v, faces, n, centre, top, FITTED[0][EYE_POINTS["Left"]].mean(0)[2])
    # where the hair hangs behind, it stays outside the back of the clothes
    hang = (v[:, 2] < 1.50) & (v[:, 1] < -.04)
    v[hang, 1] = np.minimum(v[hang, 1], -.120 - .02 * step(1.30, 1.45, v[hang, 2]))
    tree = KDTree(len(skin_v))
    for i, p in enumerate(skin_v):
        tree.insert(p, i)
    tree.balance()
    near = np.array([tree.find(p)[1] for p in v])
    keys = {f"id_{k}": (FITTED[k][ids] - skin_v)[near] * step(1.55, 1.62, v[:, 2])[:, None] for k in range(1, len(CHARS))}
    w = R.Weights(len(v))
    head = step(1.44, 1.60, v[:, 2])
    w.add("Head", head)
    w.add("UpperChest", 1 - head)
    make("HAIR_high_pony", Geo(v, f, ["HAIR_high_pony"]), w.done(), rig, uv, keys=keys, uv2=v[:, 1:3])
    make("TIE_high_pony", Geo(ring, outward(ring, ring_f), ["TIE"]), R.one_bone(len(ring), "Head"), rig,
         keys={f"id_{k}": np.zeros_like(ring) for k in range(1, len(CHARS))})


def gloves_object(rig):
    v0 = FITTED[0]

    def along(p):
        return B.to_arm(np.abs(p) * A([1, 0, 0]) + p * A([0, 1, 1]))[..., 0]
    ids, faces, uv = part(lambda f: has_bone(f, ARM_BONES) and along(v0[f].mean(0)) >= B.WRIST - 60)
    old = v0[ids]
    v, faces, _ = thin(old, faces, uv, 2900)
    tree = KDTree(len(old))
    for i, p in enumerate(old):
        tree.insert(p, i)
    tree.balance()
    near = ids[[tree.find(p)[1] for p in v]]
    keep, faces, slot, lift = T.glove(v, faces, BONE_OF[near], along(v), B.WRIST)
    v = v[keep] + normals_of(v[keep], faces) * lift[:, None]
    make("GLOVES", Geo(v, faces, ["GLOVE", "GEAR"], slot), W[near][keep], rig)


# ------------------------------------------------------------------ skin below the head
def arm_object(name, rig, start):
    """Bare arms with hands from start millimetres below the shoulder."""
    v0 = FITTED[0]

    def along(p):
        return B.to_arm(np.abs(p) * A([1, 0, 0]) + p * A([0, 1, 1]))[..., 0]
    ids, faces, uv = part(lambda f: has_bone(f, ARM_BONES) and along(v0[f].mean(0)) >= start)
    old = v0[ids]
    weights = blend(R.body_weights(old), W[ids], step(170, 270, along(old)))      # under the sleeve it bends like the sleeve
    v, faces, uv = thin(old, faces, uv, {118: 5200, 119: 3900}.get(start, 4200))
    tree = KDTree(len(old))
    for i, p in enumerate(old):
        tree.insert(p, i)
    tree.balance()
    make(name, Geo(v, faces, ["SKIN"]), weights[[tree.find(p)[1] for p in v]], rig, uv)


def torso_object(name, rig):
    """The skin a short top and shorts leave bare: shoulders, back, belly and thighs down into the socks."""
    v0 = FITTED[0]

    def along(p):
        return B.to_arm(np.abs(p) * A([1, 0, 0]) + p * A([0, 1, 1]))[..., 0]

    def wanted(f):
        x, _, z = v0[f].mean(0)
        head = not has_bone(f, ARM_BONES + LEG_BONES) and (z > 1.50 or (z > 1.33 and abs(x) < .125))
        arm = has_bone(f, ARM_BONES) and along(v0[f].mean(0)) >= 135
        return not (head or arm or z < .43)
    ids, faces, uv = part(wanted)
    old = v0[ids]
    weights = R.body_weights(old)                                     # it bends exactly like the clothes over it
    v, faces, uv = thin(old, faces, uv, 4400)
    tree = KDTree(len(old))
    for i, p in enumerate(old):
        tree.insert(p, i)
    tree.balance()
    make(name, Geo(v, faces, ["SKIN"]), weights[[tree.find(p)[1] for p in v]], rig, uv)


def halter_object(name, rig):
    """The halter top is the skin itself, lifted a few millimetres; cloth.gdshader cuts its outline out of it.
    UV2: across and height. Paint green: how far forwards."""
    v0 = FITTED[0]

    def along(p):
        return B.to_arm(np.abs(p) * A([1, 0, 0]) + p * A([0, 1, 1]))[..., 0]
    ids, faces, _ = part(lambda f: not has_bone(f, LEG_BONES) and 1.13 < v0[f].mean(0)[2] < 1.56
                         and not (has_bone(f, ARM_BONES) and along(v0[f].mean(0)) >= 90))
    old = v0[ids]
    v = old + normals_of(old, faces) * .0055
    paint = np.stack([np.ones(len(v)), np.clip(.5 + v[:, 1] * 2, 0, 1), np.ones(len(v))], 1)
    make(name, Geo(v, faces, ["TOP"]), R.body_weights(old), rig, paint=paint, uv2=v[:, [0, 2]])
    return Surface(v, faces)


def leg_object(name, top, rig):
    v0 = FITTED[0]
    ids, faces, uv = part(lambda f: has_bone(f, LEG_BONES) and v0[f].mean(0)[2] < top)
    v = v0[ids]
    make(name, Geo(v, faces, ["SKIN"]), blend(W[ids], R.body_weights(v), step(.40, .50, v[:, 2])), rig, uv)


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


def cloth_object(name, fn, box, target, mat, rig, cuts=(), h=.0105, keep=None, weights=None, smooth=True, ease=.006, over=None):
    """over: another surface the cloth lies on instead of the skin. Returns the surface of this garment."""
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
    v = SKIN.push(v, f, ease)
    if mat == "TOP":
        v = SKIN.hug(v, ease, (v[:, 2] > 1.455) & (np.abs(v[:, 0]) < .12))
    if over:
        v = over.push(v, f, .006, reach=.035)
    w = weights(v) if weights else R.body_weights(v)
    make(name, Geo(v, f, [mat]), w, rig, paint=occlusion(fn, v, normals_of(v, f), .012), uv2=cloth_uv2(v))
    return Surface(v, f)


def tactical(rig, legs, near_neck):
    """The woman's tactical outfit."""
    def ankle(z):
        return [(A([0, 0, z]), A([0, 0, -1]), lambda c: c.z < z + .12)]
    shorts = cloth_object("BOTTOM_shorts", T.shorts, (*legs, .66, 1.07), 2200, "BOTTOM", rig, ankle(.745), smooth=False, ease=.009)
    cloth_object("BOTTOM_socks", T.socks, (*legs, .10, .52), 1100, "BOTTOM", rig,
                 ankle(.135) + [(A([0, 0, .465]), A([0, 0, 1]), lambda c: c.z > .36, {"depth": .012})], smooth=False, ease=.003)
    halter = halter_object("TOP_tactical", rig)
    cloth_object("TOP_jacket", T.jacket, (.52, -.24, .12, .85, 1.42), 3000, "TOP", rig, smooth=False, ease=.012, over=halter, h=.0085)
    cloth_object("BELT_tactical", T.belt, (.25, -.20, .20, .93, 1.04), 900, "GEAR", rig, h=.0065, smooth=False, ease=.012, over=shorts)
    cloth_object("GEAR", T.gear, (.28, -.20, .20, .60, 1.02), 1200, "GEAR", rig, h=.006, smooth=False, ease=.005)
    buckle = A([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]) * A([.028, .006, .019]) + A([0, .118, .985])
    sides = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    make("BUCKLE", Geo(buckle, outward(buckle, sides), ["METAL"]), R.body_weights(buckle), rig)


def garments(rig):
    near_neck = lambda c: abs(c.x) < .115 and c.z > 1.45
    neck = (*C.NECK_CUT, near_neck, {"inset": .0035, "depth": .020, "inward": (0, -.12, -1)})
    by_neck = lambda v: .02 + .9 * step(.030, .012, np.abs((v - C.NECK_CUT[0]) @ C.NECK_CUT[1])) * step(.13, .10, np.abs(v[:, 0])) * (v[:, 2] > 1.45)

    def sleeves(a):
        p = B.from_arm(A([[a, 0, 0]]))[0]
        near = lambda s: lambda c: (Vector((p[0] * s, -p[1], p[2])) - c).length < .17
        return [(p, B.ARM, near(1)), (p * A([-1, 1, 1]), B.ARM * A([-1, 1, 1]), near(-1))]

    def bottom(z, depth=.03):
        return (A([0, 0, z]), A([0, 0, -1]), lambda c: abs(c.x) < .30 and c.z < z + .12, {"depth": depth})
    loose = lambda v: R.body_weights(v, True)
    arms = (.66, -.21, .21)
    ankle = lambda z: [(A([0, 0, z]), A([0, 0, -1]), lambda c: c.z < z + .12)]
    legs = (.27, -.21, .20)
    trousers = cloth_object("BOTTOM_trousers", C.trousers, (*legs, .0, 1.07), 3000, "BOTTOM", rig, ankle(.047), smooth=False)
    cloth_object("BOTTOM_cargo", C.cargo, (*legs, .0, 1.07), 3400, "BOTTOM", rig, ankle(.135), smooth=False)
    swim = cloth_object("BOTTOM_swim", C.swim_shorts, (*legs, .0, 1.07), 3000, "BOTTOM", rig, ankle(.445), smooth=False)
    if FEMALE:
        salwar = cloth_object("BOTTOM_salwar", C.salwar, (.30, -.23, .22, .0, 1.07), 3600, "BOTTOM", rig, ankle(.082), smooth=False, ease=.004)
    shirt = cloth_object("TOP_tshirt", C.tshirt, (.42, -.21, .21, .74, 1.70), 3400, "TOP", rig, [neck, bottom(.935)] + sleeves(188), keep=by_neck, weights=loose, ease=.008)
    cloth_object("TOP_rashguard", C.rashguard, (*arms, .82, 1.70), 4800, "TOP", rig, [neck, bottom(.915)] + sleeves(492), keep=by_neck, over=swim)
    kameez = None
    if not FEMALE:
        cloth_object("TOP_panjabi", C.panjabi, (*arms, .42, 1.70), 6000, "TOP", rig, [neck, bottom(.505)] + sleeves(500), keep=by_neck, weights=long_weights, over=trousers)
    else:
        kameez = cloth_object("TOP_kameez", C.kameez, (*arms, .42, 1.70), 6000, "TOP", rig, [neck, bottom(.525)] + sleeves(420), keep=by_neck, weights=long_weights, over=salwar)
    cloth_object("TOP_happi", C.happi, (.62, -.22, .22, .64, 1.70), 5200, "TOP", rig, [neck, bottom(.735)] + sleeves(330), weights=long_weights, over=trousers)
    cloth_object("BELT", C.belt, (.25, -.20, .20, .90, 1.16), 1100, "BELT", rig, h=.0065, smooth=False, ease=.012, over=shirt)
    if FEMALE:
        tactical(rig, legs, near_neck)
    cloth_object("TOP_vest", C.vest, (.30, -.21, .21, .98, 1.56), 2800, "VEST", rig, smooth=False, ease=.014, over=shirt)
    return kameez


def footwear(rig, name, pieces, extra=(), tabs=()):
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
        if mat == "STRAP":
            v = SKIN.push(v * A([1, 1, 1]), f, .003, reach=.02)
        parts.append(Geo(v, f, [mat]))
    for v, f in extra:
        parts.append(Geo(v, outward(v, f), ["LACE" if name == "SHOES_sneaker" else "CORD"]))
    for centre, half in tabs:
        v = A([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]) * half + centre
        sides = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        parts.append(Geo(v, outward(v, sides), ["SOLE_RED"]))
    g = merge(*parts)
    v, f, s = pair(g.v, g.f, g.slot)
    make(name, Geo(v, f, g.mats, s), np.concatenate([R.shoe_weights(g.v, "Left"), R.shoe_weights(g.v, "Right")]), rig)


def cap(rig):
    v, f = sdf.surface(C.cap_form, axis(0, 100, lambda x: 4.4, True), axis(-128, 172, lambda x: 4.4), axis(28, 148, lambda x: 3.0), 4)
    bm = heal(reduce(heal(to_bm(v / 1000, f), "cap"), 3000), "cap")
    v, f, _ = from_bm(bm)
    bm.free()
    paint = occlusion(C.cap_form, v * 1000, normals_of(v, f), 6.0)
    v = SKIN.push(v + B.HEAD_AT, f, .007)
    make("CAP", Geo(v, f, ["CAP"]), R.one_bone(len(v), "Head"), rig, paint=paint, uv2=cloth_uv2(v))


def orna(rig, under):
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
    v = under.push(SKIN.push(v, f, .012), f, .007)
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


def arms():
    """The first-person arms go into their own file, without the person's other parts."""
    for ob in list(CHAR.objects):
        bpy.data.objects.remove(ob)
    v0 = FITTED[0]

    def along(p):
        return B.to_arm(np.abs(p) * A([1, 0, 0]) + p * A([0, 1, 1]))[..., 0]
    picked = part(lambda f: has_bone(f, ARM_BONES) and along(v0[f].mean(0)) >= fp_arms.FROM)
    fp_arms.build(GAME, SEX, (v0, W, *picked), make, Geo, CHAR, log)


def main():
    if ARGS.get("only") == "arms":
        arms()
        return
    pictures()
    rig = R.build()
    SCENE.collection.objects.unlink(rig)
    CHAR.objects.link(rig)
    head_object(rig)
    for style, name in people.HAIR[SEX].items():
        hair_object(rig, style, name)
    arm_object("BODY_arms", rig, 118)
    arm_object("BODY_hands", rig, 400)
    leg_object("BODY_legs", .57, rig)
    leg_object("BODY_feet", .13, rig)
    under = garments(rig)
    footwear(rig, "SHOES_sneaker", [(C.shoe_sole, -.012, .055, "SOLE", 450, None), (C.shoe_upper, -.012, .140, "SHOE", 800, .098)], C.shoe_laces())
    footwear(rig, "SHOES_boot", [(C.boot_sole, -.012, .048, "SOLE", 500, None), (C.boot, .0, .215, "BOOT", 1100, .172)], C.shoe_laces(C.boot, .040, .105))
    footwear(rig, "SHOES_sandal", [(C.sandal_sole, -.016, .032, "SOLE", 400, None), (C.sandal_straps, -.005, .11, "STRAP", 800, None)])
    if FEMALE:
        footwear(rig, "SHOES_combat", [(C.boot_sole, -.012, .048, "SOLE_RED", 350, None), (C.boot, .0, .215, "BOOT_BLACK", 800, .172)],
                 C.shoe_laces(C.boot, .040, .105), T.BOOT_TABS)
        gloves_object(rig)
        high_pony_object(rig)
        arm_object("BODY_bare_arms", rig, 119)
        torso_object("BODY_torso", rig)
    cap(rig)
    if FEMALE:
        orna(rig, under)
    log("lowest point of the feet", round(float(FITTED[0][:13380, 2].min()), 4))
    clips.build(rig, moves.CLIPS, log)
    if "blend" in ARGS:
        bpy.ops.wm.save_as_mainfile(filepath=ARGS["blend"], compress=True)
    export(rig)
    arms()


main()
