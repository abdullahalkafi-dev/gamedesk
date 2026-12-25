"""Street and garden things: walls, fences, lanterns, the well, bridge, stalls, stage and the like."""
import math

import japan_furniture as fur
import japan_kit as kit
from japan_houses import hanging_lantern, noren, sign_board
from japan_lib import Model


def stone_wall():
    """2 m of low wall along x with a little tiled roof."""
    m = Model("stone_wall", seed=2)
    m.box((0, 0.4, 0), (2.0, 0.8, 0.3), "earth", skip="yxX")
    for row, (y, h) in enumerate(((0.13, 0.27), (0.38, 0.23))):
        x = -1.0
        while x < 0.99:
            w = min(1.0 - x, 0.34 + m.rng.random() * 0.26)
            if 1.0 - x - w < 0.18:
                w = 1.0 - x
            m.box((x + w / 2, y, 0), (w - 0.02, h - 0.02, 0.42 - row * 0.04), "stone", 0.045)
            x += w
    cap = kit.Slope(1.0, 1.0, 0.28, 0.13, 0.0, 0.1)
    for yaw in (0, 180):
        with m.at((0, 0.94, 0), yaw):
            kit.tiles(m, cap, ends=True)
    m.box((0, 0.79, 0), (2.0, 0.05, 0.42), "timber", skip="xX")
    m.tube([(-1.0, 0.97, 0), (1.0, 0.97, 0)], 0.065, "kawara", 9)
    m.solid((0, 0.55, 0), (2.0, 1.1, 0.42))
    return m


def fence_wood():
    m = Model("fence_wood", seed=3)
    for x in (-0.95, 0.0, 0.95):
        m.box((x, 0.55, -0.03), (0.09, 1.1, 0.09), "timber")
    for y in (0.35, 0.85):
        m.box((0, y, 0.03), (2.0, 0.09, 0.035), "timber")
    for i in range(12):
        x = -0.92 + i * 0.167
        h = 0.98 + m.rng.random() * 0.06
        m.box((x, h / 2 + 0.05, 0.062), (0.12, h, 0.022), "yakisugi", skip="y")
    m.solid((0, 0.55, 0), (2.0, 1.1, 0.14))
    return m


def fence_bamboo():
    m = Model("fence_bamboo", seed=4)
    for x in (-0.97, 0.97):
        m.cyl((x, 0, 0), 0.055, 1.0, "bamboo", 9)
        for y in (0.3, 0.65):
            m.cyl((x, y, 0), 0.062, 0.025, "bamboo", 9)
    for i in range(17):
        x = -0.87 + i * 0.109
        m.tube([(x, 0.04, 0), (x + m.rng.uniform(-0.01, 0.01), 0.86 + m.rng.random() * 0.03, 0)], 0.024, "bamboo", 6)
    for y in (0.22, 0.52, 0.76):
        for z in (-0.035, 0.035):
            m.tube([(-0.97, y, z), (0.97, y, z)], 0.022, "bamboo", 6)
        for x in (-0.65, -0.21, 0.21, 0.65):
            m.tube([(x - 0.02, y - 0.03, 0.06), (x + 0.02, y + 0.03, 0.06)], 0.008, "lacquer", 5)
    m.solid((0, 0.5, 0), (2.0, 1.0, 0.14))
    return m


def stone_lantern():
    m = Model("stone_lantern", seed=5)
    m.lathe((0, 0, 0), [(0.0, 0.0), (0.34, 0.0), (0.33, 0.1), (0.24, 0.16), (0.13, 0.22), (0.11, 0.55), (0.12, 0.84), (0.14, 0.9),
                        (0.3, 0.98), (0.31, 1.07), (0.0, 1.09)], "stonecap", 6)
    m.box((0, 1.24, 0), (0.27, 0.3, 0.27), "paper")
    for x in (-0.15, 0.15):
        for z in (-0.15, 0.15):
            m.box((x, 1.24, z), (0.07, 0.32, 0.07), "stonecap", 0.012)
    m.box((0, 1.24, 0.147), (0.025, 0.3, 0.012), "stonecap")
    m.box((0, 1.24, -0.147), (0.025, 0.3, 0.012), "stonecap")
    m.lathe((0, 1.38, 0), [(0.0, 0.0), (0.25, 0.01), (0.49, 0.05), (0.5, 0.1), (0.3, 0.17), (0.13, 0.27), (0.07, 0.3), (0.13, 0.4), (0.09, 0.49), (0.0, 0.55)], "stonecap", 6)
    m.solid((0, 0.8, 0), (0.55, 1.6, 0.55))
    return m


