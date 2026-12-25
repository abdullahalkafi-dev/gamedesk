"""The things of a horror night: an old wooden chest and a cabinet, the tools (crowbar, bolt cutter, ring of old keys,
cartridge fuse), and what shuts things (nailed planks, chain, padlock), with the fuse box of the back gate.
The game gives the materials their pictures by name.

blender -b --factory-startup -P art/horror_things.py
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "activities", "horror_models", "things.glb")
rng = random.Random(7)


def P(x, y, z):
    """All places here are the game's: y up, z to the front."""
    return Vector((x, -z, y))


class Thing:
    def __init__(self, name):
        self.name = name
        self.mesh = bmesh.new()
        self.materials = []

    def box(self, at, size, mat, turn=(0, 0, 0), bevel=0.004):
        """`turn` is about the game's x, y and z."""
        piece = bmesh.new()
        bmesh.ops.create_cube(piece, size=1.0)
        bmesh.ops.scale(piece, vec=(size[0], size[2], size[1]), verts=piece.verts)
        if bevel:
            bmesh.ops.bevel(piece, geom=piece.edges, offset=min(bevel, min(size) * 0.3), segments=2, affect="EDGES", profile=0.5)
        rot = Matrix.Rotation(turn[1], 4, "Z") @ Matrix.Rotation(-turn[2], 4, "Y") @ Matrix.Rotation(turn[0], 4, "X")
        bmesh.ops.transform(piece, matrix=Matrix.Translation(P(*at)) @ rot, verts=piece.verts)
        self._join(piece, mat, False)

    def tube(self, points, radius, mat, closed=False, sides=10):
        piece = bmesh.new()
        path = [P(*p) for p in points]
        rings = []
        normal = None
        for i, p in enumerate(path):
            ahead = path[(i + 1) % len(path)] if closed or i < len(path) - 1 else p
            behind = path[i - 1] if closed or i > 0 else p
            way = (ahead - behind).normalized()
            if normal is None:
                normal = way.orthogonal().normalized()
            normal = (normal - way * normal.dot(way)).normalized()
            other = way.cross(normal)
            r = radius[i] if isinstance(radius, list) else radius
            rings.append([piece.verts.new(p + (normal * math.cos(a) + other * math.sin(a)) * r)
                          for a in (math.tau * k / sides for k in range(sides))])
        for i in range(len(rings) - (0 if closed else 1)):
            a, b = rings[i], rings[(i + 1) % len(rings)]
            # the last ring of a loop may be turned against the first
            shift = min(range(sides), key=lambda s: (a[0].co - b[s].co).length)
            for k in range(sides):
                piece.faces.new([a[k], a[(k + 1) % sides], b[(k + 1 + shift) % sides], b[(k + shift) % sides]])
        if not closed:
            piece.faces.new(list(reversed(rings[0])))
            piece.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(piece, faces=piece.faces)
        self._join(piece, mat, True)

    def loop(self, centre, a, b, radius, mat, wide, high, sides=8):
        """A ring or chain link: `a` and `b` span its plane, `wide` and `high` are its half sizes."""
        c, a, b = Vector(centre), Vector(a), Vector(b)
        points = []
        for i in range(20):
            t = math.tau * i / 20
            stretch = math.copysign(max(wide - high, 0.0), math.cos(t))
            points.append(c + a * (stretch + math.cos(t) * min(wide, high)) + b * math.sin(t) * high)
        self.tube(points, radius, mat, True, sides)

    def rivet(self, at, radius=0.008, mat="IRON"):
        x, y, z = at
        self.tube([(x, y, z - 0.004), (x, y, z + 0.003), (x, y, z + 0.006)], [radius, radius, radius * 0.4], mat)

    def _join(self, piece, mat, smooth):
        if mat not in self.materials:
            self.materials.append(mat)
        index = self.materials.index(mat)
        mesh = bpy.data.meshes.new("piece")
        piece.to_mesh(mesh)
        piece.free()
        old = len(self.mesh.faces)
        self.mesh.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
        self.mesh.faces.ensure_lookup_table()
        for face in self.mesh.faces[old:]:
            face.material_index = index
            face.smooth = smooth

    def make(self):
        mesh = bpy.data.meshes.new(self.name)
        self.mesh.to_mesh(mesh)
        for mat in self.materials:
            mesh.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)


