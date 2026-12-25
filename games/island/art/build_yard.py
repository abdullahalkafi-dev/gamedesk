"""Builds the Container Yard map: geometry, lightmap UVs and baked bounce light.

blender -b --factory-startup -P build_yard.py -- <preview|bake> <output dir> <samples> [ground struct props]

Naming parts bakes only those. Do that only when the geometry has not changed.

The sun's direct light is NOT baked. The game draws it live so moving players cast shadows.
"""
import glob, math, os, random, sys, time
import bpy
import numpy as np
from mathutils import Matrix, Vector

MODE, OUT, SAMPLES, *PARTS = sys.argv[sys.argv.index("--") + 1:]
HERE = os.path.dirname(os.path.abspath(__file__))
PH = os.path.normpath(os.path.join(HERE, "../../../assets_src/polyhaven"))
SUN_DIR = Vector((0.90, 0.42, math.tan(math.radians(23)))).normalized()  # points towards the sun
SKY_STRENGTH = 0.55
ATLAS = {"ground": 2048, "struct": 2048, "props": 2048}
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


# ---------- materials (colours only matter for the light bake; the game builds the real ones by name)
def material(name, color, rough=0.7, metal=0.0, emit=0.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = emit
    return m


PAINT = {"red": (.33, .055, .035), "blue": (.035, .12, .22), "ochre": (.42, .22, .04), "green": (.07, .15, .09), "grey": (.30, .31, .30)}
ASPHALT = material("asphalt", (.075, .073, .07), .8)
CONCRETE = material("concrete", (.30, .285, .26), .85)
CLADDING = material("cladding", (.20, .205, .20), .6)
STEEL = material("steel_dark", (.05, .053, .056), .5)
YELLOW = material("steel_yellow", (.50, .27, .02), .55)
WINDOW = material("window_glow", (1.0, .60, .28), .5, 0, 3.0)
LAMP = material("lamp_glow", (.75, .87, 1.0), .5, 0, 12.0)


# ---------- mesh helpers
def new_object(group, name, verts, faces, mats, face_mats=None, uv_scale=0.5):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    for m in mats:
        me.materials.append(m)
    if face_mats:
        me.polygons.foreach_set("material_index", face_mats)
    me.update()
    uv = me.uv_layers.new(name="UVMap")  # box mapping in metres
    for p in me.polygons:
        a = max(range(3), key=lambda i: abs(p.normal[i]))
        for li in p.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = ((c.y, c.z), (c.x, c.z), (c.x, c.y))[a][0] * uv_scale, ((c.y, c.z), (c.x, c.z), (c.x, c.y))[a][1] * uv_scale
    o = bpy.data.objects.new(f"{group}_{name}", me)
    scene.collection.objects.link(o)
    return o


class Builder:
    """Collects boxes and strips into a single mesh."""

    def __init__(self):
        self.v, self.f, self.m = [], [], []

    def box(self, c, s, mat=0, bevel=0.0):
        x, y, z = (d / 2 for d in s)
        b = min(bevel, x * .9, y * .9, z * .9)
        n = len(self.v)
        if b <= 0:
            self.v += [(c[0] + i * x, c[1] + j * y, c[2] + k * z) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]
            fs = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        else:  # chamfered box: three vertices per corner
            idx, k_ = {}, 0
            for i in (-1, 1):
                for j in (-1, 1):
                    for k in (-1, 1):
                        self.v += [(c[0] + i * x, c[1] + j * (y - b), c[2] + k * (z - b)),
                                   (c[0] + i * (x - b), c[1] + j * y, c[2] + k * (z - b)),
                                   (c[0] + i * (x - b), c[1] + j * (y - b), c[2] + k * z)]
                        idx[i, j, k] = k_
                        k_ += 3
            fs = []
            for a in range(3):
                for s_ in (-1, 1):
                    q = []
                    for p, r in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                        key = [0, 0, 0]
                        key[a], key[(a + 1) % 3], key[(a + 2) % 3] = s_, p, r
                        q.append(idx[tuple(key)] + a)
                    fs.append(tuple(q if s_ > 0 else q[::-1]))
            for a in range(3):  # edges
                b1, b2 = (a + 1) % 3, (a + 2) % 3
                for p in (-1, 1):
                    for r in (-1, 1):
                        k0, k1 = [0] * 3, [0] * 3
                        k0[a], k0[b1], k0[b2] = -1, p, r
                        k1[a], k1[b1], k1[b2] = 1, p, r
                        q = (idx[tuple(k0)] + b1, idx[tuple(k1)] + b1, idx[tuple(k1)] + b2, idx[tuple(k0)] + b2)
                        fs.append(q if p * r > 0 else q[::-1])
            for (i, j, k), t in idx.items():
                q = (t, t + 1, t + 2)
                fs.append(q if i * j * k > 0 else q[::-1])
        self.f += [tuple(n + i for i in f) for f in fs]
        self.m += [mat] * len(fs)

    def corrugated(self, p0, along, up, out, length, height, pitch, depth, mat=0):
        """A wall of trapezoid ribs starting at p0. `out` is the visible side."""
        p0, along, up, out = map(Vector, (p0, along, up, out))
        prof, x = [], 0.0
        while x < length - 1e-4:
            for dx, d in ((0, 0), (.32, 0), (.5, 1), (.82, 1)):
                if x + dx * pitch < length:
                    prof.append((x + dx * pitch, d * depth))
            x += pitch
        prof.append((length, 0))
        n = len(self.v)
        for px, d in prof:
            base = p0 + along * px - out * d
            self.v += [tuple(base), tuple(base + up * height)]
        flip = along.cross(up).dot(out) < 0
        for i in range(len(prof) - 1):
            q = (n + 2 * i, n + 2 * i + 2, n + 2 * i + 3, n + 2 * i + 1)
            self.f.append(q[::-1] if flip else q)
            self.m.append(mat)

    def build(self, group, name, mats, loc=(0, 0, 0), rz=0.0, uv_scale=0.5):
        o = new_object(group, name, self.v, self.f, mats, self.m, uv_scale)
        o.matrix_world = Matrix.Translation(loc) @ Matrix.Rotation(rz, 4, "Z")
        return o


# ---------- shipping container (20 ft)
def container(x, y, level, rz, color):
    L, W, H = 6.06, 2.44, 2.59
    b = Builder()
    for s in (-1, 1):
        b.corrugated((-L / 2 + .16, s * (W / 2 - .025), .16), (1, 0, 0), (0, 0, 1), (0, s, 0), L - .32, H - .28, .278, .036)
    b.corrugated((-L / 2 + .03, -W / 2 + .16, .16), (0, 1, 0), (0, 0, 1), (-1, 0, 0), W - .32, H - .28, .25, .04)
    b.corrugated((-L / 2 + .1, -W / 2 + .1, H - .035), (1, 0, 0), (0, 1, 0), (0, 0, 1), L - .2, W - .2, .42, .02)
    for s in (-1, 1):  # frame
        b.box((0, s * (W / 2 - .05), .08), (L - .3, .1, .16), 0, .01)
        b.box((0, s * (W / 2 - .04), H - .07), (L - .3, .08, .1), 0, .01)
        for e in (-1, 1):
            b.box((e * (L / 2 - .08), s * (W / 2 - .08), H / 2), (.16, .16, H - .22), 0, .015)
            for z in (.06, H - .06):
                b.box((e * (L / 2 - .09), s * (W / 2 - .08), z), (.18, .165, .12), 1, .012)
    for e in (-1, 1):
        b.box((e * (L / 2 - .06), 0, .08), (.12, W - .3, .16), 0, .01)
        b.box((e * (L / 2 - .06), 0, H - .07), (.12, W - .3, .12), 0, .01)
    for s in (-1, 1):  # doors
        b.box((L / 2 - .07, s * .535, H / 2 + .01), (.05, 1.04, H - .32), 0, .012)
        for z in (.55, 1.05, 1.55, 2.05):
            b.box((L / 2 - .04, s * .535, z), (.03, .92, .10), 0, .012)
        for bx in (.28, .78):
            b.box((L / 2 + .005, s * bx, H / 2), (.034, .034, H - .24), 1, .008)
            for z in (.24, .85, 1.75, H - .28):
                b.box((L / 2 - .005, s * bx, z), (.05, .10, .07), 1, .008)
            b.box((L / 2 + .03, s * (bx - .11), 1.08), (.018, .26, .035), 1, .006)
        for z in (.4, 1.0, 1.6, 2.2):
            b.box((L / 2 - .03, s * 1.075, z), (.06, .07, .11), 1, .01)
    b.build("struct", f"container_{color}", [material(f"paint_{color}", PAINT[color], .55), STEEL], (x, y, level * H), rz)


R = math.radians
for args in [  # x, y, level, rotation, colour. The right side stays low and open so sunlight gets in.
    (-10.5, -9, 0, R(90), "green"), (-10.6, -2.3, 0, R(90), "blue"), (-10.5, -2.2, 1, R(91), "red"), (-10.4, 4.6, 0, R(89), "ochre"),
    (-10.5, 4.6, 1, R(90), "grey"), (-10.6, 11.4, 0, R(90), "red"), (-3.6, 10.6, 0, R(7), "blue"), (-3.2, 10.7, 1, R(4), "ochre"),
    (11.2, -8.6, 0, R(90), "grey"), (11.3, 1.4, 0, R(-88), "red"), (11.0, 11.2, 0, R(90), "blue"), (11.0, 11.4, 1, R(92), "green"),
    (4.7, 5.6, 0, R(-62), "green"), (-4.8, -4.6, 0, R(82), "ochre"), (-13.4, 1, 0, R(90), "grey"), (-13.4, 1, 1, R(90), "blue"),
    (17.5, 5, 0, R(90), "ochre"), (18.5, -7, 0, R(75), "blue"), (6, -19.5, 0, R(3), "red"), (-4, -20, 0, 0, "blue"), (-4, -20, 1, R(2), "green"),
]:
    container(*args)

# ---------- ground, perimeter wall and warehouse
g = 32
new_object("ground", "yard", [(-g, -g, 0), (g, -g, 0), (g, g, 0), (-g, g, 0)], [(0, 1, 2, 3)], [ASPHALT], uv_scale=1 / 3)

b = Builder()
for i in range(-10, 11):
    for c, s in (((i * 3, -25, 1.5), (2.96, .25, 3)), ((-22, i * 3 - 6, 1.5), (.25, 2.96, 3)), ((24, i * 3 - 6, 1.1), (.25, 2.96, 2.2))):
        b.box(c, s, 0, .03)
b.build("struct", "perimeter", [CONCRETE], uv_scale=.4)

WY, WH = 17.0, 7.6  # warehouse front wall
b = Builder()
gates = [(-8.0, 4.6, 4.4), (1.2, 4.6, 4.4), (10.4, 4.6, 4.4)]
edges = [-22] + [e for gx, gw, _ in gates for e in (gx - gw / 2, gx + gw / 2)] + [24]
for x0, x1 in zip(edges[::2], edges[1::2]):
    b.box(((x0 + x1) / 2, WY + .1, .6), (x1 - x0, .4, 1.2), 0, .03)
    b.box(((x0 + x1) / 2, WY + .57, 2.9), (x1 - x0, 1.0, 3.4), 1)  # thick walls, so sunlight cannot leak through
b.box((1, WY + .57, 6.0), (46, 1.0, 3.2), 1)
b.box((1, WY + 6, WH - .1), (46, 11, .3), 2)
for i in range(10):
    b.box((-21.7 + i * 5.06, WY - .12, WH / 2), (.22, .26, WH), 2, .015)
b.box((1, WY - .30, WH + .06), (46.4, 1.0, .16), 2, .02)
b.box((1, WY - .84, WH - .02), (46.4, .16, .22), 2, .03)
for gx, gw, gh in gates:
    for s in (-1, 1):
        b.box((gx + s * (gw / 2 + .06), WY - .06, gh / 2), (.18, .34, gh), 3, .02)
    b.box((gx, WY - .06, gh + .14), (gw + .5, .5, .5), 2, .04)
    b.box((gx, WY + .65, gh / 2), (gw, 1.0, gh), 4)
    b.box((gx, WY + .13, .06), (gw, .08, .12), 2, .02)
for i in range(9):
    b.box((-19.2 + i * 5.06, WY + .05, 6.1), (3.4, .06, .95), 5)
    for k in range(5):
        b.box((-20.9 + i * 5.06 + k * .85, WY, 6.1), (.05, .08, 1.02), 2)
    for z in (5.6, 6.6):
        b.box((-19.2 + i * 5.06, WY - .01, z), (3.5, .1, .07), 2)
b.build("struct", "warehouse", [CONCRETE, CLADDING, STEEL, YELLOW, material("shutter", (.36, .37, .37), .5), WINDOW], uv_scale=.4)

b = Builder()  # gantry crane on the skyline, and two light masts
for x in (-27, -39):
    for y in (24, 31):
        b.box((x, y, 11), (.8, .8, 22), 0, .05)
    b.box((x, 27.5, 14), (.5, 7, .6), 0, .04)
for y in (24, 31):  # twin girders carried by the legs, with a truss on top
    b.box((-26, y, 22.6), (46, .9, 1.4), 0, .05)
    b.box((-26, y, 25.4), (46, .25, .25), 0)
    for k in range(17):
        b.box((-48.6 + k * 2.82, y, 24.3), (.16, .16, 2.2), 0)
for x in (-48.5, -39, -27, -15, -3.5):
    b.box((x, 27.5, 22.8), (.7, 7, .8), 0, .04)
b.box((-16, 27.5, 21.4), (3.4, 5.6, 2.0), 1, .05)
b.box((-16, 27.5, 18.2), (.12, .12, 5), 1)
b.box((-16, 27.5, 15.6), (1.0, .5, .7), 0, .05)
MASTS = [(-15.2, 14.6), (15.4, 14.9)]
for x, y in MASTS:
    b.box((x, y, 4.8), (.16, .16, 9.6), 1, .03)
    b.box((x, y - .15, 9.6), (1.7, .22, .12), 1, .02)
    for k in (-1, 0, 1):
        b.box((x + k * .56, y - .3, 9.75), (.44, .2, .34), 1, .02)
        b.box((x + k * .56, y - .41, 9.75), (.36, .02, .26), 2)
b.build("struct", "skyline", [YELLOW, STEEL, LAMP], uv_scale=.4)


# ---------- props
_cache = {}


def source(asset):
    if asset not in _cache:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=f"{PH}/{asset}/{asset}.gltf")
        bpy.context.view_layer.update()
        parts = {}
        for o in set(bpy.data.objects) - before:
            if o.type == "MESH":
                o.data.transform(o.matrix_world)
                parts[o.name] = o.data
            bpy.data.objects.remove(o)
        _cache[asset] = parts
    return _cache[asset]


