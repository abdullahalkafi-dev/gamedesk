"""Renders the leaf, blossom and flower cards from real 3D geometry, one PNG per atlas layer.
Run: blender -b --factory-startup --python art/nature_cards.py -- <out folder> [names...]
Cards are seen from above (+Z); image up is +Y; the card spans -1..1."""
import math
import random
import sys

import bpy
from mathutils import Matrix, Vector

SIZE = 1024
ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, ONLY = ARGS[0], ARGS[1:]
TAU = math.tau
Z = Vector((0, 0, 1))


def lin(c):
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def shade(c, k):
    return tuple(min(1.0, v * k) for v in c)


class Geo:
    def __init__(self):
        self.v, self.f, self.c = [], [], []

    def add(self, pts, colors, faces):
        n = len(self.v)
        self.v += [tuple(p) for p in pts]
        self.c += [(*lin(c), 1.0) for c in colors]
        self.f += [tuple(n + i for i in face) for face in faces]

    def grid(self, rows, cols, fn):
        """fn(u, v) -> (point, colour) for u, v in 0..1."""
        pts, cs = [], []
        for j in range(rows + 1):
            for i in range(cols + 1):
                p, c = fn(i / cols, j / rows)
                pts.append(p)
                cs.append(c)
        w = cols + 1
        self.add(pts, cs, [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i)
                           for j in range(rows) for i in range(cols)])

    def line(self, a, b, r0, r1, c0, c1):
        d = (b - a).normalized()
        s = d.cross(Vector((0.3, 0.2, 1))).normalized()
        t = d.cross(s)
        pts, cs = [], []
        for p, r, c in ((a, r0, c0), (b, r1, c1)):
            for k in range(6):
                q = k * TAU / 6
                pts.append(p + (s * math.cos(q) + t * math.sin(q)) * r)
                cs.append(shade(c, 0.8 + 0.3 * max(0, math.sin(q))))
        self.add(pts, cs, [(k, (k + 1) % 6, (k + 1) % 6 + 6, k + 6) for k in range(6)])

    def stem(self, pts, r0, r1, color):
        n = len(pts) - 1
        for i in range(n):
            self.line(pts[i], pts[i + 1], r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n, color, color)


def frame(origin, along, normal):
    """Matrix taking local (side, along, up) to the card."""
    y = along.normalized()
    x = y.cross(normal).normalized()
    z = x.cross(y)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = origin
    return m


def leaf(g, base, along, length, width, color, normal=Z, fold=0.18, curl=0.12, point=0.8, vein=1.22, jag=0.0, teeth=9):
    m = frame(base, along, normal)

    def fn(u, v):
        s = u * 2 - 1
        half = width * max(0.0, math.sin(math.pi * v ** point)) ** 0.85
        if jag:
            half *= 1 - jag * ((v * teeth) % 1.0)
        p = Vector((s * half, v * length, abs(s) * half * fold * 2 - curl * length * v * v))
        veins = 1.0 + 0.09 * math.sin((v * 9 - abs(s) * 2.2) * math.pi)
        c = shade(color, (0.86 + 0.24 * v) * veins * (0.93 if s < 0 else 1.05))
        if abs(s) < 0.06:
            c = shade(color, vein)
        return m @ p, c
    g.grid(10, 8, fn)


def petal(g, m, angle, length, width, base_c, tip_c, cup, notch):
    r = Matrix.Rotation(angle, 4, 'Z')

    def fn(u, v):
        s = u * 2 - 1
        half = width * math.sin(math.pi * min(0.94, v * 0.86 + 0.02) ** 0.9) ** 0.7
        y = v * length
        if v > 0.99:
            y -= notch * length * max(0.0, 1 - abs(s) * 2.6) - 0.04 * length * (1 - abs(s))
        z = cup * length * (v * v * 0.8 + s * s * 0.35)
        c = mix(base_c, tip_c, min(1.0, v * 1.5) ** 1.2)
        c = shade(c, 1.0 - 0.05 * max(0.0, math.cos(s * 11)) * (1 - v * 0.5))
        return m @ (r @ Vector((s * half, y, z))), c
    g.grid(7, 6, fn)


