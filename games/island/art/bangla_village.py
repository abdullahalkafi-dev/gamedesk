"""The village's larger buildings, its yard things and the water side."""
import math
from mathutils import Vector

from bangla_common import sign_uv as SIGN
from bangla_lib import Asset, TAU
import bangla_parts as P
import bangla_layout as L
from bangla_houses import PLINTH, WALL, kolshi, bench


def sides(w, d, cx=0.0, cy=0.0):
    """The four walls of a footprint, front first, each running counter-clockwise."""
    a, b, c, e = (cx - w / 2, cy - d / 2), (cx + w / 2, cy - d / 2), (cx + w / 2, cy + d / 2), (cx - w / 2, cy + d / 2)
    return ((a, b, 0.0), (b, c, math.pi / 2), (c, e, math.pi), (e, a, -math.pi / 2))


def windows(a, start, end, yaw, holes, z, thick, **kw):
    along = Vector((end[0] - start[0], end[1] - start[1], 0)).normalized()
    out = along.cross(Vector((0, 0, 1)))
    for u0, u1, v0, v1 in holes:
        if v0 > 0.1:
            p = Vector((*start, 0)) + along * ((u0 + u1) / 2) + out * (thick / 2)
            P.window(a, (p.x, p.y, yaw), z + v0, u1 - u0, v1 - v0, **kw)


def brick_house():
    a = Asset("house_brick", seed=21)
    w, d, z, h = 7.2, 5.0, 0.5, 3.0
    a.moss = 0.55
    P.plinth(a, -w / 2 - 0.3, w / 2 + 0.3, -d / 2 - 1.5, d / 2 + 0.3, z, "brick", 0.02)
    P.steps(a, 0, -d / 2 - 1.5, z, 1.8, "concrete")
    front = [(w / 2 - 0.6, w / 2 + 0.6, 0, 2.3), (0.8, 1.8, 0.8, 2.1), (w - 1.8, w - 0.8, 0.8, 2.1)]
    side = [(d / 2 - 0.5, d / 2 + 0.5, 0.8, 2.1)]
    back = [(1.5, 2.4, 0.9, 2.0), (4.8, 5.7, 0.9, 2.0)]
    for (start, end, yaw), holes in zip(sides(w, d), (front, side, back, side)):
        a.moss = 0.35
        P.wall(a, start, end, z, h, "brick_old", "plaster_white", holes, 0.26)
        windows(a, start, end, yaw, holes, z, 0.26, shutter="wood_green")
        for u0, u1, v0, v1 in holes:  # a shallow brick arch over every opening
            P.arch_trim(a, start, end, z, u0 - 0.06, u1 + 0.06, v1 - 0.02, 0.2, 0.15, "brick", 0.055)
    a.moss = 0.3
    P.door_frame(a, (0, -d / 2 - 0.1, 0), z, 1.12, 2.16)
    a.door((-0.55, -d / 2 + 0.02, z), 0, "door_wood")
    for x in (-w / 2, w / 2):
        for y in (-d / 2, d / 2):
            a.box((x, y, z + h / 2), (0.36, 0.36, h), "brick", 0.02)
    for (start, end, yaw) in sides(w + 0.3, d + 0.3):  # cornice and low parapet
        mid = ((start[0] + end[0]) / 2, (start[1] + end[1]) / 2)
        length = math.hypot(end[0] - start[0], end[1] - start[1])
        a.box((*mid, z + h + 0.06), (length + 0.16, 0.16, 0.14), "brick", 0.02, yaw=yaw)
    a.quad((-w / 2, d / 2, z + h), (w / 2, d / 2, z + h), (w / 2, -d / 2, z + h), (-w / 2, -d / 2, z + h), "plaster_white")
    P.gable_roof(a, w, d, z + h + 0.12, 1.1, 0.35, "tin_rust", "brick_old", curve=0.05)
    for x in (-2.6, -0.95, 0.95, 2.6):  # veranda pillars
        a.lathe([(0.17, 0), (0.17, 0.12), (0.12, 0.18), (0.1, 2.0), (0.13, 2.12), (0.16, 2.2)], "brick_old", 10, (x, -d / 2 - 1.3, z), False)
        a.collider((x, -d / 2 - 1.3, z + 1.1), (0.28, 0.28, 2.2))
    a.box((0, -d / 2 - 1.3, z + 2.27), (w + 0.4, 0.2, 0.16), "wood_dark")
    P.shed_roof(a, -w / 2 - 0.45, w / 2 + 0.45, -d / 2 - 1.75, -d / 2 - 0.1, z + 2.32, z + 2.82, "tin_rust", None)
    for i in range(34):  # fallen bricks and plaster beside the house
        a.box((-w / 2 - 0.55 - a.rng.random() * 0.8, a.rng.uniform(-1.6, 1.8), 0.03 + a.rng.random() * 0.06), (0.22, 0.11, 0.07), "brick", 0.008,
              yaw=a.rng.random() * TAU, roll=a.rng.uniform(-0.3, 0.3))
    a.moss = 0.0
    a.light((0, 0, z + 2.5), energy=1.1, reach=6.0)
    a.ball((0, 0, z + 2.7), 0.05, "glow_bulb")
    a.export()


def railing(a, start, end, z, height, mat="p:white"):
    s, e = Vector((*start, z)), Vector((*end, z))
    n = max(2, round((e - s).length / 0.22))
    for i in range(n + 1):
        p = s.lerp(e, i / n)
        a.lathe([(0.028, 0), (0.05, height * 0.28), (0.022, height * 0.55), (0.032, height - 0.05)], mat, 6, p)
    a.box(((s.x + e.x) / 2, (s.y + e.y) / 2, z + height), ((e - s).length + 0.08, 0.11, 0.08), mat, 0.02, yaw=math.atan2(e.y - s.y, e.x - s.x))
    a.collider(((s.x + e.x) / 2, (s.y + e.y) / 2, z + height / 2), ((e - s).length, 0.1, height), math.atan2(e.y - s.y, e.x - s.x))


