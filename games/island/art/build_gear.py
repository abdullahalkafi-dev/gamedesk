"""Exports sights, grenades, shell casing, pop-up target and the loose explosive barrel.

blender -b --factory-startup -P build_gear.py -- <gear output dir> [preview dir]
"""
import math, os, sys
import bpy
from mathutils import Matrix, Vector

OUT, *PREVIEW = sys.argv[sys.argv.index("--") + 1:]
PH = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets_src/polyhaven"))
COLORS = {  # name: colour, roughness, metallic
    "black": ((.018, .019, .021), .42, .5), "dark_steel": ((.10, .10, .11), .35, .9), "olive": ((.085, .10, .045), .6, .1),
    "grey_can": ((.26, .27, .28), .5, .2), "white_band": ((.75, .76, .74), .6, 0), "yellow_band": ((.78, .50, .04), .6, 0),
    "brass": ((.72, .47, .16), .28, .95), "board": ((.50, .36, .20), .85, 0), "board_paint": ((.80, .78, .72), .8, 0),
    "zone_red": ((.62, .05, .03), .7, 0),
    "bottle": ((.11, .045, .012), .12, .2), "rag": ((.55, .48, .36), .95, 0), "steel_yellow": ((.60, .33, .03), .6, .1), "lens": ((.02, .05, .09), .05, 0),
}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name):
    m = bpy.data.materials.get(name)
    if not m:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b, (c, r, k) = m.node_tree.nodes["Principled BSDF"], COLORS[name]
        b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = (*c, 1), r, k
    return m


def finish(o, m, bevel, smooth=True):
    o.data.materials.append(mat(m))
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method = bevel, 2, "ANGLE"
    if smooth:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
    return o


def box(c, s, m, bevel=.001, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot)
    o = bpy.context.object
    o.scale = s
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(o, m, bevel)


def cyl(c, r, depth, m, axis="Z", bevel=.001, r2=None, n=28):
    rot = {"Z": (0, 0, 0), "Y": (-math.pi / 2, 0, 0), "X": (0, math.pi / 2, 0)}[axis]
    bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r if r2 is None else r2, depth=depth, location=c, rotation=rot)
    return finish(bpy.context.object, m, bevel)