def blossom(g, rng, pos, size, facing, tone):
    """One five-petal flower with a dark throat and stamens."""
    m = frame(pos, facing.orthogonal(), facing) @ Matrix.Rotation(rng.random() * TAU, 4, 'Z')
    white = (0.99, 0.93, 0.945)
    pink = (0.96, 0.73, 0.80)
    tip = mix(white, pink, tone)
    throat = mix((0.90, 0.47, 0.62), (0.80, 0.30, 0.47), tone)
    cup = rng.uniform(0.12, 0.42)
    for k in range(5):
        petal(g, m, k * TAU / 5 + rng.uniform(-0.1, 0.1), size * rng.uniform(0.92, 1.05), size * 0.50,
              mix(throat, tip, 0.45), shade(tip, rng.uniform(0.96, 1.02)), cup, 0.17)
    star = (0.70, 0.22, 0.36)
    for k in range(5):
        leaf(g, m @ Vector((0, 0, size * 0.05)), m.to_3x3() @ (Matrix.Rotation(k * TAU / 5 + 0.63, 3, 'Z') @ Vector((0, 1, 0.3))),
             size * 0.30, size * 0.055, star, m.to_3x3() @ Z, 0.1, 0, 0.6, 1.0)
    for _ in range(11):
        a, d = rng.random() * TAU, rng.uniform(0.14, 0.40) * size
        tip_p = m @ Vector((math.cos(a) * d, math.sin(a) * d, size * rng.uniform(0.24, 0.42)))
        g.line(m @ Vector((0, 0, size * 0.04)), tip_p, size * 0.013, size * 0.009, (0.93, 0.70, 0.74), (0.99, 0.92, 0.90))
        g.line(tip_p, tip_p + m.to_3x3() @ Vector((0, 0, size * 0.05)), size * 0.028, size * 0.02,
               (0.98, 0.80, 0.30), (0.90, 0.55, 0.20))


def bud(g, rng, pos, along, size):
    red = mix((0.50, 0.07, 0.16), (0.82, 0.28, 0.44), rng.random())
    for k in range(5):
        a = k * TAU / 5
        n = along.orthogonal().normalized()
        n = Matrix.Rotation(a, 3, along.normalized()) @ n
        leaf(g, pos, along.normalized() + n * 0.25, size, size * 0.34, shade(red, 1.0 + 0.2 * (k % 2)), n, 0.3, -0.28, 0.75, 1.1)


TWIG = (0.29, 0.17, 0.14)


def twigs(g, rng, count, radius, width, arc=3.6):
    """A forking spray from near the card's middle; returns points along it."""
    spots = []
    for i in range(count):
        a = math.pi / 2 + ((i + 0.5) / count - 0.5) * arc + rng.uniform(-0.3, 0.3)
        pts = [Vector((0, -0.1, -0.12))]
        d = Vector((math.cos(a), math.sin(a), rng.uniform(-0.05, 0.2)))
        for _ in range(4):
            d = (d + Vector((rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), rng.uniform(-0.2, 0.2)))).normalized()
            pts.append(pts[-1] + d * radius / 4)
            spots.append(pts[-1].copy())
        g.stem(pts, width, width * 0.35, TWIG)
    return spots


