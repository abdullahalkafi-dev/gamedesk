"""The bazaar's square and river side: gate, stage, clock tower, rickshaws, promenade, games and string lights."""
import math
from mathutils import Vector

from bangla_common import sign_uv as SIGN
from bangla_lib import Asset, TAU
import bangla_parts as P
import bangla_layout as L
from bangla_houses import bench
from bangla_village import ribbon, yard, railing
from bangla_shops import lantern, poster_on_wall, japanese_roof

PICTURE = [(0, 0), (1, 0), (1, 1), (0, 1)]


def picture(a, mat, x0, x1, y, z0, z1, uvs=PICTURE):
    """A picture facing -y."""
    a.quad((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1), mat, 0, uvs)


def garland(a, start, end, sag, size=0.07):
    s, e = Vector(start), Vector(end)
    n = max(4, int((e - s).length / (size * 1.5)))
    for i in range(n + 1):
        t = i / n
        a.ball(s.lerp(e, t) - Vector((0, 0, sag * math.sin(math.pi * t))), size, "p:orange" if i % 4 else "p:yellow", 8, 0.8)


def gate():
    a = Asset("gate", "bazaar", seed=71)
    for s in (-1, 1):
        x = s * 5.0
        a.lathe([(0.55, 0), (0.55, 0.45), (0.46, 0.52), (0.4, 0.6)], "p:stone", 20, (x, 0, 0), False)
        a.lathe([(0.33, 0.5), (0.31, 3.0), (0.28, 5.6)], "p:vermilion", 20, (x, 0, 0))
        for k in (0.62, 0.8, 5.2):
            a.lathe([(0.355, 0), (0.36, 0.05), (0.355, 0.1)], "p:brass" if k > 1 else "p:black", 20, (x, 0, k))
        a.collider((x, 0, 2.8), (0.75, 0.75, 5.6))
        for face in (-1, 1):  # painted panels in the rickshaw style on stands beside the pillars
            px = x + s * 0.95
            a.box((px, face * 0.02, 1.5), (1.06, 0.03, 0.74), "wood_dark", 0.008)
            with a.push((px, face * 0.045, 1.5), 0 if face < 0 else math.pi):
                picture(a, "rickshaw_back_1" if s < 0 else "rickshaw_back_2", -0.5, 0.5, 0, -0.34, 0.34)
        a.pole((x + s * 1.42, 0, 0), (x + s * 1.42, 0, 1.9), 0.035, "p:vermilion", 8)
        a.collider((x + s * 0.95, 0, 0.9), (1.1, 0.15, 1.8))
    a.box((0, 0, 4.55), (11.3, 0.3, 0.36), "p:vermilion", 0.04)
    # the curved top beam with its black cap, ends lifting up
    n = 26
    curve = lambda t, z: (-7.0 + 14.0 * t, 0, z + 0.55 * abs(t * 2 - 1) ** 3)
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        for z, h, depth, mat in ((5.62, 0.34, 0.46, "p:vermilion"), (5.98, 0.2, 0.66, "p:black")):
            p, q = Vector(curve(t0, z)), Vector(curve(t1, z))
            d = q - p
            a.box(tuple((p + q) / 2), (d.length + 0.015, depth, h), mat, 0.02, roll=-math.atan2(d.z, d.x), cell=1.0)
    for face in (-1, 1):
        with a.push((0, face * 0.2, 0), 0 if face < 0 else math.pi):
            a.box((0, 0.02, 5.08), (3.5, 0.06, 1.18), "p:brass", 0.02)
            picture(a, "signs", -1.65, 1.65, -0.03, 4.56, 5.6, SIGN("gate_bn" if face < 0 else "gate_jp"))
    a.box((0, 0, 4.08), (3.0, 0.1, 0.55), "wood_dark", 0.02)
    for face in (-0.06, 0.06):  # a row of carved lotus rounds
        for i in range(5):
            with a.push((-1.2 + i * 0.6, face, 4.08), 0, math.pi / 2 if face < 0 else -math.pi / 2):
                a.lathe([(0.22, 0), (0.2, 0.015), (0.09, 0.012), (0.07, 0.035), (0, 0.04)], "p:yellow" if i % 2 else "p:red", 14)
    for x0, x1 in ((-4.7, -1.8), (1.8, 4.7)):
        garland(a, (x0, -0.22, 4.4), (x1, -0.22, 4.4), 0.7)
        garland(a, (x0, 0.22, 4.4), (x1, 0.22, 4.4), 0.7)
    for x in (-3.3, -2.3, 2.3, 3.3):
        lantern(a, (x, 0, 4.2), "glow_red" if abs(x) > 3 else "glow_paper", 1.5, "lantern_fest")
    for s in (-1, 1):
        a.light((s * 3.0, -0.8, 3.6), (1.0, 0.6, 0.35), 1.6, 8.0, True)
    a.export()


