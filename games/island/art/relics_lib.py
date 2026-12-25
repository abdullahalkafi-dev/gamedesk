"""Mesh building for the relics. Coordinates are Godot's: x right, y up, z to the front, metres.
Every face is mapped onto one tile of the shared atlas."""
import contextlib
import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector, geometry, noise
from mathutils.bvhtree import BVHTree

from relics_atlas import SIDE, TILES

PAD = 3
AO_RAYS = 24
AO_REACH = 0.09
TAU = math.tau


def V(p):
    return Vector((float(p[0]), float(p[1]), float(p[2])))


def atlas(tile, u, v):
    """Atlas coordinates for a point of a tile; u to the right and v downwards, both 0 to 1."""
    x, y, w, h = TILES[tile]
    u, v = min(1.0, max(0.0, u)), min(1.0, max(0.0, v))
    return ((x + PAD + u * (w - 2 * PAD)) / SIDE, (y + PAD + v * (h - 2 * PAD)) / SIDE)


def mirror(t):
    """Folds any number into 0..1, so a tile can repeat without a seam."""
    t = math.fmod(abs(t), 2.0)
    return 2.0 - t if t > 1.0 else t


class Mesh:
    def __init__(self, seed=1, detail=1.0):
        self.detail = detail
        self.verts, self.faces, self.uvs, self.smooth, self.slot = [], [], [], [], []
        self.stack = [Matrix.Identity(4)]
        self.rng = random.Random(seed)

    @contextlib.contextmanager
    def at(self, pos=(0, 0, 0), rx=0.0, ry=0.0, rz=0.0, scale=1.0):
        local = Matrix.Translation(V(pos)) @ Matrix.Rotation(math.radians(ry), 4, "Y") \
            @ Matrix.Rotation(math.radians(rx), 4, "X") @ Matrix.Rotation(math.radians(rz), 4, "Z") @ Matrix.Scale(scale, 4)
        self.stack.append(self.stack[-1] @ local)
        try:
            yield
        finally:
            self.stack.pop()

    def add(self, points):
        start = len(self.verts)
        self.verts.extend(self.stack[-1] @ V(p) for p in points)
        return start

    def face(self, ids, uvs, smooth=True, slot=0):
        keep, kuv = [], []
        for i, uv in zip(ids, uvs):
            if not keep or (self.verts[i] - self.verts[keep[-1]]).length > 2e-5:
                keep.append(i)
                kuv.append(uv)
        if len(keep) > 2 and (self.verts[keep[0]] - self.verts[keep[-1]]).length <= 2e-5:
            keep.pop()
            kuv.pop()
        if len(keep) > 2:
            self.faces.append(tuple(keep))
            self.uvs.append(kuv)
            self.smooth.append(smooth)
            self.slot.append(slot)

    def _less(self, n, step):
        if n <= 6:
            return n
        m = max(6, round(n * self.detail))
        return m if step == 1 else max(step, round(m / step) * step)

    # ---- surfaces ----
    def surf(self, fn, nu, nv, tile, uv=None, closed=False, flip=False, smooth=True, slot=0, repeat=(1, 1), back=None):
        """A sheet fn(u, v) -> point; u runs to the right and v up when seen from outside.
        uv: None for the sheet's own coordinates, or a function(point, u, v) -> (u, v)."""
        if self.detail < 1.0:
            nu, nv = self._less(nu, repeat[0]), self._less(nv, repeat[1])
        pts = [V(fn(i / nu, j / nv)) for j in range(nv + 1) for i in range(nu if closed else nu + 1)]
        row = nu if closed else nu + 1
        start = self.add(pts)
        for j in range(nv):
            for i in range(nu):
                corners = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                ids = [start + b * row + (a % row) for a, b in corners]
                mid = ((i + 0.5) / nu, (j + 0.5) / nv)
                uvs = []
                for a, b in corners:
                    p = pts[b * row + (a % row)]
                    if uv:
                        u, v = uv(p, a / nu, b / nv)
                    else:
                        u = a / nu * repeat[0] - math.floor(mid[0] * repeat[0])
                        v = 1.0 - (b / nv * repeat[1] - math.floor(mid[1] * repeat[1]))
                    uvs.append((u, v))
                use = tile
                if back and (self.verts[ids[1]] - self.verts[ids[0]]).cross(self.verts[ids[3]] - self.verts[ids[0]]).z * (-1 if flip else 1) < -1e-10:
                    use = back
                uvs = [atlas(use, *c) for c in uvs]
                if flip:
                    ids.reverse()
                    uvs.reverse()
                self.face(ids, uvs, smooth, slot)

    def lathe(self, profile, tile, seg=40, centre=(0, 0, 0), squash=(1.0, 1.0), rmod=None, uv=None, repeat=(1, 1), smooth=True, slot=0, back=None, arc=(0.0, 1.0)):
        """Turns a list of (radius, height) round the vertical axis; u = 0.5 faces the front."""
        cx, cy, cz = centre
        lengths = [0.0]
        for a, b in zip(profile, profile[1:]):
            lengths.append(lengths[-1] + math.dist(a, b))
        total = lengths[-1] or 1.0

        def fn(u, v):
            t = v * (len(profile) - 1)
            k = min(int(t), len(profile) - 2)
            f = t - k
            r = profile[k][0] * (1 - f) + profile[k + 1][0] * f
            y = profile[k][1] * (1 - f) + profile[k + 1][1] * f
            a = (arc[0] + (arc[1] - arc[0]) * u - 0.5) * TAU
            if rmod:
                r = rmod(a, y, r)
            return (cx + r * math.sin(a) * squash[0], cy + y, cz + r * math.cos(a) * squash[1])

        if uv is None:
            def uv_fn(p, u, v):
                t = v * (len(profile) - 1)
                k = min(int(round(t * 1e4) / 1e4), len(profile) - 2)
                s = (lengths[k] + (lengths[k + 1] - lengths[k]) * (t - k)) / total
                return (mirror_step(u, repeat[0]), mirror_step(1 - s, repeat[1]))
        else:
            uv_fn = uv
        self.surf(fn, seg, len(profile) - 1, tile, uv_fn, closed=arc == (0.0, 1.0), smooth=smooth, slot=slot, back=back)

    def ball(self, centre, radii, tile, nu=24, nv=16, deform=None, uv=None, back=None, slot=0, repeat=(1, 1)):
        cx, cy, cz = centre

        def fn(u, v):
            a, b = (u - 0.5) * TAU, (v - 0.5) * math.pi
            d = Vector((math.cos(b) * math.sin(a), math.sin(b), math.cos(b) * math.cos(a)))
            p = Vector((d.x * radii[0], d.y * radii[1], d.z * radii[2]))
            if deform:
                p = deform(p, d)
            return (cx + p.x, cy + p.y, cz + p.z)

        self.surf(fn, nu, nv, tile, uv, back=back, slot=slot, repeat=repeat)

    def tube(self, points, radius, tile, sides=8, caps=True, repeat=1, closed=False, smooth=True, slot=0, flat=1.0):
        """A round rod along a line of points; `radius` may be a list, `flat` squashes it."""
        pts = [V(p) for p in points]
        if closed:
            pts.append(pts[0])
        n = len(pts)
        radii = list(radius) if isinstance(radius, (list, tuple)) else [radius] * n
        if closed and len(radii) < n:
            radii.append(radii[0])
        frames, side = [], None
        for i, p in enumerate(pts):
            d = (pts[(i + 1) % (n - 1) if closed else min(i + 1, n - 1)] - pts[(i - 1) % (n - 1) if closed else max(i - 1, 0)]).normalized()
            if side is None:
                side = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
            side = (side - d * side.dot(d)).normalized()
            frames.append((p, side.copy(), d.cross(side)))
        lengths = [0.0]
        for a, b in zip(pts, pts[1:]):
            lengths.append(lengths[-1] + (b - a).length)
        total = lengths[-1] or 1.0

        def fn(u, v):
            k = int(round(v * (n - 1)))
            p, s, o = frames[k]
            a = u * TAU
            return p + (s * math.cos(a) + o * math.sin(a) * flat) * radii[k]

        def uv(p, u, v):
            k = int(round(v * (n - 1)))
            return (mirror_step(u, 1), mirror_step(lengths[k] / total, repeat))

        self.surf(fn, sides, n - 1, tile, uv, smooth=smooth, slot=slot)
        if caps and not closed:
            for k, turn in ((0, -1), (n - 1, 1)):
                if radii[k] < 1e-4:
                    continue
                p, s, o = frames[k]
                ring = [p + (s * math.cos(turn * TAU * i / sides) + o * math.sin(turn * TAU * i / sides) * flat) * radii[k] for i in range(sides)]
                start = self.add(ring)
                self.face(list(range(start, start + sides)), [atlas(tile, 0.5 + 0.4 * math.cos(TAU * i / sides), 0.5 + 0.4 * math.sin(TAU * i / sides)) for i in range(sides)], False, slot)

    def dome(self, centre, radius, tile, out=(0, 0, 1), sides=6, high=1.0, slot=0):
        """Half a ball lying on a surface: nails, rivets, beads pressed into clay. Cheap."""
        c, n = V(centre), V(out).normalized()
        a = n.cross(Vector((0, 1, 0)) if abs(n.y) < 0.9 else Vector((1, 0, 0))).normalized()
        b = n.cross(a)
        rings = []
        for r, h in ((1.0, -0.15), (0.72, 0.68)):
            rings.append(self.add([c + (a * math.cos(TAU * i / sides) + b * math.sin(TAU * i / sides)) * radius * r + n * radius * h * high for i in range(sides)]))
        top = self.add([c + n * radius * high])
        uv = lambda i, r: atlas(tile, 0.5 + 0.35 * r * math.cos(TAU * i / sides), 0.5 + 0.35 * r * math.sin(TAU * i / sides))
        for i in range(sides):
            j = (i + 1) % sides
            self.face([rings[0] + i, rings[0] + j, rings[1] + j, rings[1] + i], [uv(i, 1), uv(j, 1), uv(j, 0.6), uv(i, 0.6)], True, slot)
            self.face([rings[1] + i, rings[1] + j, top], [uv(i, 0.6), uv(j, 0.6), atlas(tile, 0.5, 0.5)], True, slot)

    def box(self, centre, size, tile, bevel=0.004, cuts=1, rx=0.0, ry=0.0, rz=0.0, uv=None, back=None, deform=None):
        """A box with rounded edges. Its picture is laid on from the side each face looks to."""
        half = Vector(size) / 2
        r = min(bevel, min(half) * 0.95)
        inner = half - Vector((r, r, r))

        def marks(axis):
            h, i = half[axis], inner[axis]
            out = [-h, -i] if r > 0 else [-h]
            out += [-i + 2 * i * k / cuts for k in range(1, cuts)]
            out += [i, h] if r > 0 else [h]
            return out

        with self.at(centre, rx, ry, rz):
            for axis in range(3):
                for sign in (-1, 1):
                    u_axis, v_axis = {0: (2, 1), 1: (0, 2), 2: (0, 1)}[axis]
                    us, vs = marks(u_axis), marks(v_axis)
                    if (axis == 0 and sign > 0) or (axis == 1 and sign > 0) or (axis == 2 and sign < 0):
                        us = us[::-1]

                    def at_grid(a, b):
                        p = Vector((0, 0, 0))
                        p[axis] = sign * half[axis]
                        p[u_axis], p[v_axis] = us[a], vs[b]
                        q = Vector(max(-inner[k], min(inner[k], p[k])) for k in range(3))
                        d = p - q
                        if r > 0 and d.length > 1e-9:
                            p = q + d.normalized() * r
                        return p

                    grid = [at_grid(a, b) for b in range(len(vs)) for a in range(len(us))]
                    start = self.add([deform(p) for p in grid] if deform else grid)
                    use = back if back and (axis != 2 or sign < 0) else tile
                    for b in range(len(vs) - 1):
                        for a in range(len(us) - 1):
                            corners = [(a, b), (a + 1, b), (a + 1, b + 1), (a, b + 1)]
                            ids = [start + j * len(us) + i for i, j in corners]
                            uvs = []
                            for i, j in corners:
                                p = grid[j * len(us) + i]
                                if uv:
                                    u, v = uv(p, axis, sign)
                                else:
                                    u = (us[i] - us[0]) / (us[-1] - us[0])
                                    v = 1.0 - (p[v_axis] + half[v_axis]) / (2 * half[v_axis])
                                uvs.append(atlas(use, u, v))
                            self._quad_out(ids, uvs, axis, sign)

    def _quad_out(self, ids, uvs, axis, sign):
        """Adds a box face with its front away from the middle of the box."""
        a, b, c = (self.verts[ids[0]], self.verts[ids[1]], self.verts[ids[2]])
        d = self.verts[ids[3]]
        n = (c - a).cross(d - b)
        want = Vector((0, 0, 0))
        want[axis] = sign
        want = self.stack[-1].to_3x3() @ want
        if n.dot(want) < 0:
            ids, uvs = ids[::-1], uvs[::-1]
        self.face(ids, uvs, True, 0)

    def plate(self, outline, depth, tile, side=None, bevel=0.003, z=0.0, uv=None, back=None, frame=None):
        """A flat shape cut from a board: outline is a list of (x, y); it faces the front."""
        pts = [Vector((p[0], p[1])) for p in outline]
        area = sum(pts[i].x * pts[(i + 1) % len(pts)].y - pts[(i + 1) % len(pts)].x * pts[i].y for i in range(len(pts)))
        if area < 0:
            pts.reverse()
        n = len(pts)
        inset = []
        for i, p in enumerate(pts):
            e0 = (p - pts[i - 1]).normalized()
            e1 = (pts[(i + 1) % n] - p).normalized()
            n0, n1 = Vector((-e0.y, e0.x)), Vector((-e1.y, e1.x))
            m = n0 + n1
            m = m / max(0.35, m.length_squared / 2) if m.length > 1e-6 else n0
            inset.append(p + m * min(bevel, depth * 0.45))
        xs, ys = [p.x for p in pts], [p.y for p in pts]
        x0, x1, y0, y1 = frame or (min(xs), max(xs), min(ys), max(ys))
        planar = uv or (lambda x, y: ((x - x0) / (x1 - x0), 1 - (y - y0) / (y1 - y0)))
        side = side or tile
        front, rear = z + depth / 2, z - depth / 2
        b = min(bevel, depth * 0.45)
        tris = geometry.tessellate_polygon([[Vector((p.x, p.y, 0)) for p in inset]])
        for zz, turn, face_tile in ((front, 1, tile), (rear, -1, back or tile)):
            start = self.add([(p.x, p.y, zz) for p in inset])
            for tri in tris:
                i, j, k = tri
                cross = (inset[j] - inset[i]).cross(inset[k] - inset[i])
                if cross * turn < 0:
                    j, k = k, j
                self.face([start + i, start + j, start + k], [atlas(face_tile, *planar(inset[q].x, inset[q].y)) for q in (i, j, k)], False)
        rings = [[(p.x, p.y, rear) for p in inset], [(p.x, p.y, rear + b) for p in pts], [(p.x, p.y, front - b) for p in pts], [(p.x, p.y, front) for p in inset]]
        for a, c in zip(rings, rings[1:]):
            s0, s1 = self.add(a), self.add(c)
            for i in range(n):
                j = (i + 1) % n
                u0, u1 = mirror(i * 0.23), mirror(i * 0.23 + 0.2)
                self.face([s0 + i, s0 + j, s1 + j, s1 + i], [atlas(side, u0, 0.9), atlas(side, u1, 0.9), atlas(side, u1, 0.1), atlas(side, u0, 0.1)], True)

    # ---- writing ----
    def triangles(self):
        return sum(len(f) - 2 for f in self.faces)

    def centre(self):
        lo = Vector(min(v[k] for v in self.verts) for k in range(3))
        hi = Vector(max(v[k] for v in self.verts) for k in range(3))
        shift = Vector(((lo.x + hi.x) / 2, lo.y, (lo.z + hi.z) / 2))
        self.verts = [v - shift for v in self.verts]
        return hi - lo

    def occlusion(self):
        verts = list(self.verts)
        faces = [f for f, s in zip(self.faces, self.slot) if s == 0]
        start = len(verts)
        verts += [Vector((-3, -0.001, 3)), Vector((3, -0.001, 3)), Vector((3, -0.001, -3)), Vector((-3, -0.001, -3))]
        faces.append((start, start + 1, start + 2, start + 3))
        tree = BVHTree.FromPolygons(verts, faces)
        golden = math.pi * (3 - math.sqrt(5))
        rays = []
        for i in range(AO_RAYS):
            r = math.sqrt((i + 0.5) / AO_RAYS)
            rays.append((r * math.cos(golden * i), math.sqrt(1 - r * r), r * math.sin(golden * i)))
        # normals averaged per vertex, so the shade is smooth across a surface
        normals = [Vector((0, 0, 0)) for _ in self.verts]
        flat = []
        for f in self.faces:
            pts = [self.verts[i] for i in f]
            n = Vector((0, 0, 0))
            for i in range(len(pts)):
                a, b = pts[i], pts[(i + 1) % len(pts)]
                n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
            flat.append(n.normalized() if n.length > 0 else Vector((0, 1, 0)))
            for i in f:
                normals[i] += n
        cache, out = {}, []
        for f, fn in zip(self.faces, flat):
            mid = sum((self.verts[i] for i in f), Vector()) / len(f)
            for i in f:
                if i not in cache:
                    n = normals[i].normalized() if normals[i].length > 0 else fn
                    p = self.verts[i]
                    p = p.lerp(mid, min(0.3, 0.002 / max((mid - p).length, 0.001))) + n * 0.0012
                    side = n.cross(Vector((0, 1, 0)) if abs(n.y) < 0.9 else Vector((1, 0, 0))).normalized()
                    other = side.cross(n)
                    hidden = 0.0
                    for x, y, z in rays:
                        hit = tree.ray_cast(p, side * x + n * y + other * z, AO_REACH)
                        if hit[0] is not None:
                            hidden += 1.0 - 0.55 * hit[3] / AO_REACH
                    cache[i] = max(0.3, 1.0 - hidden / AO_RAYS * 0.9)
                out.append(cache[i])
        return out

    def export(self, path):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        size = self.centre()
        shade = self.occlusion()
        mesh = bpy.data.meshes.new("relic")
        mesh.from_pydata([(p.x, -p.z, p.y) for p in self.verts], [], self.faces)
        for name in ("relic", "glass")[:max(self.slot) + 1]:
            mesh.materials.append(bpy.data.materials.new(name))
        mesh.polygons.foreach_set("material_index", self.slot)
        mesh.polygons.foreach_set("use_smooth", self.smooth)
        layer = mesh.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv", [c for face in self.uvs for uv in face for c in (uv[0], 1.0 - uv[1])])
        mesh.update()
        # sharp edges where two faces meet at a clear angle
        bm = bmesh.new()
        bm.from_mesh(mesh)
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(48):
                e.smooth = False
        bm.to_mesh(mesh)
        bm.free()
        colours = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        colours.data.foreach_set("color", [c for a in shade for c in (a, 1.0, 1.0, 1.0)])
        mesh.color_attributes.active_color = colours
        mesh.color_attributes.render_color_index = 0
        bpy.context.scene.collection.objects.link(bpy.data.objects.new("relic", mesh))
        bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE",
                                  export_all_vertex_colors=False, export_tangents=False, export_materials="EXPORT")
        return size


def mirror_step(t, repeat):
    """t in 0..1 stretched `repeat` times over a tile, turning back and forth so there is no seam."""
    if repeat == 1:
        return t
    return mirror(t * repeat)


def smooth_profile(points, steps=3):
    """A soft line through (radius, height) points."""
    p = [Vector((a, b)) for a, b in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for i in range(steps):
            t = i / steps
            q = 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
            out.append((max(0.0, q.x), q.y))
    out.append((p[-2].x, p[-2].y))
    return out


def curve(points, steps=4):
    """A soft line through 3D points."""
    p = [V(q) for q in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for i in range(steps):
            t = i / steps
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(p[-2])
    return out
