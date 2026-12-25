"""Builds all scenery parts for the game tracks: trees, rocks, grass and landmarks.
Run: blender --background --factory-startup --python scenery/build_scenery.py
Writes scenery/scenery.blend, game/assets/scenery/scenery.glb and the leaf textures.
Units are metres, Z up. Every part stands on the ground at its own origin.
Surface names BARK, FOLIAGE, ROCK... are replaced by the game's own shaders."""
import bpy, math, os, random
import numpy as np
from mathutils import Vector, Matrix, noise

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "scenery")
TAU = math.tau


# ------------------------------------------------------------------ textures
class Canvas:
    def __init__(self, w, h, base):
        self.rgb = np.ones((h, w, 3), np.float32) * np.array(base, np.float32)
        self.a = np.zeros((h, w), np.float32)
        self.w, self.h = w, h

    def shape(self, x, y, reach, angle, fn, color):
        """fn(u, v) is positive inside; u runs along the shape, in pixels."""
        x0, x1 = max(0, int(x - reach)), min(self.w, int(x + reach) + 1)
        y0, y1 = max(0, int(y - reach)), min(self.h, int(y + reach) + 1)
        if x1 <= x0 or y1 <= y0:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
        c, s = math.cos(angle), math.sin(angle)
        u, v = (xx - x) * c + (yy - y) * s, -(xx - x) * s + (yy - y) * c
        m = np.clip(fn(u, v) + 0.5, 0, 1)
        shade = 1 + 0.10 * np.clip(v / max(reach, 1), -1, 1)
        box = (slice(y0, y1), slice(x0, x1))
        col = np.array(color, np.float32)[None, None] * shade[..., None]
        self.rgb[box] = self.rgb[box] * (1 - m[..., None]) + col * m[..., None]
        self.a[box] = np.maximum(self.a[box], m)

    def save(self, name):
        img = bpy.data.images.new(name, self.w, self.h, alpha=True)
        img.alpha_mode = 'STRAIGHT'
        px = np.dstack([np.clip(self.rgb, 0, 1), self.a]).astype(np.float32)
        img.pixels.foreach_set(px.ravel())
        img.filepath_raw = os.path.join(OUT, name + ".png")
        img.file_format = 'PNG'
        img.save()


def leaf_fn(length, width):
    def f(u, v):
        t = np.clip(u / length, 0, 1)
        half = width * np.sin(np.pi * t ** 0.75)
        return np.where((u > 0) & (u < length), half - np.abs(v), -9)
    return f


def disc(rx, ry):
    return lambda u, v: (1 - np.sqrt((u / rx) ** 2 + (v / ry) ** 2)) * min(rx, ry)


