"""Builds the military camp: its models and zones/camp/camp.json, which says where everything stands.

blender -b --factory-startup -P games/island/art/camp_build.py [-- model names]     (run camp_tex.py first)
Zone coordinates: x east, z south, y = 0 the flat ground at the camp.
"""
import json
import math
import pathlib
import random
import struct
import subprocess
import sys
import zlib

import bpy
import numpy as np
from mathutils import Matrix, Vector, noise

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import camp_lib                                                     # noqa: E402
from camp_things import *                                           # noqa: E402,F403
import camp_buildings as build                                      # noqa: E402
import camp_outdoor as out                                          # noqa: E402
import camp_vehicles as vehicles                                    # noqa: E402

ISLAND = HERE.parent
ZONE = ISLAND / "zones/camp"
ORIGIN = (672.0, 38.0, -452.0)
ONLY = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
RNG = random.Random(214)
use_rects(json.loads((ZONE / "tex/signs.json").read_text()))

HEIGHTS = np.fromfile(ISLAND / "world/terrain/height.r32", "<f4").reshape(1025, 1025)


def ground(x, z):
    """Terrain height at a zone position, in zone coordinates."""
    u, v = (x + ORIGIN[0] + 1024) / 2, (z + ORIGIN[2] + 1024) / 2
    i, j = int(u), int(v)
    a = HEIGHTS[j, i] * (1 - (u - i)) + HEIGHTS[j, i + 1] * (u - i)
    b = HEIGHTS[j + 1, i] * (1 - (u - i)) + HEIGHTS[j + 1, i + 1] * (u - i)
    return float(a * (1 - (v - j)) + b * (v - j)) - ORIGIN[1]


def made(name, builder, seed=1, floor=True):
    """Builds one model, or reads what an earlier run wrote when only others are asked for."""
    path = ZONE / "models" / (name + ".json")
    if ONLY and name not in ONLY and path.exists():
        return
    m = Camp(name, seed)
    builder(m)
    m.save(floor)


# ---------------------------------------------------------------- photographed props
PH_DIR = pathlib.Path(subprocess.run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"], capture_output=True,
                                     text=True, check=True, cwd=HERE).stdout.strip()).parent / "assets_src/polyhaven"
# kind: (asset, object names, triangles to keep, turned flat, copies stacked)
PROPS = {
    "crate": ("old_military_crate", ["old_military_crate_a", "old_military_crate_lid_a", "old_military_crate_latch_a"], 700, False, 1),
    "crate_wood": ("wooden_military_crate", ["wooden_military_crate", "wooden_military_crate_lid", "wooden_military_crate_latch"], 900, False, 1),
    "barrel_red": ("Barrel_01", ["Barrel_01"], 800, False, 1),
    "barrel_green": ("barrel_03", ["barrel_03"], 700, False, 1),
    "tyre_stack": ("old_tyre", ["old_tyre"], 500, True, 4),
    "bin": ("metal_trash_can", ["metal_trash_can", "metal_trash_can_handle_left", "metal_trash_can_handle_right"], 900, False, 1),
    "aircon": ("exterior_aircon_unit", ["exterior_aircon_unit_rusted"], 1200, False, 1),
    "generator": ("portable_generator", ["portable_generator", "portable_generator_dial", "portable_generator_switch"], 2500, False, 1),
}


def prop_model(kind):
    asset, names, budget, flat, stack = PROPS[kind]

    def builder(m):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(PH_DIR / asset / (asset + ".gltf")))
        objects = [bpy.context.scene.objects[n] for n in names]
        total = sum(len(o.data.polygons) for o in objects)
        meshes = []
        for o in objects:
            if total > budget:
                modifier = o.modifiers.new("thin", "DECIMATE")
                modifier.ratio = budget / total
            mesh = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
            mesh.transform(o.matrix_world)
            meshes.append(mesh)
        if flat:
            for mesh in meshes:
                mesh.transform(Matrix.Rotation(math.pi / 2, 4, "X"))
        points = [v.co for mesh in meshes for v in mesh.vertices]
        low = Vector([min(p[i] for p in points) for i in range(3)])
        high = Vector([max(p[i] for p in points) for i in range(3)])
        shift = Vector((-(low.x + high.x) / 2, -(low.y + high.y) / 2, -low.z))
        height = high.z - low.z
        for k in range(stack):
            turn = Matrix.Rotation(k * 1.9, 3, "Z")
            jitter = Vector((math.sin(k * 7.0) * 0.03, math.cos(k * 5.0) * 0.03, k * height * 0.98)) if stack > 1 else Vector()
            for mesh in meshes:
                uvs = mesh.uv_layers.active.data
                for slot, material in enumerate(mesh.materials):
                    name = "ph:" + material.name
                    camp_lib.japan_lib.CLEAN.add(name)
                    verts, faces, all_uvs, smooths = m._part(name)
                    index = {}
                    for poly in mesh.polygons:
                        if poly.material_index != slot:
                            continue
                        face, face_uv = [], []
                        for loop in poly.loop_indices:
                            v = mesh.loops[loop].vertex_index
                            if v not in index:
                                p = turn @ (mesh.vertices[v].co + shift) + jitter
                                index[v] = len(verts)
                                verts.append(Vector((p.x, p.z, -p.y)))
                            face.append(index[v])
                            face_uv.append((uvs[loop].uv.x, 1.0 - uvs[loop].uv.y))
                        faces.append(tuple(face))
                        all_uvs.append(face_uv)
                        smooths.append(True)
        size = high - low
        m.extra["size"] = [round(size.x, 3), round(size.z * stack * (0.98 if stack > 1 else 1), 3), round(size.y, 3)]
    return builder


