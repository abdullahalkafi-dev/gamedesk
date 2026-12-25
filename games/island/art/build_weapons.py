"""Exports the guns: real size in metres, barrel along the game's -Z axis, origin at the middle.
Magazines, bolts, pumps and slides become their own nodes so the game can move them.
Also writes metrics.json and bakes occlusion (and, for guns without normal maps, rounded-edge
normals and an edge mask) next to the source textures.

blender -b --factory-startup -P build_weapons.py -- <output dir> [preview dir] [--only=akm,m24] [--no-bake]
"""
import json, math, os, sys
import bmesh
import bpy
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, *PREVIEW = [a for a in ARGS if not a.startswith("--")]
ONLY = next((a.split("=")[1].split(",") for a in ARGS if a.startswith("--only=")), None)
BAKE = "--no-bake" not in ARGS
SRC = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets_src/weapons"))
# name: (file, length axis, barrel direction on it, upside down, real length in metres)
GUNS = {
    "m416": ("m416/m416.blend", "Y", -1, False, 0.88), "akm": ("akm/Wp_Gun_AKM.fbx", "X", 1, False, 0.88),
    "aug": ("aug/Aug.obj", "Y", -1, False, 0.79), "ump": ("ump/ump.obj", "Y", 1, True, 0.69),
    "bizon": ("bizon/Bizon.obj", "Y", -1, False, 0.69), "p90": ("p90/p90.obj", "Y", -1, False, 0.50),
    "mac10": ("mac10/mac-10.obj", "Y", -1, False, 0.42), "shotgun": ("shotgun/Shotgun.fbx", "X", 1, False, 1.0),
    "m24": ("m24/M24.blend", "X", 1, False, 1.09), "deagle": ("deagle/ESe.obj", "Y", 1, True, 0.27),
}
STRAIGHTEN = {"m416"}  # models that were saved slightly turned
# Moving parts, picked from the loose pieces by their box (lo, hi). Blender axes: +Y forward, +Z up.
PARTS = {
    "akm": {"mag": lambda o, l, h: l.z < -.07 and -.06 < (l.y + h.y) / 2 < .09 and h.z < .075},
    "aug": {"mag": lambda o, l, h: -.22 < (l.y + h.y) / 2 < -.105 and h.z < .06 and l.z < -.05},
    "ump": {"mag": lambda o, l, h: .1 < (l.y + h.y) / 2 < .21 and l.z < -.1},
    "bizon": {"mag": lambda o, l, h: .03 < (l.y + h.y) / 2 < .31 and h.z < .036 and l.y > .025},
    "p90": {"mag": lambda o, l, h: h.y - l.y > .2 and .01 < l.z and h.z < .045},
    "mac10": {"mag": lambda o, l, h: -.08 < (l.y + h.y) / 2 < -.03 and l.z < -.15},
    "m416": {"mag": lambda o, l, h: o == "mag", "bolt": lambda o, l, h: o == "reload"},
    "shotgun": {"pump": lambda o, l, h: o.startswith(("BarrelPump", "Grip"))},
    "m24": {"bolt": lambda o, l, h: -.27 < (l.y + h.y) / 2 < -.22 and l.z > .002},
    "deagle": {"slide": lambda o, l, h: l.z > .028 and h.y < -.02},
}
SLIDE_CUT = (.028, -.02)  # faces of the pistol's frame above this height and behind this point slide too
NEEDS_NORMALS = {"aug", "p90", "mac10"}
# Front posts too low to be seen over the rear sight: (y from, y to, half width, above z, lift).
POSTS = {"akm": (.39, .42, .0035, .102, .009), "bizon": (.29, .31, .003, .07, .003)}
M416_SIGHTS = ((-.125, -.085), (.235, .262))  # the model's solid sight blocks, replaced by real irons
M416_LINE = .142


def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if path.endswith(".blend"):
        with bpy.data.libraries.load(f"{SRC}/{path}") as (a, b):
            b.objects = a.objects
        for o in b.objects:
            if o and o.type == "MESH":
                bpy.context.scene.collection.objects.link(o)
    elif path.endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=f"{SRC}/{path}")
    else:
        bpy.ops.wm.obj_import(filepath=f"{SRC}/{path}")
    bpy.context.view_layer.update()
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]


def points(objs):
    return [o.matrix_world @ v.co for o in objs for v in o.data.vertices]