def lantern_post(name="lantern_post", light=False):
    m = Model(name, seed=6)
    m.rock((0, 0.04, 0), (0.34, 0.14, 0.34), "rock", 1, 0.15)
    m.box((0, 1.35, 0), (0.11, 2.7, 0.11), "timber", 0.012, solid=True, grain=1)
    m.box((0, 2.62, 0.2), (0.08, 0.09, 0.62), "timber", 0.01)
    m.beam((0, 2.3, 0.05), (0, 2.58, 0.34), 0.05, 0.06)
    hanging_lantern(m, 0, 2.47, 0.43, "lantern_red", 1.0, light)
    m.box((0, 2.73, 0), (0.17, 0.05, 0.17), "iron", 0.012)
    return m


def well():
    m = Model("well", seed=7)
    for i in range(14):
        a = i * math.tau / 14
        for row in range(3):
            b = a + row * 0.22
            with m.at((0.74 * math.sin(b), 0.14 + row * 0.24, 0.74 * math.cos(b)), math.degrees(b)):
                m.box((0, 0, 0), (0.32, 0.23, 0.22), "stone", 0.04)
    m.lathe((0, 0, 0), [(0.63, 0.0), (0.63, 0.74)], "stone", 20)
    m.lathe((0, 0, 0), [(0.63, 0.35), (0.0, 0.35)], "water", 20)
    for x in (-0.82, 0.82):
        m.box((x, 1.3, 0), (0.13, 2.6, 0.13), "timber", 0.015, solid=True, grain=1)
    m.box((0, 2.35, 0), (1.85, 0.12, 0.1), "timber", 0.012)
    m.lathe((0, 2.1, 0), [(0.02, -0.05), (0.13, -0.035), (0.09, 0.0), (0.13, 0.035), (0.02, 0.05)], "timber", 12)
    m.tube([(0.1, 2.1, 0), (0.1, 1.25, 0)], 0.012, "rope", 6)
    m.lathe((0.1, 0.98, 0), [(0.0, 0.0), (0.13, 0.0), (0.17, 0.27)], "boards", 14)
    for y in (1.03, 1.19):
        m.lathe((0.1, y, 0), [(0.142 + (y - 1.03) * 0.15, 0.0), (0.147 + (y - 1.03) * 0.15, 0.03)], "iron", 14)
    cover = kit.Slope(1.15, 1.15, 0.85, 0.45, 0.06, 0.2)
    for yaw in (0, 180):
        with m.at((0, 3.05, 0), yaw):
            kit.tiles(m, cover)
            kit.under(m, cover, False)
            for side in (-1, 1):
                kit.verge(m, cover, side)
    kit.ridge(m, 1.05, 3.05, oni=0.45, courses=2)
    m.solid((0, 0.4, 0), (1.55, 0.8, 1.1))
    m.solid((0, 0.4, 0), (1.1, 0.8, 1.55))
    return m