def stage():
    a = Asset("stage", "bazaar", seed=72)
    w, d, z = 11.0, 5.5, 0.9
    a.box((0, 0, z / 2), (w, d, z - 0.06), "wood_dark", 0.02, col=True)
    for i in range(int(w / 0.3)):
        a.box((-w / 2 + 0.15 + i * 0.3, 0, z - 0.02), (0.285, d + 0.1, 0.05), "wood", 0.008)
    for i in range(14):
        x0 = -w / 2 + i * w / 14
        a.cloth((x0, -d / 2 - 0.07, z - 0.05), (x0 + w / 14, -d / 2 - 0.07, z - 0.05), 0.55, "p:red" if i % 2 else "p:yellow", 1.5, 0.02, 6, 2)
    for x in (-w / 2 + 0.6, w / 2 - 0.6):
        for i in range(3):
            a.box((x, -d / 2 - 0.75 + i * 0.28, (i + 1) * z / 8), (1.2, 0.3, (i + 1) * z / 4), "wood", 0.015)
        a.ramp((x, -d / 2 - 1.15, 0), (x, -d / 2 + 0.02, z), 1.2)
    for x in (-w / 2 + 0.2, w / 2 - 0.2):
        for y in (-d / 2 + 0.2, d / 2 - 0.2):
            a.pole((x, y, z), (x, y, 4.6), 0.09, "bamboo", 10)
            a.collider((x, y, 2.7), (0.18, 0.18, 3.8))
    a.box((0, d / 2 - 0.12, 2.75), (8.2, 0.08, 3.9), "wood_dark")
    picture(a, "signs", -4.0, 4.0, d / 2 - 0.17, 0.95, 4.6, SIGN("stage"))
    for x, mat in ((-4.75, "poster_3"), (4.75, "poster_1")):
        poster_on_wall(a, mat, x, d / 2 - 0.2, 2.4)
    for i in range(20):  # a scalloped cloth roof edge in festival colours
        x0 = -w / 2 + i * w / 20
        mat = ["p:red", "p:yellow", "p:green", "p:magenta"][i % 4]
        a.cloth((x0, -d / 2 + 0.1, 4.65), (x0 + w / 20, -d / 2 + 0.1, 4.65), 0.45, mat, 1, 0.02, 5, 2, 0.3)
    a.card((-w / 2, -d / 2 + 0.1, 4.65), (w / 2, -d / 2 + 0.1, 4.65), (w / 2, d / 2 - 0.1, 4.95), (-w / 2, d / 2 - 0.1, 4.95), "p:maroon", cell=1.0)
    for x0, x1 in ((-w / 2 + 0.2, 0), (0, w / 2 - 0.2)):
        garland(a, (x0, -d / 2 + 0.05, 4.55), (x1, -d / 2 + 0.05, 4.55), 0.45)
    for x in (-3.0, 3.0):
        a.box((x, -d / 2 + 0.25, 4.45), (0.25, 0.2, 0.2), "p:black", 0.03)
        a.ball((x, -d / 2 + 0.17, 4.39), 0.07, "glow_bulb")
        a.light((x, -1.0, 3.9), (1.0, 0.85, 0.7), 2.0, 8.0, True)
        a.box((x * 1.75, -d / 2 + 0.6, z + 0.4), (0.6, 0.5, 0.8), "p:black", 0.03, col=True)
        for k, r in ((0.55, 0.19), (0.2, 0.12)):
            a.box((x * 1.75, -d / 2 + 0.34, z + k), (r * 2, 0.02, r * 2), "p:grey", 0.06)
    a.export()


def clock_tower():
    a = Asset("clock_tower", "bazaar", seed=73)
    a.prism([(-2.2, -2.2), (2.2, -2.2), (2.2, 2.2), (-2.2, 2.2)], 0, 0.45, "concrete", bevel=0.05, col=True)
    a.box((0, 0, 1.85), (2.5, 2.5, 2.8), "brick", 0.04, col=True)
    a.box((0, 0, 3.35), (2.8, 2.8, 0.2), "plaster_white", 0.04)
    a.box((0, 0, 5.4), (2.0, 2.0, 3.9), "plaster_cream", 0.03, col=True)
    for x in (-1, 1):
        for y in (-1, 1):
            a.box((x, y, 5.4), (0.22, 0.22, 3.9), "p:vermilion", 0.02)
    a.box((0, 0, 7.45), (2.5, 2.5, 0.22), "plaster_white", 0.04)
    a.box((0, 0, 8.45), (2.1, 2.1, 1.8), "plaster_cream", 0.03)
    for k in range(4):
        with a.push((0, 0, 0), k * math.pi / 2):
            picture(a, "signs", -0.82, 0.82, -1.065, 7.65, 9.29, SIGN("clock"))
            P.arch_trim(a, (-0.5, -1.0), (0.5, -1.0), 3.5, 0.0, 1.0, 1.9, 0.55, 0.03, "p:vermilion", 0.06)
            a.box((0, -1.012, 4.55), (0.82, 0.02, 2.1), "wood_green", 0.005)
    japanese_roof_square(a, 9.35)
    a.light((0, -2.2, 3.0), energy=1.4, reach=8.0, outdoor=True)
    for k in range(4):
        with a.push((0, 0, 0), k * math.pi / 2):
            lantern(a, (1.15, -1.45, 3.2), "glow_paper", 1.2)
    a.export()