def bounds(pts):
    return Vector(map(min, zip(*pts))), Vector(map(max, zip(*pts)))


def slice_middle(pts, lo_y, hi_y):
    xs = [p.x for p in pts if lo_y <= p.y <= hi_y]
    return (min(xs) + max(xs)) / 2


def islands(mesh):
    """Groups of faces that touch, found by vertex position so split seams do not matter."""
    parent = {}

    def find(a):
        while parent.setdefault(a, a) != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    keys = [tuple(round(c, 4) for c in v.co) for v in mesh.vertices]
    for p in mesh.polygons:
        first = find(keys[p.vertices[0]])
        for v in p.vertices[1:]:
            parent[find(keys[v])] = first
    groups = {}
    for p in mesh.polygons:
        groups.setdefault(find(keys[p.vertices[0]]), []).append(p.index)
    return list(groups.values())


def part_faces(name, o):
    rules, mesh, chosen = PARTS.get(name, {}), o.data, {}
    for faces in islands(mesh):
        lo, hi = bounds([mesh.vertices[v].co for f in faces for v in mesh.polygons[f].vertices])
        part = next((k for k, rule in rules.items() if rule(o.name, lo, hi)), None)
        for f in faces:
            chosen[f] = part
    if name == "deagle":
        for p in mesh.polygons:
            if p.center.z > SLIDE_CUT[0] and p.center.y < SLIDE_CUT[1]:
                chosen[p.index] = "slide"
    return chosen


def add_box(bm, centre, size):
    made = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(centre) @ Matrix.Diagonal((*size, 1)))
    return made["verts"]


def add_ring(bm, centre, outer, inner, depth, sides=20):
    rings = [[bm.verts.new((centre[0] + r * math.cos(i / sides * math.tau), centre[1] + y, centre[2] + r * math.sin(i / sides * math.tau)))
              for i in range(sides)] for y, r in ((-depth / 2, outer), (depth / 2, outer), (depth / 2, inner), (-depth / 2, inner))]
    for a in range(4):
        for i in range(sides):
            bm.faces.new((rings[a][i], rings[a][(i + 1) % sides], rings[(a + 1) % 4][(i + 1) % sides], rings[(a + 1) % 4][i]))


def m416_irons(body):
    """A rear aperture and a front post with guards, painted with the colour of the blocks they replace."""
    bm = bmesh.new()
    bm.from_mesh(body.data)
    layer = bm.loops.layers.uv.active
    old = [f for f in bm.faces if f.calc_center_median().z > .1165 and any(a < f.calc_center_median().y < b for a, b in M416_SIGHTS)]
    paint = old[0].loops[0][layer].uv.copy()
    bmesh.ops.delete(bm, geom=old, context="FACES")
    bm.to_mesh(body.data)
    bm.free()
    irons = body.copy()
    irons.data = body.data.copy()
    irons.name = irons.data.name = "irons"
    bpy.context.scene.collection.objects.link(irons)
    bm = bmesh.new()
    bm.from_mesh(irons.data)
    bmesh.ops.delete(bm, geom=list(bm.faces), context="FACES")
    layer = bm.loops.layers.uv.active
    rear, front, line = -.105, .248, M416_LINE
    add_box(bm, (0, rear, .120), (.024, .026, .012))
    add_box(bm, (0, rear, .130), (.007, .007, .010))
    add_ring(bm, (0, rear, line), .0085, .0048, .006)
    add_box(bm, (0, front, .119), (.022, .024, .010))
    add_box(bm, (0, front, (.122 + line) / 2), (.0022, .003, line - .122))
    for side in (-1, 1):
        add_box(bm, (side * .0085, front, .134), (.0032, .012, .030))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = False
        for loop in f.loops:
            loop[layer].uv = paint
    bm.to_mesh(irons.data)
    bm.free()
    return irons


def fix_sights(name, parts):
    if name == "m416":
        parts["irons"] = m416_irons(parts["body"])
    if name in POSTS:
        y0, y1, half, floor, lift = POSTS[name]
        for v in parts["body"].data.vertices:
            if y0 < v.co.y < y1 and abs(v.co.x) < half and v.co.z > floor:
                v.co.z += lift