def chest():
    t = Thing("Chest")
    for x in (-0.3, 0.3):
        for z in (-0.17, 0.17):
            t.box((x, 0.025, z), (0.09, 0.05, 0.09), "WOOD", bevel=0.012)
    t.box((0, 0.065, 0), (0.7, 0.03, 0.44), "WOOD")
    for n in range(3):                                   # planks with gaps between them
        y = 0.13 + n * 0.1
        for z in (-0.205, 0.205):
            t.box((0, y, z), (0.68, 0.095, 0.028), "WOOD", bevel=0.006)
        for x in (-0.33, 0.33):
            t.box((x, y, 0), (0.028, 0.095, 0.39), "WOOD", bevel=0.006)
    for x in (-0.23, 0.23):                              # iron straps
        t.box((x, 0.22, 0.222), (0.05, 0.31, 0.008), "IRON")
        t.box((x, 0.22, -0.222), (0.05, 0.31, 0.008), "IRON")
        for y in (0.11, 0.21, 0.32):
            t.rivet((x, y, 0.226))
    for x in (-0.335, 0.335):
        for z in (-0.212, 0.212):
            t.box((x, 0.22, z), (0.035, 0.32, 0.02), "IRON")
    for x in (-0.352, 0.352):                            # a drop handle at each end
        t.loop((x, 0.24, 0), (0, 0, 1), (0, 1, 0), 0.009, "IRON", 0.07, 0.035)
    t.box((0, 0.31, 0.222), (0.09, 0.09, 0.01), "BRASS")
    t.make()
    lid = Thing("ChestLid")                              # about the hinge at the back edge
    for n in range(7):                                   # a rounded lid of staves
        a = math.pi * (n + 0.5) / 7
        lid.box((0, 0.005 + math.sin(a) * 0.1, 0.22 - math.cos(a) * 0.215), (0.72, 0.024, 0.1), "WOOD", (-(a - math.pi / 2), 0, 0), 0.006)
    for x in (-0.345, 0.345):
        for n in range(5):
            half = 0.215 * math.cos(math.asin(min(n * 0.022 / 0.1, 0.98)))
            lid.box((x, 0.012 + n * 0.022, 0.22), (0.022, 0.023, half * 2), "WOOD")
    for x in (-0.23, 0.23):
        lid.tube([(x, 0.02 + math.sin(math.pi * i / 16) * 0.103, 0.22 - math.cos(math.pi * i / 16) * 0.222) for i in range(17)], 0.011, "IRON", sides=6)
    lid.box((0, 0.0, 0.445), (0.05, 0.09, 0.012), "BRASS")
    lid.make()


def cabinet():
    t = Thing("Cabinet")
    for x in (-0.3, 0.3):
        for z in (-0.2, 0.12):
            t.tube([(x, 0.0, z), (x, 0.05, z), (x, 0.12, z)], [0.018, 0.032, 0.028], "WOOD")
    t.box((0, 0.25, -0.04), (0.66, 0.28, 0.38), "WOOD", bevel=0.01)
    for x in (-0.315, 0.315):
        t.box((x, 0.48, -0.04), (0.03, 0.2, 0.38), "WOOD")
    t.box((0, 0.48, -0.22), (0.66, 0.2, 0.02), "WOOD")
    t.box((0, 0.6, -0.02), (0.74, 0.04, 0.46), "WOOD", bevel=0.012)
    for x in (-0.16, 0.16):                              # two panelled doors below
        t.box((x, 0.25, 0.155), (0.29, 0.23, 0.012), "WOOD", bevel=0.005)
        t.box((x, 0.25, 0.164), (0.2, 0.14, 0.01), "WOOD", bevel=0.008)
        t.rivet((x * 0.25, 0.25, 0.166), 0.016, "BRASS")
    t.make()
    d = Thing("Drawer")                                  # its front is at z 0.17
    d.box((0, -0.08, 0.0), (0.56, 0.015, 0.34), "WOOD")
    for x in (-0.275, 0.275):
        d.box((x, -0.02, 0.0), (0.015, 0.11, 0.34), "WOOD")
    d.box((0, -0.02, -0.165), (0.56, 0.11, 0.015), "WOOD")
    d.box((0, 0, 0.17), (0.6, 0.17, 0.03), "WOOD", bevel=0.008)
    d.loop((0, -0.01, 0.2), (1, 0, 0), (0, 1, 0), 0.007, "BRASS", 0.055, 0.025)
    for x in (-0.055, 0.055):
        d.rivet((x, 0.012, 0.19), 0.012, "BRASS")
    d.make()