def japanese_roof_square(a, z):
    """Two tiled hip tiers with lifted corners and a gold spire."""
    for level, half, rise in ((z, 1.9, 0.6), (z + 0.65, 1.35, 1.2)):
        for k in range(4):
            with a.push((0, 0, level), k * math.pi / 2):
                n = 8
                edge = lambda t: Vector((-half + 2 * half * t, -half, 0.25 * abs(t * 2 - 1) ** 3))
                top = lambda t: Vector(((-half + 2 * half * t) * 0.3, -half * 0.3, rise))
                for i in range(n):
                    a.face([edge(i / n), edge((i + 1) / n), top((i + 1) / n), top(i / n)], "tiles")
                    a.face([top(i / n), top((i + 1) / n), edge((i + 1) / n), edge(i / n)], "wood_dark")
                    a.tube([edge((i + 0.5) / n) + Vector((0, 0, 0.02)), top((i + 0.5) / n) + Vector((0, 0, 0.04))], 0.045, "tiles", 6)
                a.tube([edge(0), top(0) + Vector((0, 0, 0.06))], 0.085, "p:black", 8)
        a.box((0, 0, level + rise), (half * 0.62, half * 0.62, 0.14), "p:black", 0.03)
    a.lathe([(0.2, 0), (0.28, 0.12), (0.1, 0.25), (0.18, 0.4), (0.06, 0.55), (0.04, 0.95), (0, 0.97)], "p:brass", 12, (0, 0, z + 1.9))


def banyan_seat():
    a = Asset("banyan_seat", "bazaar", seed=74)
    n = 28
    for i in range(n):
        t0, t1 = i / n * TAU, (i + 1) / n * TAU
        p = lambda t, r, z: (math.cos(t) * r, math.sin(t) * r, z)
        for r0, r1, z0, z1, mat in ((2.2, 2.75, 0.0, 0.42, "brick"), (1.6, 2.9, 0.42, 0.52, "concrete")):
            a.quad(p(t0, r1, z0), p(t1, r1, z0), p(t1, r1, z1), p(t0, r1, z1), mat)
            a.quad(p(t0, r0, z1), p(t0, r1, z1), p(t1, r1, z1), p(t1, r0, z1), mat)
            a.quad(p(t1, r0, z0), p(t0, r0, z0), p(t0, r0, z1), p(t1, r0, z1), mat)
        mid = (t0 + t1) / 2
        a.collider((math.cos(mid) * 2.25, math.sin(mid) * 2.25, 0.26), (1.3, 2.25 * (t1 - t0) + 0.04, 0.52), mid)
    a.lathe([(2.2, 0.0), (2.2, 0.3), (0, 0.36)], "mud", n)
    a.export()


def wheel(a, x, y, r, tyre=0.035, spokes=14):
    """In the x-z plane, centred at (x, y, r)."""
    ring = lambda rr: [(x + math.cos(i / 24 * TAU) * rr, y, r + math.sin(i / 24 * TAU) * rr) for i in range(25)]
    a.tube(ring(r - tyre), tyre, "p:rubber", 8, False)
    a.tube(ring(r - tyre * 2.2), 0.012, "p:steel", 6, False)
    for i in range(spokes):
        t = i / spokes * TAU
        a.tube([(x, y, r), (x + math.cos(t) * (r - tyre * 2.2), y, r + math.sin(t) * (r - tyre * 2.2))], 0.004, "p:steel", 3, False)
    a.tube([(x, y - 0.07, r), (x, y + 0.07, r)], 0.035, "p:red", 10)