def bridge():
    """A small arched red bridge along x, 7 m long."""
    m = Model("bridge", seed=8)
    half, high, wide = 3.5, 0.85, 1.9

    def arc(x):
        return high * (1 - (x / half) ** 2) + 0.06

    n = 30
    for i in range(n):
        a, b = -half + 2 * half * i / n, -half + 2 * half * (i + 1) / n
        m.beam((a + 0.008, arc(a), 0), (b - 0.008, arc(b), 0), wide, 0.07, "boards", 0.008)
    for i in range(8):
        a, b = -half + 2 * half * i / 8, -half + 2 * half * (i + 1) / 8
        with m.at(((a + b) / 2, (arc(a) + arc(b)) / 2, 0), roll=math.degrees(math.atan2(arc(b) - arc(a), b - a))):
            m.solid((0, -0.065, 0), (math.hypot(b - a, arc(b) - arc(a)), 0.2, wide))
    m.ramp((-half - 0.3, -0.02, 0), (-half, arc(-half) + 0.035, 0), wide)
    m.ramp((half + 0.3, -0.02, 0), (half, arc(half) + 0.035, 0), wide)
    for z in (-wide / 2, wide / 2):
        for i in range(12):
            a, b = -half + 2 * half * i / 12, -half + 2 * half * (i + 1) / 12
            m.beam((a, arc(a) - 0.1, z), (b, arc(b) - 0.1, z), 0.14, 0.2, "vermilion")
            m.beam((a, arc(a) + 0.82, z), (b, arc(b) + 0.82, z), 0.11, 0.1, "vermilion", 0.015)
            m.beam((a, arc(a) + 0.42, z), (b, arc(b) + 0.42, z), 0.05, 0.08, "vermilion")
            with m.at(((a + b) / 2, (arc(a) + arc(b)) / 2 + 0.55, z), roll=math.degrees(math.atan2(arc(b) - arc(a), b - a))):
                m.solid((0, 0, 0), (math.hypot(b - a, arc(b) - arc(a)), 1.0, 0.12))
        for i in range(5):
            x = -half + 0.05 + (2 * half - 0.1) * i / 4
            m.box((x, arc(x) + 0.45, z), (0.14, 1.0, 0.14), "vermilion", 0.02, grain=1)
            m.lathe((x, arc(x) + 0.95, z), [(0.085, 0.0), (0.085, 0.05), (0.05, 0.07), (0.09, 0.13), (0.07, 0.18), (0.0, 0.24)], "iron", 12)
    for x in (-1.2, 1.2):
        for z in (-wide / 2 + 0.1, wide / 2 - 0.1):
            m.box((x, arc(x) / 2 - 0.1, z), (0.16, arc(x) - 0.1, 0.16), "timber", 0.015, grain=1)
    return m


def water_wheel():
    """The turning part only, its axle along z."""
    m = Model("water_wheel", seed=9)
    radius = 1.5
    for z in (-0.3, 0.3):
        for i in range(24):
            a, b = i * math.tau / 24, (i + 1) * math.tau / 24
            for r, w in ((radius, 0.16), (radius * 0.72, 0.07)):
                m.beam((r * math.cos(a), r * math.sin(a), z), (r * math.cos(b), r * math.sin(b), z), 0.08, w, "timber")
        for i in range(8):
            a = i * math.tau / 8
            m.beam((0, 0, z), (radius * math.cos(a), radius * math.sin(a), z), 0.08, 0.1, "timber")
    for i in range(20):
        a = i * math.tau / 20
        with m.at((radius * math.cos(a), radius * math.sin(a), 0), roll=math.degrees(a)):
            m.box((0.08, 0, 0), (0.34, 0.035, 0.66), "boards", 0.006, grain=2)
            m.box((0.23, 0.08, 0), (0.035, 0.18, 0.66), "boards", 0.006, grain=2)
    m.tube([(0, 0, -0.55), (0, 0, 0.55)], 0.12, "timber", 10)
    return m


def wheel_stand():
    m = Model("wheel_stand", seed=10)
    for z in (-0.52, 0.52):
        m.beam((-0.6, 0, z), (0, 1.35, z), 0.13, 0.13)
        m.beam((0.6, 0, z), (0, 1.35, z), 0.13, 0.13)
        m.box((0, 0.55, z), (0.8, 0.1, 0.09), "timber", 0.01)
        m.solid((0, 0.7, z), (0.7, 1.4, 0.16))
    for z in (-0.3, 0.3):
        m.rock((-1.75, 0.1, z), (0.4, 0.3, 0.4), "rock", 1)
    m.box((-1.6, 2.95, 0), (2.0, 0.05, 0.5), "boards", grain=0)
    for z in (-0.26, 0.26):
        m.box((-1.6, 3.05, z), (2.0, 0.16, 0.04), "boards", 0.006)
    for x in (-2.4, -1.25):
        for z in (-0.32, 0.32):
            m.box((x, 1.46, z), (0.11, 2.92, 0.11), "timber", 0.01, grain=1)
    return m


def stepping_stones():
    m = Model("stepping_stones", seed=12)
    for i in range(7):
        m.rock((math.sin(i * 1.9) * 0.22, 0.0, -2.1 + i * 0.7), (0.56 + m.rng.random() * 0.14, 0.11, 0.46), "rock", 2, 0.14)
    return m