def pucca_house():
    a = Asset("house_pucca", seed=22)
    w, d, z, h = 8.0, 6.0, 0.45, 3.0
    P.plinth(a, -w / 2 - 0.3, w / 2 + 0.3, -d / 2 - 1.3, d / 2 + 0.3, z, "concrete", 0.0)
    P.steps(a, -1.6, -d / 2 - 1.3, z, 1.8, "concrete")
    front = [(1.8, 3.0, 0, 2.25), (4.6, 5.8, 0.85, 2.1), (6.3, 7.4, 0.85, 2.1)]
    side = [(1.0, 2.2, 0.85, 2.1), (3.8, 5.0, 0.85, 2.1)]
    back = [(1.2, 2.4, 0.9, 2.0), (5.4, 6.6, 0.9, 2.0)]
    for (start, end, yaw), holes in zip(sides(w, d), (front, side, back, side)):
        P.wall(a, start, end, z, h, "plaster_cream", "plaster_white", holes, 0.22)
        windows(a, start, end, yaw, holes, z, 0.22, shutter="wood_blue", frame="p:white")
        P.wall(a, start, end, z + h + 0.14, 2.9, "plaster_cream", None, (), 0.22)
        upper = [(u0, u1, 0.75, 1.95) for u0, u1, v0, v1 in holes]
        windows(a, start, end, yaw, upper, z + h + 0.14, 0.22, shutter="wood_blue", frame="p:white", glow=True)
    P.door_frame(a, (-1.6, -d / 2 - 0.08, 0), z, 1.12, 2.16, "p:maroon")
    a.door((-2.15, -d / 2 + 0.02, z), 0, "door_wood")
    for level in (z + h + 0.07, z + h * 2 + 0.11):
        a.box((0, -0.65 if level < 5 else 0, level), (w + 0.4, d + (1.7 if level < 5 else 0.4), 0.14), "plaster_pink", 0.02, col=True)
    top = z + h * 2 + 0.18
    for (start, end, yaw) in sides(w + 0.2, d + 0.2):
        railing(a, start, end, top, 0.75)
    upper_floor = z + h + 0.14
    for start, end in (((-w / 2, -d / 2 - 1.4), (w / 2, -d / 2 - 1.4)), ((w / 2, -d / 2 - 1.4), (w / 2, -d / 2)), ((-w / 2, -d / 2), (-w / 2, -d / 2 - 1.4))):
        railing(a, start, end, upper_floor, 0.9, "p:teal")
    for x in (-w / 2 + 0.15, -0.55, 1.4, w / 2 - 0.15):  # ground floor pillars carry the balcony
        a.box((x, -d / 2 - 1.2, z + h / 2), (0.22, 0.22, h), "plaster_pink", 0.025, col=True)
        a.pole((x, -d / 2 - 1.3, upper_floor), (x, -d / 2 - 1.3, upper_floor + 0.9), 0.04, "p:teal", 6)
    for x in (2.2, 3.3):  # washing on the balcony rail
        a.cloth((x, -d / 2 - 1.47, upper_floor + 0.93), (x + 0.8, -d / 2 - 1.47, upper_floor + 0.93), 0.7, ["p:magenta", "p:sky"][int(x) % 2], 2, 0.02, 8, 3)
    for x in (2.0, 3.2):  # water tank on its stand
        for y in (1.0, 2.2):
            a.box((x, y, top + 0.4), (0.18, 0.18, 0.8), "concrete")
    a.box((2.6, 1.6, top + 0.86), (1.6, 1.6, 0.14), "concrete")
    a.lathe([(0, 0), (0.68, 0), (0.7, 0.3), (0.66, 0.34), (0.7, 0.38), (0.7, 0.72), (0.66, 0.76), (0.7, 0.8), (0.68, 1.1), (0.3, 1.25), (0.22, 1.27), (0.22, 1.34), (0, 1.35)],
            "p:black", 24, (2.6, 1.6, top + 0.93))
    a.tube([(3.3, 1.6, top + 1.1), (w / 2 + 0.16, 1.6, top + 0.3), (w / 2 + 0.16, 1.6, z)], 0.035, "p:grey", 8)
    a.box((-2.6, 2.0, top + 1.05), (2.2, 1.8, 2.1), "plaster_cream", 0.02, col=True)  # stair room
    a.box((-2.6, 2.0, top + 2.18), (2.5, 2.1, 0.14), "plaster_pink", 0.02)
    a.box((-2.6, 1.09, top + 0.95), (0.9, 0.05, 1.8), "wood_blue")
    a.light((0, 0, z + 2.6), energy=1.2, reach=6.5)
    a.ball((0, 0, z + 2.85), 0.06, "glow_bulb")
    a.box((w / 2 - 0.6, -d / 2 - 0.16, z + 2.6), (1.1, 0.09, 0.05), "glow_bulb")
    a.light((w / 2 - 0.6, -d / 2 - 0.45, z + 2.55), (0.85, 0.92, 1.0), 1.0, 6.0, True)
    a.export()


def chula(a, pos, yaw=0.0):
    """A two-mouth clay stove with its pots, burning."""
    with a.push(pos, yaw):
        a.prism([(-0.55, -0.3), (0.55, -0.3), (0.55, 0.3), (-0.55, 0.3)], 0.0, 0.34, "mud", wobble=0.03, bevel=0.06, col=True)
        for x in (-0.26, 0.26):
            a.box((x, -0.305, 0.14), (0.2, 0.04, 0.17), "p:soot", 0.02)
            a.ball((x, -0.3, 0.1), 0.045, "glow_red", 6, 0.6)
            a.lathe([(0.16, 0), (0.18, 0.02), (0.13, 0.04)], "p:soot", 12, (x, 0, 0.34))
        a.lathe([(0, 0), (0.12, 0), (0.2, 0.09), (0.19, 0.2), (0.12, 0.24), (0.14, 0.27), (0.1, 0.27)], "p:soot", 14, (-0.26, 0, 0.36))
        a.lathe([(0, 0), (0.15, 0.01), (0.22, 0.09), (0.235, 0.1), (0.2, 0.1), (0.04, 0.14), (0.03, 0.18), (0, 0.18)], "p:steel", 14, (0.26, 0, 0.36))
        for i in range(7):
            x = a.rng.uniform(-0.5, 0.5)
            a.pole((x, -0.42 - a.rng.random() * 0.2, 0.03), (x + a.rng.uniform(-0.25, 0.25), -0.8, 0.03 + a.rng.random() * 0.05), 0.022, "p:tan", 5)


def kitchen():
    a = Asset("kitchen", seed=23)
    w, d, z, h = 3.6, 2.8, 0.25, 2.0
    P.plinth(a, -w / 2 - 0.2, w / 2 + 0.2, -d / 2 - 0.2, d / 2 + 0.2, z)
    P.steps(a, 0, -d / 2 - 0.2, z, 1.2, count=1)
    for (start, end, yaw), holes in zip(sides(w, d), (None, [(1.0, 1.8, 0.9, 1.6)], [], [])):
        if holes is not None:
            P.wall(a, start, end, z, h, "bera", "bera", holes, 0.06)
    for x in (-w / 2, w / 2):
        for y in (-d / 2, d / 2):
            P.post(a, x, y, z, z + h + 0.05, radius=0.06)
    P.gable_roof(a, w, d, z + h, 0.8, 0.4, "tin_rust", "bera", None, 0.08)
    chula(a, (0.7, 0.8, z))
    for i in range(3):
        kolshi(a, (-1.45 + i * 0.4, 1.05, z), 0.9, "p:clay" if i else "p:brass")
    a.box((-1.4, 0.0, z + 0.55), (0.5, 0.9, 0.04), "wood")
    a.box((-1.4, 0.0, z + 0.27), (0.4, 0.8, 0.5), "bera", col=True)
    for i in range(3):
        a.lathe([(0, 0), (0.09, 0), (0.13, 0.08), (0.12, 0.09), (0.085, 0.012), (0, 0.012)], "p:steel", 12, (-1.4, -0.3 + i * 0.28, z + 0.57))
    a.export()


