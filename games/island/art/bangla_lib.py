"""Geometry helpers for the village and bazaar kits (runs inside Blender).

Blender axes: x right, y back, z up; a model's front faces -y. Every asset is one mesh with one surface per material,
baked occlusion in vertex colour R, grime in G and damp or moss in B, and a JSON of colliders, doors and lamps.
"""
import json, math, pathlib, random, sys
import bpy, bmesh
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from bangla_common import PALETTE, PALETTE_COLUMNS, MATERIALS

ISLAND = pathlib.Path(__file__).resolve().parent.parent
TAU = math.tau
AO_RAYS, AO_REACH, AO_STRENGTH = 14, 1.1, 0.8
CELL = 0.55  # longest edge of a large face, so occlusion has vertices to live on


def V(*p):
    return Vector(p)


def _hemisphere(n):
    out = []
    for i in range(n):
        r = math.sqrt((i + 0.5) / n)
        a = i * 2.39996
        out.append(Vector((r * math.cos(a), r * math.sin(a), math.sqrt(max(0.0, 1 - r * r)))))
    return out


RAYS = _hemisphere(AO_RAYS)


class Asset:
    def __init__(self, name, folder="bangla", seed=1):
        self.name, self.folder = name, folder
        self.rng = random.Random(seed)
        self.verts, self.faces, self.mats, self.uvs, self.smooth, self.damp = [], [], [], [], [], []
        self.meta = {"colliders": [], "doors": [], "lights": [], "spots": []}
        self.stack = [Matrix.Identity(4)]
        self.moss = 0.0

    # placement -----------------------------------------------------------
    def push(self, pos=(0, 0, 0), yaw=0.0, pitch=0.0, roll=0.0, scale=1.0):
        m = Matrix.Translation(Vector(pos)) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(pitch, 4, "X") @ Matrix.Rotation(roll, 4, "Y")
        if scale != 1.0:
            m = m @ Matrix.Scale(scale, 4)
        self.stack.append(self.stack[-1] @ m)
        return self

    def pop(self):
        self.stack.pop()

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.pop()

    def world(self, p):
        return self.stack[-1] @ Vector(p)

    # faces ----------------------------------------------------------------
    def face(self, points, mat, uvs=None, smooth=False, tile=None):
        """One polygon, counter-clockwise seen from outside."""
        pts = [self.world(p) for p in points]
        if mat.startswith("p:"):
            k = list(PALETTE).index(mat[2:])
            u = (k % PALETTE_COLUMNS + 0.5) / PALETTE_COLUMNS
            v = 1 - (k // PALETTE_COLUMNS + 0.5) / PALETTE_COLUMNS
            uvs, mat = [(u, v)] * len(pts), "palette"
        elif uvs is None:
            size = tile or MATERIALS[mat].get("tile", 1.0)
            n = Vector((0, 0, 0))
            for i in range(len(pts)):
                a, b = pts[i], pts[(i + 1) % len(pts)]
                n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
            if n.length < 1e-10:
                return
            n.normalize()
            side = Vector((0, 0, 1)).cross(n)
            side = Vector((1, 0, 0)) if side.length < 0.2 else side.normalized()
            up = n.cross(side)
            uvs = [(p.dot(side) / size, p.dot(up) / size) for p in pts]
        first = len(self.verts)
        self.verts.extend(pts)
        self.faces.append(list(range(first, first + len(pts))))
        self.mats.append(mat)
        self.uvs.append(uvs)
        self.smooth.append(smooth)
        self.damp.append(self.moss)

    def quad(self, a, b, c, d, mat, cell=CELL, uvs=None, smooth=False, tile=None):
        """A four-cornered face, cut into a grid."""
        a, b, c, d = Vector(a), Vector(b), Vector(c), Vector(d)
        nu = max(1, math.ceil(max((b - a).length, (c - d).length) / cell - 1e-6)) if cell else 1
        nv = max(1, math.ceil(max((d - a).length, (c - b).length) / cell - 1e-6)) if cell else 1
        at = lambda i, j: a.lerp(b, i / nu).lerp(d.lerp(c, i / nu), j / nv)
        for i in range(nu):
            for j in range(nv):
                st = None
                if uvs:
                    ua, ub, uc, ud = (Vector(t) for t in uvs)
                    uv = lambda i, j: tuple(ua.lerp(ub, i / nu).lerp(ud.lerp(uc, i / nu), j / nv))
                    st = [uv(i, j), uv(i + 1, j), uv(i + 1, j + 1), uv(i, j + 1)]
                self.face([at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)], mat, st, smooth, tile)

    def card(self, a, b, c, d, mat, uvs=None, cell=0, tile=None):
        """A thin sheet seen from both sides."""
        self.quad(a, b, c, d, mat, cell, uvs, tile=tile)
        back = [uvs[1], uvs[0], uvs[3], uvs[2]] if uvs else None
        self.quad(b, a, d, c, mat, cell, back, tile=tile)

    def box(self, center, size, mat, bevel=0.008, yaw=0.0, pitch=0.0, roll=0.0, cell=CELL, col=False, skip=""):
        """A box with bevelled edges. skip: faces to leave out, from "XxYyZz" (capital = +)."""
        with self.push(center, yaw, pitch, roll):
            h = [s / 2 for s in size]
            b = min(bevel, min(h) * 0.45)
            def p(sx, sy, sz, axis):
                s = (sx, sy, sz)
                return Vector([s[i] * (h[i] if i == axis else h[i] - b) for i in range(3)])
            for axis, name in enumerate("xyz"):
                u, v = (axis + 1) % 3, (axis + 2) % 3
                for sign in (1, -1):
                    if (name.upper() if sign > 0 else name) in skip:
                        continue
                    ring = []
                    for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                        s = [0, 0, 0]
                        s[axis], s[u], s[v] = sign, su, sv
                        ring.append(p(*s, axis))
                    if sign < 0:
                        ring.reverse()
                    self.quad(*ring, mat, cell)
            if b > 0.001:
                for axis in range(3):  # twelve edges
                    u, v = (axis + 1) % 3, (axis + 2) % 3
                    for su in (-1, 1):
                        for sv in (-1, 1):
                            s = [0, 0, 0]
                            s[u], s[v] = su, sv
                            s[axis] = -1
                            a0, a1 = p(*s, u), p(*s, v)
                            s[axis] = 1
                            b0, b1 = p(*s, u), p(*s, v)
                            ring = [a0, a1, b1, b0]
                            if (ring[1] - ring[0]).cross(ring[2] - ring[0]).dot(Vector([s[i] if i != axis else 0 for i in range(3)])) < 0:
                                ring.reverse()
                            self.face(ring, mat)
                for sx in (-1, 1):
                    for sy in (-1, 1):
                        for sz in (-1, 1):
                            tri = [p(sx, sy, sz, 0), p(sx, sy, sz, 1), p(sx, sy, sz, 2)]
                            if sx * sy * sz < 0:
                                tri.reverse()
                            self.face(tri, mat)
        if col:
            self.collider(center, size, yaw, pitch)

    def tube(self, points, radius, mat, sides=8, caps=True, taper=1.0, smooth=True):
        """A round bar along a line: posts, bamboo, ropes, pipes, rails."""
        pts = [Vector(p) for p in points]
        rings, length = [], 0.0
        ref = None
        for k, p in enumerate(pts):
            d = (pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]).normalized()
            if ref is None:
                ref = d.orthogonal().normalized()
            ref = (ref - d * ref.dot(d)).normalized()
            other = d.cross(ref)
            r = radius * (1 + (taper - 1) * k / max(1, len(pts) - 1))
            if k:
                length += (p - pts[k - 1]).length
            rings.append(([p + (ref * math.cos(i / sides * TAU) + other * math.sin(i / sides * TAU)) * r for i in range(sides)], length))
        tile = MATERIALS[mat].get("tile", 1.0) if not mat.startswith("p:") else 1.0
        for (a, la), (b, lb) in zip(rings, rings[1:]):
            for i in range(sides):
                j = (i + 1) % sides
                u0, u1 = i / sides, (i + 1) / sides
                self.face([a[i], a[j], b[j], b[i]], mat, [(u0, la / tile), (u1, la / tile), (u1, lb / tile), (u0, lb / tile)], smooth)
        if caps:
            self.face(list(reversed(rings[0][0])), mat)
            self.face(rings[-1][0], mat)

    def pole(self, a, b, radius, mat, sides=8, **kw):
        a, b = Vector(a), Vector(b)
        n = max(1, math.ceil((b - a).length / CELL))
        self.tube([a.lerp(b, i / n) for i in range(n + 1)], radius, mat, sides, **kw)

    def lathe(self, profile, mat, sides=16, center=(0, 0, 0), smooth=True, scale=(1, 1)):
        """profile: (radius, height) pairs from bottom to top."""
        c = Vector(center)
        at = lambda r, z, i: c + Vector((r * scale[0] * math.cos(i / sides * TAU), r * scale[1] * math.sin(i / sides * TAU), z))
        for (r0, z0), (r1, z1) in zip(profile, profile[1:]):
            for i in range(sides):
                ring = [at(r0, z0, i), at(r0, z0, i + 1), at(r1, z1, i + 1), at(r1, z1, i)]
                if r0 < 1e-5:
                    ring = [ring[0], ring[2], ring[3]]
                elif r1 < 1e-5:
                    ring = [ring[0], ring[1], ring[2]]
                self.face(ring, mat, smooth=smooth)

    def ball(self, center, radius, mat, sides=8, squash=1.0):
        rows = max(4, sides // 2)
        prof = [(radius * math.sin(math.pi * i / rows), -radius * squash * math.cos(math.pi * i / rows)) for i in range(rows + 1)]
        prof[0], prof[-1] = (0, prof[0][1]), (0, prof[-1][1])
        self.lathe(prof, mat, sides, center)

    def prism(self, outline, z0, z1, mat, side_mat=None, wobble=0.0, bevel=0.03, col=False):
        """An extruded flat shape (counter-clockwise from above) with a rounded top edge: plinths, platforms."""
        side_mat = side_mat or mat
        pts = []
        for k, p in enumerate(outline):
            a, b = Vector((*p, 0)), Vector((*outline[(k + 1) % len(outline)], 0))
            n = max(1, math.ceil((b - a).length / CELL))
            pts += [a.lerp(b, i / n) for i in range(n)]
        mid = sum(pts, Vector()) / len(pts)
        def ring(z, inset, shake):
            out = []
            for p in pts:
                d = (p - mid).normalized()
                w = noise.noise(Vector((p.x * 1.7, p.y * 1.7, z * 3))) * wobble * shake
                out.append(Vector((p.x, p.y, z)) + d * (w - inset))
            return out
        levels = [ring(z0, -wobble, 1.0), ring((z0 + z1) * 0.5, 0, 1.0), ring(z1 - bevel, 0, 0.6), ring(z1, bevel, 0.4)]
        for low, high in zip(levels, levels[1:]):
            for i in range(len(pts)):
                j = (i + 1) % len(pts)
                self.face([low[i], low[j], high[j], high[i]], side_mat, smooth=True)
        top = levels[-1]
        inner = [Vector((mid.x, mid.y, z1)).lerp(p, 0.62) for p in top]
        core = Vector((mid.x, mid.y, z1))
        for i in range(len(pts)):
            j = (i + 1) % len(pts)
            self.face([top[i], top[j], inner[j], inner[i]], mat)
            self.face([inner[i], inner[j], core], mat)
        if col:
            xs, ys = [p[0] for p in outline], [p[1] for p in outline]
            self.collider(((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, (z0 + z1) / 2), (max(xs) - min(xs), max(ys) - min(ys), z1 - z0))

    def cloth(self, a, b, drop, mat, waves=3, depth=0.04, cols=10, rows=3, scallop=0.0):
        """Fabric hanging from the line a-b."""
        a, b = Vector(a), Vector(b)
        out = (b - a).cross(Vector((0, 0, 1))).normalized()
        def at(i, j):
            t, s = i / cols, j / rows
            p = a.lerp(b, t) + out * math.sin(t * waves * TAU) * depth * (0.3 + s)
            return p - Vector((0, 0, s * drop * (1 - scallop * (i % 2) * (j == rows))))
        for i in range(cols):
            for j in range(rows):
                ring = [at(i, j + 1), at(i + 1, j + 1), at(i + 1, j), at(i, j)]
                self.face(ring, mat, smooth=True)
                self.face(ring[::-1], mat, smooth=True)

    # game data -------------------------------------------------------------
    def collider(self, center, size, yaw=0.0, pitch=0.0):
        with self.push(center, yaw, pitch):
            m = self.stack[-1]
        self.meta["colliders"].append({"pos": list(m.translation), "basis": [list(r) for r in m.to_3x3().normalized()], "size": list(size)})

    def ramp(self, low, high, width):
        """A collision slope from the middle of its low edge to the middle of its high edge."""
        low, high = Vector(low), Vector(high)
        d = high - low
        flat = math.hypot(d.x, d.y)
        yaw, pitch = math.atan2(-d.x, d.y), math.atan2(d.z, flat)
        rot = Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(pitch, 3, "X")
        center = (low + high) / 2 - rot @ Vector((0, 0, 0.1))
        self.collider(center, (width, d.length, 0.2), yaw, pitch)

    def light(self, pos, color=(1.0, 0.72, 0.42), energy=1.6, reach=7.0, outdoor=False):
        """outdoor lamps are off by day."""
        self.meta["lights"].append({"pos": list(self.world(pos)), "color": list(color), "energy": energy, "range": reach, "outdoor": outdoor})

    def door(self, pos, yaw, leaf, open_angle=100.0, prompt="Open door"):
        """pos: the hinge at floor height. The leaf model runs from the hinge along +x."""
        with self.push(pos, yaw):
            m = self.stack[-1]
        self.meta["doors"].append({"pos": list(m.translation), "yaw": math.atan2(m[1][0], m[0][0]), "leaf": leaf, "angle": open_angle, "prompt": prompt})

    def spot(self, name, pos, yaw=0.0):
        with self.push(pos, yaw):
            m = self.stack[-1]
        self.meta["spots"].append({"name": name, "pos": list(m.translation), "yaw": math.atan2(m[1][0], m[0][0])})

    # output -------------------------------------------------------------------
    def _bake(self):
        normals = []
        for f in self.faces:
            pts = [self.verts[i] for i in f]
            n = Vector((0, 0, 0))
            for i in range(len(pts)):
                a, b = pts[i], pts[(i + 1) % len(pts)]
                n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
            normals.append(n.normalized() if n.length > 1e-10 else Vector((0, 0, 1)))
        low = min(v.z for v in self.verts)
        ground = min(0.0, low) - 0.005
        big = 60.0
        verts = self.verts + [Vector((-big, -big, ground)), Vector((big, -big, ground)), Vector((big, big, ground)), Vector((-big, big, ground))]
        n0 = len(self.verts)
        tree = BVHTree.FromPolygons(verts, self.faces + [[n0, n0 + 1, n0 + 2, n0 + 3]])
        cache, colors = {}, []
        for f, n, damp in zip(self.faces, normals, self.damp):
            center = sum((self.verts[i] for i in f), Vector()) / len(f)
            rot = n.to_track_quat("Z", "Y").to_matrix()
            dirs = [rot @ r for r in RAYS]
            row = []
            for i in f:
                p = self.verts[i]
                origin = p.lerp(center, 0.06) + n * 0.012
                key = (round(origin.x, 2), round(origin.y, 2), round(origin.z, 2), round(n.x, 1), round(n.y, 1), round(n.z, 1))
                ao = cache.get(key)
                if ao is None:
                    hit = 0.0
                    for d in dirs:
                        h = tree.ray_cast(origin, d, AO_REACH)
                        if h[0] is not None:
                            hit += 1.0 - h[3] / AO_REACH * 0.6
                    ao = cache[key] = max(0.18, 1.0 - AO_STRENGTH * hit / AO_RAYS)
                speck = noise.noise(Vector((p.x * 2.3, p.y * 2.3, p.z * 2.3)))
                grime = max(0.0, 1.0 - max(0.0, p.z) / (0.75 + speck * 0.4)) * 0.7 + max(0.0, 0.8 - ao) * 0.25 + max(0.0, speck) * 0.12
                moss = damp * max(0.0, min(1.0, 1.0 - p.z / 1.6 + speck))
                row.append((ao, min(1.0, grime), min(1.0, moss), 1.0))
            colors.append(row)
        return colors

    def export(self, out_dir=None):
        colors = self._bake()
        names = sorted(set(self.mats))
        bm = bmesh.new()
        uv_layer = bm.loops.layers.uv.new("UVMap")
        color_layer = bm.loops.layers.float_color.new("Color")
        made = {}
        for f, mat, uv, col, smooth in zip(self.faces, self.mats, self.uvs, colors, self.smooth):
            verts = []
            for i in f:
                p = self.verts[i]
                key = (round(p.x, 4), round(p.y, 4), round(p.z, 4), smooth, mat)
                v = made.get(key)
                if v is None:
                    v = made[key] = bm.verts.new(p)
                verts.append(v)
            if len(set(verts)) < len(verts):
                continue
            try:
                face = bm.faces.new(verts)
            except ValueError:  # the same face twice
                face = bm.faces.new([bm.verts.new(v.co) for v in verts])
            face.material_index = names.index(mat)
            face.smooth = smooth
            for loop, t, c in zip(face.loops, uv, col):
                loop[uv_layer].uv = t
                loop[color_layer] = c
        mesh = bpy.data.meshes.new(self.name)
        bm.to_mesh(mesh)
        bm.free()
        mesh.set_sharp_from_angle(angle=math.radians(38))
        for n in names:
            material = bpy.data.materials.get(n) or bpy.data.materials.new(n)
            mesh.materials.append(material)
        mesh.color_attributes.active_color_index = 0
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        folder = pathlib.Path(out_dir) if out_dir else ISLAND / "zones" / self.folder / "models"
        folder.mkdir(parents=True, exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=str(folder / f"{self.name}.glb"), export_format="GLB", use_selection=True, export_yup=True,
                                  export_normals=True, export_texcoords=True, export_materials="EXPORT", export_image_format="NONE",
                                  export_vertex_color="NAME", export_vertex_color_name="Color", export_all_vertex_colors=False,
                                  export_animations=False)
        tris = sum(len(f) - 2 for f in self.faces)
        self.meta["materials"] = names
        self.meta["tris"] = tris
        (folder / f"{self.name}.json").write_text(json.dumps(self.meta))
        bpy.data.objects.remove(obj)
        bpy.data.meshes.remove(mesh)
        print(f"ASSET {self.name}: {tris} triangles")