def bicycle():
    m = Model("bicycle", seed=13)
    for x in (-0.55, 0.55):
        ring = [(x + 0.34 * math.cos(a), 0.36 + 0.34 * math.sin(a), 0) for a in (i * math.tau / 20 for i in range(21))]
        m.tube(ring, 0.025, "rubber", 7, False)
        m.tube([(x + 0.3 * math.cos(a), 0.36 + 0.3 * math.sin(a), 0) for a in (i * math.tau / 20 for i in range(21))], 0.01, "iron", 5, False)
        for i in range(10):
            a = i * math.tau / 10
            m.tube([(x, 0.36, 0), (x + 0.3 * math.cos(a), 0.36 + 0.3 * math.sin(a), 0)], 0.003, "brass", 3, False)
        m.tube([(x + 0.4 * math.cos(a), 0.36 + 0.4 * math.sin(a), 0) for a in (0.5 + i * 2.1 / 8 for i in range(9))], 0.018, "cloth_green", 6)
    for a, b in (((-0.55, 0.36), (-0.02, 0.32)), ((-0.02, 0.32), (-0.2, 0.86)), ((-0.55, 0.36), (-0.19, 0.82)), ((-0.19, 0.8), (0.37, 0.84)),
                 ((-0.02, 0.32), (0.39, 0.76)), ((0.55, 0.36), (0.33, 1.02)), ((0.33, 1.02), (0.22, 1.08))):
        m.tube([(a[0], a[1], 0), (b[0], b[1], 0)], 0.018, "cloth_green", 7)
    m.tube([(0.22, 1.08, -0.27), (0.22, 1.08, 0.27)], 0.012, "iron", 6)
    for z in (-0.27, 0.27):
        m.tube([(0.22, 1.08, z * 0.72), (0.22, 1.08, z)], 0.02, "rubber", 6)
    m.box((-0.23, 0.9, 0), (0.27, 0.06, 0.13), "lacquer", 0.025)
    m.box((0.66, 0.86, 0), (0.28, 0.22, 0.32), "boards", 0.02)
    m.box((-0.62, 0.74, 0), (0.34, 0.025, 0.16), "iron")
    m.tube([(-0.02, 0.32, -0.14), (-0.02, 0.32, 0.14)], 0.015, "iron", 6)
    m.tube([(-0.35, 0.34, 0.05), (-0.5, 0.0, 0.2)], 0.012, "iron", 5)
    m.solid((0, 0.55, 0), (1.7, 1.1, 0.4))
    return m


def vending_machine():
    m = Model("vending_machine", seed=14)
    m.box((0, 0.94, 0), (1.05, 1.84, 0.72), "red_paint", 0.04, solid=True, grain=1)
    m.box((0, 0.015, 0), (0.95, 0.03, 0.62), "iron")
    m.box((0, 1.28, 0.362), (0.92, 0.95, 0.012), "screen")
    colours = ("cloth_indigo", "red_paint", "leaf", "flower", "brass", "white_paint")
    for row in range(3):
        y = 0.9 + row * 0.31
        m.box((0, y - 0.012, 0.4), (0.92, 0.025, 0.08), "iron")
        for i in range(7):
            x = -0.39 + i * 0.13
            mat = colours[(i + row * 2) % len(colours)]
            m.lathe((x, y, 0.405), [(0.0, 0.0), (0.037, 0.0), (0.037, 0.15), (0.018, 0.19), (0.018, 0.21), (0.0, 0.21)], mat, 9)
            m.box((x, y - 0.045, 0.442), (0.07, 0.035, 0.012), "white_paint")
    for x in (-0.47, 0.47):
        m.box((x, 1.28, 0.41), (0.05, 1.0, 0.11), "white_paint", 0.01)
    m.box((0, 1.79, 0.4), (0.99, 0.06, 0.1), "white_paint", 0.01)
    m.box((0, 0.73, 0.4), (0.99, 0.08, 0.1), "white_paint", 0.01)
    m.box((0.3, 0.55, 0.37), (0.12, 0.2, 0.03), "iron", 0.008)
    m.box((-0.06, 0.25, 0.37), (0.7, 0.2, 0.02), "lacquer", 0.008)
    m.lamp((0, 1.3, 0.8), 0.8, 4.0, True)
    return m