def textures():
    rng = random.Random(3)

    def spot(r):
        a, d = rng.random() * TAU, r * math.sqrt(rng.random())
        return 256 + math.cos(a) * d, 256 + math.sin(a) * d
    c = Canvas(512, 512, (0.95, 0.74, 0.82))                       # cherry blossom cluster
    for i in range(120):
        x, y = spot(218)
        r, turn, k = rng.uniform(15, 25), rng.random() * TAU, rng.uniform(0.84, 1.0)
        warm = rng.uniform(0.70, 0.92)
        for p in range(5):
            a = turn + p * TAU / 5
            c.shape(x + math.cos(a) * r * .6, y + math.sin(a) * r * .6, r, a, disc(r * .62, r * .46), (k, k * warm, k * (warm + .08)))
        c.shape(x, y, r, 0, disc(r * .2, r * .2), (0.82, 0.30, 0.45))
    c.save("blossom")
    c = Canvas(512, 512, (0.72, 0.72, 0.72))                       # leaf cluster, colored in the game
    for i in range(170):
        x, y = spot(205)
        n, k = rng.uniform(38, 62), rng.uniform(0.5, 1.0)
        c.shape(x, y, n + 2, rng.random() * TAU, leaf_fn(n, n * .27), (k, k, k))
    c.save("leaves")
    c = Canvas(512, 256, (0.62, 0.62, 0.62))                       # pine twig, grows to the right
    for i in range(330):
        t = i / 330
        x, s = 6 + t * 480, 1 if i % 2 else -1
        n = (1 - t * .75) * rng.uniform(82, 118) + 8
        k = rng.uniform(0.45, 1.0)
        c.shape(x, 128, n + 2, s * rng.uniform(.75, 1.15), leaf_fn(n, 3.4), (k, k, k))
    c.shape(250, 128, 252, 0, lambda u, v: 3.0 - np.abs(v), (.4, .33, .28))
    c.save("needles")
    c = Canvas(512, 256, (0.62, 0.62, 0.62))                       # palm frond, grows to the right
    for i in range(74):
        t = i / 74
        x, s = 30 + t * 470, 1 if i % 2 else -1
        n = 118 * math.sin(math.pi * min(1, .16 + t * .86)) ** .6 + 6
        k = rng.uniform(0.6, 1.0)
        c.shape(x, 128, n + 2, s * (1.18 - .5 * t), leaf_fn(n, 5.2), (k, k, k))
    c.shape(250, 128, 252, 0, lambda u, v: 3.6 - np.abs(v), (.85, .85, .6))
    c.save("frond")
    c = Canvas(128, 128, (0.8, 0.8, 0.8))                          # one maple leaf for the ground
    for a, n in [(0, 58), (.75, 50), (-.75, 50), (1.6, 36), (-1.6, 36)]:
        c.shape(50, 64, n + 2, a, leaf_fn(n, n * .27), (.92, .92, .92))
    c.shape(50, 64, 12, 0, disc(11, 11), (.88, .88, .88))
    c.shape(26, 64, 26, 0, lambda u, v: np.where(np.abs(u) < 24, 1.8 - np.abs(v), -9), (.6, .5, .4))
    c.save("leaf_one")
    c = Canvas(64, 64, (0.97, 0.80, 0.86))                         # one cherry petal
    c.shape(32, 32, 31, 0, disc(27, 19), (1.0, .86, .90))
    yy, xx = np.mgrid[0:64, 0:64]
    c.a *= 1 - np.clip(5 - np.hypot(xx - 60, (yy - 32) * 1.6) + 3, 0, 1)
    c.save("petal")


# ------------------------------------------------------------------ mesh helpers
MATS = {}


def mat(name, color=(.5, .5, .5), rough=.8, metal=0, glow=0):
    if name not in MATS:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*color, 1)
        b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
        if glow:
            b.inputs["Emission Color"].default_value = (*color, 1)
            b.inputs["Emission Strength"].default_value = glow
        MATS[name] = m
    return MATS[name]