# ---------------------------------------------------------------- doors and gates
def leaf(kind):
    def builder(m):
        w, h = 1.3, 2.24
        if kind == "door_wood":
            for k in range(6):
                m.box((0.108 + k * 0.2167, h / 2, 0), (0.212, h, 0.05), "planks", 0.008)
            for y in (0.25, 1.15, 2.0):
                m.box((w / 2, y, 0.035), (w - 0.06, 0.13, 0.022), "wood", 0.008)
            m.beam((0.1, 0.3, 0.038), (w - 0.1, 1.1, 0.038), 0.02, 0.1, "wood")
        else:
            m.box((w / 2, h / 2, 0), (w, h, 0.055), "metal_green", 0.01)
            for y in (0.12, 0.95, 2.12):
                m.box((w / 2, y, 0), (w - 0.06, 0.09, 0.075), "metal_dark", 0.01)
            m.box((w / 2, 1.62, 0), (0.42, 0.2, 0.065), "black", 0.008)
            for y in (0.4, 0.6, 0.8, 1.2, 1.35):
                for x in (0.1, w - 0.1):
                    m.cyl((x, y, 0.02), 0.012, 0.02, "steel", 6)
        for z in (-0.07, 0.07):
            m.box((w - 0.14, 1.05, z * 0.75), (0.035, 0.035, 0.05), "metal_dark", 0.008)
            m.box((w - 0.19, 1.05, z), (0.14, 0.03, 0.028), "steel", 0.01)
        for y in (0.35, 1.9):
            m.cyl((0.0, y - 0.07, 0.035), 0.022, 0.14, "metal_dark", 8)
        m.solid((w / 2, h / 2, 0), (w, h, 0.08))
    return builder


def gate_leaf(w):
    def builder(m):
        for y in (0.22, 1.35, 2.6):
            m.tube([(0.04, y, 0), (w - 0.04, y, 0)], 0.035, "metal_dark", 7)
        for x in (0.04, w - 0.04):
            m.tube([(x, 0.15, 0), (x, 2.7, 0)], 0.045, "metal_dark", 8)
        m.tube([(0.06, 0.25, 0), (w - 0.06, 2.58, 0)], 0.022, "metal_dark", 6)
        m.quad((0.06, 0.24, 0), (w - 0.06, 0.24, 0), (w - 0.06, 2.6, 0), (0.06, 2.6, 0), "mesh", (0, 0, w, 2.36))
        x = 0.15
        while x < w - 0.1:
            m.tube([(x, 2.6, 0), (x, 2.92, 0)], 0.012, "metal_dark", 4)
            x += 0.2
        if w > 2.5:
            plate = RECTS["restricted"]
            m.sign((w / 2, 1.55, 0.05), 1.35, 0.84, plate)
            m.quad((w / 2 + 0.67, 1.13, -0.05), (w / 2 - 0.67, 1.13, -0.05), (w / 2 - 0.67, 1.97, -0.05), (w / 2 + 0.67, 1.97, -0.05), "signs", RECTS["stop"])
        m.solid((w / 2, 1.55, 0), (w, 2.9, 0.1))
    return builder


def gate_posts(m):
    """Concrete gate posts for both openings, the boom post and the sand bag positions at the road."""
    for x, z in [(x, z) for x in (-27.2, -20.8) for z in (52.0, 55.5)] + [(x, z) for x in (23.85, 28.15) for z in (52.0, 55.5)]:
        m.box((x, 1.65, z), (0.42, 3.3, 0.42), "concrete", 0.05, solid=True)
        m.box((x, 3.38, z), (0.52, 0.16, 0.52), "concrete", 0.04)
        m.sign((x, 1.9, z + 0.23), 0.3, 1.4, RECTS["hazard"], board=False)
    for x in (-27.2, -20.8):
        m.box((x, 3.52, 55.5), (0.16, 0.14, 0.16), "lamp_glow", 0.04)
    m.box((-27.7, 0.6, 48.8), (0.55, 1.2, 0.5), "paint_yellow", 0.05, solid=True)
    m.box((-20.6, 0.55, 48.8), (0.14, 1.1, 0.14), "metal_dark", 0.02, solid=True)
    for k in range(3):
        m.box((-24.0, 0.045, 46.6 - k * 0.0), (5.4, 0.09, 0.5), "rubber", 0.04)
        break
    for a, b in (((-19.6, 57.6), (-16.4, 57.6)), ((-31.6, 57.6), (-28.4, 57.6))):
        sandbags(m, a, b, 6)
    for x in (-19.8, -28.2):
        m.sign((x, 1.55, 55.9), 1.5, 0.94, RECTS["restricted"])
        for dx in (-0.6, 0.6):
            m.cyl((x + dx, 0, 55.86), 0.035, 1.9, "metal_dark", 6)
    plate = RECTS["stop"]
    m.sign((-27.7, 1.55, 49.07), 0.62, 0.4, plate)