def prop(asset, loc, rz=0.0, only=None, skip="\0", max_tris=8000, center=(0, 0, 0), scale=1.0, rot=None):
    import bmesh
    bm, mats = bmesh.new(), []
    for name, me in sorted(source(asset).items()):
        if (only and not name.startswith(only)) or skip in name:
            continue
        n = len(bm.faces)
        bm.from_mesh(me)
        remap = []
        for m in me.materials:
            if m not in mats:
                mats.append(m)
            remap.append(mats.index(m))
        bm.faces.ensure_lookup_table()
        for f in bm.faces[n:]:
            f.material_index = remap[f.material_index] if remap else 0
    me = bpy.data.meshes.new(asset)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    me.transform(Matrix.Scale(scale, 4) @ Matrix.Translation(-Vector(center)))
    o = bpy.data.objects.new(f"props_{asset}", me)
    scene.collection.objects.link(o)
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    if tris > max_tris:
        d = o.modifiers.new("d", "DECIMATE")
        d.ratio = max_tris / tris
        dg = bpy.context.evaluated_depsgraph_get()
        o.data = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
        o.modifiers.clear()
    o.matrix_world = Matrix.Translation(loc) @ Matrix.Rotation(R(rz), 4, "Z") @ (Matrix.Rotation(*rot) if rot else Matrix())
    return o