def crowbar():
    t = Thing("crowbar")
    hook = [(0.24 + math.sin(a) * 0.06, 0.02, 0.06 - math.cos(a) * 0.06) for a in (i * 2.7 / 10 for i in range(11))]
    t.tube([(-0.3, 0.008, -0.004), (-0.25, 0.02, 0.0), (0.0, 0.02, 0.0)] + hook, [0.005, 0.015, 0.016] + [0.016] * 8 + [0.012, 0.008, 0.003], "RED", sides=6)
    t.make()


def bolt_cutter():
    t = Thing("pliers")
    for side in (-1.0, 1.0):
        t.tube([(-0.3, 0.022, side * 0.075), (-0.02, 0.022, side * 0.035), (0.08, 0.022, side * 0.02)], 0.011, "IRON")
        t.tube([(-0.31, 0.022, side * 0.0765), (-0.19, 0.022, side * 0.059)], 0.019, "RED")
        t.box((0.12, 0.022, -side * 0.012), (0.09, 0.022, 0.022), "IRON", (0, side * 0.32, 0))
        t.box((0.19, 0.022, side * 0.014), (0.085, 0.026, 0.026), "IRON", (0, -side * 0.24, 0), 0.01)
        t.tube([(0.14, 0.006, side * 0.012), (0.14, 0.04, side * 0.012)], 0.012, "BRASS")
    t.tube([(0.09, 0.005, 0), (0.09, 0.043, 0)], 0.016, "BRASS")
    t.make()


def old_key(t, at, angle, length):
    x, y, z = at
    way = Vector((math.cos(angle), 0, math.sin(angle)))
    side = Vector((-way.z, 0, way.x))
    start = Vector(at)
    t.loop(start + way * 0.025, way, side, 0.006, "BRASS", 0.026, 0.022)
    t.tube([start + way * 0.048, start + way * length], 0.0065, "BRASS")
    for back, deep in ((0.004, 0.032), (0.028, 0.024)):
        a = start + way * (length - back)
        t.tube([a, a + side * deep], 0.0055, "BRASS", sides=6)


def keys():
    t = Thing("key")
    t.loop((-0.07, 0.012, 0), (1, 0, 0), (0, 0, 1), 0.006, "IRON", 0.055, 0.055)
    for i, (angle, length) in enumerate(((-0.55, 0.19), (0.08, 0.22), (0.7, 0.16))):
        old_key(t, (-0.035, 0.014 + i * 0.006, math.sin(angle) * 0.04), angle, length)
    t.make()


def fuse():
    t = Thing("fuse")
    t.tube([(x, 0.035, 0) for x in (-0.055, -0.05, 0.05, 0.055)], [0.02, 0.028, 0.028, 0.02], "CERAMIC", sides=16)
    for end in (-1.0, 1.0):
        t.tube([(end * x, 0.035, 0) for x in (0.048, 0.052, 0.092, 0.096)], [0.026, 0.033, 0.033, 0.024], "BRASS", sides=16)
        t.box((end * 0.113, 0.035, 0), (0.036, 0.008, 0.04), "BRASS")
    for x in (-0.012, 0.012):
        t.loop((x, 0.035, 0), (0, 1, 0), (0, 0, 1), 0.002, "RED", 0.029, 0.029, sides=5)
    t.make()