def rickshaw(name, back):
    """A cycle rickshaw, laid out with its front at -x and turned to face -y."""
    a = Asset(name, "bazaar", seed=75)
    a.push((0, 0, 0), math.pi / 2)
    rear, front = 0.6, -1.05
    for y in (-0.55, 0.55):
        wheel(a, rear, y, 0.36)
        a.tube([(rear + math.cos(t) * 0.42, y, 0.36 + math.sin(t) * 0.42) for t in (math.pi * i / 10 for i in range(11))], 0.028, "p:red", 8)
        a.tube([(rear + math.cos(t) * 0.45, y * 1.03, 0.36 + math.sin(t) * 0.45) for t in (math.pi * i / 10 for i in range(11))], 0.012, "p:yellow", 6)
    wheel(a, front, 0, 0.36)
    a.tube([(rear, -0.55, 0.36), (rear, 0.55, 0.36)], 0.025, "p:iron", 8)
    for p, q in (((front, 0, 0.36), (front + 0.22, 0, 1.0)), ((front + 0.22, 0, 1.0), (front + 0.2, 0, 1.14)), ((front + 0.22, 0, 0.92), (-0.1, 0, 0.42)),
                 ((-0.1, 0, 0.42), (rear, 0, 0.36)), ((-0.1, 0, 0.42), (-0.22, 0, 0.9)), ((-0.22, 0, 0.9), (front + 0.22, 0, 0.94)), ((-0.1, 0, 0.42), (0.35, 0, 0.66))):
        a.tube([p, q], 0.028, "p:dark_green", 8)
    for y in (-0.05, 0.05):
        a.tube([(front, y, 0.36), (front + 0.2, y, 0.9)], 0.018, "p:steel", 8)
    a.tube([(front + 0.3, -0.33, 1.14), (front + 0.18, -0.2, 1.18), (front + 0.2, 0.2, 1.18), (front + 0.3, 0.33, 1.14)], 0.016, "p:steel", 8)
    a.ball((front + 0.18, -0.09, 1.23), 0.035, "p:brass", 10, 0.7)
    a.box((-0.22, 0, 0.95), (0.27, 0.19, 0.07), "p:black", 0.03)
    a.tube([(-0.1 + math.cos(t / 12 * TAU) * 0.1, 0.09, 0.42 + math.sin(t / 12 * TAU) * 0.1) for t in range(13)], 0.012, "p:steel", 6)
    a.box((-0.1, 0.17, 0.32), (0.09, 0.1, 0.03), "p:rubber")
    # the passenger seat, foot board and painted back
    a.box((0.55, 0, 0.82), (0.55, 0.95, 0.14), "p:red", 0.05)
    a.box((0.55, 0, 0.71), (0.6, 0.98, 0.1), "p:dark_green", 0.02)
    a.box((0.84, 0, 1.12), (0.1, 0.95, 0.52), "p:red", 0.045, roll=0.12)
    a.box((0.16, 0, 0.5), (0.34, 0.8, 0.035), "p:steel", 0.008)
    for y in (-0.48, 0.48):
        a.tube([(0.28, y, 0.78), (0.3, y, 1.0), (0.66, y, 1.06), (0.88, y, 1.02)], 0.022, "p:steel", 8)
        a.box((0.62, y, 0.62), (0.6, 0.035, 0.22), "p:yellow", 0.01)
        a.box((0.62, y * 1.04, 0.62), (0.5, 0.012, 0.13), "p:blue", 0.004)
        for i in range(6):
            a.ball((0.36 + i * 0.1, y * 1.06, 0.73), 0.025, ["p:red", "p:white"][i % 2], 8)
    a.box((0.92, 0, 0.8), (0.04, 1.02, 0.66), "p:brass", 0.01)
    with a.push((0.945, 0, 0.8), math.pi / 2):
        picture(a, back, -0.48, 0.48, 0, -0.31, 0.31)
    # the folding hood
    n, m = 10, 8
    def hood(i, j, lift=0.0):
        t = math.radians(5) + math.radians(118) * j / m
        y = -0.53 + 1.06 * i / n
        rr = 0.62 + lift - 0.015 * math.sin(j / m * math.pi * 4) ** 2
        return Vector((0.62 + math.cos(t) * rr, y, 1.18 + math.sin(t) * rr * 0.95))
    for i in range(n):
        for j in range(m):
            st = [(i / n, j / m), ((i + 1) / n, j / m), ((i + 1) / n, (j + 1) / m), (i / n, (j + 1) / m)]
            a.face([hood(i, j), hood(i + 1, j), hood(i + 1, j + 1), hood(i, j + 1)], "rickshaw_hood", st, True)
            a.face([hood(i, j + 1, -0.012), hood(i + 1, j + 1, -0.012), hood(i + 1, j, -0.012), hood(i, j, -0.012)], "p:maroon", smooth=True)
    for j in (0, 3, 6, m):
        a.tube([hood(i, j, 0.012) for i in range(n + 1)], 0.014, "p:iron", 6)
        for i in (0, n):
            a.tube([(0.62, hood(i, j).y, 1.14), hood(i, j)], 0.009, "p:steel", 5)
    for i in range(14):  # tassels on the hood's front edge
        p = hood(i * n / 14 + 0.3, m)
        a.tube([p, p - Vector((0, 0, 0.11))], 0.008, ["p:yellow", "p:red", "p:sky"][i % 3], 4)
    for i, mat in enumerate(("p:red", "p:yellow", "p:pink", "p:white")):  # plastic flowers
        for k in range(6):
            a.ball((front + 0.2 + math.cos(k) * 0.035, -0.15 + i * 0.1 + math.sin(k) * 0.035, 1.08), 0.022, mat, 6)
    a.collider((0.55, 0, 0.75), (0.8, 1.15, 1.4))
    a.collider((-0.55, 0, 0.6), (1.2, 0.35, 1.2))
    a.pop()
    a.export()