class Mesh:
    def __init__(self):
        self.v, self.f, self.uv, self.uv2, self.n, self.m, self.mats = [], [], [], [], [], [], []

    def slot(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def face(self, pts, uvs, m, normals=None, info=None):
        i = len(self.v)
        self.v += [tuple(p) for p in pts]
        self.f.append(tuple(range(i, i + len(pts))))
        self.uv += uvs
        self.uv2 += info or [(1, 0)] * len(pts)
        self.n += normals or [None] * len(pts)
        self.m.append(self.slot(m))

    def tube(self, path, radii, sides, m, info=(1, 0)):
        rings, at = [], 0
        for i, p in enumerate(path):
            d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            a = d.cross(Vector((.3, 1, .2))).normalized()
            b = d.cross(a)
            rings.append([(p + (a * math.cos(k * TAU / sides) + b * math.sin(k * TAU / sides)) * radii[i],
                           (a * math.cos(k * TAU / sides) + b * math.sin(k * TAU / sides))) for k in range(sides + 1)])
        for i in range(len(path) - 1):
            step = (path[i + 1] - path[i]).length
            for k in range(sides):
                q = [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]]
                self.face([x[0] for x in q], [(k / sides, at), ((k + 1) / sides, at), ((k + 1) / sides, at + step), (k / sides, at + step)],
                          m, [x[1] for x in q], [info] * 4)
            at += step

    def card(self, center, right, up, m, crown, reach):
        pts = [center - right - up, center + right - up, center + right + up, center - right + up]
        normals = []
        for p in pts:
            n = (p - crown) / reach
            normals.append((n + Vector((0, 0, .35))).normalized())
        depth = min(1, ((center - crown).length / reach))
        self.face(pts, [(0, 0), (1, 0), (1, 1), (0, 1)], m, normals, [(.35 + .65 * depth, 1)] * 4)

    def box(self, center, size, m, rot=0.0, tilt=0.0):
        r = Matrix.Rotation(rot, 3, 'Z') @ Matrix.Rotation(tilt, 3, 'X')
        c, s = Vector(center), Vector(size) / 2
        for ax in range(3):
            for sg in (-1, 1):
                n = Vector((0, 0, 0)); n[ax] = sg
                a = Vector((0, 0, 0)); a[(ax + 1) % 3] = 1
                b = n.cross(a)
                q = [n - a - b, n + a - b, n + a + b, n - a + b]
                pts = [c + r @ Vector((p.x * s.x, p.y * s.y, p.z * s.z)) for p in q]
                self.face(pts, [(0, 0), (1, 0), (1, 1), (0, 1)], m, [r @ n] * 4)

    def make(self, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        for m in self.mats:
            me.materials.append(m)
        me.polygons.foreach_set("material_index", self.m)
        for lname, data in (("UVMap", self.uv), ("Info", self.uv2)):
            layer = me.uv_layers.new(name=lname)
            layer.data.foreach_set("uv", np.array(data, np.float32).ravel())
        me.polygons.foreach_set("use_smooth", [True] * len(self.f))
        me.update()
        fallback = {}
        for p in me.polygons:
            for v in p.vertices:
                fallback[v] = p.normal.copy()
        me.normals_split_custom_set_from_vertices([tuple(n if n is not None else fallback[i]) for i, n in enumerate(self.n)])
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


bpy.ops.wm.read_factory_settings(use_empty=True)          # start from an empty scene
BARK, FOLIAGE = mat("BARK", (.13, .08, .05)), mat("FOLIAGE", (.8, .8, .8))


def limb(rng, start, direction, length, bend, lift, steps):
    pts, p, d = [start], start.copy(), direction.normalized()
    for i in range(steps):
        d = (d + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * bend + Vector((0, 0, lift))).normalized()
        p = p + d * length / steps
        pts.append(p.copy())
    return pts


def broad_tree(name, seed, trunk, spread, height, cards, size, radius, flat):
    """Trunk, main limbs, twigs, then leaf cards around the twigs."""
    for low in (False, True):
        rng = random.Random(seed)
        me = Mesh()
        path = limb(rng, Vector((0, 0, -.3)), Vector((rng.uniform(-.1, .1), rng.uniform(-.1, .1), 1)), trunk + .3, .10, .2, 5)
        me.tube(path, [radius * k for k in (1.55, 1.12, .96, .88, .82, .74)], 5 if low else 10, BARK)
        tips = []
        limbs = 7
        for i in range(limbs):
            a = i * TAU / limbs + rng.uniform(-.3, .3)
            up = rng.uniform(.45, .95) if i % 2 else rng.uniform(.9, 1.7)
            main = limb(rng, path[-1] - Vector((0, 0, rng.uniform(0, trunk * .22))), Vector((math.cos(a), math.sin(a), up)),
                        spread * rng.uniform(.85, 1.1), .13, .05, 5)
            me.tube(main, [radius * k for k in (.52, .42, .33, .24, .16, .08)], 4 if low else 7, BARK)
            tips += main[2:]
            for j in range(5):
                at = main[2 + j % 3]
                b = a + rng.uniform(-1.3, 1.3)
                tw = limb(rng, at, Vector((math.cos(b), math.sin(b), rng.uniform(.1, 1.1))), spread * .55, .2, .02, 3)
                if not low:
                    me.tube(tw, [radius * k for k in (.2, .14, .09, .04)], 4, BARK)
                tips += tw[1:]
        crown = Vector((0, 0, trunk + height * .42))
        n = cards // 5 if low else cards
        for i in range(n):
            t = tips[rng.randrange(len(tips))]
            c = t + Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, .7))) * spread * .17
            if flat:
                c.z = min(c.z, trunk + height)
            s = size * rng.uniform(.75, 1.2) * (1.9 if low else 1)
            q = Matrix.Rotation(rng.random() * TAU, 3, 'Z') @ Matrix.Rotation(rng.uniform(.2, 1.5), 3, 'X') @ Matrix.Rotation(rng.random() * TAU, 3, 'Z')
            me.card(c, q @ Vector((s / 2, 0, 0)), q @ Vector((0, s / 2, 0)), FOLIAGE, crown, spread * 1.35)
        me.make(name + ("_low" if low else ""))


