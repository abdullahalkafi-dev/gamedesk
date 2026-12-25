"""Exports the guns: real size in metres, barrel along the game's -Z axis, origin at the middle.
Also writes metrics.json (muzzle, sight line and rail position), used to fill in the GunData files.

blender -b --factory-startup -P build_weapons.py -- <output dir> [preview dir]
"""
import json, math, os, sys
import bpy
from mathutils import Matrix, Vector

OUT, *PREVIEW = sys.argv[sys.argv.index("--") + 1:]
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


metrics = {}
for name, (path, axis, barrel, upside_down, length) in GUNS.items():
    objs = load(path)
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
        o.select_set(True)
    if name in STRAIGHTEN:  # line up the middle of the stock with the middle of the muzzle
        pts = points(objs)
        back, front = slice_middle(pts, -length, -length * .44), slice_middle(pts, length * .44, length)
        m = Matrix.Rotation(math.atan2(front - back, length * .95), 4, "Z") @ Matrix.Translation((-(back + front) / 2, 0, 0))
        for o in objs:
            o.data.transform(m)
    pts = points(objs)
    lo, hi = bounds(pts)
    tip = [p for p in pts if p.y > hi.y - .015]
    muzzle_z = (min(p.z for p in tip) + max(p.z for p in tip)) / 2
    top = lambda y0, y1: max((p.z for p in pts if y0 * length <= p.y <= y1 * length), default=0)
    metrics[name] = {"muzzle": [0, round(muzzle_z, 3), round(-hi.y, 3)], "sight_top": round(hi.z, 3),
                     "top_profile": [round(top(i / 10 - .5, i / 10 - .4), 3) for i in range(10)],
                     "tris": sum(len(p.vertices) - 2 for o in objs for p in o.data.polygons), "parts": [o.name for o in objs]}
    print("GUN", name, metrics[name], flush=True)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", use_selection=True, export_image_format="NONE", export_tangents=True)
    if PREVIEW:
        sc = bpy.context.scene
        cd = bpy.data.cameras.new("c")
        cd.type, cd.ortho_scale = "ORTHO", length * 1.15
        co = bpy.data.objects.new("c", cd)
        sc.collection.objects.link(co)
        co.location, co.rotation_euler = (-3, 0, 0), (math.pi / 2, 0, -math.pi / 2)
        sc.camera = co
        sc.render.engine = "BLENDER_WORKBENCH"
        sc.display.shading.light, sc.display.shading.show_cavity = "STUDIO", True
        sc.render.resolution_x, sc.render.resolution_y = 480, 270
        sc.render.filepath = f"{PREVIEW[0]}/{name}.png"
        bpy.ops.render.render(write_still=True)
json.dump(metrics, open(f"{OUT}/metrics.json", "w"), indent=1)