def cng():
    a = Asset("cng", "bazaar", seed=76)  # front towards -y
    for x in (-0.6, 0.6):
        with a.push((0, 0, 0), math.pi / 2):
            wheel(a, 0.65, -x, 0.24, 0.065, 8)
    with a.push((0, 0, 0), math.pi / 2):
        wheel(a, -0.95, 0, 0.24, 0.065, 8)
    a.box((0, 0.2, 0.46), (1.3, 1.75, 0.14), "p:dark_green", 0.04)
    a.box((0, 0.92, 0.82), (1.32, 0.4, 0.68), "p:green", 0.14)
    a.box((0, -0.85, 0.68), (0.66, 0.34, 0.55), "p:green", 0.15)
    a.box((0, -0.62, 0.86), (1.18, 0.1, 0.36), "p:green", 0.04)
    a.lathe([(0, 0), (0.085, 0.01), (0.07, 0.07), (0, 0.075)], "glow_bulb", 14, (0, -1.02, 0.78))
    for x in (-0.62, 0.62):
        for y in (-0.64, 0.12, 1.02):
            a.tube([(x, y, 0.55), (x * 0.99, y * 0.98, 1.66)], 0.028, "p:green", 8)
        a.box((x, 0.6, 0.72), (0.05, 0.72, 0.42), "p:green", 0.02)
        a.box((x * 1.03, 0.6, 0.83), (0.012, 0.74, 0.06), "p:yellow", 0.003)
        for i in range(6):  # the barred window of the passenger cage
            a.tube([(x, 0.2 + i * 0.14, 0.93), (x, 0.2 + i * 0.14, 1.62)], 0.008, "p:steel", 5)
        a.tube([(x, -0.64, 1.02), (x * 1.18, -0.72, 1.2)], 0.008, "p:iron", 5)
        a.box((x * 1.18, -0.72, 1.24), (0.06, 0.02, 0.1), "p:mirror", 0.008)
    a.box((0, 0.2, 1.74), (1.34, 1.86, 0.16), "p:dark_green", 0.07)
    a.box((0, 0.2, 1.84), (1.1, 1.55, 0.07), "p:yellow", 0.03)
    a.box((0, -0.66, 1.32), (1.2, 0.012, 0.56), "p:glass", 0.003)
    a.box((0, -0.67, 1.04), (1.26, 0.035, 0.05), "p:black")
    a.tube([(-0.2, -0.675, 1.07), (0.15, -0.675, 1.4)], 0.008, "p:black", 4)
    a.box((0, 0.78, 0.82), (1.1, 0.42, 0.16), "p:red", 0.06)
    a.box((0, -0.18, 0.78), (0.44, 0.38, 0.13), "p:black", 0.05)
    a.tube([(0, -0.62, 0.8), (0, -0.45, 1.05), (-0.25, -0.42, 1.08), (0.25, -0.42, 1.08)], 0.018, "p:iron", 6)
    a.box((0, 1.13, 1.3), (1.2, 0.035, 0.6), "p:green", 0.012)
    with a.push((0, 1.155, 1.3), math.pi):
        picture(a, "signs", -0.55, 0.55, 0, -0.15, 0.14, SIGN("art_cng"))
    with a.push((0, 1.125, 0.6), math.pi):
        picture(a, "signs", -0.28, 0.28, 0, -0.07, 0.07, SIGN("plate"))
    picture(a, "signs", -0.24, 0.24, -1.03, 0.45, 0.57, SIGN("plate"))
    for x in (-0.55, 0.55):
        a.box((x, 1.13, 0.72), (0.12, 0.03, 0.09), "glow_red", 0.01)
    a.collider((0, 0.1, 0.95), (1.4, 2.2, 1.8))
    a.export()