def mosque():
    a = Asset("mosque", seed=24)
    w, d, z, h = 10.0, 7.6, 0.6, 3.6
    P.plinth(a, -w / 2 - 0.4, w / 2 + 0.4, -d / 2 - 2.4, d / 2 + 0.4, z, "concrete", 0.0)
    P.steps(a, 0, -d / 2 - 2.4, z, 4.0, "concrete", 3)
    arches = [(1.0, 2.6, 0, 2.95), (4.2, 5.8, 0, 2.95), (7.4, 9.0, 0, 2.95)]
    side = [(1.2, 2.3, 0.8, 2.6), (3.25, 4.35, 0.8, 2.6), (5.3, 6.4, 0.8, 2.6)]
    for (start, end, yaw), holes in zip(sides(w, d), (arches, side, [], side)):
        P.wall(a, start, end, z, h, "plaster_white", "plaster_white", holes, 0.3)
        for u0, u1, v0, v1 in holes:
            spring = v1 - 0.65
            P.arch(a, start, end, z, u0, u1, spring, 0.65, 0.3, "plaster_white")
            for off in (0.17, -0.17):
                P.arch_trim(a, start, end, z, u0, u1, spring, 0.65, off, "p:green", 0.05)
        windows(a, start, end, yaw, [(u0, u1, v0, v1 - 0.65) for u0, u1, v0, v1 in holes], z, 0.3, shutter="wood_green", frame="p:green", grill="p:green", swing=False)
    for (start, end, yaw) in sides(w + 0.3, d + 0.3):
        mid = ((start[0] + end[0]) / 2, (start[1] + end[1]) / 2)
        length = math.hypot(end[0] - start[0], end[1] - start[1])
        a.box((*mid, z + h + 0.09), (length + 0.3, 0.3, 0.18), "p:green", 0.03, yaw=yaw)
        a.box((*mid, z + h + 0.45), (length, 0.14, 0.55), "plaster_white", 0.02, yaw=yaw)
        n = int(length / 0.55)
        along = Vector((end[0] - start[0], end[1] - start[1], 0)) / length
        for i in range(n):
            p = Vector((*start, 0)) + along * (length * (i + 0.5) / n)
            a.lathe([(0.13, 0), (0.15, 0.1), (0.08, 0.2), (0, 0.3)], "p:green", 8, (p.x, p.y, z + h + 0.7))
    a.box((0, 0, z + h + 0.08), (w, d, 0.14), "concrete", col=True)

    def dome(x, y, base, r, drum):
        a.lathe([(r * 1.02, 0), (r * 1.02, drum), (r * 1.1, drum), (r * 1.1, drum + 0.08), (r * 0.96, drum + 0.09)], "plaster_white", 24, (x, y, base), False)
        prof = [(r * math.cos(t) * (1 + 0.12 * math.sin(2 * t)), drum + 0.09 + r * 1.05 * math.sin(t)) for t in (math.pi / 2 * i / 10 for i in range(10))]
        a.lathe(prof + [(0, drum + 0.09 + r * 1.1)], "p:green", 24, (x, y, base))
        top = base + drum + 0.09 + r * 1.08
        a.lathe([(0.1 * r, 0), (0.18 * r, 0.1 * r), (0.05 * r, 0.2 * r), (0.11 * r, 0.3 * r), (0.02, 0.42 * r), (0.015, 0.75 * r), (0, 0.76 * r)], "p:brass", 10, (x, y, top))

    dome(0, 0.4, z + h + 0.15, 2.3, 0.75)
    for x in (-w / 2 + 1.0, w / 2 - 1.0):
        for y in (-d / 2 + 0.9, d / 2 - 0.9):
            dome(x, y, z + h + 0.15, 0.7, 0.45)
    mx, my = w / 2 + 1.5, -d / 2 + 0.4
    a.lathe([(0.95, 0), (0.95, 0.9), (0.72, 1.0), (0.66, 7.4), (0.72, 7.5), (1.15, 7.8), (1.15, 7.95), (0.5, 7.95), (0.46, 10.2), (0.55, 10.3), (0.75, 10.5), (0.75, 10.6), (0.42, 10.65)],
            "plaster_white", 8, (mx, my, 0), False)
    for k in (2.4, 4.4, 6.4, 9.0):
        a.lathe([(0.75 if k < 7 else 0.55, 0), (0.77 if k < 7 else 0.57, 0.08), (0.72 if k < 7 else 0.52, 0.16)], "p:green", 8, (mx, my, k), False)
    for i in range(16):
        t = i / 16 * TAU
        a.pole((mx + math.cos(t) * 1.05, my + math.sin(t) * 1.05, 7.95), (mx + math.cos(t) * 1.05, my + math.sin(t) * 1.05, 8.55), 0.03, "p:green", 6)
    a.tube([(mx + math.cos(i / 24 * TAU) * 1.05, my + math.sin(i / 24 * TAU) * 1.05, 8.55) for i in range(25)], 0.045, "p:green", 6, False)
    dome(mx, my, 10.55, 0.55, 0.3)
    for t in (0.6, 2.4, 4.4):  # loudspeakers
        with a.push((mx + math.cos(t) * 0.55, my + math.sin(t) * 0.55, 9.6), t - math.pi / 2):
            with a.push((0, 0.1, 0), 0, -math.pi / 2):
                a.lathe([(0.08, 0), (0.12, 0.15), (0.26, 0.4), (0.24, 0.41), (0.09, 0.2)], "p:grey", 14)
    a.collider((mx, my, 3.9), (1.5, 1.5, 7.8))
    a.quad((-1.9, -d / 2 - 0.17, z + h - 0.62), (1.9, -d / 2 - 0.17, z + h - 0.62), (1.9, -d / 2 - 0.17, z + h - 0.05), (-1.9, -d / 2 - 0.17, z + h - 0.05), "signs", 0, SIGN("mosque"))
    for i in range(5):  # prayer mats
        for j in range(3):
            a.box((-3.6 + i * 1.8, -1.9 + j * 1.9, z + 0.012), (1.6, 0.7, 0.014), "p:dark_green" if (i + j) % 2 else "p:maroon", 0.003)
    # ablution drum with taps and a shoe rack at the steps
    a.box((-w / 2 - 1.5, -d / 2 - 1.0, 0.45), (0.7, 2.2, 0.9), "concrete", col=True)
    for i in range(4):
        y = -d / 2 - 1.8 + i * 0.52
        a.tube([(-w / 2 - 1.15, y, 0.7), (-w / 2 - 1.0, y, 0.7), (-w / 2 - 1.0, y, 0.62)], 0.018, "p:brass", 6)
        a.box((-w / 2 - 0.85, y, 0.1), (0.3, 0.3, 0.2), "concrete")
    for k in (0.15, 0.4):
        a.box((3.2, -d / 2 - 2.0, z + k), (1.4, 0.34, 0.03), "wood")
    for i in range(8):
        a.box((2.65 + i * 0.16, -d / 2 - 2.0, z + (0.19 if i % 2 else 0.44)), (0.1, 0.26, 0.05), ["p:rubber", "p:brown", "p:blue"][i % 3], 0.02)
    a.light((0, 0, z + 3.0), (0.9, 0.95, 1.0), 1.4, 8.0)
    a.box((0, 0, z + h - 0.05), (1.2, 0.08, 0.05), "glow_bulb")
    a.light((0, -d / 2 - 1.0, z + 3.3), (0.8, 1.0, 0.85), 1.2, 9.0, True)
    a.ball((0, -d / 2 - 0.3, z + 3.15), 0.09, "glow_bulb")
    a.export()