for x, y, rz in [(-1.2, 1.6, 3), (.45, 1.55, -2), (2.1, 1.75, 6), (6.6, -4.2, 70), (-6.9, 6.4, 88), (7.3, 12.6, -20)]:
    prop("concrete_road_barrier", (x, y, 0), rz, max_tris=7000)
for x, y, rz in [(-7.3, -12.5, 80), (3.4, -8.8, -14), (15, 0, 80), (15.1, -2, 95)]:
    prop("concrete_road_barrier_02", (x, y, 0), rz, max_tris=5000)
for x, y, rz in [(3.1, 1.1, 20), (3.65, 1.5, 80), (-8.6, 7.9, 10), (8.8, 5.4, 190), (8.4, 6.0, 40), (-2.2, -8.2, 130)]:
    prop("Barrel_01", (x, y, 0), rz)
for x, y, rz in [(3.3, 1.85, 0), (-8.7, 8.7, 70), (9.0, 6.4, 20), (-7.2, -9.4, 0), (-7.9, -9.7, 50), (13.8, 15.8, 0), (14.6, 15.9, 40)]:
    prop("barrel_03", (x, y, 0), rz)
prop("barrel_03", (5.1, -7.6, .32), 35, rot=(R(90), 4, "X"))
for x, y, z, rz in [(-3.1, -1.4, 0, 12), (-3.0, -1.35, .26, 4), (-2.1, -1.7, 0, -30), (8.6, -4.9, 0, 78), (8.65, -4.9, .26, 84), (5.4, 15.6, 0, 3)]:
    prop("old_military_crate", (x, y, z), rz, only=("old_military_crate_lid_a", "old_military_crate_loop_a", "old_military_crate_latch_a", "old_military_crate_a"), center=(-.5, 0, 0))