def games():
    a = Asset("carrom_table", "bazaar", seed=77)
    for x in (-0.36, 0.36):
        for y in (-0.36, 0.36):
            a.box((x, y, 0.35), (0.07, 0.07, 0.7), "wood_dark")
    a.box((0, 0, 0.71), (0.96, 0.96, 0.03), "wood")
    a.quad((-0.45, -0.45, 0.728), (0.45, -0.45, 0.728), (0.45, 0.45, 0.728), (-0.45, 0.45, 0.728), "signs", 0, SIGN("carrom"))
    for k in range(4):
        with a.push((0, 0, 0), k * math.pi / 2):
            a.box((0, -0.48, 0.745), (1.02, 0.065, 0.06), "wood_dark", 0.012)
    for i in range(9):
        a.lathe([(0.022, 0), (0.022, 0.012), (0, 0.012)], "p:black" if i % 2 else "p:white", 12, (math.cos(i * 0.7) * 0.05 * (i > 0), math.sin(i * 0.7) * 0.05 * (i > 0), 0.73))
    a.lathe([(0.032, 0), (0.03, 0.012), (0, 0.012)], "p:sky", 14, (0.05, -0.27, 0.73))
    a.collider((0, 0, 0.39), (1.02, 1.02, 0.78))
    for k in range(4):
        with a.push((0, 0, 0), k * math.pi / 2):
            a.lathe([(0.17, 0), (0.16, 0.04), (0.05, 0.08), (0.05, 0.38), (0.19, 0.42), (0.18, 0.46), (0, 0.47)], "p:wood", 14, (0, -0.95, 0))
    a.export()

    a = Asset("ludo_table", "bazaar", seed=78)
    a.lathe([(0.3, 0), (0.07, 0.06), (0.06, 0.6), (0.2, 0.66)], "p:dark_wood", 14)
    a.box((0, 0, 0.68), (0.92, 0.92, 0.04), "wood", 0.012)
    a.quad((-0.42, -0.42, 0.703), (0.42, -0.42, 0.703), (0.42, 0.42, 0.703), (-0.42, 0.42, 0.703), "signs", 0, SIGN("ludo"))
    for k, mat in enumerate(("p:red", "p:green", "p:yellow", "p:blue")):
        for i in range(2):
            with a.push((0, 0, 0), k * math.pi / 2):
                a.lathe([(0.022, 0), (0.008, 0.028), (0.016, 0.042), (0, 0.055)], mat, 10, (-0.24 + i * 0.07, -0.24, 0.7))
    a.box((0.04, 0.02, 0.73), (0.05, 0.05, 0.05), "p:white", 0.012, yaw=0.5)
    a.collider((0, 0, 0.35), (0.92, 0.92, 0.72))
    for k in (0, 2):
        with a.push((0, 0, 0), k * math.pi / 2):
            bench(a, (0, -0.8, 0), 0.9)
    a.export()

    a = Asset("notice_board", "bazaar", seed=79)
    for x in (-1.15, 1.15):
        a.box((x, 0, 1.2), (0.12, 0.12, 2.4), "wood_dark", col=True)
    a.box((0, 0.02, 1.5), (2.3, 0.08, 1.55), "wood")
    picture(a, "signs", -1.05, 1.05, -0.03, 0.8, 2.2, SIGN("notice"))
    for y, z in ((-0.42, 2.34), (0.42, 2.34)):
        a.card((-1.35, y, z), (1.35, y, z), (1.35, 0, 2.62), (-1.35, 0, 2.62), "tin_red", cell=0.5)
    a.box((0, -0.06, 2.3), (0.9, 0.05, 0.05), "glow_bulb")
    a.collider((0, 0, 1.4), (2.3, 0.15, 1.7))
    a.export()

    a = Asset("bench_park", "bazaar", seed=80)
    for i in range(4):
        a.box((0, -0.18 + i * 0.12, 0.45), (1.8, 0.1, 0.045), "wood")
    for i in range(3):
        a.box((0, 0.3 + i * 0.015, 0.62 + i * 0.13), (1.8, 0.035, 0.1), "wood", pitch=-0.12)
    for x in (-0.82, 0.82):
        a.tube([(x, -0.24, 0), (x, -0.2, 0.44), (x, 0.24, 0.44), (x, 0.34, 0.95)], 0.028, "p:black", 8)
        a.tube([(x, 0.3, 0), (x, 0.22, 0.44)], 0.028, "p:black", 8)
        a.tube([(x, -0.2, 0.44), (x, -0.2, 0.65), (x, 0.26, 0.68)], 0.022, "p:black", 8)
    a.collider((0, 0.05, 0.25), (1.85, 0.55, 0.5))
    a.export()

    a = Asset("lamp_post", "bazaar", seed=81)
    a.lathe([(0.2, 0), (0.2, 0.12), (0.09, 0.3), (0.055, 3.0), (0.09, 3.05)], "p:black", 12)
    a.collider((0, 0, 1.5), (0.18, 0.18, 3.0))
    a.tube([(0, 0, 2.9), (0.35, 0, 3.1), (0.45, 0, 3.0)], 0.018, "p:black", 6)
    lantern(a, (0.45, 0, 2.95), "glow_paper", 1.3)
    a.light((0.45, 0, 2.6), (1.0, 0.72, 0.42), 1.3, 7.0, True)
    a.export()

    a = Asset("planter", "bazaar", seed=82)
    a.lathe([(0, 0), (0.24, 0), (0.36, 0.4), (0.39, 0.45), (0.33, 0.46), (0.31, 0.4), (0, 0.4)], "p:clay", 16)
    for i in range(120):
        t, r, h = a.rng.random() * TAU, a.rng.random() ** 0.5 * 0.36, 0.45 + a.rng.random() * 0.4
        base = Vector((math.cos(t) * r, math.sin(t) * r, h))
        side = Vector((-math.sin(t), math.cos(t), 0)) * 0.05
        tip = base + Vector((math.cos(t) * 0.14, math.sin(t) * 0.14, a.rng.uniform(-0.03, 0.09)))
        a.face([base - side, tip, base + side], "p:leaf")
        a.face([base + side, tip, base - side], "p:leaf")
        if i % 6 == 0:
            a.ball(tip, 0.04, "p:orange" if i % 12 else "p:red", 6)
    a.collider((0, 0, 0.3), (0.7, 0.7, 0.6))
    a.export()