def tube(c, r, wall, depth, m, axis="Y"):
    o = cyl(c, r, depth, m, axis, 0, n=36)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.delete(type="ONLY_FACE")
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.data.objects.remove(o)
    import bmesh
    bm, rings, n = bmesh.new(), [], 40
    for y, rad in ((-depth / 2, r), (depth / 2, r), (depth / 2, r - wall), (-depth / 2, r - wall)):
        rings.append([bm.verts.new((rad * math.cos(i / n * math.tau), y, rad * math.sin(i / n * math.tau))) for i in range(n)])
    for a in range(4):
        for i in range(n):
            bm.faces.new((rings[a][i], rings[a][(i + 1) % n], rings[(a + 1) % 4][(i + 1) % n], rings[(a + 1) % 4][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("tube")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("tube", me)
    bpy.context.scene.collection.objects.link(o)
    o.location = c
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    return finish(o, m, .0006)


def export(name, view=(-1, -1.2, .5)):
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", use_selection=True, export_apply=True, export_image_format="NONE")
    if PREVIEW:
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        lo, hi = Vector(map(min, zip(*pts))), Vector(map(max, zip(*pts)))
        sc = bpy.context.scene
        cd = bpy.data.cameras.new("c")
        cd.type, cd.ortho_scale = "ORTHO", (hi - lo).length * 1.25
        co = bpy.data.objects.new("c", cd)
        sc.collection.objects.link(co)
        co.location = (lo + hi) / 2 + Vector(view).normalized() * 5
        co.rotation_euler = (-Vector(view)).to_track_quat("-Z", "Y").to_euler()
        sc.camera = co
        sc.render.engine = "BLENDER_WORKBENCH"
        sc.display.shading.light, sc.display.shading.color_type, sc.display.shading.show_cavity = "STUDIO", "MATERIAL", True
        for m in bpy.data.materials:
            m.diffuse_color = (*[v ** .6 for v in COLORS[m.name][0]], 1) if m.name in COLORS else (.5, .1, .1, 1)
        sc.render.resolution_x, sc.render.resolution_y = 480, 270
        sc.render.filepath = f"{PREVIEW[0]}/{name}.png"
        bpy.ops.render.render(write_still=True)


# Sights: origin on the rail, looking along +Y. The game reads the glass centre height from OpticData.
reset()
box((0, 0, .006), (.034, .062, .012), "black", .002)
for s in (-1, 1):
    box((s * .019, 0, .006), (.006, .03, .010), "dark_steel")
    box((s * .0195, .014, .031), (.0045, .016, .042), "black", .0015)
box((0, .014, .053), (.0435, .016, .005), "black", .0015)
box((0, .012, .0145), (.036, .036, .007), "black", .002)
cyl((.024, -.012, .013), .007, .008, "dark_steel", "X")
export("red_dot")

reset()
tube((0, 0, .042), .0165, .0025, .13, "black")
tube((0, .083, .042), .0235, .003, .05, "black")
tube((0, -.075, .042), .0205, .003, .04, "black")
cyl((0, .10, .042), .0208, .002, "lens", "Y", 0)
cyl((0, -.088, .042), .0178, .002, "lens", "Y", 0)
cyl((0, 0, .064), .010, .014, "dark_steel")
cyl((.022, 0, .042), .010, .014, "dark_steel", "X")
for y in (-.035, .035):
    tube((0, y, .042), .0195, .0035, .014, "dark_steel")
    box((0, y, .013), (.026, .014, .026), "dark_steel", .002)
export("scope")

# Grenades: origin in the middle, about 10 cm tall
reset()
bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=.031)
o = bpy.context.object
o.scale.z = 1.18
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
finish(o, "olive", 0)
for k in range(5):
    z = -.022 + k * .011
    tube((0, 0, z), math.sqrt(max(0, 1 - (z / .0366) ** 2)) * .031 + .0012, .003, .004, "olive").rotation_euler.x = math.pi / 2
cyl((0, 0, .0395), .011, .016, "dark_steel")
box((.012, 0, .047), (.026, .011, .004), "dark_steel")
box((.0265, 0, .02), (.004, .011, .058), "dark_steel", rot=(0, .12, 0))
tube((-.016, 0, .044), .010, .0015, .002, "dark_steel")
export("grenade_frag")
for name, body, band in (("grenade_smoke", "olive", "white_band"), ("grenade_flash", "grey_can", "yellow_band")):
    reset()
    cyl((0, 0, -.005), .026, .10, body, bevel=.004)
    cyl((0, 0, .012), .0264, .014, band, bevel=0)
    if "flash" in name:
        for k in range(8):
            a = k / 8 * math.tau
            cyl((math.cos(a) * .0255, math.sin(a) * .0255, -.028), .0055, .003, "black", "Z", 0).rotation_euler = (0, math.pi / 2, a)
    cyl((0, 0, .051), .011, .016, "dark_steel")
    box((.013, 0, .058), (.028, .011, .004), "dark_steel")
    box((.0285, 0, .026), (.004, .011, .064), "dark_steel", rot=(0, .06, 0))
    export(name)

# The fire grenade: a bottle of fuel with a rag stuffed in its neck.
reset()
cyl((0, 0, -.035), .031, .11, "bottle", bevel=.006)
cyl((0, 0, .0375), .031, .035, "bottle", bevel=0, r2=.0125)
cyl((0, 0, .074), .0125, .038, "bottle", bevel=0)
cyl((0, 0, .095), .0145, .006, "bottle")
cyl((0, 0, -.035), .0314, .042, "rag", bevel=0)
cyl((0, 0, .106), .0115, .022, "rag", bevel=.003, r2=.016, n=9)
cyl((.004, 0, .122), .012, .018, "rag", bevel=.002, r2=.004, n=7)
box((.022, 0, .104), (.028, .016, .006), "rag", .002, (0, .5, 0))
box((.038, 0, .082), (.006, .018, .044), "rag", .002, (0, -.3, 0))
box((.045, 0, .057), (.005, .012, .018), "black", .001, (0, -.3, 0))
export("grenade_fire")

reset()
cyl((0, 0, 0), .0052, .036, "brass", "Y", .0006, n=12)
export("shell")

# Pop-up target: the board pivots at the origin, 0.35 m above the ground when standing
reset()
import bmesh
pts = [(-.10, 0), (.10, 0), (.13, .22), (.235, .30), (.235, .74), (.17, .84), (.075, .87), (.075, .92), (.10, .96), (.10, 1.10), (.06, 1.16)]
outline = pts + [(-x, z) for x, z in reversed(pts[1:]) if x > 0]
outline = [p for i, p in enumerate(outline) if p != outline[i - 1]]


def board(shape, y, thick, m):
    bm = bmesh.new()
    f = bm.faces.new([bm.verts.new((x, y, z)) for x, z in shape])
    e = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, vec=(0, thick, 0), verts=[v for v in e["geom"] if isinstance(v, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("board")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("board", me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(mat(m))


circle = lambda cx, cz, rx, rz: [(cx + rx * math.cos(i / 24 * math.tau), cz + rz * math.sin(i / 24 * math.tau)) for i in range(24)]
board(outline, 0, .018, "board")
board([(x * .86, .02 + z * .965) for x, z in outline], -.002, .003, "board_paint")
board(circle(0, .56, .15, .18), -.004, .003, "board")
board(circle(0, .56, .095, .115), -.006, .003, "board_paint")
board(circle(0, .56, .042, .05), -.008, .003, "zone_red")
board(circle(0, 1.05, .055, .065), -.004, .003, "zone_red")
export("target_board", (.5, -1, .25))
reset()
box((0, .03, -.31), (.62, .5, .05), "steel_yellow", .008)
for s in (-1, 1):
    box((s * .17, .02, -.15), (.04, .06, .30), "dark_steel", .004)
cyl((0, .01, 0), .018, .42, "dark_steel", "X")
export("target_stand", (.5, -1, .4))

reset()
bpy.ops.import_scene.gltf(filepath=f"{PH}/Barrel_01/Barrel_01.gltf")
o = next(o for o in bpy.context.scene.objects if o.type == "MESH")
o.data.transform(Matrix.Translation((0, 0, -.43)) @ o.matrix_world)
o.matrix_world = Matrix()
export("explosive_barrel")
print("GEAR DONE")