def cluster(seed, flowers, size, buds, young, spread, tone_base, twig_count=5):
    def build(g):
        rng = random.Random(seed)
        spots = twigs(g, rng, twig_count, 0.80, 0.024, TAU)
        heads = [spots[(i * 7 + 2) % len(spots)] for i in range(max(1, flowers // 4))]
        for i in range(flowers):
            base = heads[i % len(heads)]
            p = base + Vector((rng.gauss(0, spread), rng.gauss(0, spread), rng.uniform(-0.05, 0.22)))
            if p.xy.length > 0.82:
                p *= 0.82 / p.xy.length
            facing = Vector((p.x * 0.7 + rng.uniform(-0.6, 0.6), p.y * 0.7 + rng.uniform(-0.6, 0.6), rng.uniform(0.35, 1.2))).normalized()
            g.line(base, p, 0.008, 0.008, (0.36, 0.42, 0.20), (0.62, 0.30, 0.30))
            blossom(g, rng, p, size * rng.uniform(0.82, 1.1), facing, min(1.0, max(0.0, tone_base + rng.uniform(-0.3, 0.45))))
        for _ in range(buds):
            base = spots[rng.randrange(len(spots))]
            d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(0, 0.6))).normalized()
            p = base + d * rng.uniform(0.08, 0.17)
            if p.xy.length > 0.9:
                continue
            g.line(base, p, 0.007, 0.006, (0.34, 0.30, 0.16), (0.55, 0.14, 0.20))
            bud(g, rng, p, d, rng.uniform(0.07, 0.11))
        for _ in range(young):
            base = spots[rng.randrange(len(spots))] * 0.9
            d = Vector((base.x + rng.uniform(-0.5, 0.5), base.y + rng.uniform(-0.5, 0.5), 0.1))
            leaf(g, base, d, rng.uniform(0.18, 0.3), 0.065, mix((0.46, 0.22, 0.14), (0.44, 0.50, 0.20), rng.random()),
                 Z, 0.3, 0.1, 0.75, 1.25, 0.12, 14)
    return build


def leaf_spray(seed, count, length, width, dark, light, curl=0.12, point=0.8, jag=0.0, teeth=9, droop=0.0, twig=(0.30, 0.24, 0.14)):
    def build(g):
        rng = random.Random(seed)
        spots = []
        for i in range(7):
            a = math.pi / 2 + (i / 6 - 0.5) * 4.2 + rng.uniform(-0.25, 0.25)
            pts = [Vector((0, -0.3, -0.15))]
            end = Vector((math.cos(a) * 0.6, math.sin(a) * 0.6 - droop * 0.25, rng.uniform(-0.1, 0.1)))
            for s in (0.33, 0.66, 1.0):
                pts.append(pts[0].lerp(end, s) + Vector((rng.uniform(-0.06, 0.06), rng.uniform(-0.06, 0.06), 0.03)))
                spots.append((pts[-1], end - pts[0]))
            g.stem(pts, 0.018, 0.006, twig)
        for i in range(count):
            p, d = spots[i % len(spots)]
            side = 1 if i % 2 else -1
            direction = Matrix.Rotation(side * rng.uniform(0.3, 1.4), 3, 'Z') @ d.normalized()
            direction.y -= droop
            ln = length * rng.uniform(0.75, 1.15)
            base = p + Vector((0, 0, rng.uniform(-0.1, 0.12)))
            end = (base + direction.normalized() * ln).xy.length
            if end > 0.95:
                ln *= max(0.35, 1 - (end - 0.95) / ln)
            c = mix(dark, light, rng.random() ** 1.3)
            tilt = Vector((rng.uniform(-0.55, 0.55), rng.uniform(-0.55, 0.55), 1)).normalized()
            leaf(g, base, direction, ln, width * rng.uniform(0.85, 1.15), c, tilt, 0.2, curl, point, 1.25, jag, teeth)
    return build


def maple(g):
    rng = random.Random(11)
    spots = twigs(g, rng, 6, 0.72, 0.016)
    for i in range(46):
        p = spots[i % len(spots)] + Vector((rng.gauss(0, 0.11), rng.gauss(0, 0.11), rng.uniform(-0.05, 0.15)))
        if p.xy.length > 0.72:
            p *= 0.72 / p.xy.length
        size = rng.uniform(0.17, 0.25)
        turn = rng.random() * TAU
        k = rng.uniform(0.7, 1.0)
        tilt = Vector((rng.uniform(-0.45, 0.45), rng.uniform(-0.45, 0.45), 1)).normalized()
        for a, s in ((0, 1.0), (0.8, 0.9), (-0.8, 0.9), (1.65, 0.62), (-1.65, 0.62), (2.6, 0.3), (-2.6, 0.3)):
            d = Matrix.Rotation(a + turn, 3, 'Z') @ Vector((0, 1, 0))
            leaf(g, p, d, size * s, size * s * 0.19, (0.86 * k, 0.86 * k, 0.86 * k), tilt, 0.15, 0.1, 0.62, 1.15, 0.22, 7)


def pine(g):
    """Tufts of long needles on short shoots."""
    rng = random.Random(5)
    spots = twigs(g, rng, 7, 0.60, 0.030)
    centres = [Vector((0, 0.1, 0))] + [spots[i] for i in range(1, len(spots), 2)]
    for p in centres:
        for _ in range(115):
            a = rng.random() * TAU
            d = Vector((math.cos(a), math.sin(a), rng.uniform(-0.1, 0.75))).normalized()
            ln = rng.uniform(0.2, 0.38)
            q = p + d * ln
            if q.xy.length > 0.95:
                q = p + d * ln * 0.6
            c = mix((0.07, 0.17, 0.10), (0.30, 0.45, 0.22), rng.random())
            g.line(p + d * 0.02, q, 0.0075, 0.0035, shade(c, 0.8), shade(c, 1.2))
        g.line(p, p + Vector((0, 0, 0.1)), 0.025, 0.008, (0.45, 0.33, 0.2), (0.6, 0.45, 0.28))


def cedar(g):
    rng = random.Random(9)
    main = [Vector((0, -0.95, 0))]
    for i in range(8):
        main.append(main[-1] + Vector((rng.uniform(-0.05, 0.05), 0.23, 0)))
    g.stem(main, 0.03, 0.008, TWIG)
    for i in range(1, 9):
        for side in (-1, 1):
            reach = (0.75 - 0.065 * i) * rng.uniform(0.8, 1.15)
            a = main[i - 1].lerp(main[i], rng.random())
            d = Vector((side * 0.8, 0.6, rng.uniform(-0.1, 0.2))).normalized()
            pts = [a, a + d * reach * 0.5, a + d * reach + Vector((0, 0.08, 0))]
            g.stem(pts, 0.012, 0.004, TWIG)
            for _ in range(80):
                t = rng.random()
                p = pts[0].lerp(pts[1], t * 2) if t < 0.5 else pts[1].lerp(pts[2], t * 2 - 1)
                nd = (d + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.4, 0.8)))).normalized()
                c = mix((0.08, 0.19, 0.12), (0.34, 0.48, 0.22), rng.random())
                g.line(p, p + nd * rng.uniform(0.06, 0.12), 0.011, 0.003, shade(c, 0.85), shade(c, 1.2))