def pine(name, seed, height, width):
    for low in (False, True):
        rng = random.Random(seed)
        me = Mesh()
        me.tube([Vector((0, 0, -.3)), Vector((0, 0, height * .5)), Vector((0, 0, height * .97))], [height * .022, height * .010, .012], 4 if low else 8, BARK)
        layers = 10 if low else 30
        for i in range(layers):
            t = i / (layers - 1)
            z = height * (.13 + .85 * t)
            reach = width * (1 - t) ** .8 + .42 * (1 - t * .55)
            count = max(4, round((6 if low else 10) * (1 - t * .45)))
            for k in range(count):
                a = (k + (i % 2) * .5 + rng.uniform(-.2, .2)) * TAU / count
                r = reach * rng.uniform(.85, 1.12)
                out = Vector((math.cos(a), math.sin(a), 0))
                side = Vector((-out.y, out.x, 0)) * r * (.52 if low else .36)
                droop = .38 - .30 * t
                p0 = Vector((0, 0, z)) + out * .05
                p1 = p0 + out * r * .55 + Vector((0, 0, -r * droop * .40))
                p2 = p0 + out * r + Vector((0, 0, -r * droop * 1.0))
                nn = (out * .55 + Vector((0, 0, .9))).normalized()
                for a0, a1, u0, u1 in ((p0, p1, 0, .55), (p1, p2, .55, 1)):
                    fold = Vector((0, 0, r * .10))
                    d0, d1 = .35 + .65 * u0, .35 + .65 * u1
                    me.face([a0 - side - fold, a1 - side - fold, a1, a0], [(u0, 0), (u1, 0), (u1, .5), (u0, .5)], FOLIAGE, [nn] * 4, [(d0, .5), (d1, .5), (d1, .5), (d0, .5)])
                    me.face([a0, a1, a1 + side - fold, a0 + side - fold], [(u0, .5), (u1, .5), (u1, 1), (u0, 1)], FOLIAGE, [nn] * 4, [(d0, .5), (d1, .5), (d1, .5), (d0, .5)])
        me.make(name + ("_low" if low else ""))


def palm(name, seed, height, lean):
    for low in (False, True):
        rng = random.Random(seed)
        me = Mesh()
        steps = 5 if low else 14
        path = [Vector((lean * (i / steps) ** 1.8, 0, -.3 + (height + .3) * i / steps)) for i in range(steps + 1)]
        rad = [(.21 - .09 * i / steps) * (1.5 if i == 0 else 1) for i in range(steps + 1)]
        me.tube(path, rad, 5 if low else 9, BARK)
        top = path[-1]
        for i in range(12 if low else 26):
            a = i * 2.39996
            rise = 1.1 - 1.45 * (i / (12 if low else 26))
            n = rng.uniform(2.5, 3.1)
            out = Vector((math.cos(a), math.sin(a), 0))
            wide = Vector((-out.y, out.x, 0)) * (.80 if low else .62)
            segs, pts, d, p = (3 if low else 7), [top.copy()], rise, top.copy()
            for s in range(segs):
                p = p + (out * math.cos(d) + Vector((0, 0, math.sin(d)))) * n / segs
                d -= 1.45 / segs
                pts.append(p.copy())
            for s in range(segs):
                u0, u1 = s / segs, (s + 1) / segs
                dn = Vector((0, 0, -.22))
                nn = (out * .4 + Vector((0, 0, 1))).normalized()
                info = [(.6 + .4 * u0, u0), (.6 + .4 * u1, u1), (.6 + .4 * u1, u1), (.6 + .4 * u0, u0)]
                me.face([pts[s] - wide + dn, pts[s + 1] - wide + dn, pts[s + 1], pts[s]], [(u0, 0), (u1, 0), (u1, .5), (u0, .5)], FOLIAGE, [nn] * 4, info)
                me.face([pts[s], pts[s + 1], pts[s + 1] + wide + dn, pts[s] + wide + dn], [(u0, .5), (u1, .5), (u1, 1), (u0, 1)], FOLIAGE, [nn] * 4, info)
        if not low:
            for i in range(5):
                a = i * TAU / 5
                me.box(top + Vector((math.cos(a) * .2, math.sin(a) * .2, -.22)), (.22, .22, .26), mat("COCONUT", (.12, .06, .02)), a)
        me.make(name + ("_low" if low else ""))


