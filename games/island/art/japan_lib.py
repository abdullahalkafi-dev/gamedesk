"""Mesh building for the Japanese places. Coordinates are Godot's: x right, y up, z to the front, metres."""
import contextlib
import json
import math
import pathlib
import random

import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

ISLAND = pathlib.Path(__file__).resolve().parent.parent
CELL = 1.0          # large faces are cut into cells, so baked occlusion can vary across them
AO_RAYS = 20
AO_REACH = 1.4
UP = Vector((0, 1, 0))

# Grain of the texture: "v" = runs along the texture's height, "u" = along its width.
GRAIN = {"timber": "v", "boards": "u", "hinoki": "u", "yakisugi": "v", "vermilion": "v", "bamboo": "v"}
# Parts that collect moss and damp.
MOSSY = {"kawara": 0.55, "stone": 0.8, "thatch": 0.5, "rock": 0.7, "stonecap": 0.6}
# No occlusion or dirt is wanted on these.
CLEAN = {"path_edge", "gravel_edge", "water", "onsen_water", "paper", "lantern_red", "lantern_white", "glow", "path", "gravel", "soil", "screen", "sign", "noren"}


def vec(p):
    return Vector((float(p[0]), float(p[1]), float(p[2])))


class Model:
    def __init__(self, name, folder="japan", seed=1):
        self.name, self.folder = name, folder
        self.parts = {}                 # (group, material) -> [verts, faces, uvs, smooth]
        self.group = "body"
        self.stack = [Matrix.Identity(4)]
        self.boxes = []                 # collision: [matrix rows, size]
        self.rim = set()                # points where a path fades out
        self.extra = {"doors": [], "lamps": [], "uses": []}
        self.rng = random.Random(seed)

    # ---- placing ----
    @property
    def matrix(self):
        return self.stack[-1]

    @contextlib.contextmanager
    def at(self, pos=(0, 0, 0), yaw=0.0, pitch=0.0, roll=0.0, scale=1.0):
        local = Matrix.Translation(vec(pos)) @ Matrix.Rotation(math.radians(yaw), 4, "Y") \
            @ Matrix.Rotation(math.radians(pitch), 4, "X") @ Matrix.Rotation(math.radians(roll), 4, "Z") \
            @ Matrix.Scale(scale, 4)
        self.stack.append(self.matrix @ local)
        try:
            yield
        finally:
            self.stack.pop()

    @contextlib.contextmanager
    def inside(self):
        """Furniture and other things that exist only while a player is near."""
        old, self.group = self.group, "inner"
        try:
            yield
        finally:
            self.group = old

    # ---- raw geometry ----
    def _part(self, mat):
        return self.parts.setdefault((self.group, mat), [[], [], [], []])

    def face(self, pts, mat, uvs=None, smooth=False):
        """One polygon, counter-clockwise seen from outside."""
        pts = [vec(p) for p in pts]
        if uvs is None:
            uvs = project(pts, mat)
        verts, faces, all_uvs, smooths = self._part(mat)
        start = len(verts)
        verts.extend(self.matrix @ p for p in pts)
        faces.append(tuple(range(start, len(verts))))
        all_uvs.append(uvs)
        smooths.append(smooth)

    def grid(self, rows, mat, uvs=None, smooth=True, flip=False):
        """A sheet through rows of points (all the same length); shared vertices give smooth shading."""
        verts, faces, all_uvs, smooths = self._part(mat)
        start, n = len(verts), len(rows[0])
        for row in rows:
            verts.extend(self.matrix @ vec(p) for p in row)
        for j in range(len(rows) - 1):
            for i in range(n - 1):
                ids = [(j, i), (j + 1, i), (j + 1, i + 1), (j, i + 1)]
                if flip:
                    ids.reverse()
                if len({(vec(rows[a][b]) - Vector()).to_tuple(4) for a, b in ids}) < 3:
                    continue
                faces.append(tuple(start + a * n + b for a, b in ids))
                if uvs:
                    all_uvs.append([uvs[a][b] for a, b in ids])
                else:
                    all_uvs.append(project([vec(rows[a][b]) for a, b in ids], mat))
                smooths.append(smooth)

    # ---- solids ----
    def box(self, centre, size, mat, bevel=0.0, yaw=0.0, pitch=0.0, roll=0.0, grain=None, solid=False, skip=""):
        """A box; `skip` leaves faces out, any of "x X y Y z Z" (capital = the positive side)."""
        sx, sy, sz = size
        if grain is None:
            grain = max(range(3), key=lambda k: size[k])
        with self.at(centre, yaw, pitch, roll):
            if solid:
                self.solid((0, 0, 0), size)
            half = Vector((sx / 2, sy / 2, sz / 2))
            b = min(bevel, min(half) * 0.6)
            for axis in range(3):
                for sign in (-1, 1):
                    if ("xyz"[axis].upper() if sign > 0 else "xyz"[axis]) in skip:
                        continue
                    u, v = (axis + 1) % 3, (axis + 2) % 3
                    if sign < 0:
                        u, v = v, u
                    nu = max(1, math.ceil(size[u] / CELL))
                    nv = max(1, math.ceil(size[v] / CELL))
                    for i in range(nu):
                        for j in range(nv):
                            pts = []
                            for a, c in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                                p = Vector((0, 0, 0))
                                p[axis] = sign * half[axis]
                                p[u] = -(half[u] - b) + 2 * (half[u] - b) * a / nu
                                p[v] = -(half[v] - b) + 2 * (half[v] - b) * c / nv
                                pts.append(p)
                            self.face(pts, mat, project(pts, mat, grain, centre))
            if b > 0:
                self._chamfers(half, b, mat, grain, centre)

    def _chamfers(self, half, b, mat, grain, centre):
        def point(axis, signs):
            return Vector([signs[k] * (half[k] - (0 if k == axis else b)) for k in range(3)])

        def add(pts):
            mid = sum(pts, Vector()) / len(pts)
            if (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(mid) < 0:
                pts.reverse()
            self.face(pts, mat, project(pts, mat, grain, centre))

        for axis in range(3):
            u, v = (axis + 1) % 3, (axis + 2) % 3
            for su in (-1, 1):
                for sv in (-1, 1):
                    ends = []
                    for sa in (-1, 1):
                        s = [0, 0, 0]
                        s[axis], s[u], s[v] = sa, su, sv
                        ends.append((point(u, s), point(v, s)))
                    add([ends[0][0], ends[1][0], ends[1][1], ends[0][1]])
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    add([point(k, (sx, sy, sz)) for k in range(3)])

    def beam(self, p0, p1, width, height, mat="timber", bevel=0.0, solid=False):
        """A square timber from p0 to p1."""
        p0, p1 = vec(p0), vec(p1)
        d = p1 - p0
        yaw = math.degrees(math.atan2(d.x, d.z))
        pitch = -math.degrees(math.atan2(d.y, math.hypot(d.x, d.z)))
        self.box((p0 + p1) / 2, (width, height, d.length), mat, bevel, yaw, pitch, grain=2, solid=solid)

    def tube(self, points, radius, mat, sides=8, caps=True):
        """A round rod along a line of points; `radius` may be a list."""
        points = [vec(p) for p in points]
        radii = radius if isinstance(radius, (list, tuple)) else [radius] * len(points)
        rings, uvs, length = [], [], 0.0
        side = None
        for i, p in enumerate(points):
            d = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
            if side is None:
                side = d.cross(UP if abs(d.y) < 0.9 else Vector((1, 0, 0))).normalized()
            side = (side - d * side.dot(d)).normalized()
            other = d.cross(side)
            length += (p - points[i - 1]).length if i else 0.0
            ring = [p + (side * math.cos(a) + other * math.sin(a)) * radii[i] for a in (math.tau * k / sides for k in range(sides + 1))]
            rings.append(ring)
            around = math.tau * radii[i]
            uvs.append([(k / sides * around, length) for k in range(sides + 1)])
        self.grid(rings, mat, uvs, flip=True)
        if caps:
            if radii[0] > 0:
                self.face(rings[0][-2::-1], mat)
            if radii[-1] > 0:
                self.face(rings[-1][:-1], mat)

    def cyl(self, centre, radius, height, mat, sides=10, top=None, solid=False):
        x, y, z = centre
        self.tube([(x, y, z), (x, y + height, z)], [radius, radius if top is None else top], mat, sides)
        if solid:
            self.solid((x, y + height / 2, z), (radius * 1.7, height, radius * 1.7))

    def lathe(self, centre, profile, mat, sides=12):
        """Turns a list of (radius, height) around the vertical axis through `centre`."""
        cx, cy, cz = centre
        rows, uvs, length = [], [], 0.0
        for i, (r, h) in enumerate(profile):
            length += math.dist(profile[i - 1], (r, h)) if i else 0.0
            rows.append([(cx + r * math.cos(a), cy + h, cz - r * math.sin(a)) for a in (math.tau * k / sides for k in range(sides + 1))])
            uvs.append([(k / sides * math.tau * max(r, 0.1), length) for k in range(sides + 1)])
        self.grid(rows, mat, uvs, smooth=len(profile) > 4, flip=True)

    def prism(self, outline, z0, z1, mat):
        """Extrudes a counter-clockwise (x, y) outline from z0 to z1."""
        front = [(x, y, z1) for x, y in outline]
        back = [(x, y, z0) for x, y in outline]
        self.face(front, mat)
        self.face(back[::-1], mat)
        for i in range(len(outline)):
            j = (i + 1) % len(outline)
            self.face([back[i], back[j], front[j], front[i]], mat)

    def rock(self, centre, size, mat="rock", detail=2, rough=0.28):
        """A lumpy stone."""
        cx, cy, cz = centre
        n, m = 4 + detail * 3, 3 + detail * 2
        offset = Vector((self.rng.random() * 50, self.rng.random() * 50, self.rng.random() * 50))
        rows = []
        for j in range(m + 1):
            lat = math.pi * j / m - math.pi / 2
            row = []
            for i in range(n + 1):
                lon = math.tau * (i % n) / n
                d = Vector((math.cos(lat) * math.cos(lon), math.sin(lat), -math.cos(lat) * math.sin(lon)))
                k = 1.0 + noise.noise(d * 1.6 + offset) * rough * 2
                row.append((cx + d.x * size[0] * k / 2, cy + d.y * size[1] * k / 2, cz + d.z * size[2] * k / 2))
            rows.append(row)
        self.grid(rows, mat, smooth=detail > 2, flip=True)

    # ---- game data ----
    def solid(self, centre, size, yaw=0.0, pitch=0.0):
        m = self.matrix @ Matrix.Translation(vec(centre)) @ Matrix.Rotation(math.radians(yaw), 4, "Y") @ Matrix.Rotation(math.radians(pitch), 4, "X")
        self.boxes.append([[round(m[r][c], 4) for c in range(4)] for r in range(3)] + [[round(s, 3) for s in size]])

    def ramp(self, low, high, width):
        """An invisible slope from the middle of its low edge to the middle of its high edge."""
        low, high = vec(low), vec(high)
        d = high - low
        yaw = math.degrees(math.atan2(d.x, d.z))
        pitch = -math.degrees(math.atan2(d.y, math.hypot(d.x, d.z)))
        with self.at((low + high) / 2, yaw, pitch):
            self.solid((0, -0.1, 0), (width, 0.2, d.length))

    def point(self, p):
        return [round(c, 3) for c in self.matrix @ vec(p)]

    def yaw(self, extra=0.0):
        forward = self.matrix.to_3x3() @ Vector((0, 0, 1))
        return round(math.degrees(math.atan2(forward.x, forward.z)) + extra, 2)

    def door(self, kind, panel, pos, yaw=0.0, slide=1.0):
        self.extra["doors"].append({"kind": kind, "panel": panel, "pos": self.point(pos), "yaw": self.yaw(yaw), "slide": slide})

    def lamp(self, pos, energy=1.0, reach=6.0, night_only=False):
        self.extra["lamps"].append({"pos": self.point(pos), "energy": energy, "range": reach, "night": night_only})

    def use(self, kind, pos, size, prompt):
        self.extra["uses"].append({"kind": kind, "pos": self.point(pos), "yaw": self.yaw(), "size": list(size), "prompt": prompt})

    # ---- writing ----
    def save(self, ground=True):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        shade = Occlusion(self.parts.values(), ground)
        triangles = 0
        materials = {}
        for group in ("body", "inner"):
            names = [m for g, m in self.parts if g == group]
            if not names:
                continue
            verts, faces, uvs, smooths, slots, mats = [], [], [], [], [], []
            for slot, name in enumerate(names):
                v, f, u, s = self.parts[(group, name)]
                start = len(verts)
                verts.extend(v)
                faces.extend(tuple(i + start for i in face) for face in f)
                uvs.extend(u)
                smooths.extend(s)
                slots.extend([slot] * len(f))
                mats.append(materials.setdefault(name, bpy.data.materials.new(name)))
            mesh = bpy.data.meshes.new(group)
            mesh.from_pydata([(p.x, -p.z, p.y) for p in verts], [], faces)
            for m in mats:
                mesh.materials.append(m)
            mesh.polygons.foreach_set("material_index", slots)
            mesh.polygons.foreach_set("use_smooth", smooths)
            layer = mesh.uv_layers.new(name="UVMap")
            layer.data.foreach_set("uv", [c for face in uvs for uv in face for c in (uv[0], 1.0 - uv[1])])
            mesh.update()
            colors = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
            values = []
            for poly in mesh.polygons:
                name = names[poly.material_index]
                centre = sum((verts[i] for i in faces[poly.index]), Vector()) / len(faces[poly.index])
                normal = Vector((poly.normal.x, poly.normal.z, -poly.normal.y))
                for i in faces[poly.index]:
                    colour = shade.colour(name, verts[i], normal, centre)
                    values.extend((*colour[:3], 0.0) if verts[i].to_tuple(3) in self.rim else colour)
                triangles += len(faces[poly.index]) - 2
            colors.data.foreach_set("color", values)
            mesh.color_attributes.active_color = colors
            mesh.color_attributes.render_color_index = 0
            bpy.context.scene.collection.objects.link(bpy.data.objects.new(group, mesh))
        folder = ISLAND / "zones" / self.folder / "models"
        folder.mkdir(parents=True, exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=str(folder / f"{self.name}.glb"), export_format="GLB", export_yup=True,
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_tangents=False)
        (folder / f"{self.name}.json").write_text(json.dumps({"boxes": self.boxes, **self.extra}, separators=(",", ":")))
        print(f"MODEL {self.name}: {triangles} triangles, {len(self.boxes)} boxes")


def project(pts, mat, grain=None, shift=(0, 0, 0)):
    """Texture coordinates in metres, seen from the side the face looks to most."""
    n = (pts[1] - pts[0]).cross(pts[2] - pts[0])
    if n.length < 1e-9 and len(pts) > 3:
        n = (pts[2] - pts[0]).cross(pts[3] - pts[0])
    axis = max(range(3), key=lambda k: abs(n[k]))
    u, v = {0: (2, 1), 1: (0, 2), 2: (0, 1)}[axis]
    want = GRAIN.get(mat)
    if want and grain is not None and grain != axis:
        if (grain == u) != (want == "u"):
            u, v = v, u
    offset = shift[0] * 0.37 + shift[1] * 0.53 + shift[2] * 0.29
    return [(p[u] + offset, -p[v] + offset) for p in pts]


class Occlusion:
    """Baked vertex colour: R = open to the sky and walls, G = dirt, B = moss."""

    def __init__(self, parts, ground):
        verts, faces = [], []
        for v, f, _, _ in parts:
            start = len(verts)
            verts.extend(v)
            faces.extend(tuple(i + start for i in face) for face in f)
        if ground:
            start = len(verts)
            verts.extend(Vector(p) for p in ((-60, -0.01, 60), (60, -0.01, 60), (60, -0.01, -60), (-60, -0.01, -60)))
            faces.append((start, start + 1, start + 2, start + 3))
        self.tree = BVHTree.FromPolygons(verts, faces)
        self.ground = ground
        self.cache = {}
        self.rays = []
        golden = math.pi * (3 - math.sqrt(5))
        for i in range(AO_RAYS):
            r = math.sqrt((i + 0.5) / AO_RAYS)
            self.rays.append((r * math.cos(golden * i), math.sqrt(1 - r * r), r * math.sin(golden * i)))

    def colour(self, mat, p, n, centre):
        if mat in CLEAN:
            return (1.0, 0.0, 0.0, 1.0)
        start = p.lerp(centre, min(0.45, 0.06 / max((centre - p).length, 0.01))) + n * 0.012
        key = (start.to_tuple(2), n.to_tuple(1))
        if key not in self.cache:
            side = n.cross(UP if abs(n.y) < 0.9 else Vector((1, 0, 0))).normalized()
            other = side.cross(n)
            hidden = 0.0
            for x, y, z in self.rays:
                hit = self.tree.ray_cast(start, side * x + n * y + other * z, AO_REACH)
                if hit[0] is not None:
                    hidden += 1.0 - 0.6 * hit[3] / AO_REACH
            self.cache[key] = max(0.22, 1.0 - hidden / AO_RAYS * 0.95)
        ao = self.cache[key]
        patch = noise.noise(p * 1.3) * 0.5 + 0.5
        dirt = max(0.0, 1.0 - p.y / 0.7) * 0.75 * patch if self.ground else 0.0
        dirt = min(1.0, dirt + max(0.0, 0.6 - ao) * 0.35)
        moss = 0.0
        if mat in MOSSY:
            spot = noise.noise(p * 0.55 + Vector((7.1, 3.3, 1.9))) + 0.35 * noise.noise(p * 3.1)
            north = 1.0 if n.z < 0.0 else 0.6
            moss = max(0.0, min(1.0, spot * 1.8)) * MOSSY[mat] * north * max(0.0, n.y * 0.6 + 0.4)
        return (ao, dirt, moss, 1.0)