def frond(g):
    """A whole palm frond; the card is stretched along the frond's length (image up)."""
    rng = random.Random(21)
    rachis = [Vector((0, -1 + 2 * i / 10, 0.02)) for i in range(11)]
    g.stem(rachis, 0.035, 0.008, (0.55, 0.58, 0.22))
    for i in range(36):
        t = i / 36
        for side in (-1, 1):
            y = -0.86 + 1.80 * t + rng.uniform(-0.012, 0.012)
            reach = 1.05 * math.sin(math.pi * (0.14 + 0.80 * t)) ** 0.5
            d = Vector((side * 1.0, 0.42 + 0.9 * t * t, rng.uniform(-0.12, 0.12)))
            c = mix((0.17, 0.33, 0.07), (0.50, 0.62, 0.17), rng.random() * 0.7 + 0.3 * t)
            ln = min(reach, 0.95 / abs(d.normalized().x))
            leaf(g, Vector((0, y, 0)), d, ln, 0.021, c, Vector((side * rng.uniform(0, 0.5), 0, 1)), 0.35, 0.05, 0.45, 1.35)


def fern(g):
    rng = random.Random(31)
    g.stem([Vector((0, -1, 0)), Vector((0.02, 0, 0.02)), Vector((0, 0.93, 0))], 0.03, 0.006, (0.34, 0.36, 0.12))
    for i in range(19):
        t = i / 19
        y = -0.82 + 1.7 * t
        reach = 0.88 * (1 - t) ** 0.7 * min(1.0, 0.45 + t * 3)
        for side in (-1, 1):
            d = Vector((side, 0.34, 0)).normalized()
            c = mix((0.16, 0.34, 0.08), (0.42, 0.60, 0.18), t * 0.7 + rng.random() * 0.3)
            leaf(g, Vector((0, y, 0)), d, reach, 0.055 * (1 - t * 0.5), c, Z, 0.25, 0.08, 0.55, 1.2, 0.45, 11)