def bush(name, seed, r):
    rng = random.Random(seed)
    me = Mesh()
    for i in range(46):
        a, d = rng.random() * TAU, math.sqrt(rng.random()) * r
        c = Vector((math.cos(a) * d, math.sin(a) * d, rng.uniform(.15, .85) * r * (1 - .5 * (d / r) ** 2)))
        q = Matrix.Rotation(rng.random() * TAU, 3, 'Z') @ Matrix.Rotation(rng.uniform(.2, 1.4), 3, 'X')
        s = r * rng.uniform(.35, .55)
        me.card(c, q @ Vector((s, 0, 0)), q @ Vector((0, s, 0)), FOLIAGE, Vector((0, 0, 0)), r * 1.1)
    me.make(name)


def rock(name, seed, size, flat):
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1)
    rng = random.Random(seed)
    off = Vector((rng.uniform(0, 90), rng.uniform(0, 90), 0))
    cuts = [(Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(.2, .8))).normalized(), rng.uniform(.55, .85)) for _ in range(11)]
    for v in bm.verts:
        p = v.co.copy()
        for n, d in cuts:                                          # broken flat faces
            over = p.dot(n) - d
            if over > 0:
                p -= n * over * .92
        p *= 1 + .10 * noise.fractal(v.co * 2.2 + off, 1, 2, 5)
        v.co = Vector((p.x * size, p.y * size * .8, p.z * size * flat + size * flat * .25))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    me.materials.append(mat("ROCK", (.3, .3, .3)))
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.uv_layers.new(name="UVMap")
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, me))


def grass(name, seed, blades, tall):
    rng = random.Random(seed)
    me = Mesh()
    for i in range(blades):
        a, d = rng.random() * TAU, rng.uniform(0, .22)
        base = Vector((math.cos(a) * d, math.sin(a) * d, -.03))
        h, b = tall * rng.uniform(.55, 1.15), rng.random() * TAU
        w, lean = Vector((math.cos(b), math.sin(b), 0)) * .016, Vector((math.cos(a), math.sin(a), 0)) * h * rng.uniform(.1, .5)
        mid, tip = base + Vector((0, 0, h * .55)) + lean * .35, base + Vector((0, 0, h)) + lean
        up = [Vector((0, 0, 1))] * 4
        me.face([base - w, base + w, mid + w * .8, mid - w * .8], [(0, 0), (1, 0), (1, .55), (0, .55)], FOLIAGE, up, [(.45, 0), (.45, 0), (.8, .4), (.8, .4)])
        me.face([mid - w * .8, mid + w * .8, tip], [(0, .55), (1, .55), (.5, 1)], FOLIAGE, up[:3], [(.8, .4), (.8, .4), (1, 1)])
    me.make(name)


def torii():
    me = Mesh()
    red, dark = mat("TORII_RED", (.62, .055, .02), .45), mat("TORII_DARK", (.025, .022, .025), .5)
    for s in (-1, 1):
        x = s * 9.6
        me.tube([Vector((x, 0, -.5)), Vector((x - s * .12, 0, 4)), Vector((x - s * .25, 0, 8.6))], [.42, .38, .34], 20, red)
        me.tube([Vector((x, 0, -.5)), Vector((x, 0, .9))], [.52, .49], 20, dark)
    me.box((0, 0, 6.7), (20.6, .42, .62), red)
    me.box((0, 0, 7.35), (.62, .3, .9), red)
    n = 22                                                          # curved double roof beam
    for z, h, d, m, w in ((8.35, .5, .75, red, 11.9), (8.85, .42, .98, dark, 12.6)):
        for i in range(n):
            a, b = -1 + 2 * i / n, -1 + 2 * (i + 1) / n
            za, zb = z + .85 * abs(a) ** 2.6, z + .85 * abs(b) ** 2.6
            c = Vector(((a + b) / 2 * w, 0, (za + zb) / 2))
            P = lambda x, y, k: Vector((x * w, y * d / 2, (za if x == a else zb) + k * h / 2))
            for q, nn in (([P(a, -1, -1), P(b, -1, -1), P(b, -1, 1), P(a, -1, 1)], (0, -1, 0)), ([P(b, 1, -1), P(a, 1, -1), P(a, 1, 1), P(b, 1, 1)], (0, 1, 0)),
                          ([P(a, -1, 1), P(b, -1, 1), P(b, 1, 1), P(a, 1, 1)], (0, 0, 1)), ([P(a, 1, -1), P(b, 1, -1), P(b, -1, -1), P(a, -1, -1)], (0, 0, -1))):
                me.face(q, [(0, 0), (1, 0), (1, 1), (0, 1)], m, [Vector(nn)] * 4)
        for s in (-1, 1):
            me.box((s * w, 0, z + .85), (.06, d, h), m)
    me.make("torii")