for x, y, z, rz in [(-2.9, -.6, 0, 6), (8.4, -3.4, 0, 96), (6.6, 15.8, 0, -4), (6.5, 15.8, .46, 3), (-7.6, 2.4, 0, 92)]:
    prop("wooden_military_crate", (x, y, z), rz, max_tris=6000)
for x, y, z, rz in [(-8.2, -.4, 0, 20), (-8.2, -.4, .25, 30), (-8.3, -1.0, 0, 5), (4.4, -8.4, 0, 40), (7.6, 15.7, 0, 12)]:
    prop("plastic_crate_02", (x, y, z), rz, max_tris=3500)
for k in range(4):
    prop("old_tyre", (9.2 + .03 * k, .3 - .02 * k, .08 + k * .165), k * 40, rot=(R(90), 4, "X"))
prop("old_tyre", (8.72, -.42, .29), 50, rot=(R(-14), 4, "X"))
prop("portable_generator", (-6.6, -10.9, 0), 25, max_tris=9000)
prop("portable_generator", (12.4, 15.6, 0), -8, max_tris=9000)
prop("utility_box_02", (-3.4, 16.3, 0), 0)
prop("utility_box_02", (-2.4, 16.3, 0), 0)
prop("rollershutter_door", (5.6, WY - .02, 0), 0, only="rollershutter_door_graffiti", center=(2, 0, 0))
prop("metal_trash_can", (4.3, 16.3, 0), 20, only=("metal_trash_can_rust",), center=(-.5, 0, 0))
prop("metal_trash_can", (3.6, 16.2, 0), 0, skip="rust", center=(.5, 0, 0))
for x, n in ((-12.6, "exterior_aircon_unit_rusted"), (14.8, "exterior_aircon_unit")):
    o = prop("exterior_aircon_unit", (x, WY - .32, 3.6), 0, only=n, skip="rusted" if n[-1] == "t" else "\0", center=(.51 if "rusted" in n else -.49, 0, 0))