def banana(g):
    """One broad leaf with splits along its sides."""
    rng = random.Random(41)
    cuts = {side: sorted(rng.uniform(0.2, 0.92) for _ in range(5)) for side in (-1, 1)}
    for side in (-1, 1):
        edges = [0.02] + cuts[side] + [1.0]
        for a, b in zip(edges, edges[1:]):
            gap = rng.uniform(0.004, 0.022)
            k = rng.uniform(0.92, 1.08)

            def fn(u, v, a=a, b=b, gap=gap, k=k, side=side):
                t = a + gap * u + (b - a - gap) * v
                half = 0.82 * math.sin(math.pi * min(0.985, max(0.02, t)) ** 0.85) ** 0.55
                y = -0.93 + 1.86 * t + 0.22 * u * u
                c = shade((0.34, 0.54, 0.14), k * (0.92 + 0.14 * math.sin(t * 90) * 0.5 + 0.1 * u))
                if u > 0.93 and rng.random() < 0.5:
                    c = (0.55, 0.48, 0.18)
                return Vector((side * u * half, min(0.98, y), u * 0.12)), c
            g.grid(16, 8, fn)
    g.stem([Vector((0, -1, 0.02)), Vector((0, 0, 0.04)), Vector((0, 0.9, 0.02))], 0.045, 0.008, (0.66, 0.72, 0.30))


def hydrangea(g):
    rng = random.Random(51)
    for i in range(260):
        d = Vector((rng.gauss(0, 1), rng.gauss(0, 1), abs(rng.gauss(0, 1)))).normalized()
        p = d * 0.72
        tone = mix((0.45, 0.55, 0.90), (0.74, 0.55, 0.86), rng.random())
        tone = shade(tone, rng.uniform(0.85, 1.1))
        m = frame(p, d.orthogonal(), d) @ Matrix.Rotation(rng.random() * TAU, 4, 'Z')
        for k in range(4):
            petal(g, m, k * TAU / 4, 0.14, 0.085, shade(tone, 0.85), mix(tone, (1, 1, 1), 0.3), 0.18, 0.0)
        g.line(p, p + d * 0.03, 0.02, 0.012, (0.85, 0.85, 0.6), (0.9, 0.9, 0.7))


def flower_heads(color, centre, petals, width, seed):
    def build(g):
        rng = random.Random(seed)
        for x, y, r in ((0.0, 0.25, 0.52), (-0.5, -0.35, 0.40), (0.48, -0.3, 0.42), (-0.45, 0.55, 0.28), (0.55, 0.45, 0.26)):
            p = Vector((x, y, r * 0.3))
            d = Vector((x * 0.5, y * 0.5, 1)).normalized()
            g.stem([Vector((0, -0.95, -0.2)), p * 0.6 + Vector((0, -0.2, -0.1)), p], 0.02, 0.012, (0.28, 0.45, 0.16))
            m = frame(p, d.orthogonal(), d) @ Matrix.Rotation(rng.random(), 4, 'Z')
            for k in range(petals):
                petal(g, m, k * TAU / petals, r * 0.7, r * width, shade(color, 0.8), color, 0.15, 0.08)
            for _ in range(40):
                q = m @ Vector((rng.gauss(0, r * 0.07), rng.gauss(0, r * 0.07), r * 0.08))
                g.line(q, q + d * 0.02, 0.022, 0.012, centre, shade(centre, 1.2))
        for i in range(9):
            leaf(g, Vector((0, -0.9, -0.15)), Vector((rng.uniform(-1, 1), rng.uniform(0.3, 1), 0)), rng.uniform(0.5, 0.85), 0.09,
                 (0.27, 0.46, 0.15), Z, 0.3, 0.2)
    return build


def lotus_pad(g):
    def fn(u, v):
        a = 0.12 + u * (TAU - 0.24)
        r = 0.97 * v * (1 + 0.025 * math.sin(a * 9))
        c = mix((0.42, 0.55, 0.25), (0.20, 0.40, 0.20), v)
        veins = abs(math.sin(a * 11)) ** 0.15
        c = shade(c, 0.82 + 0.22 * veins)
        if v > 0.97:
            c = (0.44, 0.40, 0.18)
        return Vector((math.cos(a) * r, math.sin(a) * r, 0.05 * v * v)), c
    g.grid(24, 120, fn)


def petals(g):
    """Fallen petals scattered thickly in the middle and thinly at the rim."""
    rng = random.Random(61)
    for i in range(330):
        r = abs(rng.gauss(0, 0.40))
        a = rng.random() * TAU
        if r > 0.93:
            continue
        tone = mix((0.99, 0.90, 0.92), (0.93, 0.62, 0.74), rng.random())
        m = Matrix.Translation((math.cos(a) * r, math.sin(a) * r, rng.random() * 0.05))
        m = m @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, 'X') @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, 'Y')
        petal(g, m, rng.random() * TAU, rng.uniform(0.055, 0.075), 0.029, shade(tone, 0.82), tone, 0.3, 0.16)