def cart():
    """A two-wheeled wooden hand cart with a load."""
    m = Model("cart", seed=15)
    for z in (-0.68, 0.68):
        ring = [(0.55 * math.cos(a), 0.55 + 0.55 * math.sin(a), z) for a in (i * math.tau / 18 for i in range(19))]
        m.tube(ring, 0.045, "timber", 7, False)
        for i in range(8):
            a = i * math.tau / 8
            m.tube([(0, 0.55, z), (0.55 * math.cos(a), 0.55 + 0.55 * math.sin(a), z)], 0.024, "timber", 5, False)
        m.tube([(0, 0.55, z - 0.05), (0, 0.55, z + 0.05)], 0.09, "iron", 10)
    m.tube([(0, 0.55, -0.7), (0, 0.55, 0.7)], 0.04, "iron", 8)
    for i in range(8):
        m.box((0, 0.66, -0.52 + i * 0.149), (1.7, 0.05, 0.135), "boards", 0.008)
    for z in (-0.56, 0.56):
        m.box((0, 0.82, z), (1.7, 0.14, 0.05), "boards", 0.01)
        m.beam((0.7, 0.66, z * 0.75), (2.0, 0.42, z * 0.75), 0.07, 0.07)
    for x, z in ((-0.5, -0.25), (-0.45, 0.27), (0.05, 0.0)):
        _bale(m, x, 0.87, z)
    m.solid((0, 0.55, 0), (1.8, 1.1, 1.45))
    return m


def _bale(m, x, y, z):
    m.tube([(x - 0.3, y, z), (x - 0.15, y, z), (x + 0.15, y, z), (x + 0.3, y, z)], [0.15, 0.2, 0.2, 0.15], "rope", 10)
    for s in (-0.17, 0.0, 0.17):
        m.tube([(x + s - 0.015, y, z), (x + s + 0.015, y, z)], 0.208, "boards", 10, False)


def barrels():
    """Three sake barrels wrapped in straw rope."""
    m = Model("barrels", seed=16)
    for x, y, z in ((-0.4, 0.0, 0.0), (0.4, 0.0, 0.02), (0.0, 0.69, 0.0)):
        m.lathe((x, y, z), [(0.0, 0.0), (0.31, 0.0), (0.37, 0.22), (0.37, 0.48), (0.32, 0.68), (0.0, 0.68)], "cloth_white", 18)
        for h, r in ((0.06, 0.325), (0.17, 0.365), (0.56, 0.365), (0.64, 0.335)):
            m.lathe((x, y + h, z), [(r, 0.0), (r + 0.016, 0.02), (r, 0.045)], "rope", 18)
        fur.picture(m, "tea", (x, y + 0.36, z + 0.378), 0.3, 0.26)
    m.solid((0, 0.34, 0), (1.55, 0.68, 0.75))
    m.solid((0, 1.0, 0), (0.75, 0.66, 0.75))
    return m


def flower_pots():
    m = Model("flower_pots", seed=17)
    for x, z, s in ((-0.34, 0.0, 1.0), (0.08, 0.08, 1.3), (0.45, -0.05, 0.8)):
        m.lathe((x, 0, z), [(0.0, 0.0), (0.09 * s, 0.0), (0.14 * s, 0.2 * s), (0.155 * s, 0.22 * s), (0.12 * s, 0.22 * s), (0.11 * s, 0.19 * s), (0.0, 0.19 * s)], "earth", 14)
        for i in range(int(16 * s)):
            a, r = i * 2.4, 0.11 * s * math.sqrt(i / (16 * s))
            p = (x + r * math.cos(a), 0.26 * s + m.rng.random() * 0.1 * s, z + r * math.sin(a))
            m.rock(p, (0.09 * s, 0.07 * s, 0.09 * s), "leaf" if i % 4 else ("flower" if s > 0.9 else "cloth_white"), 0, 0.45)
    return m


def bench():
    """A tea bench with red felt and a large paper umbrella."""
    m = Model("bench", seed=18)
    m.box((0, 0.42, 0), (1.8, 0.07, 0.75), "cloth_red", 0.02)
    for x in (-0.8, 0.8):
        for z in (-0.3, 0.3):
            m.box((x, 0.2, z), (0.07, 0.4, 0.07), "timber", 0.008)
    m.solid((0, 0.23, 0), (1.8, 0.45, 0.75))
    m.tube([(-1.2, 0, -0.35), (-1.2, 2.45, -0.35)], 0.032, "bamboo", 8)
    top = (-1.2, 2.62, -0.35)
    for i in range(20):
        a, b = i * math.tau / 20, (i + 1) * math.tau / 20
        rim_a = (top[0] + 1.35 * math.cos(a), 2.18, top[2] - 1.35 * math.sin(a))
        rim_b = (top[0] + 1.35 * math.cos(b), 2.18, top[2] - 1.35 * math.sin(b))
        m.face([rim_a, rim_b, top], "cloth_red")
        m.face([top, rim_b, rim_a], "cloth_red")
        m.tube([(top[0], 2.6, top[2]), rim_a], 0.008, "bamboo", 4, False)
    for x in (-0.35, 0.3):
        m.lathe((x, 0.455, 0.05), [(0.0, 0.0), (0.03, 0.0), (0.045, 0.08), (0.038, 0.08), (0.028, 0.012)], "ceramic", 10)
    return m