def paving():
    a = Asset("bazaar_ground", "bazaar", seed=83)
    for i, (width, points) in enumerate(L.STREETS):
        ribbon(a, points, width, 0.035 + i * 0.002, "cobble")
    yard(a, 0, 0, L.SQUARE_RADIUS, L.SQUARE_RADIUS, 0.045, "cobble")
    for x0, x1, z in ((-66, -20, -8.5), (-66, -20, 8.5), (24, 60, -8.5), (24, 60, 8.5)):  # earth under the shop rows
        ribbon(a, [(x0, z), (x1, z)], 8.0, 0.02, "mud_path")
    # an alpana ring painted in the middle of the square
    for r, mat, dots in ((4.2, "p:white", 70), (3.5, "p:red", 44), (2.6, "p:white", 36)):
        for i in range(dots):
            t = i / dots * TAU
            a.lathe([(0.17 if i % 2 else 0.11, 0), (0, 0.004)], mat, 8, (math.cos(t) * r, math.sin(t) * r, 0.047))
    a.export()


def strings():
    a = Asset("strings", "bazaar", seed=84)
    for k, (start, end) in enumerate(L.STRINGS):
        s, e = Vector((start[0], -start[1], 4.55)), Vector((end[0], -end[1], 4.55))
        for p in (s, e):
            a.pole((p.x, p.y, 0), (p.x, p.y, 4.65), 0.055, "bamboo", 8)
            a.collider((p.x, p.y, 2.3), (0.11, 0.11, 4.6))
        at = lambda t: s.lerp(e, t) - Vector((0, 0, 0.45 * math.sin(math.pi * t)))
        a.tube([at(i / 20) for i in range(21)], 0.008, "p:black", 4, False)
        n = int((e - s).length / 0.95)
        for i in range(1, n):
            p = at(i / n)
            if k % 2 == 0:
                lantern(a, (p.x, p.y, p.z - 0.04), ["glow_red", "glow_paper"][i % 2], 0.75)
            else:
                a.ball((p.x, p.y, p.z - 0.09), 0.05, "glow_bulb", 8)
                a.ball((p.x, p.y, p.z - 0.04), 0.025, "p:black", 6)
                q = at((i + 0.5) / n)
                a.face([q + Vector((0, 0, 0)), q + Vector((0.11, 0, -0.2)), q + Vector((0.22, 0, 0))], ["p:red", "p:yellow", "p:sky", "p:green"][i % 4])
                a.face([q + Vector((0.22, 0, 0)), q + Vector((0.11, 0, -0.2)), q], ["p:red", "p:yellow", "p:sky", "p:green"][i % 4])
        if k % 2 == 0:
            mid = at(0.5)
            a.light((mid.x, mid.y, mid.z - 0.6), (1.0, 0.65, 0.4), 1.5, 9.0, True)
    a.export()


