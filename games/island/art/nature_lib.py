"""Mesh building for the plants: tubes, leaf cards, strips, baked crown shade and the file the packer reads.
Coordinates are Godot's (+Y up). Vertex colour: R shade, G sway, B flutter, A random.
UV2: x atlas layer, y tint index of the foliage shader."""
import json
import math
import random

from mathutils import Matrix, Vector, noise

TAU = math.tau
UP = Vector((0, 1, 0))
# The order is shared with art/nature_atlas.py.
LAYERS = {name: i for i, name in enumerate([
    "sakura_a", "sakura_b", "sakura_bud", "broad", "mango", "maple", "pine", "cedar", "frond", "banana", "bamboo", "fern",
    "hydrangea", "leaf_big", "leaf_small", "flower_yellow", "flower_white", "flower_violet", "lotus_pad", "petals", "petal",
    "blade_green", "blade_gold", "blade_dry",
    "bark_sakura", "bark_brown", "bark_pine", "bark_cedar", "bark_palm", "bark_bamboo", "bark_banana", "white"])}
# The order is shared with nature/foliage.gdshaderinc.
TINTS = {name: i for i, name in enumerate(["none", "maple_red", "maple_green", "dead_wood", "pink", "brown_leaf", "lime", "dark"])}


def rand_unit(rng):
    while True:
        v = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
        if 0.05 < v.length <= 1.0:
            return v.normalized()


def side_of(direction):
    ref = Vector((0, 0, 1)) if abs(direction.z) < 0.9 else Vector((1, 0, 0))
    return direction.cross(ref).normalized()


class Surface:
    def __init__(self):
        self.pos, self.nor, self.tan, self.col, self.uv, self.uv2, self.index = [], [], [], [], [], [], []

    def vertex(self, p, n, uv, layer, tint=0, flutter=0.0, rand=0.0, shade=1.0, tangent=None):
        n = n.normalized()
        t = tangent if tangent is not None else side_of(n)
        self.pos.append(Vector(p))
        self.nor.append(n)
        self.tan.append((t.x, t.y, t.z, -1.0))
        self.col.append([shade, 0.0, flutter, rand])
        self.uv.append((uv[0], uv[1]))
        self.uv2.append((float(layer), float(tint)))
        return len(self.pos) - 1

    def tri(self, a, b, c):
        self.index += (a, b, c)

    def quad(self, a, b, c, d):
        self.index += (a, b, c, a, c, d)

    @property
    def triangles(self):
        return len(self.index) // 3