def boom(m):
    """Its pivot is the origin; it reaches along +x over the road."""
    for k in range(13):
        m.box((0.25 + k * 0.5, 0, 0), (0.5, 0.13, 0.09), "paint_red" if k % 2 else "paint_white", 0.015)
    m.box((-0.45, 0, 0), (0.55, 0.3, 0.2), "metal_dark", 0.05)
    m.solid((3.25, 0, 0), (6.5, 0.14, 0.1))


# ---------------------------------------------------------------- perimeter
INNER = [(-58, -52), (-30, -66), (30, -66), (62, -50), (70, -20), (72, 30), (48, 52), (-56, 52), (-70, 26), (-70, -28)]
GAPS = {"south": [(-27.2, -20.8), (23.85, 28.15)]}
CUTS = [(-12.0, "north"), (16.0, "west"), (6.0, "south")]     # Cut_1..3: where along the side


def offset_polygon(points, d):
    lines = []
    for i, a in enumerate(points):
        b = points[(i + 1) % len(points)]
        dx, dz = b[0] - a[0], b[1] - a[1]
        length = math.hypot(dx, dz)
        # the list runs clockwise on a map, so (dz, -dx) points out
        n = (dz / length * d, -dx / length * d)
        lines.append(((a[0] + n[0], a[1] + n[1]), (dx, dz)))
    result = []
    for i, (p, r) in enumerate(lines):
        q, s = lines[i - 1]
        cross = s[0] * r[1] - s[1] * r[0]
        t = ((p[0] - q[0]) * r[1] - (p[1] - q[1]) * r[0]) / cross
        result.append((q[0] + s[0] * t, q[1] + s[1] * t))
    return result


def fences():
    """Panels as [x, y, z, yaw, length scale] and the cut places."""
    panels, cuts = [], [[] for _ in CUTS]

    def run(a, b, y=0.0):
        length, yaw, d = camp_lib.along(a, b)
        if length < 0.4:
            return
        n = max(1, round(length / 3))
        for i in range(n):
            t = (i + 0.5) * length / n
            panels.append([round(a[0] + d[0] * t, 3), y, round(a[1] + d[1] * t, 3), round(yaw, 2), round(length / n / 3, 4)])

    def side(a, b, name):
        """One straight side, leaving out gates, cut places and the piece that rides on the drain bank."""
        along_x = abs(b[0] - a[0]) > abs(b[1] - a[1])
        k = 0 if along_x else 1
        holes = [(lo, hi, None) for lo, hi in GAPS.get(name, [])]
        holes += [(c - 1.5, c + 1.5, i) for i, (c, where) in enumerate(CUTS) if where == name]
        if name == "west":
            holes.append((-14.0, 2.0, "drain"))
        forward = b[k] > a[k]
        point = lambda v: (a[0] + (b[0] - a[0]) * (v - a[k]) / (b[k] - a[k]), a[1] + (b[1] - a[1]) * (v - a[k]) / (b[k] - a[k]))
        at = a[k]
        for lo, hi, what in sorted(holes, key=lambda h: h[0], reverse=not forward):
            first, second = (lo, hi) if forward else (hi, lo)
            run(point(at), point(first))
            if what == "drain":
                run(point(first), point(second), 2.8)
            elif what is not None:
                p = point((lo + hi) / 2)
                cuts[what].append([round(p[0], 3), 0.0, round(p[1], 3), round(camp_lib.along(a, b)[1], 2), 1.0])
            at = second
        run(point(at), b)

    names = {0: "nw", 1: "north", 2: "ne", 5: "se", 6: "south", 7: "sw", 8: "west", 9: "nnw"}
    for ring in (INNER, offset_polygon(INNER, 3.5)):
        for i, name in names.items():
            side(ring[i], ring[(i + 1) % len(ring)], name)
    return panels, cuts


# ---------------------------------------------------------------- the yard
def png(path, array):
    h, w, c = array.shape
    raw = b"".join(b"\x00" + array[y].tobytes() for y in range(h))
    chunk = lambda tag, data: struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6 if c == 4 else 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


MASK_RECT = (-96.0, -84.0, 192.0, 168.0)     # x, z, width, depth
TRACKS = [[(-33, 66), (-24, 55), (-24, 38), (-14, 24), (-22, 6), (-32, -10), (-24, -26), (-2, -26), (14, -20), (28, -6), (36, 2)],
          [(-24, 40), (0, 41), (20, 43), (26, 52), (26, 58), (28, 67)], [(-14, 24), (-8, 41), (12, 41)], [(20, 43), (30, 22), (31, 8), (36, 2)]]