def lantern():
    me = Mesh()
    stone = mat("STONE", (.34, .33, .31), .95)
    for z, w, h in ((.12, .85, .24), (.32, .6, .16), (1.45, .62, .14), (1.95, 1.0, .14), (2.10, .7, .16), (2.28, .3, .2)):
        me.box((0, 0, z), (w, w, h), stone)
    me.box((0, 0, .88), (.26, .26, 1.0), stone)
    me.box((0, 0, 1.70), (.40, .40, .38), mat("LANTERN_LIGHT", (1.0, .55, .2), .5, 0, 3))
    for x in (-1, 1):
        for y in (-1, 1):
            me.box((x * .22, y * .22, 1.70), (.07, .07, .38), stone)
    me.make("lantern")


def lighthouse():
    me = Mesh()
    white, red = mat("LH_WHITE", (.82, .80, .76), .6), mat("LH_RED", (.55, .03, .02), .5)
    glass, dark = mat("LH_LIGHT", (1.0, .85, .5), .2, 0, 6), mat("LH_DARK", (.03, .03, .035), .5, .6)
    H = 22
    for i in range(6):
        a, b = i / 6, (i + 1) / 6
        me.tube([Vector((0, 0, H * a - (1 if i == 0 else 0))), Vector((0, 0, H * b))], [3.1 - 1.2 * a, 3.1 - 1.2 * b], 32, red if i % 2 else white)
    me.tube([Vector((0, 0, H)), Vector((0, 0, H + .01)), Vector((0, 0, H + .3)), Vector((0, 0, H + .31))], [.1, 2.7, 2.7, .1], 32, dark)
    me.tube([Vector((0, 0, H + .3)), Vector((0, 0, H + 2.9))], [1.35, 1.35], 24, glass)
    me.tube([Vector((0, 0, H + 2.9)), Vector((0, 0, H + 2.91)), Vector((0, 0, H + 4.5)), Vector((0, 0, H + 5.4))], [.1, 1.8, .22, .03], 24, red)
    for k in range(16):
        a = k * TAU / 16
        me.box((math.cos(a) * 2.55, math.sin(a) * 2.55, H + .85), (.05, .05, 1.1), dark)
    me.tube([Vector((math.cos(k * TAU / 32) * 2.55, math.sin(k * TAU / 32) * 2.55, H + 1.4)) for k in range(33)], [.05] * 33, 6, dark)
    me.box((0, -3.0, 1.1), (1.2, .5, 2.2), dark)
    for z in (7, 13):
        me.box((0, -2.75 + z * .055, z), (.7, .4, 1.2), dark)
    me.make("lighthouse")