def padlock():
    t = Thing("Padlock")                                 # hangs from the middle of its shackle
    t.box((0, -0.075, 0), (0.11, 0.095, 0.05), "BRASS", bevel=0.022)
    t.tube([(-0.035, -0.04, 0)] + [(-0.035 * math.cos(math.pi * i / 10), 0.005 + 0.035 * math.sin(math.pi * i / 10), 0) for i in range(11)]
           + [(0.035, -0.04, 0)], 0.011, "IRON")
    t.rivet((0, -0.065, 0.026), 0.013)
    t.box((0, -0.088, 0.027), (0.007, 0.028, 0.004), "IRON", bevel=0)
    t.make()


def chain():
    """One metre of sagging chain from corner to corner, links turned in turn."""
    for name, rise in (("Chain", 0.17), ("ChainBack", -0.17)):
        t = Thing(name)
        count = 26
        for i in range(count):
            s = i / (count - 1) - 0.5
            here = Vector((s, rise * 2 * s - 0.06 * math.cos(s * math.pi), 0.0 if rise > 0 else -0.012))
            along = Vector((1, rise * 2 + 0.06 * math.pi * math.sin(s * math.pi), 0)).normalized()
            across = Vector((-along.y, along.x, 0)) if i % 2 else Vector((0, 0, 1))
            t.loop(here, along, across, 0.0075, "IRON", 0.033, 0.02, sides=6)
        t.make()


def planks():
    """Three old boards a metre wide, nailed across."""
    t = Thing("Planks")
    for n, tilt in enumerate((0.09, -0.06, 0.13)):
        y = -0.2 + n * 0.22
        wide = 1.0 + rng.uniform(-0.04, 0.08)
        t.box((rng.uniform(-0.02, 0.02), y, 0.004 * n), (wide, rng.uniform(0.11, 0.14), 0.032), "WOOD", (0, 0, tilt), 0.006)
        for x in (-0.44, 0.44):
            for dy in (-0.028, 0.03):
                t.rivet((x + rng.uniform(-0.01, 0.01), y + dy + x * tilt, 0.022 + 0.004 * n), 0.011)
    t.make()


def hasp():
    """The iron strap across a shut door that a padlock holds."""
    t = Thing("Hasp")
    t.box((0, 0.0, -0.012), (0.8, 0.055, 0.014), "IRON")
    for x in (-0.37, -0.22, 0.22, 0.37):
        t.rivet((x, 0, -0.004), 0.013)
    t.loop((0, -0.004, 0.008), (0, 0, 1), (0, 1, 0), 0.008, "IRON", 0.018, 0.018)
    t.make()


def fuse_box():
    t = Thing("FuseBox")
    t.box((0, 0, -0.03), (0.28, 0.36, 0.03), "IRON")
    for x in (-0.13, 0.13):
        t.box((x, 0, 0.01), (0.02, 0.36, 0.06), "IRON")
    for y in (-0.17, 0.17):
        t.box((0, y, 0.01), (0.28, 0.02, 0.06), "IRON")
    t.box((0.215, 0, 0.085), (0.015, 0.36, 0.16), "IRON", (0, 0.55, 0))   # its little door stands open
    for x in (-0.092, 0.092):                            # the empty clips
        t.box((x, 0.04, -0.002), (0.035, 0.07, 0.03), "CERAMIC")
        t.box((x + math.copysign(-0.004, x), 0.04, 0.02), (0.016, 0.045, 0.028), "BRASS")
    t.tube([(-0.092, 0.005, -0.01), (-0.08, -0.1, 0.0), (-0.02, -0.18, -0.01), (-0.03, -0.34, -0.02)], 0.008, "RED")
    t.tube([(0.092, 0.005, -0.01), (0.07, -0.1, 0.0), (0.04, -0.18, -0.01), (0.05, -0.34, -0.02)], 0.008, "IRON")
    t.make()


bpy.ops.wm.read_factory_settings(use_empty=True)
for build in (chest, cabinet, crowbar, bolt_cutter, keys, fuse, padlock, chain, planks, hasp, fuse_box):
    build()
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_animations=False, export_apply=True, export_image_format="NONE")
print("things", sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects), "triangles")