def select_only(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def split_parts(name, objs):
    """Returns one object per part, the rest joined as "body"."""
    pieces = {}
    for o in objs:
        chosen = part_faces(name, o)
        for part in sorted({p for p in chosen.values() if p}):
            select_only([o])
            flags = o.data.attributes.new("pick", "INT", "FACE")
            for i, p in chosen.items():
                flags.data[i].value = int(p == part)
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="DESELECT")
            bpy.ops.mesh.select_mode(type="FACE")
            bpy.ops.object.mode_set(mode="OBJECT")
            picks = [d.value for d in o.data.attributes["pick"].data]
            for p, v in zip(o.data.polygons, picks):
                p.select = bool(v)
            o.data.attributes.remove(o.data.attributes["pick"])
            if all(picks):
                pieces.setdefault(part, []).append(o)
                chosen = {}
                break
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.separate(type="SELECTED")
            bpy.ops.object.mode_set(mode="OBJECT")
            new = next(n for n in bpy.context.selected_objects if n != o)
            pieces.setdefault(part, []).append(new)
            left = [p for i, p in sorted(chosen.items()) if p != part]
            chosen = dict(enumerate(left))
        if not any(o in group for group in pieces.values()):
            pieces.setdefault("body", []).append(o)
    out = {}
    for part, group in pieces.items():
        select_only(group)
        if len(group) > 1:
            bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.name = o.data.name = part
        out[part] = o
    return out


def use_gpu():
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for kind in ("OPTIX", "CUDA", "HIP"):
        try:
            prefs.compute_device_type = kind
        except TypeError:
            continue
        prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type == kind
        bpy.context.scene.cycles.device = "GPU"
        return