for k in range(3):  # downpipes on the warehouse
    for z in (1.0, 2.95, 4.9):
        prop("modular_industrial_pipes_01", ((-4.6, 5.0, 15.9)[k], WY - .16, z), 0, only="modular_industrial_pipes_01_pipe02", center=(-.6, 0, 0))
STANDS = [(-5.9, -7.4, 200), (8.2, 3.6, 60)]
for x, y, rz in STANDS:
    prop("flood_lights", (x, y, 0), rz, only="flood_lights_standing_double_c", center=(0, 0, 0), max_tris=9000)
LAMPS = [(gx, WY - .22, gh + .95) for gx, _, gh in gates] + [(5.6, WY - .02, 3.1)]
for l in LAMPS:
    prop("industrial_wall_lamp", l, 0, scale=1.5)


# ---------- lights
def light(kind, loc, energy, color, target, size=.15, angle=100):
    d = bpy.data.lights.new("lamp", kind)
    d.energy, d.color = energy, color
    if kind == "SPOT":
        d.spot_size, d.spot_blend, d.shadow_soft_size = R(angle), .7, size
    o = bpy.data.objects.new("lamp", d)
    scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


lamps = [light("SPOT", (x, y - .45, z), 420, (1, .58, .26), (x, y - 1.6, 0), angle=140) for x, y, z in LAMPS]
lamps += [light("SPOT", (x, y - .7, 9.6), 1700, (.62, .80, 1.0), (x * .35, 3, 0), angle=95) for x, y in MASTS]
for x, y, rz in STANDS:
    d = Matrix.Rotation(R(rz), 3, "Z") @ Vector((0, -1, 0))
    lamps.append(light("SPOT", (x + d.x * .3, y + d.y * .3, 1.5), 260, (1, .86, .66), (x + d.x * 6, y + d.y * 6, .4), angle=110))