def school():
    a = Asset("school", seed=25)
    w, d, z, h = 17.0, 5.6, 0.5, 3.0
    front_edge = -d / 2 - 1.9
    P.plinth(a, -w / 2 - 0.3, w / 2 + 0.3, front_edge, d / 2 + 0.3, z, "brick", 0.015)
    for x in (-5.6, 0.0, 5.6):
        P.steps(a, x, front_edge, z, 2.2, "concrete")
    P.fine[0] = False
    doors = (2.9, 8.5, 14.1)
    front = sorted([(u - 0.6, u + 0.6, 0, 2.25) for u in doors] + [(u + s - 0.55, u + s + 0.55, 0.9, 2.0) for u in doors for s in (-1.7, 1.7)])
    back = [(i * 2.1 + 0.9, i * 2.1 + 1.9, 0.9, 2.0) for i in range(8)]
    side = [(1.6, 2.6, 0.9, 2.0), (3.4, 4.4, 0.9, 2.0)]
    for (start, end, yaw), holes in zip(sides(w, d), (front, side, back, side)):
        P.wall(a, start, end, z, h, "plaster_cream", "plaster_white", holes, 0.22)
        windows(a, start, end, yaw, holes, z, 0.22, shutter="wood_green", frame="p:green")
        P.wall(a, start, end, z + 0.02, 0.75, "plaster_pink", None, [o for o in holes if o[2] < 0.1], 0.24, col=False)
    for x in (-w / 6, w / 6):
        P.wall(a, (x, -d / 2 + 0.1), (x, d / 2 - 0.1), z, h, "plaster_white", None, (), 0.12)
    for i, u in enumerate(doors):
        x = u - w / 2
        P.door_frame(a, (x, -d / 2 - 0.08, 0), z, 1.12, 2.16, "p:green")
        a.door((x - 0.55, -d / 2 + 0.02, z), 0, "door_green", -100.0 if i == 2 else 100.0)
        cx = (i - 1) * w / 3
        a.box((cx - w / 6 + 0.13, 0.3, z + 1.55), (0.04, 2.6, 1.15), "p:soot", 0.005)
        for dz in (-0.6, 0.6):
            a.box((cx - w / 6 + 0.15, 0.3, z + 1.55 + dz), (0.05, 2.7, 0.06), "wood")
        a.box((cx - w / 6 + 0.9, -0.9, z + 0.74), (0.6, 1.0, 0.05), "wood", col=True)
        for row in range(3):
            for col in (-0.9, 0.95):
                px = cx - 0.55 + row * 1.15
                a.box((px, col + 0.3, z + 0.7), (0.34, 1.45, 0.045), "wood_light")
                a.box((px + 0.42, col + 0.3, z + 0.42), (0.26, 1.45, 0.04), "wood_light")
                for y in (-0.65, 0.65):
                    a.box((px, col + 0.3 + y, z + 0.35), (0.06, 0.06, 0.7), "p:iron")
                    a.box((px + 0.42, col + 0.3 + y, z + 0.21), (0.06, 0.06, 0.42), "p:iron")
                a.collider((px + 0.2, col + 0.3, z + 0.36), (0.75, 1.45, 0.72))
        a.light((cx, 0, z + 2.6), (0.9, 0.95, 1.0), 1.2, 6.5)
        a.box((cx, 0, z + h - 0.06), (1.2, 0.08, 0.05), "glow_bulb")
    a.quad((-w / 2, d / 2, z + h), (w / 2, d / 2, z + h), (w / 2, -d / 2, z + h), (-w / 2, -d / 2, z + h), "bera", 1.0)
    for x in (-w / 2 + 0.1, -4.0, -1.5, 1.5, 4.0, w / 2 - 0.1):  # none in front of a door
        a.pole((x, front_edge + 0.2, z), (x, front_edge + 0.2, z + 2.45), 0.065, "p:green", 8)
        a.collider((x, front_edge + 0.2, z + 1.2), (0.13, 0.13, 2.4))
    a.box((0, front_edge + 0.2, z + 2.47), (w + 0.2, 0.1, 0.1), "p:green")
    P.shed_roof(a, -w / 2 - 0.4, w / 2 + 0.4, front_edge - 0.15, -d / 2, z + 2.55, z + h + 0.05, "tin_red")
    P.gable_roof(a, w, d, z + h, 1.5, 0.45, "tin_silver", "tin_silver", curve=0.0)
    a.quad((-3.0, front_edge + 0.1, z + 2.55), (3.0, front_edge + 0.1, z + 2.55), (3.0, front_edge - 0.1, z + 3.35), (-3.0, front_edge - 0.1, z + 3.35), "signs", 0, SIGN("school"))
    a.quad((3.02, front_edge + 0.11, z + 2.55), (-3.02, front_edge + 0.11, z + 2.55), (-3.02, front_edge - 0.09, z + 3.35), (3.02, front_edge - 0.09, z + 3.35), "wood_dark", 0)
    a.lathe([(0.12, 0), (0.12, 0.25), (0.08, 0.3)], "p:brass", 12, (-w / 6 + 0.2, -d / 2 - 0.35, z + 2.0))  # the bell
    P.fine[0] = True
    a.export()


def flagpole():
    a = Asset("flagpole", seed=26)
    for r, h in ((0.75, 0.18), (0.5, 0.36)):
        a.lathe([(r, 0), (r, h - 0.03), (r - 0.03, h), (0, h)], "brick", 16, smooth=False)
    a.pole((0, 0, 0.3), (0, 0, 7.2), 0.05, "p:steel", 10)
    a.ball((0, 0, 7.27), 0.08, "p:brass", 10)
    cols, rows, w, h = 24, 12, 2.0, 1.2
    def at(i, j):
        t = i / cols
        return Vector((0.05 + w * t, math.sin(t * 9) * 0.09 * t, 7.1 - h * j / rows - 0.14 * t * t))
    for i in range(cols):
        for j in range(rows):
            mx, my = (i + 0.5) / cols * w - w * 0.45, (j + 0.5) / rows * h - h / 2
            mat = "p:red" if math.hypot(mx, my) < 0.4 else "p:green"
            ring = [at(i, j + 1), at(i + 1, j + 1), at(i + 1, j), at(i, j)]
            a.face(ring, mat, smooth=True)
            a.face(ring[::-1], mat, smooth=True)
    a.collider((0, 0, 0.18), (1.2, 1.2, 0.36))
    a.collider((0, 0, 3.6), (0.12, 0.12, 7.2))
    a.export()


def goal_post():
    a = Asset("goal_post", seed=27)
    for x in (-2.0, 2.0):
        a.pole((x, 0, 0), (x, 0, 1.9), 0.06, "bamboo")
        a.pole((x, 0.9, 0), (x, 0, 1.75), 0.04, "bamboo", 6)
        a.collider((x, 0, 0.95), (0.12, 0.12, 1.9))
    a.pole((-2.1, 0, 1.9), (2.1, 0, 1.9), 0.06, "bamboo")
    for i in range(17):
        x = -2 + i * 0.25
        a.tube([(x, 0.02, 1.86), (x, 0.55, 1.2), (x, 0.85, 0.02)], 0.004, "p:net", 3, False)
    for k in (0.25, 0.5, 0.75, 1.0, 1.25, 1.55):
        y = 0.85 - 0.35 * k if k < 1.2 else max(0.05, 0.55 - (k - 1.2) * 0.8)
        a.tube([(-2, y, k), (2, y, k)], 0.004, "p:net", 3, False)
    a.export()


def jar(a, pos, filling):
    with a.push(pos):
        a.lathe([(0, 0), (0.085, 0), (0.1, 0.04), (0.1, 0.2), (0.07, 0.235)], "p:glass", 12)
        a.lathe([(0.075, 0.235), (0.075, 0.27), (0, 0.275)], filling[1], 12)
        for i in range(14):
            t, r = i * 2.4, 0.104
            a.ball((math.cos(t) * r, math.sin(t) * r, 0.03 + i * 0.012), 0.022, filling[0], 6, 0.45)