def single_petal(g):
    petal(g, Matrix.Translation((0, -0.8, 0)), 0, 1.6, 0.62, (0.92, 0.66, 0.76), (0.99, 0.91, 0.93), 0.12, 0.14)


BAMBOO = ((0.30, 0.46, 0.12), (0.62, 0.70, 0.24))
CARDS = {
    "sakura_a": cluster(2, 62, 0.135, 10, 0, 0.14, 0.18, 6),
    "sakura_b": cluster(7, 40, 0.14, 14, 2, 0.11, 0.38, 6),
    "sakura_bud": cluster(13, 9, 0.12, 60, 16, 0.10, 0.75, 7),
    "broad": leaf_spray(3, 80, 0.36, 0.11, (0.14, 0.30, 0.09), (0.42, 0.58, 0.16), jag=0.08, teeth=12),
    "mango": leaf_spray(4, 46, 0.62, 0.085, (0.09, 0.25, 0.08), (0.34, 0.50, 0.14), 0.18, 0.7, droop=0.5),
    "maple": maple,
    "pine": pine,
    "cedar": cedar,
    "frond": frond,
    "banana": banana,
    "bamboo": leaf_spray(8, 54, 0.52, 0.048, *BAMBOO, 0.1, 0.55, droop=0.35, twig=(0.55, 0.58, 0.22)),
    "fern": fern,
    "hydrangea": hydrangea,
    "leaf_big": leaf_spray(17, 40, 0.48, 0.19, (0.13, 0.31, 0.11), (0.38, 0.57, 0.18), jag=0.1, teeth=13),
    "leaf_small": leaf_spray(23, 190, 0.17, 0.062, (0.11, 0.26, 0.08), (0.40, 0.55, 0.17)),
    "flower_yellow": flower_heads((0.98, 0.80, 0.16), (0.75, 0.42, 0.05), 11, 0.17, 1),
    "flower_white": flower_heads((0.97, 0.97, 0.94), (0.95, 0.72, 0.10), 16, 0.12, 2),
    "flower_violet": flower_heads((0.62, 0.42, 0.85), (0.98, 0.86, 0.35), 6, 0.30, 3),
    "lotus_pad": lotus_pad,
    "petals": petals,
    "petal": single_petal,
}


def material():
    m = bpy.data.materials.new("card")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    attr = nt.nodes.new("ShaderNodeAttribute")
    attr.attribute_name = "c"
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.22
    ao.samples = 8
    soft = nt.nodes.new("ShaderNodeMapRange")
    soft.inputs["To Min"].default_value = 0.58
    soft.inputs["To Max"].default_value = 1.06
    mul = nt.nodes.new("ShaderNodeVectorMath")
    mul.operation = 'SCALE'
    em = nt.nodes.new("ShaderNodeEmission")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(ao.outputs["AO"], soft.inputs["Value"])
    nt.links.new(attr.outputs["Color"], mul.inputs[0])
    nt.links.new(soft.outputs["Result"], mul.inputs["Scale"])
    nt.links.new(mul.outputs["Vector"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return m


def setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = 'OPTIX'
    prefs.get_devices()
    for d in prefs.devices:
        d.use = d.type != 'CPU'
    sc.cycles.device = 'GPU'
    sc.cycles.samples = 24
    sc.cycles.use_denoising = False
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = SIZE
    sc.view_settings.view_transform = 'Standard'
    sc.render.image_settings.color_mode = 'RGBA'
    cam = bpy.data.cameras.new("cam")
    cam.type = 'ORTHO'
    cam.ortho_scale = 2.0
    ob = bpy.data.objects.new("cam", cam)
    ob.location = (0, 0, 5)
    sc.collection.objects.link(ob)
    sc.camera = ob


def render(name, build, mat):
    g = Geo()
    build(g)
    me = bpy.data.meshes.new(name)
    me.from_pydata(g.v, [], g.f)
    me.materials.append(mat)
    layer = me.color_attributes.new("c", 'FLOAT_COLOR', 'POINT')
    layer.data.foreach_set("color", [v for c in g.c for v in c])
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.scene.render.filepath = f"{OUT}/{name}.png"
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(ob)


setup()
MAT = material()
for card_name, card_build in CARDS.items():
    if not ONLY or card_name in ONLY:
        render(card_name, card_build, MAT)