sd = bpy.data.lights.new("sun", "SUN")
sd.energy, sd.color, sd.angle = 9.0, (1.0, .66, .38), .01
sun = bpy.data.objects.new("sun", sd)
scene.collection.objects.link(sun)
sun.rotation_euler = (-SUN_DIR).to_track_quat("-Z", "Y").to_euler()

world = bpy.data.worlds.new("sky")
scene.world = world
world.use_nodes = True
nt = world.node_tree
bg = nt.nodes.get("Background") or nt.nodes.new("ShaderNodeBackground")
wo = nt.nodes.get("World Output") or nt.nodes.new("ShaderNodeOutputWorld")
env, mapping, coord = (nt.nodes.new(t) for t in ("ShaderNodeTexEnvironment", "ShaderNodeMapping", "ShaderNodeTexCoord"))
sky = bpy.data.images.load(f"{PH}/industrial_sunset_02_puresky.hdr")
px = np.empty(sky.size[0] * sky.size[1] * 4, np.float32)
sky.pixels.foreach_get(px)
px = px.reshape(sky.size[1], sky.size[0], 4)
sun_v, sun_u = np.unravel_index(px[..., :3].sum(2).argmax(), px.shape[:2])
sun_u = (sun_u + .5) / sky.size[0]
print("SKY sun u", round(float(sun_u), 4), "elevation", round((sun_v / sky.size[1] - .5) * 180, 1))
px[..., :3] = np.minimum(px[..., :3], 6.0)  # the sun lamp replaces the sun disc, so it is not counted twice
env.image = bpy.data.images.new("sky", *sky.size, float_buffer=True)
env.image.pixels.foreach_set(px.ravel())
mapping.inputs["Rotation"].default_value[2] = (.5 - sun_u) * math.tau - math.atan2(SUN_DIR.y, SUN_DIR.x)
bg.inputs[1].default_value = SKY_STRENGTH
for a, c in ((coord.outputs["Generated"], mapping.inputs["Vector"]), (mapping.outputs[0], env.inputs[0]), (env.outputs[0], bg.inputs[0]), (bg.outputs[0], wo.inputs[0])):
    nt.links.new(a, c)

# ---------- render settings
scene.render.engine = "CYCLES"
cy = scene.cycles
prefs = bpy.context.preferences.addons["cycles"].preferences
prefs.compute_device_type = "OPTIX"
prefs.get_devices()
for d in prefs.devices:
    d.use = d.type == "OPTIX"
cy.device, cy.samples, cy.use_denoising, cy.max_bounces, cy.sample_clamp_indirect = "GPU", int(SAMPLES), True, 5, 6
scene.render.use_simplify, cy.texture_limit_render = True, "512"  # keeps the bake inside 6 GB of GPU memory
scene.view_settings.view_transform = "AgX"