def bake(name, objs):
    """Bakes from a joined copy, so all parts share one picture."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    use_gpu()
    sc.render.bake.margin = 6
    select_only(objs)
    bpy.ops.object.duplicate()
    copies = list(bpy.context.selected_objects)
    if len(copies) > 1:
        bpy.ops.object.join()
    copy = bpy.context.view_layer.objects.active
    for o in objs:
        o.hide_render = True
    # Some models keep their UVs outside the picture and rely on it repeating; bring them back inside.
    layer = copy.data.uv_layers.active.data
    for p in copy.data.polygons:
        offset = [math.floor(sum(layer[i].uv[k] for i in p.loop_indices) / p.loop_total) for k in (0, 1)]
        for i in p.loop_indices:
            layer[i].uv = (layer[i].uv[0] - offset[0], layer[i].uv[1] - offset[1])
    mat = bpy.data.materials.new("bake")
    mat.use_nodes = True
    copy.data.materials.clear()
    copy.data.materials.append(mat)
    for p in copy.data.polygons:
        p.material_index = 0
    nodes, link = mat.node_tree.nodes, mat.node_tree.links.new
    out, bsdf = nodes["Material Output"], nodes["Principled BSDF"]
    target = nodes.new("ShaderNodeTexImage")

    def run(suffix, size, samples, kind):
        image = bpy.data.images.new(suffix, size, size, alpha=False)
        image.colorspace_settings.name = "Non-Color"
        image.generated_color = {"ao": (1, 1, 1, 1), "edge": (0, 0, 0, 1), "normal": (.5, .5, 1, 1)}[suffix]
        target.image = image
        nodes.active = target
        sc.cycles.samples = samples
        bpy.ops.object.bake(type=kind, use_clear=False)
        image.filepath_raw, image.file_format = f"{SRC}/{name}/baked_{suffix}.png", "PNG"
        image.save()

    emit = nodes.new("ShaderNodeEmission")
    ao = nodes.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = .035
    ao.samples = 32
    link(ao.outputs["AO"], emit.inputs["Color"])
    link(emit.outputs[0], out.inputs["Surface"])
    run("ao", 1024, 24, "EMIT")
    bevel = nodes.new("ShaderNodeBevel")
    bevel.samples = 16
    bevel.inputs["Radius"].default_value = .0018
    geometry, dot, edge = nodes.new("ShaderNodeNewGeometry"), nodes.new("ShaderNodeVectorMath"), nodes.new("ShaderNodeMapRange")
    dot.operation = "DOT_PRODUCT"
    link(bevel.outputs[0], dot.inputs[0])
    link(geometry.outputs["Normal"], dot.inputs[1])
    link(dot.outputs["Value"], edge.inputs["Value"])
    for socket, value in (("From Min", .995), ("From Max", .9), ("To Min", 0), ("To Max", 1)):
        edge.inputs[socket].default_value = value
    link(edge.outputs[0], emit.inputs["Color"])
    run("edge", 1024, 8, "EMIT")
    if name in NEEDS_NORMALS:
        link(bevel.outputs[0], bsdf.inputs["Normal"])
        link(bsdf.outputs[0], out.inputs["Surface"])
        run("normal", 2048, 8, "NORMAL")
    bpy.data.objects.remove(copy)
    for o in objs:
        o.hide_render = False


def place(name, objs, axis, barrel, upside_down, length):
    lo, hi = bounds(points(objs))
    a = "XYZ".index(axis)
    turn = {("X", 1): 90, ("X", -1): -90, ("Y", 1): 0, ("Y", -1): 180}[axis, barrel]
    fix = Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(length / (hi[a] - lo[a]), 4) @ Matrix.Translation(-(lo + hi) / 2)
    if upside_down:
        fix = Matrix.Rotation(math.pi, 4, "Y") @ fix
    mat = bpy.data.materials.new(name)
    for o in objs:
        o.modifiers.clear()
        o.data = o.data.copy()
        world = fix @ o.matrix_world
        o.parent = None
        o.matrix_world = Matrix()
        o.data.transform(world)
        if world.determinant() < 0:
            o.data.flip_normals()
        o.data.materials.clear()
        o.data.materials.append(mat)
        for p in o.data.polygons:
            p.material_index = 0
    pts = points(objs)
    if name in STRAIGHTEN:  # line up the middle of the stock with the middle of the muzzle
        back, front = slice_middle(pts, -length, -length * .44), slice_middle(pts, length * .44, length)
        m = Matrix.Rotation(math.atan2(front - back, length * .95), 4, "Z") @ Matrix.Translation((-(back + front) / 2, 0, 0))
    else:  # the barrel must be at x = 0, or the sights would sit beside the screen centre
        lo, hi = bounds(pts)
        m = Matrix.Translation((-slice_middle(pts, hi.y - .015, hi.y), 0, 0))
    for o in objs:
        o.data.transform(m)


def preview(name, length):
    sc = bpy.context.scene
    cd = bpy.data.cameras.new("c")
    cd.type, cd.ortho_scale = "ORTHO", length * 1.15
    co = bpy.data.objects.new("c", cd)
    sc.collection.objects.link(co)
    co.location, co.rotation_euler = (-3, 0, 0), (math.pi / 2, 0, -math.pi / 2)
    sc.camera = co
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light, sc.display.shading.show_cavity = "STUDIO", True
    sc.display.shading.color_type = "RANDOM"
    sc.render.resolution_x, sc.render.resolution_y = 640, 320
    sc.render.filepath = f"{PREVIEW[0]}/{name}.png"
    bpy.ops.render.render(write_still=True)


try:
    metrics = json.load(open(f"{OUT}/metrics.json"))
except OSError:
    metrics = {}
for name, (path, axis, barrel, upside_down, length) in GUNS.items():
    if ONLY and name not in ONLY:
        continue
    objs = load(path)
    place(name, objs, axis, barrel, upside_down, length)
    parts = split_parts(name, objs)
    fix_sights(name, parts)
    objs = list(parts.values())
    pts = points(objs)
    lo, hi = bounds(pts)
    tip = [p for p in pts if p.y > hi.y - .015]
    muzzle_z = (min(p.z for p in tip) + max(p.z for p in tip)) / 2
    top = lambda y0, y1: max((p.z for p in pts if y0 * length <= p.y <= y1 * length), default=0)
    boxes = {}
    for part, o in parts.items():
        a, b = bounds(points([o]))
        boxes[part] = [[round(a.x, 3), round(a.z, 3), round(-b.y, 3)], [round(b.x, 3), round(b.z, 3), round(-a.y, 3)]]
    metrics[name] = {"muzzle": [0, round(muzzle_z, 3), round(-hi.y, 3)], "sight_top": round(hi.z, 3),
                     "top_profile": [round(top(i / 10 - .5, i / 10 - .4), 3) for i in range(10)],
                     "tris": sum(len(p.vertices) - 2 for o in objs for p in o.data.polygons), "parts": boxes}
    print("GUN", name, metrics[name], flush=True)
    select_only(objs)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", use_selection=True, export_image_format="NONE", export_tangents=True)
    if BAKE:
        bake(name, objs)
    if PREVIEW:
        preview(name, length)
json.dump(metrics, open(f"{OUT}/metrics.json", "w"), indent=1)