class Plant:
    """One detail level of one plant: a wood surface and a leaf surface."""

    def __init__(self, merged=False, leaf_name="leaf", bark_name="bark"):
        self.names = (bark_name, "mid" if merged and leaf_name == "leaf" else leaf_name)
        self.bark = Surface()
        self.leaf = self.bark if merged else Surface()
        self.merged = merged
        self.clumps = []     # (centre, weight) used to shade the inside of crowns

    @property
    def surfaces(self):
        if self.merged:
            return [(self.names[1], self.bark)]
        return [(n, s) for n, s in zip(self.names, (self.bark, self.leaf)) if s.pos]

    @property
    def triangles(self):
        return sum(s.triangles for _, s in self.surfaces)

    def tube(self, path, radii, sides, layer, tint=0, tile=1.0, lumps=0.0, twist=0.0, flare=0.0, seed=0, repeat_u=None, v_tile=None):
        """A tapering limb along a list of points. `lumps` makes old bark knotty, `flare` spreads the root."""
        s = self.bark
        length = [0.0]
        for a, b in zip(path, path[1:]):
            length.append(length[-1] + (b - a).length)
        around = repeat_u or max(1, round(TAU * radii[0] / tile))
        offset = Vector((seed * 3.7, seed * 1.3, 0))
        normal = None
        rings = []
        for i, p in enumerate(path):
            d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            normal = side_of(d) if normal is None else (normal - d * normal.dot(d)).normalized()
            bi = d.cross(normal)
            ring = []
            for k in range(sides + 1):
                a = (k % sides) * TAU / sides + twist * length[i]
                out = normal * math.cos(a) + bi * math.sin(a)
                tangent = bi * math.cos(a) - normal * math.sin(a)
                r = radii[i]
                if lumps:
                    q = Vector((math.cos((k % sides) * TAU / sides) * 1.7, math.sin((k % sides) * TAU / sides) * 1.7, length[i] * 0.9)) + offset
                    r *= 1 + lumps * (noise.noise(q) + 0.6 * noise.noise(q * 2.6))
                if flare:
                    root = max(0.0, 1.0 - max(0.0, p.y) / 0.7)
                    r *= 1 + flare * root * root * root * (1 + 0.35 * math.sin(a * 4 + seed))
                ring.append(s.vertex(p + out * r, out, (k / sides * around, length[i] / (v_tile or tile)), layer, tint, tangent=tangent))
            rings.append(ring)
        for a, b in zip(rings, rings[1:]):
            for k in range(sides):
                s.quad(a[k], b[k], b[k + 1], a[k + 1])

    def card(self, centre, right, up, layer, crown, tint=0, rand=0.0, bulge=0.0, round_=0.55, lift=0.35, uv=(0, 0, 1, 1)):
        """A leaf cluster picture. With `bulge` it is a shallow dome of four triangles, else a flat quad.
        Normals point away from the crown's middle, so the whole crown shades as one round body."""
        s = self.leaf
        face = right.cross(up).normalized()
        if face.dot(centre - crown) < 0:
            face = -face
        outward = (centre - crown).normalized() + UP * lift

        def add(x, y, depth, flutter):
            p = centre + right * x + up * y + face * depth
            n = outward + (p - centre).normalized() * round_ + face * 0.15
            u = uv[0] + (uv[2] - uv[0]) * (x * 0.5 + 0.5)
            v = uv[1] + (uv[3] - uv[1]) * (0.5 - y * 0.5)
            return s.vertex(p, n, (u, v), layer, tint, flutter, rand)

        back = -bulge * 0.5
        corners = [add(-1, -1, back, 1.0), add(1, -1, back, 1.0), add(1, 1, back, 1.0), add(-1, 1, back, 1.0)]
        if not bulge:
            s.quad(*corners)
            return
        middle = add(0, 0, bulge * 0.5, 0.15)
        for i in range(4):
            s.tri(corners[i], corners[(i + 1) % 4], middle)

    def dome(self, centre, face, radius, layer, tint=0, rand=0.0, around=9):
        """A rounded flower head: the picture stretched over a cap."""
        s = self.leaf
        right = side_of(face)
        up = face.cross(right)
        rings = []
        for tilt, reach in ((0.0, 0.0), (0.75, 0.62), (1.55, 0.98)):
            ring = []
            for i in range(1 if tilt == 0.0 else around):
                a = i * TAU / around + rand * TAU
                flat = right * math.cos(a) + up * math.sin(a)
                n = face * math.cos(tilt) + flat * math.sin(tilt)
                uv = (0.5 + 0.48 * reach * math.cos(a), 0.5 - 0.48 * reach * math.sin(a))
                ring.append(s.vertex(centre + n * radius, n + UP * 0.3, uv, layer, tint, 0.2 * reach, rand))
            rings.append(ring)
        for i in range(around):
            j = (i + 1) % around
            s.tri(rings[0][0], rings[1][i], rings[1][j])
            s.quad(rings[1][i], rings[2][i], rings[2][j], rings[1][j])

    def strip(self, path, widths, sides_axis, layer, fold=0.0, tint=0, rand=0.0, droop_edge=0.0, flutter=0.5, normal_up=0.5):
        """A long leaf or frond along `path`: the picture's bottom is at the start, its rib in the middle."""
        s = self.leaf
        rows = []
        n = len(path) - 1
        for i, p in enumerate(path):
            t = i / n
            d = (path[min(i + 1, n)] - path[max(i - 1, 0)]).normalized()
            x = (sides_axis - d * sides_axis.dot(d)).normalized()
            top = x.cross(d).normalized()
            if top.y < 0:
                top = -top
            w = widths[i]
            row = []
            for k, u in ((-1, 0.0), (0, 0.5), (1, 1.0)):
                q = p + x * (k * w) + top * (abs(k) * w * fold) - UP * (abs(k) * w * droop_edge)
                nn = top + x * (k * 0.4) + UP * normal_up
                row.append(s.vertex(q, nn, (u, 1.0 - t), layer, tint, flutter * abs(k) * (0.3 + t), rand))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            s.quad(a[0], b[0], b[1], a[1])
            s.quad(a[1], b[1], b[2], a[2])

    def ball(self, centre, radius, layer, tint=0, squash=1.0, shade=1.0):
        """A small eight-sided fruit or bud."""
        s = self.bark
        points = [Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((-1, 0, 0)), Vector((0, 0, -1)), Vector((0, 1, 0)), Vector((0, -1, 0))]
        ids = [s.vertex(centre + Vector((q.x, q.y * squash, q.z)) * radius, q, (q.x, q.z), layer, tint, shade=shade) for q in points]
        for i in range(4):
            s.tri(ids[i], ids[(i + 1) % 4], ids[4])
            s.tri(ids[(i + 1) % 4], ids[i], ids[5])

    def bake(self, height, spread, shade=0.085, lowest=0.34, sway=1.0):
        """Darkens what is deep inside or under the crown and sets how much each point sways."""
        cell = 0.7
        grid = {}
        for c, weight in self.clumps:
            key = (int(c.x // cell), int(c.y // cell), int(c.z // cell))
            grid[key] = grid.get(key, 0.0) + weight
        steps = [Vector(d).normalized() for d in ((0, 1, 0), (1, 1, 0), (-1, 1, 0), (0, 1, 1), (0, 1, -1), (1, 0.2, 0), (-1, 0.2, 0), (0, 0.2, 1), (0, 0.2, -1))]
        cache = {}

        def density(p):
            key = (int(p.x // 0.35), int(p.y // 0.35), int(p.z // 0.35))
            if key not in cache:
                q = Vector(((key[0] + 0.5) * 0.35, (key[1] + 0.5) * 0.35, (key[2] + 0.5) * 0.35))
                total = 0.0
                for d in steps:
                    hit = 0.0
                    for i in range(1, 6):
                        r = q + d * (i * cell * 0.9)
                        hit += grid.get((int(r.x // cell), int(r.y // cell), int(r.z // cell)), 0.0)
                    total += min(1.0, hit * shade * 2.0) * (1.6 if d.y > 0.9 else 1.0)
                cache[key] = total / (len(steps) + 0.6)
            return cache[key]

        for s in ([self.bark] if self.merged else [self.bark, self.leaf]):
            for i, p in enumerate(s.pos):
                open_ = 1.0 - density(p) if grid else 1.0
                ground = min(1.0, 0.55 + p.y / max(0.1, min(1.6, height * 0.4)))
                s.col[i][0] *= max(lowest, min(1.0, open_ * 1.12)) * ground
                reach = math.hypot(p.x, p.z) / max(0.1, spread)
                rise = max(0.0, p.y) / max(0.1, height)
                s.col[i][1] = min(1.0, sway * (rise * rise * 0.65 + rise * min(1.0, reach) * 0.35))


def write(path, plant):
    head, body = [], []
    from array import array
    for name, s in plant.surfaces:
        head.append({"name": name, "verts": len(s.pos), "indices": len(s.index)})
        for data in (s.pos, s.nor, s.tan, s.col, s.uv, s.uv2):
            body.append(array("f", [float(v) for row in data for v in row]).tobytes())
        body.append(array("i", s.index).tobytes())
    with open(path, "wb") as f:
        f.write((json.dumps({"surfaces": head}) + "\n").encode())
        f.write(b"".join(body))


def path_from(rng, start, direction, length, steps, wiggle, lift, end_lift=None):
    """A wandering branch line. `lift` pulls it up (or down when negative), changing towards `end_lift`."""
    end_lift = lift if end_lift is None else end_lift
    points, d, p = [start.copy()], direction.normalized(), start.copy()
    for i in range(steps):
        t = (i + 1) / steps
        d = (d + rand_unit(rng) * wiggle + UP * (lift + (end_lift - lift) * t) / steps).normalized()
        p = p + d * (length / steps)
        points.append(p.copy())
    return points


def along(path, t):
    """Point and direction at fraction t of a path."""
    x = max(0.0, min(0.999, t)) * (len(path) - 1)
    i = int(x)
    return path[i].lerp(path[i + 1], x - i), (path[i + 1] - path[i]).normalized()


def turned(direction, angle, around):
    """`direction` bent away by `angle`, in the plane picked by `around`."""
    side = Matrix.Rotation(around, 3, direction) @ side_of(direction)
    return (direction * math.cos(angle) + side * math.sin(angle)).normalized()


def rng_for(seed):
    return random.Random(seed)