SLABS = [(0, -25.5, 14, 8), (26, 3, 14, 20), (46, -51, 10, 9), (-22, -5, 9, 4), (2, 20.5, 40, 4.5), (-24, 50, 8, 10), (48, -25, 3, 9)]


def yard_mask():
    """R concrete, G worn track, A how much of the yard covers the grass."""
    step = 0.375
    x0, z0, w, d = MASK_RECT
    xs, zs = np.meshgrid(np.arange(x0, x0 + w, step) + step / 2, np.arange(z0, z0 + d, step) + step / 2)
    rng = np.random.default_rng(8)

    def soft(n):
        coarse = rng.random((int(d / n) + 2, int(w / n) + 2))
        u, v = (xs - x0) / n, (zs - z0) / n
        i, j = u.astype(int), v.astype(int)
        fu, fv = u - i, v - j
        return (coarse[j, i] * (1 - fu) + coarse[j, i + 1] * fu) * (1 - fv) + (coarse[j + 1, i] * (1 - fu) + coarse[j + 1, i + 1] * fu) * fv

    wobble = (soft(5) - 0.5) * 4 + (soft(1.6) - 0.5) * 1.6

    def distance(a, b):
        ax, az = a
        bx, bz = b
        t = np.clip(((xs - ax) * (bx - ax) + (zs - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2), 0, 1)
        return np.hypot(xs - ax - t * (bx - ax), zs - az - t * (bz - az))

    ring = offset_polygon(INNER, 4.5)
    inside = np.zeros(xs.shape, bool)
    edge = np.full(xs.shape, 1e9)
    for i, a in enumerate(ring):
        b = ring[(i + 1) % len(ring)]
        crosses = (a[1] > zs) != (b[1] > zs)
        with np.errstate(divide="ignore", invalid="ignore"):
            inside ^= crosses & (xs < a[0] + (zs - a[1]) / (b[1] - a[1]) * (b[0] - a[0]))
        edge = np.minimum(edge, distance(a, b))
    cover = np.clip(np.where(inside, edge, -edge) / 3 + 0.5 + wobble * 0.35, 0, 1)
    track = np.full(xs.shape, 1e9)
    for line in TRACKS:
        for a, b in zip(line, line[1:]):
            track = np.minimum(track, distance(a, b))
    cover = np.maximum(cover, np.clip((3.6 - track + wobble * 0.5) / 1.2, 0, 1))
    ruts = np.clip(1 - np.abs(track - 1.0) / 0.55, 0, 1)
    worn = np.clip(np.clip((2.6 - track + wobble * 0.4) / 1.6, 0, 1) * 0.6 + ruts * 0.55, 0, 1)
    hard = np.zeros(xs.shape)
    for cx, cz, sw, sd in SLABS:
        inside_slab = np.minimum(sw / 2 - np.abs(xs - cx), sd / 2 - np.abs(zs - cz))
        hard = np.maximum(hard, np.clip(inside_slab / 0.3 + 0.5, 0, 1))
    image = np.stack([hard, worn, soft(9), cover], -1)
    png(ZONE / "tex/ground_mask.png", (image * 255).astype(np.uint8))
    return cover, step


def yard(m):
    cover, step = yard_mask()
    x0, z0, w, d = MASK_RECT
    cell = 3.0
    n = int(cell / step)
    for j in range(int(d / cell)):
        for i in range(int(w / cell)):
            if cover[j * n:(j + 1) * n + 1, i * n:(i + 1) * n + 1].max() < 0.05:
                continue
            a, b = x0 + i * cell, z0 + j * cell
            m.face([(a, 0.02, b + cell), (a + cell, 0.02, b + cell), (a + cell, 0.02, b), (a, 0.02, b)], "yard")


# ---------------------------------------------------------------- fortifications in zone places
NESTS = [  # sand bag lines (from, to)
    ((-33.5, -22.0), (-28.5, -22.0)), ((-12.5, -23.0), (-12.5, -18.0)), ((8.0, -20.0), (13.0, -20.0)), ((13.0, -20.0), (14.5, -16.5)),
    ((22.0, -22.0), (26.0, -17.0)), ((26.0, -17.0), (30.0, -13.5)), ((24.2, -23.8), (28.2, -18.8)), ((28.2, -18.8), (32.2, -15.3)),
    ((-33.0, 16.0), (-29.0, 13.0)), ((-20.0, 36.0), (-16.0, 36.0)), ((14.0, 46.0), (18.0, 46.0)), ((58.0, -8.0), (62.0, -8.0)),
    ((60.0, 16.0), (60.0, 20.0)), ((-58.0, -16.0), (-58.0, -12.0)), ((-60.0, 6.0), (-57.0, 6.0)), ((10.0, -55.0), (14.0, -55.0)),
    ((-14.0, -50.0), (-14.0, -45.0)), ((34.0, 42.0), (34.0, 46.0)), ((-37.0, -44.0), (-33.0, -44.0))]
BARRIERS = [(-24.0, 36.0, 15), (-28.0, 26.0, 80), (-11.0, -28.0, 0), (20.0, -28.0, 90), (31.0, -30.0, 0), (-30.0, -36.0, 90),
            (-32.0, 2.0, 100), (27.0, 20.0, 60), (46.0, 18.0, 0), (64.0, -24.0, 40), (2.0, 46.5, 0), (-44.0, -46.0, 30),
            (22.0, 36.5, 90), (40.0, -40.0, 0), (-19.0, 18.0, 90), (-18.0, 61.0, 20), (-30.0, 63.0, -15)]
HESCOS = [(-16.0, -24.0), (-16.0, -22.8), (16.0, -30.0), (17.2, -30.0), (-34.0, -6.0), (-34.0, -4.8), (-34.0, -3.6),
          (22.0, 0.0), (22.0, 1.2), (24.0, 17.0), (44.0, -14.0), (45.2, -14.0), (-28.0, 40.0), (-26.8, 40.0),
          (56.0, 10.0), (56.0, 11.2), (-8.0, -52.0), (-6.8, -52.0), (20.0, -42.8), (20.0, -44.0), (38.0, 24.0), (-58.0, -30.0)]
CRATES = [(-30, -14, 20), (-15, -6, 100), (20, -8, 0), (24, 8, 90), (-31, 22, 45), (-12, 46, 0), (8, 37, 75), (30, 46, 0),
          (60, -34, 30), (38, -20, 0), (-18, -28, 90), (-52, -12, 0), (-54, 20, 80), (6, -48, 10), (54, 44, 0), (-6, -16, 40)]
BARRELS = [(-29, -10, 3), (21, -12, 2), (25, 12, 4), (-14, 34, 2), (33, -24, 3), (58, 2, 2), (-52, 40, 3), (12, -52, 2), (48, 20, 2), (-30, -48, 3)]


def defences(quarter):
    """Sand bags, crates and barrels of one quarter of the camp, so that each quarter can be culled."""
    def mine(x, z):
        return (x >= 0) == (quarter % 2 == 1) and (z >= 0) == (quarter >= 2)

    def builder(m):
        for a, b in NESTS:
            if mine((a[0] + b[0]) / 2, (a[1] + b[1]) / 2):
                sandbags(m, a, b, 6)
        for x, z, yaw in CRATES:
            if mine(x, z):
                crates(m, (x, 0, z), yaw, kind="crate_wood" if (x + z) % 3 else "crate",
                       stack=((0, 0, 0), (1.3, 0, 0.1), (0.6, 1, 0.0), (0.0, 0, 0.6), (0.1, 1, 0.55), (0.7, 2, 0.1)))
                m.solid((x, 0.45, z), (1.3, 0.9, 1.0), yaw)
        for x, z, count in BARRELS:
            if mine(x, z):
                for k in range(count):
                    m.prop("barrel_red" if k == 0 else "barrel_green", (x + (k % 2) * 0.68, 0, z + (k // 2) * 0.68), k * 97)
    return builder


def extras(m):
    """Camouflage nets, the sniper nests on the west ridge, the berm and posts outside the fences."""
    for x, z, w, d, h in ((-10, 41, 9.5, 5.5, 3.9), (22, -15, 6.5, 9.5, 3.9), (-31, 14, 5, 5, 2.6), (60, 18, 5, 6, 2.6)):
        with m.at((x, 0, z)):
            camo_net(m, w, d, h)
    for x0, x1 in ((-14.0, -2.0), (4.0, 18.0)):
        out.bank(m, x0, x1, 60.5, 61.5, 1.05, 1.4, 1.4, 1.2, 1.2)
        for k in range(int((x1 - x0) * 3)):
            z = RNG.uniform(-1.4, 1.4)
            size = RNG.uniform(0.12, 0.45)
            m.rock((RNG.uniform(x0 - 0.4, x1 + 0.4), 1.05 - max(0.0, abs(z) - 0.5) * 0.85, 61.0 + z), (size, size * 0.6, size), "rock" if k % 4 == 0 else "turf", 1)
        m.hull([(x0 - 1.4, 0, 59.3), (x0 - 1.4, 0, 62.7), (x1 + 1.4, 0, 59.3), (x1 + 1.4, 0, 62.7), (x0, 1.05, 60.5), (x1, 1.05, 60.5), (x0, 1.05, 61.5), (x1, 1.05, 61.5)])
        sandbags(m, (x0 + 1, 58.4), (x1 - 1, 58.4), 0, False)
    for i, (x, z) in enumerate(((-97, -26), (-96, 14))):
        y = ground(x, z)
        for k in range(7):
            a = math.radians(-70 + k * 23)
            p = (x + math.cos(a) * 2.2, z + math.sin(a) * 2.2)
            yy = ground(*p) - 0.05
            for row in range(3):
                bag(m, (p[0], yy + 0.1 + row * 0.175, p[1]), math.degrees(-a) + 90)
        m.marker("Post_ridge_%d" % (i + 1), (x, y + 0.05, z))


def cam_pole(m):
    m.box((0, 0.12, 0), (0.36, 0.24, 0.36), "concrete", 0.03)
    m.cyl((0, 0.2, 0), 0.06, 3.0, "metal_dark", 8)
    m.solid((0, 1.6, 0), (0.16, 3.2, 0.16))


def berm_stones(m):
    """Loose stones and a marked foot path up from the beach to the eastern rocks."""
    path = [(70, 163), (71, 140), (73, 118), (76, 96), (79, 72), (80, 48), (80, 28), (77, 12)]
    for a, b in zip(path, path[1:]):
        length = math.hypot(b[0] - a[0], b[1] - a[1])
        for k in range(int(length / 1.3)):
            t = k * 1.3 / length
            x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            y = ground(x, z)
            m.box((x + RNG.uniform(-0.15, 0.15), y + 0.03, z), (1.3, 0.12, 0.34), "wood", 0.02,
                  yaw=math.degrees(math.atan2(b[0] - a[0], b[1] - a[1])), pitch=-math.degrees(math.atan2(ground(x, z + 0.5) - ground(x, z - 0.5), 1.0)))
            for s in (-1.5, 1.5):
                if k % 3 == 0:
                    px = x + s
                    m.cyl((px, ground(px, z) - 0.2, z), 0.05, 1.1, "wood", 7)
            if k % 2 == 0:
                s = RNG.choice([-1, 1]) * RNG.uniform(1.8, 3.2)
                m.rock((x + s, ground(x + s, z) + 0.1, z + RNG.uniform(-0.5, 0.5)), (RNG.uniform(0.4, 1.3), RNG.uniform(0.3, 0.8), RNG.uniform(0.4, 1.2)), "rock", 1)


# ---------------------------------------------------------------- where everything stands
PIECES = []                                   # [model, x, y, z, yaw]


def put(model, x, z, yaw=0.0, y=0.0):
    PIECES.append([model, x, round(y, 3), z, yaw])


def placed(model, pos, yaw):
    return [model, *pos, yaw]


def main():
    for kind in PROPS:
        made("prop_" + kind, prop_model(kind), floor=False)
    made("hq", build.hq, 2)
    made("barracks_a", lambda m: build.barracks(m, "barracks_a"), 3)
    made("barracks_b", lambda m: build.barracks(m, "barracks_b"), 4)
    made("armoury", build.armoury, 5)
    made("comms", build.comms, 6)
    made("radar", build.radar, 7)
    made("radar_tower", build.radar_tower)
    made("radar_dish", build.radar_dish, floor=False)
    made("power", build.power, 8)
    made("mess", build.mess, 9)
    made("hangar", build.hangar, 10)
    made("fuel", build.fuel, 11)
    made("guard_house", build.guard_house, 12)
    made("bunker", out.bunker, 13)
    made("drain", out.drain, 14)
    made("cliff_climb", out.cliff_climb, 15)
    made("rail_yard", out.rail_yard, 16)
    made("wagon_box", lambda m: out.wagon(m, True), 17)
    made("wagon_open", lambda m: out.wagon(m, False), 18)
    made("dock", out.dock, 19, False)
    made("truck", vehicles.truck, 20)
    made("helicopter", vehicles.helicopter, 21)
    made("tower", tower, 22)
    made("searchlight", searchlight, floor=False)
    made("camera_head", camera_head, floor=False)
    made("siren", siren, floor=False)
    made("lamp_post", lambda m: lamp_post(m, True))
    made("flag", flag_pole)
    made("fence", fence_panel, floor=False)
    made("fence_cut", lambda m: fence_panel(m, True), floor=False)
    made("barrier", barrier)
    made("hesco", hesco, 23)
    made("cam_pole", cam_pole)
    for kind in ("door_wood", "door_steel"):
        made(kind, leaf(kind), floor=False)
    made("gate2", gate_leaf(2.0), floor=False)
    made("gate3", gate_leaf(3.0), floor=False)
    made("gate_posts", gate_posts, 24)
    made("boom", boom, floor=False)
    made("yard", yard, floor=False)
    for q in range(4):
        made("defences_%d" % q, defences(q), 30 + q)
    made("extras", extras, 40)
    made("trail", berm_stones, 41, False)

    put("hq", 0, -36)
    put("barracks_a", -46, -30, 90)
    put("barracks_b", -46, 4, 90)
    put("mess", -43, 32, 90)
    put("armoury", -22, -12)
    put("comms", -25, -53)
    put("radar", 30, -52)
    put("radar_tower", 44, -52)
    put("power", 52, -25, -90)
    put("hangar", 42, 3, -90)
    put("fuel", 56, 32)
    put("guard_house", -32, 45)
    put("bunker", 4, 6)
    put("drain", -71.75, -6)
    put("cliff_climb", 71, 12)
    put("rail_yard", 2, 26)
    put("wagon_box", -7, 30.45)
    put("wagon_open", 8, 30.45)
    pier = (70.0, 165.0)
    put("dock", pier[0], pier[1], 0, 1.2 - ORIGIN[1])
    put("truck", -10, 41, 92)
    put("truck", 22, -15, -8)
    put("helicopter", 42.5, 3, -90, 0.03)
    put("flag", -8, -22)
    put("flag", -18, 47)
    for name in ["gate_posts", "yard", "extras", "trail"] + ["defences_%d" % q for q in range(4)]:
        put(name, 0, 0)
    towers = [(-52, -47, 0), (56, -42, 0), (-58, 38, 180), (40, 44, 0)]
    for x, z, yaw in towers:
        put("tower", x, z, yaw)
    posts = [(-19, 44, 90), (12, 37, 0), (-31, -22, 90), (17, -23, -90), (30, 17, -90), (-30, 18, 90), (10, -58, 0), (62, -6, -90)]
    for x, z, yaw in posts:
        put("lamp_post", x, z, yaw)
    for x, z, yaw in BARRIERS:
        put("barrier", x, z, yaw)
    for x, z in HESCOS:
        put("hesco", x, z, 0)

    # towers: a search light on the corner that looks into the camp, a guard post on the deck
    def tower_point(x, z, yaw, local):
        p = Matrix.Rotation(math.radians(yaw), 4, "Y") @ Vector(local)
        return [round(x + p.x, 3), round(p.y, 3), round(z + p.z, 3)]

    searchlights = []
    posts_at = []
    for i, (x, z, yaw) in enumerate(towers):
        local = (1.55 if x < 0 else -1.0, 6.36, 1.55 if z < 0 else -1.55)
        if yaw == 180:
            local = (-local[0], local[1], -local[2])
        look = math.degrees(math.atan2(-x, -z))
        searchlights.append(tower_point(x, z, yaw, local) + [round(look, 1)])
        posts_at.append(["Post_tower_%d" % (i + 1), tower_point(x, z, yaw, (0.5, 5.22, 0.2))])
    cameras = []
    for x, y, z, yaw, pole in ((-9.6, 3.1, -29.7, 0, False), (-19.6, 3.25, 50.2, 180, True), (33.0, 4.3, -6.2, -90, False),
                               (-16.7, 2.9, -7.7, 45, False), (-62.0, 3.25, -14.0, -90, True), (50.0, 3.25, 26.0, -45, True),
                               (44.0, 3.25, -44.0, 0, True), (24.0, 3.25, 49.0, 180, True)):
        cameras.append([x, y, z, yaw])
        if pole:
            put("cam_pole", x, z)
    sirens = [[-10.6, 7.9, -30.4], [-34.0, 3.3, 45.0], [33.2, 4.9, 11.0], [-46.0, 4.3, -20.5]]

    panels, cuts = fences()
    rocks = []
    east = [(62, -50), (70, -20), (72, 30), (62, 40)]
    k = 0
    for a, b in zip(east, east[1:]):
        length, yaw, d = camp_lib.along(a, b)
        for i in range(int(length / 6.2) + 1):
            t = min(length, i * 6.2 + 1.0)
            x, z = a[0] + d[0] * t + RNG.uniform(-0.4, 0.8), a[1] + d[1] * t
            if 3.5 < z < 20.5:
                continue
            rocks.append(["cliff_b" if k % 3 == 1 else "cliff_a", round(x + 1.0, 2), -0.3, round(z, 2),
                          round(yaw + RNG.choice([0, 180]) + RNG.uniform(-7, 7), 1), round(RNG.uniform(0.72, 0.9), 2)])
            k += 1
    rocks += [["cliff_b", 71.6, -0.3, 5.0, 94, 0.62], ["cliff_b", 71.8, -0.3, 19.2, -86, 0.66],
              ["cliff_a", 64.5, -0.4, -52.0, 40, 0.8], ["cliff_a", 58.0, -0.4, 46.5, -48, 0.75]]
    for _ in range(70):
        side = RNG.random()
        x, z = RNG.uniform(75, 88), RNG.uniform(-44, 34)
        if abs(z - 12) < 6 and x < 82:
            continue
        rocks.append(["boulder_%s" % "abcd"[RNG.randrange(4)], round(x, 2), round(ground(x, z) - 0.2, 2), round(z, 2),
                      round(RNG.uniform(0, 360)), round(RNG.uniform(0.5, 1.6), 2)])
    for x, z in ((-108, -36), (-104, 20), (-112, 3), (-103, -8), (76, 120), (68, 100), (84, 84), (74, 56)):
        rocks.append(["boulder_c", x, round(ground(x, z) - 0.3, 2), z, RNG.randrange(360), round(RNG.uniform(0.8, 1.4), 2)])

    markers = []

    def mark(name, x, z, y=None):
        markers.append([name, [x, round(ground(x, z) + 0.1 if y is None else y, 3), z]])

    for i, (x, z) in enumerate(((-146, -16), (-149, -8), (-147, 1), (-145, 8), (68, 150), (72, 147), (66, 156), (75, 156))):
        mark("Raider_%d" % (i + 1), x, z)
    mark("Exit_truck", -33, 64)
    mark("Boat_1", 76.0, 186.0, -38.0)
    mark("Truck_1", -30, 61)
    mark("Truck_2", -10, 41, 0.05)
    mark("Post_gate_main", -22.0, 47.5, 0.05)
    mark("Post_gate_cove", 26.0, 49.5, 0.05)
    mark("Post_drain", -63.5, -6.0, 0.05)
    mark("Post_climb", 61.0, 12.0, 0.05)
    for name, p in posts_at:
        markers.append([name, p])
    cover = [(a[0] * 0.5 + b[0] * 0.5, a[1] * 0.5 + b[1] * 0.5 + 1.0) for a, b in NESTS]
    cover += [(x, z + 1.2) for x, z, _ in BARRIERS[:12]] + [(x, z + 1.3) for x, z in HESCOS[::3]]
    for i, (x, z) in enumerate(cover):
        mark("Cover_%d" % (i + 1), round(x, 2), round(z, 2), 0.05)

    ground_routes = {
        "north": [(-50, -44), (-35, -58), (0, -58), (16, -51), (38, -44), (56, -50)],
        "gate": [(-23, 45), (-16, 34), (4, 38), (18, 41), (24, 49), (0, 48)],
        "west": [(-62, -42), (-62, -18), (-62, 14), (-56, 22), (-36, 18), (-36, -16)],
        "east": [(62, -16), (62, 0), (60, 26), (46, 24), (28, 14), (27, -8), (42, -18)],
        "yard": [(-10, -24), (10, -26), (18, -5), (22, 16), (-14, 17), (-16, -2)],
    }
    routes = [[[x, 0.05, z] for x, z in line] for line in ground_routes.values()]
    named = [["Patrol_hq_1", "Patrol_hq_2", "Patrol_hq_3", "Patrol_hq_4", "Patrol_hq_5"],
             ["Patrol_bunker_5", "Patrol_bunker_1", "Patrol_bunker_3", "Patrol_bunker_2", "Patrol_bunker_6", "Patrol_bunker_4"],
             ["Patrol_barracks_a_1", "Patrol_barracks_a_2", "Patrol_barracks_b_2", "Patrol_barracks_b_1", "Patrol_mess_1", "Patrol_mess_2"],
             ["Patrol_hangar_1", "Patrol_hangar_2", "Patrol_hangar_3", "Patrol_power_1", "Patrol_radar_1", "Patrol_comms_1"]]

    sizes = {k: json.loads((ZONE / "models" / ("prop_%s.json" % k)).read_text())["size"] for k in PROPS}
    # bushes on the slopes of the bunker mound: (kind, place from the bunker, how far up the slope, size)
    bushes = [[kind, 4 + x, round(3.6 * up - 0.1, 2), 6 + z, RNG.randrange(360), size] for kind, x, z, up, size in (
        ("bush_a", -13.2, 6.4, 0.3, 0.8), ("bush_b", -12.0, -7.4, 0.25, 1.0), ("bush_c", -5.0, 7.6, 0.3, 0.7),
        ("bush_b", 6.5, 8.2, 0.15, 0.9), ("bush_a", 12.6, 6.6, 0.35, 0.9), ("bush_c", 13.4, -5.8, 0.3, 0.8),
        ("bush_a", 2.0, -7.9, 0.22, 0.7), ("bush_b", -8.0, -6.6, 0.55, 0.6))]
    data = {"pieces": PIECES, "bushes": bushes, "fence": panels, "cuts": cuts, "rocks": rocks, "markers": markers, "routes": routes, "named_routes": named,
            "searchlights": searchlights, "cameras": cameras, "sirens": sirens, "dish": [44, 8.95, -52], "boom": [-27.45, 1.05, 48.8],
            "gates": [["gate3", -27.0, 52.0, 0, 100], ["gate3", -21.0, 52.0, 180, -100], ["gate3", -27.0, 55.5, 0, 100], ["gate3", -21.0, 55.5, 180, -100],
                      ["gate2", 24.05, 52.0, 0, 100], ["gate2", 27.95, 52.0, 180, -100], ["gate2", 24.05, 55.5, 0, 100], ["gate2", 27.95, 55.5, 180, -100]],
            "prop_sizes": sizes, "mask_rect": MASK_RECT}
    (ZONE / "camp.json").write_text(json.dumps(data, separators=(",", ":")))
    print("pieces", len(PIECES), "fence panels", len(panels), "rocks", len(rocks))
    print("pier ground", round(ground(*pier) + ORIGIN[1], 2), "exit truck", round(ground(-33, 64), 2), "raider", round(ground(-124, -16), 1))


main()