def stall(name, cell, curtain):
    """A food stall with a counter, stools and a tiled roof."""
    m = Model(name, seed=19)
    m.box((0, 0.5, 0.55), (2.9, 1.0, 0.5), "boards", 0.015, solid=True, grain=1)
    m.box((0, 1.04, 0.6), (3.1, 0.07, 0.68), "hinoki", 0.015, grain=0)
    for x in (-1.4, -0.7, 0.0, 0.7, 1.4):
        m.box((x, 0.5, 0.81), (0.07, 1.0, 0.035), "timber", 0.008)
    m.box((0, 0.45, -0.75), (2.9, 0.9, 0.12), "yakisugi", solid=True, grain=1)
    for x in (-1.45, 1.45):
        for z in (-0.75, 0.75):
            m.box((x, 1.25, z), (0.11, 2.5, 0.11), "timber", 0.012, solid=True, grain=1)
    roof = kit.Slope(1.85, 1.85, 1.3, 0.55, 0.08, 0.2)
    for yaw in (0, 180):
        with m.at((0, 3.02, 0), yaw):
            kit.tiles(m, roof)
            kit.under(m, roof, False)
            for side in (-1, 1):
                kit.verge(m, roof, side)
    kit.ridge(m, 1.75, 3.02, oni=0.5, courses=2)
    for z in (-0.75, 0.75):
        m.box((0, 2.44, z), (3.1, 0.12, 0.09), "timber", 0.01)
    noren(m, curtain, 0, 2.38, 0.86, 2.6, 0.45)
    sign_board(m, cell, 0, 2.75, 1.05, 0.9, 0.5)
    for x in (-1.62, 1.62):
        hanging_lantern(m, x, 2.3, 0.95, "lantern_red", 1.1, x < 0)
    for x in (-0.9, 0.0, 0.9):
        m.cyl((x, 0.56, 1.35), 0.18, 0.07, "timber", 14)
        for i in range(3):
            a = i * math.tau / 3
            m.tube([(x + 0.09 * math.cos(a), 0.56, 1.35 + 0.09 * math.sin(a)), (x + 0.16 * math.cos(a), 0, 1.35 + 0.16 * math.sin(a))], 0.022, "timber", 6)
        m.solid((x, 0.3, 1.35), (0.3, 0.6, 0.3))
        m.lathe((x + 0.1, 1.075, 0.66), [(0.0, 0.0), (0.05, 0.0), (0.12, 0.1), (0.105, 0.1), (0.045, 0.015)], "lacquer" if x else "ceramic", 14)
    m.lathe((-0.8, 1.075, -0.1), [(0.0, 0.0), (0.24, 0.0), (0.27, 0.35), (0.0, 0.36)], "iron", 16)
    m.box((-0.8, 0.54, -0.1), (0.7, 1.08, 0.6), "earth", 0.05)
    m.box((-0.8, 0.25, 0.205), (0.22, 0.16, 0.012), "glow")
    for i in range(5):
        x = 0.35 + i * 0.16
        m.tube([(x, 1.08, 0.45), (x, 1.34, 0.4)], 0.006, "bamboo", 5)
        for k, mat in enumerate(("cloth_white", "flower", "leaf")):
            m.rock((x, 1.34 - k * 0.075, 0.4 + k * 0.014), (0.075, 0.075, 0.075), mat, 1, 0.04)
    return m