def cabin():
    me = Mesh()
    wood, trim = mat("CABIN_WOOD", (.17, .085, .04), .85), mat("CABIN_TRIM", (.07, .035, .02), .8)
    roof, glow = mat("CABIN_ROOF", (.10, .10, .11), .9), mat("CABIN_WINDOW", (1.0, .62, .25), .4, 0, 2.5)
    for i in range(11):                                             # log walls
        z = .25 + i * .27
        for s in (-1, 1):
            me.tube([Vector((-4.2, s * 3, z)), Vector((4.2, s * 3, z))], [.16, .16], 10, wood)
            me.tube([Vector((s * 3.9, -3.3, z)), Vector((s * 3.9, 3.3, z))], [.16, .16], 10, wood)
    for s in (-1, 1):                                               # gable ends
        for i in range(9):
            z = 3.2 + i * .27
            w = 3.0 * (1 - i / 9.4)
            me.tube([Vector((s * 3.9, -w, z)), Vector((s * 3.9, w, z))], [.16, .16], 10, wood)
        tilt = math.atan2(2.55, 3.25)
        me.box((0, s * 1.95, 4.42), (9.4, 4.75, .22), roof, 0, -s * tilt)
        me.box((s * 2.2, -3.17, 1.75), (1.3, .1, 1.1), glow)
        for dx in (-.68, 0, .68):
            me.box((s * 2.2 + dx, -3.2, 1.75), (.08, .14, 1.2), trim)
    me.box((0, -3.17, 1.2), (1.15, .12, 2.2), trim)
    me.box((2.4, 1.3, 5.6), (.8, .8, 2.6), mat("STONE", (.34, .33, .31), .95))
    me.box((0, -4.1, .12), (8.6, 2.2, .24), trim)
    me.make("cabin")


def umbrella(name, color):
    me = Mesh()
    a_, b_ = mat("CLOTH_" + color[0], color[1], .8), mat("CLOTH_WHITE", (.85, .83, .78), .8)
    me.tube([Vector((0, 0, -.3)), Vector((0, 0, 2.35))], [.03, .03], 8, b_)
    for k in range(16):
        for top, bot in (((.0, 2.42), (.75, 2.25)), ((.75, 2.25), (1.45, 1.88))):
            P = lambda r, z, i: Vector((math.cos(i * TAU / 16) * r, math.sin(i * TAU / 16) * r, z))
            me.face([P(bot[0], bot[1], k), P(bot[0], bot[1], k + 1), P(max(top[0], .01), top[1], k + 1), P(max(top[0], .01), top[1], k)],
                    [(0, 0), (1, 0), (1, 1), (0, 1)], a_ if k // 2 % 2 else b_)
    me.box((1.5, .3, .22), (.62, 1.7, .08), a_)
    me.box((1.5, 1.25, .45), (.62, .08, .7), a_, 0, -.5)
    me.make(name)


def main():
    os.makedirs(OUT, exist_ok=True)
    textures()
    broad_tree("cherry_a", 11, 1.7, 3.1, 3.6, 420, 1.05, .21, True)
    broad_tree("cherry_b", 23, 1.5, 3.6, 3.4, 460, 1.05, .24, True)
    broad_tree("broad_a", 31, 2.7, 3.1, 5.4, 460, 1.15, .22, False)
    broad_tree("broad_b", 47, 3.2, 3.6, 6.2, 520, 1.2, .26, False)
    pine("pine_a", 5, 9.5, 2.5)
    pine("pine_b", 9, 13.0, 3.0)
    palm("palm_a", 3, 7.2, 1.6)
    palm("palm_b", 8, 9.0, 2.6)
    bush("bush", 4, .9)
    rock("rock_a", 2, 1.0, .75)
    rock("rock_b", 6, 1.0, .55)
    grass("grass", 5, 16, .34)
    torii(); lantern(); lighthouse(); cabin()
    umbrella("umbrella_a", ("RED", (.75, .05, .04)))
    umbrella("umbrella_b", ("BLUE", (.02, .25, .55)))
    for o in bpy.data.objects:
        tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
        lo = min(v.co.z for v in o.data.vertices); hi = max(v.co.z for v in o.data.vertices)
        print(f"PART {o.name:14s} {tris:6d} triangles, z {lo:.2f} to {hi:.2f}")
        assert tris > 0 and all(math.isfinite(c) for v in o.data.vertices for c in v.co)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "scenery.glb"), export_format='GLB', export_yup=True, export_apply=False)
    # spread the parts out and show the leaf pictures, only for looking at the .blend
    x = 0
    for o in list(bpy.data.objects):
        if not o.name.endswith("_low"):
            o.location.x = x; x += 26 if o.name == "torii" else 10
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "scenery", "scenery.blend"))
    print("SCENERY DONE")


main()