def stone_rail(a, start, end):
    s, e = Vector((*start, 0)), Vector((*end, 0))
    length = (e - s).length
    n = max(1, round(length / 1.8))
    yaw = math.atan2(e.y - s.y, e.x - s.x)
    for i in range(n + 1):
        p = s.lerp(e, i / n)
        a.box((p.x, p.y, 0.55), (0.24, 0.24, 1.1), "p:stone", 0.03)
        a.lathe([(0.15, 0), (0.17, 0.08), (0.07, 0.18), (0, 0.24)], "p:stone", 10, (p.x, p.y, 1.1))
    mid = (s + e) / 2
    for z in (0.5, 0.92):
        a.box((mid.x, mid.y, z), (length, 0.13, 0.11), "wood_dark", 0.02, yaw=yaw)
    a.collider((mid.x, mid.y, 0.6), (length, 0.2, 1.2), yaw)


def promenade():
    """Stone quays along the river, steps down to the water and a wooden jetty."""
    a = Asset("promenade", "bazaar", seed=85)
    edge, inner = L.QUAY_X, 93.0
    sz = -L.STEPS_Z
    for z0, z1 in L.QUAY_SPANS:
        y0, y1 = -z1, -z0
        mid, size = (y0 + y1) / 2, y1 - y0
        a.quad((inner, y0, 0.06), (edge, y0, 0.06), (edge, y1, 0.06), (inner, y1, 0.06), "cobble", 1.0)
        a.moss = 0.7
        a.box((edge - 0.25, mid, -3.5), (0.5, size, 7.0), "brick", 0.03)
        for y in (y0 + 0.2, y1 - 0.2):
            a.box(((edge + inner) / 2 + 4, y, -3.5), (edge - inner - 8, 0.4, 7.0), "brick", 0.03)
        a.moss = 0.0
        a.box((edge - 0.2, mid, 0.04), (0.7, size + 0.1, 0.14), "concrete", 0.03)
        a.collider(((edge + inner) / 2, mid, -0.24), (edge - inner, size, 0.6))
        gap = (sz - 2.0, sz + 2.0)
        if y0 < sz < y1:
            stone_rail(a, (edge - 0.2, y0), (edge - 0.2, gap[0]))
            stone_rail(a, (edge - 0.2, gap[1]), (edge - 0.2, y1))
        else:
            stone_rail(a, (edge - 0.2, y0), (edge - 0.2, y1))
        for y in (y0, y1):
            if abs(y) > 8:  # the outer ends; the road side stays open
                stone_rail(a, (inner + 2, y), (edge - 0.5, y))
    # the steps of the ghat
    n, rise, run = 24, (-L.WATER - 0.45) / 24, 0.34
    a.moss = 0.8
    for i in range(n):
        x, z = edge + i * run, -i * rise
        a.box((x + run / 2, sz, z - 0.6), (run + 0.02, 3.8, 1.15), "brick", 0.02)
        a.box((x + run / 2, sz, z - 0.035), (run + 0.05, 3.84, 0.055), "concrete", 0.015)
    low, foot = -n * rise, edge + n * run
    for s in (-2.1, 2.1):
        a.box(((edge + foot) / 2, sz + s, low / 2 - 1.2), (math.hypot(foot - edge, low) + 0.3, 0.36, 2.4), "brick", 0.03, roll=math.atan2(-low, foot - edge))
    a.moss = 0.0
    a.ramp((foot, sz, low), (edge - 0.05, sz, 0.05), 3.8)
    end = foot + 9.0
    for i in range(int((end - foot) / 0.26)):
        a.box((foot + 0.13 + i * 0.26, sz, low - 0.035 + a.rng.uniform(-0.008, 0.008)), (0.24, 3.2, 0.06), "wood", 0.008)
    a.collider(((foot + end) / 2, sz, low - 0.11), (end - foot, 3.2, 0.2))
    for x in (foot + 0.3, foot + 3, foot + 6, end - 0.15):
        for y in (sz - 1.5, sz + 1.5):
            a.pole((x, y, -7.0), (x, y, low + 0.55), 0.12, "wood_dark", 10)
        a.box((x, sz, low - 0.16), (0.2, 3.2, 0.16), "wood_dark")
    for y in (sz - 1.5, sz + 1.5):
        a.tube([(foot + 0.3 + i * (end - foot - 0.45) / 12, y, low + 0.45 - 0.09 * (i % 4 != 0)) for i in range(13)], 0.03, "p:rope", 6)
    a.spot("Seat_jetty", (end - 0.5, sz, low))
    a.export()


def build():
    gate()
    stage()
    clock_tower()
    banyan_seat()
    rickshaw("rickshaw", "rickshaw_back_1")
    rickshaw("rickshaw_b", "rickshaw_back_2")
    cng()
    games()
    paving()
    strings()
    promenade()