def stage():
    """A low dancing stage, 8 by 6 m, with lantern strings around it."""
    m = Model("stage", seed=20)
    w, d, h = 8.0, 6.0, 0.55
    for i in range(int(d / 0.3)):
        m.box((0, h - 0.035, -d / 2 + 0.15 + i * 0.3), (w, 0.07, 0.288), "boards", 0.008, grain=0)
    for x in (-w / 2 + 0.1, -w / 6, w / 6, w / 2 - 0.1):
        for z in (-d / 2 + 0.1, d / 2 - 0.1):
            m.box((x, (h - 0.07) / 2, z), (0.18, h - 0.07, 0.18), "timber", 0.015, grain=1)
    for z in (-d / 2 + 0.03, d / 2 - 0.03):
        m.box((0, h - 0.17, z), (w, 0.2, 0.05), "vermilion", 0.008)
    for x in (-w / 2 + 0.03, w / 2 - 0.03):
        m.box((x, h - 0.17, 0), (0.05, 0.2, d), "vermilion", 0.008)
    m.solid((0, h / 2, 0), (w, h, d))
    for z, x, length, along in ((d / 2, 0, w, True), (-d / 2, 0, w, True), (0, -w / 2, d, False), (0, w / 2, d, False)):
        sign = 1 if (z or x) > 0 else -1
        if along:
            m.ramp((0, 0, z + sign * h * 1.6), (0, h, z), length)
        else:
            m.ramp((x + sign * h * 1.6, 0, 0), (x, h, 0), length)
    for x in (-w / 2 + 0.15, w / 2 - 0.15):
        for z in (-d / 2 + 0.15, d / 2 - 0.15):
            m.box((x, 1.9, z), (0.12, 2.8, 0.12), "vermilion", 0.015, solid=True, grain=1)
    for z in (-d / 2 + 0.15, d / 2 - 0.15):
        _string(m, (-w / 2 + 0.15, 3.25, z), (w / 2 - 0.15, 3.25, z), 9)
    for x in (-w / 2 + 0.15, w / 2 - 0.15):
        _string(m, (x, 3.25, -d / 2 + 0.15), (x, 3.25, d / 2 - 0.15), 7)
    with m.at((0, h, -0.9)):
        m.lathe((0, 0, 0), [(0.0, 0.1), (0.32, 0.1), (0.42, 0.35), (0.42, 0.65), (0.32, 0.9), (0.0, 0.9)], "timber", 18)
        for y, r in ((0.9, 0.33), (0.08, 0.33)):
            m.cyl((0, y, 0), r, 0.03, "cloth_white", 18)
        for s in (-0.25, 0.25):
            m.beam((s, 0, -0.3), (s, 0.3, 0.3), 0.07, 0.07)
        m.solid((0, 0.5, 0), (0.8, 1.0, 0.8))
    for x in (-2.0, 2.0):
        m.lamp((x, 3.0, 0), 1.2, 8.0, True)
    return m


def _string(m, a, b, count):
    """A sagging cord with small lanterns."""
    def at(t):
        return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - 0.25 * 4 * t * (1 - t), a[2] + (b[2] - a[2]) * t)

    m.tube([at(i / 12) for i in range(13)], 0.008, "rope", 4, False)
    for i in range(count):
        x, y, z = at((i + 0.5) / count)
        hanging_lantern(m, x, y - 0.1, z, "lantern_white" if i % 2 else "lantern_red", 0.65)


def lantern_string():
    """Two posts 8 m apart with lanterns between them, to hang over a lane."""
    m = Model("lantern_string", seed=21)
    for x in (-4.0, 4.0):
        m.box((x, 1.85, 0), (0.12, 3.7, 0.12), "timber", 0.012, solid=True, grain=1)
    _string(m, (-4.0, 3.62, 0), (4.0, 3.62, 0), 11)
    return m


def notice_board():
    """The village board with a travel poster under a little roof."""
    m = Model("notice_board", seed=27)
    for x in (-0.6, 0.6):
        m.box((x, 1.05, 0), (0.1, 2.1, 0.1), "timber", 0.012, solid=True, grain=1)
    m.box((0, 1.35, -0.01), (1.12, 1.25, 0.05), "boards", 0.01, grain=1)
    fur.framed_art(m, "poster_1", (-0.14, 1.35, 0.02), 0.72, 1.08)
    fur.picture(m, "tea", (0.38, 1.62, 0.02), 0.26, 0.26)
    fur.picture(m, "dango", (0.38, 1.2, 0.02), 0.3, 0.2)
    cap = kit.Slope(0.85, 0.85, 0.3, 0.16, 0.0, 0.1)
    for yaw in (0, 180):
        with m.at((0, 2.25, 0), yaw):
            kit.tiles(m, cap)
            kit.under(m, cap, False)
    m.tube([(-0.85, 2.3, 0), (0.85, 2.3, 0)], 0.06, "kawara", 8)
    return m