for m in bpy.data.materials:  # metal has no diffuse light, so it would bake as pure black
    for n in m.node_tree.nodes:
        if n.type == "BSDF_PRINCIPLED":
            for l in list(n.inputs["Metallic"].links):
                m.node_tree.links.remove(l)
            n.inputs["Metallic"].default_value = 0

meshes = {k: [o for o in scene.objects if o.type == "MESH" and o.name.startswith(k + "_")] for k in ATLAS}
print("BUILD", {k: (len(v), sum(len(p.vertices) - 2 for o in v for p in o.data.polygons)) for k, v in meshes.items()})

if MODE == "preview":
    cam = bpy.data.cameras.new("c")
    cam.lens = 22
    co = bpy.data.objects.new("c", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720
    for i, (p, t) in enumerate([((-.6, -13, 1.7), (.6, 6, 1.9)), ((0, -22, 24), (0, 4, 0))]):
        co.location = p
        co.rotation_euler = (Vector(t) - Vector(p)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"{OUT}/preview_{i}.png"
        bpy.ops.render.render(write_still=True)
    sys.exit()


# ---------- lightmap UVs, bake and export
def select(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


for name, objs in meshes.items():
    t0, size = time.time(), ATLAS[name]
    for o in objs:
        while len(o.data.uv_layers) > 1:
            o.data.uv_layers.remove(o.data.uv_layers[-1])
        o.data.uv_layers.new(name="lightmap")
        o.data.uv_layers.active_index = 1
    select(objs)
    if name == "ground":
        for l in objs[0].data.uv_layers[1].data:
            l.uv = (l.uv[0] / (2 * g / 3) + .5, l.uv[1] / (2 * g / 3) + .5)
    else:
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=R(66), island_margin=3 / size, area_weight=0)
        bpy.ops.object.mode_set(mode="OBJECT")
    print("UV", name, round(time.time() - t0, 1), "s", flush=True)

for name, objs in meshes.items():
    if PARTS and name not in PARTS:
        continue
    t0, size = time.time(), ATLAS[name]
    select(objs)
    bpy.ops.object.duplicate()
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    for o in objs:
        o.hide_render = True
    joined.data.uv_layers.active_index = 1
    passes = []
    for tag, filt in (("lamps", {"DIRECT", "INDIRECT"}), ("sun", {"INDIRECT"})):
        img = bpy.data.images.new(f"{name}_{tag}", size, size, float_buffer=True, alpha=True)
        img.generated_color = (0, 0, 0, 0)
        for m in {s.material for s in joined.material_slots}:
            n = m.node_tree.nodes.get("bake") or m.node_tree.nodes.new("ShaderNodeTexImage")
            n.name, n.image = "bake", img
            m.node_tree.nodes.active = n
        sun.hide_render = tag == "lamps"
        for l in lamps:
            l.hide_render = tag == "sun"
        bg.inputs[1].default_value = SKY_STRENGTH if tag == "lamps" else 0.0
        bpy.ops.object.bake(type="DIFFUSE", pass_filter=filt, margin=6, margin_type="EXTEND", use_clear=True)
        passes.append(img)
        print("BAKED", name, tag, round(time.time() - t0, 1), "s", flush=True)
    total = np.zeros(size * size * 4, np.float32)
    for img in passes:
        buf = np.empty_like(total)
        img.pixels.foreach_get(buf)
        total += buf
    total[3::4] = 1.0
    out = bpy.data.images.new(f"lm_{name}", size, size, float_buffer=True, alpha=False)
    out.use_half_precision = True
    out.pixels.foreach_set(total)
    scene.render.image_settings.file_format, scene.render.image_settings.color_depth, scene.render.image_settings.exr_codec = "OPEN_EXR", "16", "ZIP"
    out.save_render(f"{OUT}/lightmap_{name}.exr", scene=scene)
    bpy.data.objects.remove(joined)
    for o in objs:
        o.hide_render = False

select([o for v in meshes.values() for o in v])
bpy.ops.export_scene.gltf(filepath=f"{OUT}/yard.glb", use_selection=True, export_image_format="NONE", export_apply=True, export_tangents=True)
print("DONE", flush=True)