def tea_stall():
    a = Asset("tea_stall", seed=28)
    w, d, z, h = 3.4, 2.2, 0.55, 2.1
    for x in (-w / 2 + 0.1, 0, w / 2 - 0.1):
        for y in (-d / 2 + 0.1, d / 2 - 0.1):
            a.box((x, y, z / 2), (0.16, 0.16, z), "wood_dark")
    a.box((0, 0, z), (w, d, 0.09), "wood", col=True)
    for (start, end, yaw), holes in zip(sides(w, d), (None, [], [], [])):
        if holes is not None:
            P.wall(a, start, end, z + 0.04, h, "tin_blue" if yaw != math.pi else "tin_green", "bera", holes, 0.05, ribbed=True)
    for x in (-w / 2, w / 2):
        P.post(a, x, -d / 2, 0, z + h + 0.05, "wood_dark", 0.06)
    P.gable_roof(a, w, d, z + h, 0.6, 0.35, "tin_rust", "bera", curve=0.06)
    a.card((-w / 2 - 0.3, -d / 2 - 1.3, 2.3), (w / 2 + 0.3, -d / 2 - 1.3, 2.3), (w / 2 + 0.3, -d / 2 - 0.3, 2.68), (-w / 2 - 0.3, -d / 2 - 0.3, 2.68), "p:blue", cell=0.5)
    for x in (-w / 2 - 0.2, w / 2 + 0.2):
        P.post(a, x, -d / 2 - 1.25, 0, 2.3, "bamboo", 0.045)
    a.quad((-1.3, -d / 2 - 0.44, z + h - 0.02), (1.3, -d / 2 - 0.44, z + h - 0.02), (1.3, -d / 2 - 0.44, z + h + 1.28), (-1.3, -d / 2 - 0.44, z + h - 0.02 + 1.3), "board_village_tea", 0, [(0, 0), (1, 0), (1, 1), (0, 1)])
    a.box((0, -d / 2 - 0.41, z + h + 0.63), (2.68, 0.04, 1.38), "wood_dark")
    a.quad((w / 2 + 0.035, -0.35, z + 0.75), (w / 2 + 0.035, 0.35, z + 0.75), (w / 2 + 0.035, 0.35, z + 1.8), (w / 2 + 0.035, -0.35, z + 1.8), "poster_3", 0, [(0, 0), (1, 0), (1, 1), (0, 1)])
    a.cloth((-w / 2 - 0.03, -d / 2 + 0.02, 1.9), (-w / 2 + 0.3, -d / 2 - 0.12, 1.9), 0.65, "gamcha", 1, 0.02, 5, 3)
    a.box((-0.6, -d / 2 + 0.25, z + 0.48), (1.9, 0.5, 0.05), "wood")  # counter
    a.box((-0.6, -d / 2 + 0.03, z + 0.26), (1.9, 0.05, 0.45), "wood_blue", col=True)
    fillings = [("p:puri", "p:red"), ("p:fried", "p:steel"), ("p:cream", "p:red"), ("p:pink", "p:green"), ("p:brown", "p:steel")]
    for i, f in enumerate(fillings):
        jar(a, (-1.4 + i * 0.27, -d / 2 + 0.22, z + 0.505), f)
    chula(a, (1.05, -d / 2 + 0.35, z + 0.04))
    with a.push((0.82, -d / 2 + 0.35, z + 0.62)):  # the kettle
        a.lathe([(0, 0), (0.12, 0), (0.15, 0.05), (0.13, 0.17), (0.06, 0.2), (0.06, 0.22), (0.02, 0.23), (0.025, 0.26), (0, 0.262)], "p:steel", 16)
        a.tube([(0.11, 0, 0.06), (0.19, 0, 0.12), (0.23, 0, 0.21)], 0.017, "p:steel", 8, taper=0.6)
        a.tube([(-0.1, 0, 0.16), (-0.06, 0, 0.31), (0.06, 0, 0.31), (0.1, 0, 0.16)], 0.009, "p:black", 6)
    for i in range(9):  # glasses of tea
        p = (-1.35 + i * 0.13, -d / 2 + 0.45, z + 0.505)
        a.lathe([(0.026, 0), (0.035, 0.09)], "p:glass", 8, p)
        a.lathe([(0.032, 0.066), (0, 0.068)], "p:tea", 8, p)
    a.tube([(-1.65, -d / 2 - 0.05, 2.45), (0.4, -d / 2 - 0.05, 2.42)], 0.008, "p:rope", 4)
    for i in range(10):  # strings of chips packets
        x = -1.55 + i * 0.2
        for k in range(2 + i % 2):
            top = 2.4 - k * 0.24
            a.card((x - 0.08, -d / 2 - 0.06, top - 0.23), (x + 0.08, -d / 2 - 0.06, top - 0.23), (x + 0.08, -d / 2 - 0.07, top), (x - 0.08, -d / 2 - 0.07, top), "signs",
                   uvs=SIGN("chips_" + "abcd"[(i + k // 3) % 4]))
    for i in range(12):  # a bunch of bananas
        t = i / 12 * TAU
        base = Vector((0.72, -d / 2 - 0.02, 2.05 - (i % 3) * 0.07))
        a.tube([base, base + Vector((math.cos(t) * 0.07, math.sin(t) * 0.07, -0.06)), base + Vector((math.cos(t) * 0.09, math.sin(t) * 0.09, -0.15))], 0.022, "p:banana", 6)
    a.tube([(0.72, -d / 2 - 0.02, 2.05), (0.72, -d / 2 - 0.02, 2.4)], 0.008, "p:rope", 4)
    for k in (0.7, 1.15):
        a.box((0, d / 2 - 0.22, z + k), (w - 0.3, 0.28, 0.035), "wood")
        for i in range(9):
            a.box((-1.35 + i * 0.33, d / 2 - 0.22, z + k + 0.13), (0.2, 0.18, 0.22), ["p:red", "p:yellow", "p:blue", "p:green", "p:white"][(i + int(k * 3)) % 5], 0.015)
    for x, y, yaw in ((-1.0, -d / 2 - 0.95, 0.0), (1.15, -d / 2 - 1.05, 0.12)):
        with a.push((x, y, 0), yaw):
            bench(a, (0, 0, 0), 1.6)
            a.collider((0, 0, 0.22), (1.6, 0.34, 0.45))
    a.light((0, -d / 2 - 0.5, 2.3), energy=1.5, reach=7.0, outdoor=True)
    a.ball((0, -d / 2 - 0.35, 2.42), 0.06, "glow_bulb")
    a.export()


def yard_things():
    a = Asset("haystack", seed=31)
    prof = [(1.05, 0), (1.35, 0.5), (1.4, 1.1), (1.25, 1.8), (0.95, 2.4), (0.55, 2.9), (0.2, 3.25), (0.08, 3.4)]
    a.lathe(prof, "thatch", 28)
    for i in range(700):  # loose straws break the outline
        k = a.rng.randrange(len(prof) - 1)
        t, ang = a.rng.random(), a.rng.random() * TAU
        r = prof[k][0] + (prof[k + 1][0] - prof[k][0]) * t
        h = prof[k][1] + (prof[k + 1][1] - prof[k][1]) * t
        out = Vector((math.cos(ang), math.sin(ang), 0))
        side = Vector((-out.y, out.x, 0)) * 0.012
        p = out * r * 0.98 + Vector((0, 0, h))
        q = p + out * a.rng.uniform(0.06, 0.2) - Vector((0, 0, a.rng.uniform(0.08, 0.3)))
        q.z = max(0.01, q.z)
        a.face([p - side, q, p + side], "p:straw")
        a.face([p + side, q, p - side], "p:straw")
    a.pole((0, 0, 3.3), (0, 0, 3.95), 0.045, "bamboo")
    a.lathe([(0.12, 0), (0.17, 0.08), (0.14, 0.2), (0, 0.22)], "p:clay_dark", 10, (0, 0, 3.55))
    a.collider((0, 0, 1.2), (2.2, 2.2, 2.4))
    a.export()

    a = Asset("tubewell", seed=32)
    a.prism([(-0.8, -0.8), (0.8, -0.8), (0.8, 0.8), (-0.8, 0.8)], 0.0, 0.14, "concrete", bevel=0.04, col=True)
    a.lathe([(0.16, 0), (0.15, 0.05), (0.05, 0.08), (0.048, 0.55), (0.07, 0.57), (0.085, 0.6), (0.085, 0.92), (0.11, 0.94), (0.11, 0.99), (0.05, 1.0), (0.03, 1.06)], "p:dark_green", 16, (0, 0, 0.14))
    a.tube([(0, -0.07, 0.84), (0, -0.22, 0.84), (0, -0.3, 0.76)], 0.032, "p:dark_green", 10)
    a.box((0, 0.09, 1.17), (0.05, 0.1, 0.1), "p:iron")
    a.lathe([(0.13, 0), (0.16, 0.24), (0.15, 0.24), (0.12, 0.02), (0, 0.02)], "p:steel", 14, (0, -0.36, 0.14))
    a.collider((0, 0, 0.65), (0.22, 0.22, 1.1))
    a.export()

    a = Asset("tubewell_handle", seed=33)  # pivot at the origin, the grip reaches back
    a.tube([(0, -0.1, -0.03), (0, 0.05, 0.02), (0, 0.45, 0.06), (0, 0.72, -0.08)], 0.022, "p:dark_green", 8)
    a.tube([(0, 0.72, -0.08), (0, 0.8, -0.14)], 0.03, "p:iron", 8)
    a.export()

    a = Asset("tubewell_water", seed=34)
    a.tube([(0, -0.3, 0.75), (0, -0.33, 0.62), (0, -0.35, 0.42), (0, -0.36, 0.2)], 0.022, "p:water", 8)
    a.export()

    a = Asset("cowshed", seed=35)
    w, d = 4.2, 3.0
    for x in (-w / 2, 0, w / 2):
        P.post(a, x, -d / 2, 0, 1.95, radius=0.07)
        P.post(a, x, d / 2, 0, 1.65, radius=0.07)
    P.wall(a, (w / 2, d / 2), (-w / 2, d / 2), 0, 1.5, "bera", None, (), 0.06)
    a.moss = 0.3
    for x0, x1 in ((-w / 2 - 0.35, w / 2 + 0.35),):
        for i in range(2):
            y0, y1 = -d / 2 - 0.45 + i * (d + 0.9) / 2, -d / 2 - 0.45 + (i + 1) * (d + 0.9) / 2
            z0, z1 = 2.05 - i * 0.2, 1.85 - i * 0.2
            a.card((x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1), "thatch", cell=0.5)
    for i in range(500):
        x, y = a.rng.uniform(-w / 2 - 0.35, w / 2 + 0.35), -d / 2 - 0.45
        a.face([(x - 0.012, y, 2.05), (x + a.rng.uniform(-0.05, 0.05), y - 0.05, 2.05 - a.rng.uniform(0.1, 0.26)), (x + 0.012, y, 2.05)], "p:straw")
    a.moss = 0.0
    for dy in (-0.18, 0.18):
        a.box((0, d / 2 - 0.45 + dy, 0.35), (w - 0.6, 0.05, 0.3), "wood")
    a.box((0, d / 2 - 0.45, 0.22), (w - 0.6, 0.34, 0.04), "wood")
    for i in range(200):
        x, y = a.rng.uniform(-1.7, 1.7), d / 2 - 0.45 + a.rng.uniform(-0.13, 0.13)
        a.tube([(x, y, 0.4), (x + a.rng.uniform(-0.2, 0.2), y + a.rng.uniform(-0.1, 0.1), 0.5)], 0.006, "p:straw", 3, False)
    a.collider((0, d / 2 - 0.45, 0.3), (w - 0.6, 0.45, 0.6))
    cow(a, (-0.9, -0.1, 0), math.radians(8), "p:clay_dark")
    cow(a, (1.0, -0.2, 0), math.radians(-12), "p:cream")
    a.export()


def cow(a, pos, yaw, hide):
    """A small deshi cow, head towards +y."""
    with a.push(pos, yaw):
        with a.push((0, 0, 0.82), 0, -math.pi / 2):
            a.lathe([(0, -0.6), (0.2, -0.58), (0.3, -0.42), (0.31, 0.0), (0.33, 0.3), (0.26, 0.5), (0, 0.6)], hide, 14, scale=(0.9, 1.05))
        a.ball((0, 0.34, 1.07), 0.17, hide, 10, 0.8)
        a.tube([(0, 0.45, 0.92), (0, 0.66, 1.05), (0, 0.8, 1.13)], 0.14, hide, 10, taper=0.7)
        a.tube([(0, 0.78, 1.2), (0, 0.94, 1.04), (0, 1.03, 0.94)], 0.11, hide, 10, taper=0.6)
        a.ball((0, 1.04, 0.93), 0.068, "p:soot", 8)
        for s in (-1, 1):
            a.tube([(s * 0.07, 0.8, 1.27), (s * 0.15, 0.8, 1.35), (s * 0.15, 0.82, 1.44)], 0.022, "p:cream" if hide != "p:cream" else "p:stone", 6, taper=0.2)
            a.ball((s * 0.15, 0.77, 1.2), 0.065, hide, 6, 0.45)
            a.ball((s * 0.08, 0.89, 1.14), 0.018, "p:black", 6)
            for y in (-0.42, 0.36):
                a.tube([(s * 0.18, y, 0.72), (s * 0.19, y + 0.03, 0.36), (s * 0.19, y, 0.06)], 0.075, hide, 8, taper=0.55)
                a.lathe([(0.048, 0), (0.04, 0.08)], "p:soot", 8, (s * 0.19, y, 0))
        a.tube([(0, -0.58, 0.96), (0, -0.7, 0.7), (0, -0.68, 0.34)], 0.022, hide, 6)
        a.ball((0, -0.68, 0.28), 0.045, "p:soot", 6, 1.8)
        a.tube([(0, 0.72, 0.98), (0.1, 1.2, 0.3), (0.2, 1.3, 0.02)], 0.01, "p:rope", 4)
    a.collider((pos[0], pos[1], 0.6), (0.62, 1.5, 1.2), yaw)


def paddy():
    a = Asset("rice_yard", seed=36)
    a.prism([(math.cos(i / 20 * TAU) * 3.6, math.sin(i / 20 * TAU) * 3.0) for i in range(20)], 0.0, 0.05, "mud", wobble=0.15, bevel=0.02)
    n = 36
    def height(x, y):
        rows = 0.5 + 0.5 * math.sin((x + 0.35 * y) * 11)
        return 0.052 + 0.035 * rows * max(0.0, 1 - math.hypot(x / 2.4, y / 1.9) ** 4)
    for i in range(n):
        for j in range(n):
            pts = [(-2.5 + 5 * (i + di) / n, -2.0 + 4 * (j + dj) / n) for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1))]
            if math.hypot((pts[0][0] + pts[2][0]) / 5, (pts[0][1] + pts[2][1]) / 4) < 0.98:
                a.face([(x, y, height(x, y)) for x, y in pts], "p:paddy", smooth=True)
    a.lathe([(0.55, 0), (0.3, 0.24), (0, 0.36)], "p:paddy", 16, (2.7, 0.9, 0.05))
    a.pole((2.9, -1.2, 0.07), (1.6, -2.3, 0.09), 0.022, "bamboo")
    a.box((2.93, -1.17, 0.09), (0.5, 0.07, 0.06), "wood", yaw=math.radians(-48))
    with a.push((-2.9, -1.3, 0.06)):  # winnowing tray and baskets
        a.lathe([(0, 0), (0.35, 0.01), (0.4, 0.08), (0.37, 0.085), (0.33, 0.03), (0, 0.025)], "p:jute", 18)
    for x, y in ((-3.0, 0.9), (-2.6, 1.5)):
        a.lathe([(0, 0), (0.2, 0), (0.34, 0.3), (0.36, 0.34), (0.32, 0.34)], "p:jute", 16, (x, y, 0.05))
        a.lathe([(0.32, 0.3), (0, 0.42)], "p:paddy", 16, (x, y, 0.05))
    a.export()


def small_things():
    a = Asset("clothesline", seed=41)
    for x in (-2.2, 2.2):
        a.pole((x, 0, 0), (x + 0.03, 0, 1.85), 0.045, "bamboo")
        a.collider((x, 0, 0.9), (0.1, 0.1, 1.8))
    line = lambda x: 1.78 - 0.08 * (1 - (x / 2.2) ** 2)
    a.tube([(x / 4, 0, line(x / 4)) for x in range(-9, 10)], 0.007, "p:rope", 4)
    for x, width, drop, mat, band in ((-1.9, 1.15, 1.35, "p:magenta", "p:yellow"), (-0.6, 0.55, 0.65, "p:white", "p:blue"), (0.1, 0.7, 0.85, "p:indigo", "p:white"),
                                      (0.95, 0.95, 1.25, "jamdani", "p:maroon"), (-2.15, 0.4, 0.75, "gamcha", "p:red")):
        top = line(x + width / 2) + 0.02
        a.cloth((x, 0, top), (x + width, 0, top), drop, mat, 2.2, 0.035, 12, 5)
        a.cloth((x, -0.004, top - drop * 0.86), (x + width, -0.004, top - drop * 0.86), drop * 0.1, band, 2.2, 0.064, 12, 1)
    a.export()

    a = Asset("kolshi_stack", seed=42)
    for x, y, s in ((0, 0, 1.2), (0.45, 0.1, 1.0), (0.2, -0.35, 0.85), (-0.38, -0.18, 0.95)):
        kolshi(a, (x, y, 0), s)
    a.lathe([(0, 0), (0.3, 0), (0.42, 0.22), (0.45, 0.45), (0.36, 0.62), (0.4, 0.68), (0.34, 0.68)], "p:clay_dark", 18, (-0.35, 0.5, 0))
    a.collider((0, 0.05, 0.25), (1.3, 1.1, 0.5))
    a.export()

    a = Asset("net_rack", seed=43)  # a fishing net drying on poles
    xs = (-2.4, -0.8, 0.8, 2.4)
    for x in xs:
        a.pole((x, 0, 0), (x + a.rng.uniform(-0.08, 0.08), 0, 2.3), 0.04, "bamboo")
        a.collider((x, 0, 1.1), (0.09, 0.09, 2.2))
    a.pole((-2.55, 0, 2.2), (2.55, 0, 2.25), 0.035, "bamboo")
    def p(u, v):
        x = -2.3 + 4.6 * u
        sag = math.sin(u * 3 * math.pi) ** 2
        return Vector((x, v * 0.7 + 0.12 * math.sin(u * 11) * v, 2.19 - v * (1.45 + 0.45 * sag)))
    for k in range(-20, 30):  # two families of crossing threads make the mesh
        for slope in (1, -1):
            pts = [p(k / 20 + slope * v * 0.5, v) for v in (i / 6 for i in range(7)) if 0 <= k / 20 + slope * v * 0.5 <= 1]
            if len(pts) > 1:
                a.tube(pts, 0.0035, "p:net", 3, False)
    for i in range(24):
        a.ball(p(i / 23, 1.0), 0.028, "p:clay_dark", 6)
    a.export()

    a = Asset("nouka", seed=44)  # a wooden boat pulled ashore
    n, m, length = 26, 8, 6.4
    def hull(u, v, inset=0.0):
        s = (u - 0.5) * 2
        half = 0.78 * max(0.0, 1 - abs(s) ** 2.4) ** 0.8 + 0.02 - inset * 0.6
        rise = 0.5 * abs(s) ** 3
        t = (v - 0.5) * math.pi
        depth = 0.52 - inset
        return Vector((s * length / 2, math.sin(t) * half, 0.02 + inset + rise + depth * (1 - math.cos(t)) + max(0.0, -math.cos(t) * 0)))
    for i in range(n):
        for j in range(m):
            ring = [hull(i / n, j / m), hull(i / n, (j + 1) / m), hull((i + 1) / n, (j + 1) / m), hull((i + 1) / n, j / m)]
            a.face(ring, "wood_dark", smooth=True)
            inner = [hull(i / n, j / m, 0.07), hull((i + 1) / n, j / m, 0.07), hull((i + 1) / n, (j + 1) / m, 0.07), hull(i / n, (j + 1) / m, 0.07)]
            a.face(inner, "wood", smooth=True)
    for v in (0.0, 1.0):
        a.tube([hull(i / n, v) for i in range(n + 1)], 0.045, "wood", 8)
        a.tube([hull(i / n, v) - Vector((0, 0, 0.1)) for i in range(2, n - 1)], 0.02, "p:red" if v == 0 else "p:blue", 6)
    for u in (0.2, 0.36, 0.62, 0.8):
        top = hull(u, 1.0)
        a.box((top.x, 0, top.z - 0.1), (0.2, abs(top.y) * 2 - 0.08, 0.04), "wood")
    for u in (0.0, 1.0):
        end = hull(u, 0.5)
        a.tube([end + Vector((0, 0, 0.45)), end + Vector(((u - 0.5) * 0.5, 0, 0.72))], 0.05, "wood_dark", 8, taper=0.4)
    with a.push((1.0, 0, 0)):  # the straw mat hood
        for i in range(12):
            t0, t1 = math.pi * i / 12, math.pi * (i + 1) / 12
            pt = lambda x, t: (x, math.cos(t) * 0.72, 0.5 + math.sin(t) * 0.62)
            a.card(pt(-0.75, t0), pt(-0.75, t1), pt(0.75, t1), pt(0.75, t0), "bera")
        for x in (-0.75, 0, 0.75):
            a.tube([(x, math.cos(math.pi * i / 12) * 0.735, 0.5 + math.sin(math.pi * i / 12) * 0.635) for i in range(13)], 0.025, "bamboo", 6)
    a.tube([(-2.4, 0.3, 0.7), (1.2, -0.95, 0.1), (2.6, -1.3, 0.04)], 0.035, "bamboo", 6)
    a.collider((0, 0, 0.35), (5.2, 1.4, 0.7))
    a.export()

    a = Asset("lantern", seed=45)  # hurricane lamp
    a.lathe([(0, 0), (0.085, 0), (0.09, 0.025), (0.06, 0.07), (0.03, 0.085)], "p:red", 14)
    a.lathe([(0.03, 0.085), (0.05, 0.14), (0.045, 0.19), (0.025, 0.23)], "glow_paper", 14)
    a.lathe([(0.04, 0.23), (0.055, 0.25), (0.02, 0.28), (0.03, 0.3), (0, 0.31)], "p:red", 14)
    for s in (-1, 1):
        a.tube([(s * 0.075, 0, 0.04), (s * 0.085, 0, 0.14), (s * 0.05, 0, 0.27)], 0.008, "p:red", 6)
    a.tube([(-0.05, 0, 0.27), (-0.07, 0, 0.36), (0, 0, 0.4), (0.07, 0, 0.36), (0.05, 0, 0.27)], 0.003, "p:iron", 4)
    a.export()

    a = Asset("charpoy", seed=46)  # string bed
    for x in (-0.95, 0.95):
        for y in (-0.45, 0.45):
            a.lathe([(0.035, 0), (0.055, 0.1), (0.035, 0.2), (0.05, 0.42), (0.05, 0.47), (0, 0.49)], "wood", 10, (x, y, 0))
    for y in (-0.45, 0.45):
        a.pole((-0.95, y, 0.4), (0.95, y, 0.4), 0.032, "bamboo")
    for x in (-0.95, 0.95):
        a.pole((x, -0.45, 0.4), (x, 0.45, 0.4), 0.032, "bamboo")
    for i in range(24):
        x = -0.9 + i * 0.078
        a.box((x, 0, 0.405 + 0.006 * (i % 2)), (0.028, 0.9, 0.012), "p:jute", 0)
    for j in range(11):
        a.box((0, -0.38 + j * 0.076, 0.41), (1.82, 0.026, 0.012), "p:rope", 0)
    a.box((-0.68, 0, 0.46), (0.36, 0.62, 0.11), "p:maroon", 0.05)
    a.collider((0, 0, 0.24), (2.0, 1.0, 0.48))
    a.export()

    a = Asset("chair", seed=47)  # moulded plastic chair
    for x in (-0.22, 0.22):
        for y in (-0.2, 0.22):
            a.tube([(x * 1.18, y * 1.25, 0), (x, y, 0.44)], 0.024, "p:red", 8, taper=1.3)
    a.box((0, 0, 0.45), (0.48, 0.46, 0.035), "p:red", 0.015)
    for x in (-0.22, 0.22):
        a.tube([(x, 0.22, 0.45), (x, 0.3, 0.86)], 0.022, "p:red", 8)
        a.tube([(x, -0.2, 0.44), (x * 1.1, -0.18, 0.66), (x * 1.1, 0.25, 0.66)], 0.022, "p:red", 8)
    for x in (-0.12, 0, 0.12):
        a.box((x, 0.275, 0.68), (0.07, 0.018, 0.26), "p:red", 0.006, pitch=-0.19)
    a.box((0, 0.3, 0.85), (0.47, 0.035, 0.09), "p:red", 0.015, pitch=-0.19)
    a.collider((0, 0, 0.25), (0.5, 0.5, 0.5))
    a.export()

    a = Asset("jute", seed=48)  # bundles of jute fibre stood to dry
    for cx, cy in ((0, 0), (0.8, 0.2), (-0.7, 0.35)):
        for i in range(46):
            t, r = a.rng.random() * TAU, math.sqrt(a.rng.random())
            a.tube([(cx + math.cos(t) * r * 0.36, cy + math.sin(t) * r * 0.36, 0.0), (cx + math.cos(t) * r * 0.07, cy + math.sin(t) * r * 0.07, 1.15),
                    (cx + math.cos(t) * r * 0.16, cy + math.sin(t) * r * 0.16, 1.5 + a.rng.random() * 0.15)], 0.012, "p:jute" if i % 3 else "p:straw", 4, False)
        a.tube([(cx + math.cos(k / 12 * TAU) * 0.09, cy + math.sin(k / 12 * TAU) * 0.09, 1.15) for k in range(13)], 0.018, "p:rope", 5, False)
        a.collider((cx, cy, 0.6), (0.5, 0.5, 1.2))
    a.export()


def water_side():
    a = Asset("ghat", seed=51)  # steps go down towards -y; the top edge is at y = 0, z = 0
    a.moss = 0.9
    steps, rise, run = 12, 0.2, 0.34
    for i in range(steps):
        z, y = -i * rise, -i * run
        a.box((0, y - run / 2, z - rise / 2 - 0.02), (3.4, run + 0.02, rise + 0.04), "brick", 0.02)
        a.box((0, y - run / 2, z - 0.015), (3.4, run + 0.04, 0.045), "concrete", 0.015)
    for x in (-1.95, 1.95):
        a.box((x, -0.15, -0.15), (0.5, 1.0, 1.0), "brick", 0.03)
        a.box((x, -0.15, 0.38), (0.62, 1.12, 0.1), "plaster_white", 0.03, col=True)
        a.box((x, -2.4, -1.55), (0.5, 3.6, 1.7), "brick", 0.03, pitch=math.atan2(rise, run))
    a.box((0, 0.6, 0.0), (4.4, 1.4, 0.06), "concrete", 0.02)
    low = -steps * rise
    a.ramp((0, -steps * run, low), (0, 0.02, 0.01), 3.4)
    a.ramp((0, 2.6, -0.7), (0, 1.25, 0.03), 4.4)  # up from the bank, which dips a little
    a.box((0, 1.9, -0.36), (4.4, 1.5, 0.1), "brick", 0.02, pitch=-0.45)
    a.collider((0, -steps * run - 0.6, low - 0.1), (3.4, 1.3, 0.2))
    a.moss = 0.0
    for x in (-1.95, 1.95):
        with a.push((x, 0.2, 0.43)):
            a.lathe([(0.12, 0), (0.17, 0.1), (0.08, 0.22), (0, 0.3)], "plaster_white", 12)
    a.export()

    a = Asset("shako", seed=52)  # bamboo footbridge, 34 m between its ends, along y
    half, top, bank = 17.0, 1.25, -0.6  # the ground around the pond dips a little below the village
    height = lambda y: (top - bank) * max(0.0, 1 - (y / half) ** 2) ** 0.7 + bank + 0.04
    n = 68
    pts = [(-half + 2 * half * i / n) for i in range(n + 1)]
    for x in (-0.14, 0.0, 0.14):
        a.tube([(x + a.rng.uniform(-0.012, 0.012), y, height(y)) for y in pts], 0.065, "bamboo", 8)
    for i in range(0, n + 1, 7):
        y = pts[i]
        z = height(y)
        for s in (-1, 1):
            a.pole((s * 0.75, y, -3.0), (-s * 0.18, y, z + 0.1), 0.06, "bamboo")
        a.pole((-0.55, y, z - 0.1), (0.55, y, z - 0.1), 0.05, "bamboo", 6)
        a.pole((0.45, y, -0.4), (0.45, y, z + 1.0), 0.04, "bamboo", 6)
    a.tube([(0.45, y, height(y) + 0.95 + 0.02 * math.sin(y * 3)) for y in pts], 0.04, "bamboo", 8)
    for y0, y1 in zip(pts, pts[1:]):
        a.ramp((0, y0, height(y0) + 0.065), (0, y1, height(y1) + 0.065), 0.7)
        a.collider((0.48, (y0 + y1) / 2, (height(y0) + height(y1)) / 2 + 0.55), (0.06, y1 - y0, 0.9))
        a.collider((-0.48, (y0 + y1) / 2, (height(y0) + height(y1)) / 2 + 0.3), (0.06, y1 - y0, 0.5))
    a.export()


def ribbon(a, points, width, z, mat="mud_path"):
    """A worn earth path with ragged edges, along x, z points of the layout."""
    pts = [Vector((x, -y, 0)) for x, y in points]
    fine = []
    for p, q in zip(pts, pts[1:]):
        n = max(1, int((q - p).length / 1.2))
        fine += [p.lerp(q, i / n) for i in range(n)]
    fine.append(pts[-1])
    edges = []
    for i, p in enumerate(fine):
        d = (fine[min(i + 1, len(fine) - 1)] - fine[max(i - 1, 0)]).normalized()
        side = Vector((-d.y, d.x, 0))
        wl, wr = (width / 2 * a.rng.uniform(0.82, 1.18) for _ in range(2))
        edges.append((p - side * wr + Vector((0, 0, z - 0.012)), p + Vector((0, 0, z)), p + side * wl + Vector((0, 0, z - 0.012))))
    for (r0, c0, l0), (r1, c1, l1) in zip(edges, edges[1:]):
        a.face([r0, r1, c1, c0], mat)
        a.face([c0, c1, l1, l0], mat)


def yard(a, x, y, rx, ry, z, mat="mud"):
    n = 40
    rim = [Vector((x + math.cos(i / n * TAU) * rx * a.rng.uniform(0.9, 1.1), y + math.sin(i / n * TAU) * ry * a.rng.uniform(0.9, 1.1), z - 0.008)) for i in range(n)]
    mid = Vector((x, y, z))
    for i in range(n):
        p, q = rim[i], rim[(i + 1) % n]
        p1, q1 = mid.lerp(p, 0.6), mid.lerp(q, 0.6)
        p1.z = q1.z = z
        a.face([p, q, q1, p1], mat)
        a.face([p1, q1, mid], mat)


def fence(a, start, end):
    s, e = Vector((start[0], -start[1], 0)), Vector((end[0], -end[1], 0))
    length = (e - s).length
    n = max(1, round(length / 1.6))
    for i in range(n + 1):
        p = s.lerp(e, i / n)
        a.pole(p, p + Vector((0, 0, 1.05)), 0.045, "bamboo", 6)
    d = (e - s) / length
    side = Vector((-d.y, d.x, 0)) * 0.045
    for h in (0.35, 0.82):
        a.pole(s + Vector((0, 0, h)) + side, e + Vector((0, 0, h)) + side, 0.028, "bamboo", 5)
    for i in range(int(length / 0.14)):
        p = s + d * (i * 0.14 + 0.07)
        a.tube([p + Vector((0, 0, 0.06)), p + Vector((0, 0, a.rng.uniform(0.9, 1.02)))], 0.016, "bamboo", 4, False)
    mid = (s + e) / 2
    a.collider((mid.x, mid.y, 0.5), (length, 0.14, 1.0), math.atan2(d.y, d.x))


def ground():
    a = Asset("village_ground", seed=61)
    for x, z, r, _ in L.BARIS.values():
        yard(a, x, -z, r + 2.5, r + 2.0, 0.02)
    yard(a, L.MOSQUE[0] + 6, -L.MOSQUE[1], 6, 8, 0.022)
    yard(a, L.TEA_STALL[0] - 1.5, -L.TEA_STALL[1] + 2, 7, 6, 0.024)
    fx, fz, fw, fd = L.FIELD
    yard(a, fx, -fz, fw * 0.36, fd * 0.36, 0.018, "mud_path")
    yard(a, L.SCHOOL[0], -L.SCHOOL[1] - 7, 10, 4, 0.021)
    for i, (width, points) in enumerate(L.LANES):
        ribbon(a, points, width, 0.052 - i * 0.004)
    for i, (width, points) in enumerate(L.PATHS):
        ribbon(a, points, width, 0.036 + (i % 3) * 0.003)
    a.export()

    a = Asset("village_fences", seed=62)
    for x, z, r, homes in L.BARIS.values():
        busy = [b for _, b, _ in homes]
        for k in range(16):  # short runs of fence where no house stands, leaving ways in
            b = k * 22.5 + 11
            if k % 3 != 2 and all(min(abs(b - h) % 360, 360 - abs(b - h) % 360) > 34 for h in busy):
                fence(a, L.polar(x, z, b - 10, r + 5.5), L.polar(x, z, b + 10, r + 5.5))
    a.export()


def build():
    brick_house()
    pucca_house()
    kitchen()
    mosque()
    school()
    flagpole()
    goal_post()
    tea_stall()
    yard_things()
    paddy()
    small_things()
    water_side()
    ground()