def signpost():
    m = Model("signpost", seed=22)
    m.box((0, 0.9, 0), (0.12, 1.8, 0.12), "timber", 0.015, solid=True, grain=1)
    for y, yaw, cell in ((1.6, 20, "tea"), (1.22, -65, "onsen")):
        with m.at((0, y, 0), yaw):
            m.box((0.34, 0, 0), (0.72, 0.3, 0.045), "boards", 0.012)
            fur.picture(m, cell, (0.4, 0, 0.026), 0.32, 0.24)
    m.box((0, 1.84, 0), (0.18, 0.06, 0.18), "timber", 0.02)
    return m


def vegetable_plot():
    """Raised beds of greens, 6 by 4 m."""
    m = Model("vegetable_plot", seed=24)
    for row in range(5):
        z = -1.6 + row * 0.8
        m.tube([(-2.9, -0.04, z), (-2.7, 0.0, z), (2.7, 0.0, z), (2.9, -0.04, z)], [0.1, 0.19, 0.19, 0.1], "soil", 8)
        x = -2.6
        while x < 2.6:
            size = 0.18 + m.rng.random() * 0.14 + (0.1 if row % 2 else 0.0)
            for i in range(3):
                a = i * 2.1 + x
                m.rock((x + 0.07 * math.cos(a), 0.2 + size * 0.2, z + 0.07 * math.sin(a)), (size, size * (0.8 if row != 2 else 1.6), size), "leaf", 0, 0.45)
            x += 0.42
    return m


def woodpile():
    m = Model("woodpile", seed=25)
    for row in range(5):
        for i in range(12 - row % 2):
            x = -0.95 + i * 0.17 + (row % 2) * 0.085
            y = 0.1 + row * 0.15
            r = 0.07 + m.rng.random() * 0.018
            m.tube([(x, y, -0.3 + m.rng.random() * 0.05), (x, y, 0.3 + m.rng.random() * 0.05)], r, "timber", 7, False)
            with m.at((x, y, 0.33), 0, 90):
                m.lathe((0, 0, 0), [(r, 0.0), (0.0, 0.004)], "hinoki", 7)
    for x in (-1.08, 1.08):
        m.box((x, 0.45, 0), (0.08, 0.9, 0.08), "timber", 0.01, grain=1)
    m.box((0, 0.93, 0), (2.4, 0.04, 0.8), "boards", 0.008, roll=3, grain=0)
    m.solid((0, 0.45, 0), (2.2, 0.9, 0.7))
    return m


def laundry():
    """A drying pole with cloths."""
    m = Model("laundry", seed=26)
    for x in (-1.4, 1.4):
        m.box((x, 0.85, 0), (0.07, 1.7, 0.07), "timber", 0.008, solid=True, grain=1)
    m.tube([(-1.55, 1.68, 0), (1.55, 1.68, 0)], 0.025, "bamboo", 8)
    x = -1.1
    for mat, wide, long in (("cloth_white", 0.55, 0.8), ("cloth_indigo", 0.7, 1.0), ("cloth_red", 0.35, 0.55), ("cloth_white", 0.45, 0.6)):
        for z in (-0.028, 0.028):
            m.face([(x, 1.7 - long, z * 2.5), (x + wide, 1.7 - long, z * 1.5), (x + wide, 1.7, z), (x, 1.7, z)][:: 1 if z > 0 else -1], mat)
        x += wide + 0.08
    return m


PROPS = [vegetable_plot, woodpile, laundry, stone_wall, fence_wood, fence_bamboo, stone_lantern, lantern_post, well, bridge, water_wheel, wheel_stand, stepping_stones,
         bicycle, vending_machine, cart, barrels, flower_pots, bench, stage, lantern_string, signpost,
         notice_board]
PROP_MODELS = {f.__name__: f for f in PROPS}
PROP_MODELS["lantern_post_lit"] = lambda: lantern_post("lantern_post_lit", True)
PROP_MODELS["stall_ramen"] = lambda: stall("stall_ramen", "ramen", "noren_ramen")
PROP_MODELS["stall_dango"] = lambda: stall("stall_dango", "dango", "noren_tea")
