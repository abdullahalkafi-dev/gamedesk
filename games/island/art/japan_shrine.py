"""The shrine on the hill: torii gates in three sizes, stairs, the hall and what stands around it."""
import math

import japan_furniture as fur
import japan_kit as kit
from japan_houses import hanging_lantern
from japan_lib import Model
from japan_scene import Scene, line

TORII = {"small": (2.3, 2.6), "medium": (3.6, 3.9), "large": (6.0, 6.2)}


def torii(size):
    width, height = TORII[size]
    m = Model(f"torii_{size}", "shrine", seed=30)
    r = width * 0.055
    half = width / 2
    for side in (-1, 1):
        x = side * half
        m.lathe((x, 0, 0), [(r * 1.7, 0.0), (r * 1.6, height * 0.045), (r * 1.15, height * 0.06)], "rock", 14)
        m.tube([(x * 1.04, 0.0, 0), (x * 0.97, height * 0.93, 0)], [r, r * 0.88], "vermilion", 14)
        m.lathe((x * 1.037, 0, 0), [(r * 1.12, height * 0.055), (r * 1.1, height * 0.15)], "lacquer", 14)
        m.solid((x, height / 2, 0), (r * 2, height, r * 2))
        m.box((x * 0.985, height * 0.755, 0), (r * 0.8, r * 0.8, r * 3.0), "lacquer", r * 0.1)
    m.box((0, height * 0.755, 0), (width * 1.22, height * 0.065, r * 1.1), "vermilion", r * 0.15)
    m.box((0, height * 0.835, 0), (r * 1.5, height * 0.095, r * 0.8), "lacquer", r * 0.1)
    n = 14
    wide = half * 1.42
    for part, (lift, thick, deep, mat) in enumerate(((0.92, 0.062, 1.8, "vermilion"), (0.975, 0.045, 2.3, "lacquer"))):
        reach = wide * (1.0 + part * 0.05)

        def at(t):
            return (reach * t, height * lift + height * 0.055 * abs(t) ** 2.6, 0)

        for i in range(n):
            a, b = -1 + 2 * i / n, -1 + 2 * (i + 1) / n
            m.beam(at(a), at(b), r * deep, height * thick, mat, r * 0.12)
    return m


def fox():
    """A guardian fox sitting on its plinth, facing +z."""
    m = Model("fox", "shrine", seed=31)
    m.box((0, 0.12, 0), (0.9, 0.24, 1.0), "stonecap", 0.04)
    m.box((0, 0.6, 0), (0.66, 0.72, 0.76), "stone", 0.05)
    m.box((0, 1.02, 0), (0.82, 0.12, 0.92), "stonecap", 0.035)
    m.rock((0, 1.34, -0.14), (0.44, 0.52, 0.56), "stonecap", 3, 0.05)
    m.tube([(0, 1.32, -0.02), (0, 1.62, 0.08), (0, 1.86, 0.11)], [0.19, 0.14, 0.1], "stonecap", 10)
    m.rock((0, 1.93, 0.13), (0.26, 0.23, 0.26), "stonecap", 3, 0.04)
    m.tube([(0, 1.9, 0.2), (0, 1.86, 0.34), (0, 1.85, 0.41)], [0.085, 0.045, 0.018], "stonecap", 8)
    for side in (-1, 1):
        m.tube([(side * 0.08, 2.0, 0.11), (side * 0.11, 2.12, 0.1), (side * 0.12, 2.22, 0.09)], [0.055, 0.035, 0.004], "stonecap", 6)
        m.tube([(side * 0.12, 1.48, 0.08), (side * 0.12, 1.1, 0.24), (side * 0.12, 1.1, 0.34)], [0.075, 0.048, 0.055], "stonecap", 8)
        m.rock((side * 0.2, 1.2, -0.12), (0.18, 0.28, 0.34), "stonecap", 2, 0.05)
        m.rock((side * 0.055, 1.96, 0.245), (0.03, 0.022, 0.02), "lacquer", 0, 0.0)
    m.tube([(0, 1.16, -0.36), (0.02, 1.42, -0.56), (0.04, 1.78, -0.54), (0.03, 2.04, -0.4)], [0.09, 0.16, 0.14, 0.015], "stonecap", 10)
    # the red bib
    m.prism([(-0.15, 1.68), (0.0, 1.45), (0.15, 1.68)], 0.19, 0.215, "cloth_red")
    m.tube([(0.125 * math.cos(a), 1.69, 0.085 + 0.125 * math.sin(a)) for a in (math.tau * i / 14 for i in range(15))], 0.022, "cloth_red", 6, False)
    m.solid((0, 1.0, 0), (0.85, 2.0, 0.95))
    return m


def offering_box(m, pos):
    with m.at(pos):
        m.box((0, 0.36, 0), (1.5, 0.6, 0.7), "boards", 0.02, solid=True, grain=0)
        for x in (-0.72, 0.72):
            for z in (-0.32, 0.32):
                m.box((x, 0.34, z), (0.11, 0.68, 0.11), "timber", 0.015, grain=1)
        for i in range(7):
            m.box((-0.6 + i * 0.2, 0.69, 0), (0.07, 0.06, 0.66), "timber", 0.012)
        for x in (-0.45, 0.0, 0.45):
            m.box((x, 0.38, 0.356), (0.16, 0.16, 0.012), "brass", 0.004, roll=45)


def shimenawa(m, a, b, thick=0.14, papers=4):
    """A twisted straw rope that sags between two points, with folded white paper."""
    def at(t):
        return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - 0.3 * 4 * t * (1 - t), a[2] + (b[2] - a[2]) * t)

    n = 36
    for strand in (0.0, math.pi):
        points, radii = [], []
        for i in range(n + 1):
            t = i / n
            r = thick * (0.45 + 0.55 * math.sin(math.pi * t) ** 0.6)
            x, y, z = at(t)
            angle = t * 42 + strand
            points.append((x, y + math.sin(angle) * r * 0.5, z + math.cos(angle) * r * 0.5))
            radii.append(r * 0.7)
        m.tube(points, radii, "rope", 8)
    for i in range(papers):
        x, y, z = at((i + 0.5) / papers)
        top = y - thick
        for k in range(4):
            dx = 0.06 * (k % 2)
            pts = [(x - 0.07 + dx, top - 0.13 * (k + 1), z + 0.06), (x + 0.05 + dx, top - 0.13 * (k + 1), z + 0.06),
                   (x + 0.05 + dx, top - 0.13 * k + 0.02, z + 0.06), (x - 0.07 + dx, top - 0.13 * k + 0.02, z + 0.06)]
            m.face(pts, "cloth_white")
            m.face(pts[::-1], "cloth_white")


def hall():
    """The worship hall: a raised floor, red posts, a great curved roof and the bell before the steps."""
    m = Model("hall", "shrine", seed=32)
    w, d, h, floor = 11.0, 7.0, 3.2, 1.0
    for i in range(5):
        for j in range(4):
            x, z = -w / 2 - 0.9 + i * (w + 1.8) / 4, -d / 2 - 0.9 + j * (d + 1.8) / 3
            m.rock((x, 0.06, z), (0.55, 0.24, 0.55), "rock", 1, 0.15)
            m.cyl((x, 0.06, z), 0.15, floor - 0.1, "vermilion", 12)
    m.box((0, floor - 0.1, 0), (w + 2.2, 0.2, d + 2.2), "boards", 0.02, grain=0)
    m.box((0, floor - 0.32, 0), (w + 1.9, 0.16, d + 1.9), "vermilion", 0.015)
    m.solid((0, floor / 2, 0), (w + 2.2, floor, d + 2.2))
    kit.wall(m, (-w / 2, d / 2), (w / 2, d / 2), floor, h, "plaster",
             [(2.0, 2.2, 0.8, 2.3, "window"), (5.5, 2.4, 0.0, 2.45, "open"), (9.0, 2.2, 0.8, 2.3, "window")], frame="vermilion", post=0.22)
    for a, b, holes in (((w / 2, d / 2), (w / 2, -d / 2), [(3.5, 1.8, 1.0, 2.2, "window")]), ((w / 2, -d / 2), (-w / 2, -d / 2), []),
                        ((-w / 2, -d / 2), (-w / 2, d / 2), [(3.5, 1.8, 1.0, 2.2, "window")])):
        kit.wall(m, a, b, floor, h, "plaster", holes, frame="vermilion", post=0.22)
    for x, slide in ((-0.6, -1.0), (0.6, 1.0)):
        m.door("slide", "lattice", (x, floor, d / 2 + 0.16), 0, slide)
    kit.irimoya_roof(m, w, d, floor + h, 3.6, 2.0, oni=1.4)
    # crossed beam ends and short logs on the ridge
    top = floor + h - 0.14 + 3.6
    for side in (-1, 1):
        x = side * 3.1
        for s in (-1, 1):
            m.beam((x, top + 0.05, s * 0.55), (x, top + 1.35, -s * 0.55), 0.12, 0.16, "timber", 0.015)
            m.box((x, top + 1.33, -s * 0.54), (0.15, 0.17, 0.17), "gold", 0.02)
    for x in (-1.8, -0.6, 0.6, 1.8):
        m.tube([(x, top + 0.46, -0.42), (x, top + 0.46, 0.42)], 0.11, "timber", 10)
        for z in (-0.43, 0.43):
            m.tube([(x, top + 0.46, z - 0.01), (x, top + 0.46, z + 0.01)], 0.115, "gold", 10)
    # the porch roof over the steps
    front = d / 2 + 1.9
    m.box((0, floor - 0.1, front - 0.4), (3.8, 0.198, 0.8), "boards", 0.02, grain=0)
    m.solid((0, floor / 2, front - 0.4), (3.8, floor, 0.8))
    kit.pent_roof(m, 5.6, floor + h - 0.02, 3.0, (0, 0, front - 0.6), 0, 0.7)
    for x in (-2.4, 2.4):
        m.rock((x, 0.05, front + 2.0), (0.6, 0.26, 0.6), "rock", 1, 0.1)
        m.box((x, 1.72, front + 2.0), (0.24, 3.3, 0.24), "vermilion", 0.03, solid=True, grain=1)
        m.beam((x, floor + h - 0.55, front - 0.4), (x, floor + h - 0.8, front + 2.0), 0.16, 0.22, "vermilion")
    m.box((0, floor + h - 0.85, front + 2.0), (5.5, 0.28, 0.2), "vermilion", 0.025)
    shimenawa(m, (-2.3, floor + h - 1.0, front + 2.15), (2.3, floor + h - 1.0, front + 2.15), 0.17, 5)
    # steps
    for i in range(5):
        y = floor * (i + 1) / 5
        m.box((0, y / 2, front + 0.3 * (5 - i - 0.5)), (3.6, y, 0.32), "boards", 0.02, grain=0)
    m.ramp((0, -0.02, front + 1.75), (0, floor, front), 3.6)
    # veranda railing
    half_x, half_z = w / 2 + 1.0, d / 2 + 1.0
    for a, b in (((-half_x, half_z), (-1.9, half_z)), ((1.9, half_z), (half_x, half_z)), ((half_x, half_z), (half_x, -half_z)),
                 ((half_x, -half_z), (-half_x, -half_z)), ((-half_x, -half_z), (-half_x, half_z))):
        railing(m, a, b, floor)
    offering_box(m, (0, floor, d / 2 + 1.25))
    # bell and rope above the offering box
    bell_y = floor + 2.62
    m.lathe((0, bell_y - 0.16, front + 0.2), [(0.0, 0.0), (0.12, 0.02), (0.18, 0.13), (0.16, 0.26), (0.06, 0.32), (0.0, 0.33)], "gold", 18)
    m.box((0, bell_y - 0.1, front + 0.2), (0.3, 0.025, 0.37), "lacquer")
    m.tube([(0, bell_y + 0.17, front + 0.2), (0, floor + h - 0.3, front + 0.1)], 0.015, "iron", 6)
    for k, mat in enumerate(("cloth_red", "cloth_white", "rope")):
        a = math.tau * k / 3
        m.tube([(0.03 * math.cos(a + t * 14), bell_y - 0.15 - t * 1.35, front + 0.2 + 0.03 * math.sin(a + t * 14)) for t in (i / 20 for i in range(21))],
               0.024, mat, 7)
    m.lathe((0, bell_y - 1.72, front + 0.2), [(0.03, 0.0), (0.09, 0.02), (0.05, 0.22), (0.03, 0.24)], "rope", 10)
    m.use("bell", (0, floor + 1.4, front + 0.2), (0.8, 1.6, 0.8), "Ring the bell")
    m.box((0, floor + h - 0.36, d / 2 + 0.2), (0.62, 0.62, 0.05), "gold", 0.012)
    fur.picture(m, "shrine", (0, floor + h - 0.36, d / 2 + 0.23), 0.28, 0.56)
    fur.framed_art(m, "scroll_3", (0, floor + 1.7, -d / 2 + 0.09), 0.8, 1.6)
    for x in (-3.0, 3.0):
        with m.at((x, floor, -d / 2 + 0.09)):
            fur.framed_art(m, "scroll_1" if x < 0 else "scroll_2", (0, 1.6, 0), 0.75, 1.5)
    with m.inside():
        kit.boards_floor(m, -w / 2 + 0.1, -d / 2 + 0.1, w / 2 - 0.1, d / 2 - 0.1, floor + 0.004, "hinoki")
        m.box((0, floor + h + 0.02, 0), (w - 0.1, 0.03, d - 0.1), "boards", skip="Y", grain=0)
        # the altar
        m.box((0, floor + 0.35, -d / 2 + 0.85), (3.0, 0.7, 1.0), "hinoki", 0.02, solid=True, grain=0)
        m.box((0, floor + 0.85, -d / 2 + 0.65), (1.8, 0.3, 0.55), "hinoki", 0.02, grain=0)
        m.lathe((0, floor + 1.0, -d / 2 + 0.65), [(0.0, 0.0), (0.12, 0.0), (0.05, 0.06), (0.22, 0.3), (0.0, 0.32)], "gold", 20)
        for x in (-1.1, 1.1):
            fur.vase(m, (x, floor + 0.7, -d / 2 + 0.85), "leaf")
            fur.andon(m, (x * 2.4, floor, -d / 2 + 0.8))
        for x in (-1.6, 0.0, 1.6):
            fur.cushion(m, (x, floor, 0.6), 0, "cloth_red")
    for x in (-3.6, 3.6):
        hanging_lantern(m, x, floor + h - 0.45, front - 0.1, "lantern_white", 1.4, True)
    return m


def railing(m, a, b, y, height=0.85):
    """A red rail from a to b (x, z) on a floor at y."""
    length = math.dist(a, b)
    n = max(1, round(length / 1.4))
    for i in range(n + 1):
        x, z = a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n
        m.box((x, y + height / 2, z), (0.11, height, 0.11), "vermilion", 0.015, grain=1)
        m.lathe((x, y + height, z), [(0.07, 0.0), (0.07, 0.04), (0.04, 0.06), (0.07, 0.1), (0.0, 0.17)], "iron", 10)
    for h, thick in ((height - 0.07, 0.09), (height * 0.5, 0.06)):
        m.beam((a[0], y + h, a[1]), (b[0], y + h, b[1]), thick, thick, "vermilion", 0.01)
    yaw = math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))
    m.solid(((a[0] + b[0]) / 2, y + 0.55, (a[1] + b[1]) / 2), (length, 1.1, 0.1), yaw)


def purification():
    """The stone basin for washing hands, under its own little roof."""
    m = Model("purification", "shrine", seed=33)
    m.box((0, 0.3, 0), (1.9, 0.6, 1.0), "stone", 0.06)
    for x in (-0.99, 0.99):
        m.box((x, 0.72, 0), (0.18, 0.28, 1.14), "stonecap", 0.04)
    for z in (-0.48, 0.48):
        m.box((0, 0.72, z), (1.82, 0.28, 0.18), "stonecap", 0.04)
    m.grid([[(-0.9, 0.79, -0.4), (0.9, 0.79, -0.4)], [(-0.9, 0.79, 0.4), (0.9, 0.79, 0.4)]], "water", smooth=False)
    m.solid((0, 0.45, 0), (2.2, 0.9, 1.15))
    for z in (-0.1, 0.1):
        m.tube([(-0.95, 0.9, z), (0.95, 0.9, z)], 0.018, "bamboo", 6)
    for x in (-0.55, -0.15, 0.3, 0.65):
        m.cyl((x, 0.92, -0.1), 0.055, 0.09, "hinoki", 10)
        m.tube([(x, 0.96, -0.1), (x, 0.93, 0.42)], 0.011, "bamboo", 6)
    m.tube([(-1.25, 1.25, -0.2), (-0.6, 1.1, -0.1)], 0.04, "bamboo", 8)
    m.tube([(-0.6, 1.09, -0.1), (-0.58, 0.8, -0.1)], 0.012, "water", 6)
    for x in (-1.35, 1.35):
        for z in (-0.85, 0.85):
            m.rock((x, 0.04, z), (0.34, 0.16, 0.34), "rock", 1, 0.1)
            m.box((x, 1.3, z), (0.13, 2.5, 0.13), "vermilion", 0.018, solid=True, grain=1)
    kit.gable_roof(m, 2.9, 1.9, 2.62, 0.9, 0.55, 0.45, 0.6, "boards")
    return m


def ema_board():
    """The rack of wooden wish plaques."""
    m = Model("ema_board", "shrine", seed=34)
    for x in (-1.3, 1.3):
        m.box((x, 1.05, 0), (0.13, 2.1, 0.13), "vermilion", 0.018, solid=True, grain=1)
    for y in (0.75, 1.2, 1.65):
        m.box((0, y, 0), (2.6, 0.07, 0.06), "timber", 0.008)
        x = -1.14
        while x < 1.14:
            tilt = m.rng.uniform(-9, 9)
            with m.at((x, y - 0.13, 0.05 + m.rng.random() * 0.02), roll=tilt):
                m.prism([(-0.085, -0.075), (0.085, -0.075), (0.085, 0.045), (0.0, 0.095), (-0.085, 0.045)], -0.008, 0.008, "hinoki")
                m.box((m.rng.uniform(-0.01, 0.01), -0.015, 0.01), (0.09, 0.05, 0.002), "cloth_red" if m.rng.random() < 0.3 else "lacquer")
                m.tube([(0, 0.09, 0), (0, 0.15, -0.03)], 0.004, "cloth_red", 4, False)
            x += 0.19 + m.rng.random() * 0.04
    cap = kit.Slope(1.6, 1.6, 0.36, 0.2, 0.05, 0.15)
    for yaw in (0, 180):
        with m.at((0, 2.28, 0), yaw):
            kit.tiles(m, cap)
            kit.under(m, cap, False)
    m.tube([(-1.6, 2.33, 0), (1.6, 2.33, 0)], 0.065, "kawara", 8)
    m.solid((0, 1.1, 0), (2.6, 1.3, 0.14))
    return m


def court():
    """The raised court with its stone walls, the wide stairs and the paved path up to them."""
    m = Model("court", "shrine", seed=35)
    h, x0, x1, z0, z1 = COURT_H, -18.0, 18.0, -28.0, 6.0
    cz, w, d = (z0 + z1) / 2, x1 - x0, z1 - z0
    for yaw, length, depth in ((0, w, d), (180, w, d), (90, d, w), (-90, d, w)):
        with m.at((0, 0, cz), yaw):
            z = depth / 2
            n = math.ceil(length / 1.2)
            for i in range(n):
                a, b = -length / 2 + length * i / n, -length / 2 + length * (i + 1) / n
                m.face([(a * 1.015, 0, z + 0.45), (b * 1.015, 0, z + 0.45), (b, h, z), (a, h, z)], "stone")
            n = round(length / 1.1)
            for i in range(n):
                x = -length / 2 + length * (i + 0.5) / n
                if yaw == 0 and abs(x) < 2.8:
                    continue
                m.box((x, h - 0.05, z - 0.14), (length / n - 0.02, 0.16, 0.44), "stonecap", 0.035)
                m.rock((x + 0.4, 0.08, z + 0.5), (0.7, 0.34, 0.5), "rock", 1, 0.2)
    m.grid([[(x0 + w * i / 18, h, z0 + d * j / 17) for i in range(19)] for j in range(18)], "gravel", smooth=False)
    m.solid((0, h / 2, cz), (w, h, d))
    steps, tread = 12, 0.36
    for i in range(steps):
        top = h * (i + 1) / steps
        m.box((0, top / 2, z1 + 0.3 + tread * (steps - i - 0.5)), (5.0, top, tread + 0.02), "stonecap", 0.03)
    m.ramp((0, -0.02, z1 + 0.3 + tread * (steps + 0.2)), (0, h, z1 + 0.25), 5.0)
    m.box((0, h - 0.07, z1 + 0.15), (5.0, 0.16, 0.5), "stonecap", 0.03)
    for x in (-2.85, 2.85):
        m.beam((x, 0.15, z1 + 0.3 + tread * steps), (x, h + 0.05, z1 + 0.15), 0.62, 0.42, "stone", 0.06)
        m.rock((x, 0.2, z1 + 0.45 + tread * steps), (0.8, 0.7, 0.8), "rock", 2, 0.12)
    # paving: from the hall to the stairs, then along the torii to the road
    z = z1 - 0.75
    while z > -13.0:
        for x in (-0.8, 0.8):
            m.box((x, h + 0.012, z), (1.55, 0.035, 1.05), "stonecap", 0.012)
        z -= 1.1
    for a, b in zip(APPROACH, APPROACH[1:]):
        length = math.dist(a, b)
        yaw = math.degrees(math.atan2(b[0] - a[0], b[1] - a[1]))
        for i in range(int(length / 0.85) + 1):
            t = i * 0.85 / length
            x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            for side in (-0.55, 0.55):
                with m.at((x, 0.02, z), yaw + m.rng.uniform(-3, 3)):
                    m.box((side + m.rng.uniform(-0.04, 0.04), 0, 0), (1.04, 0.07, 0.8), "stonecap", 0.015)
    return m


COURT_H = 2.3
APPROACH = [(11.0, 41.0), (7.0, 30.0), (1.5, 18.0), (0.0, 10.5)]
MODELS = [hall, fox, purification, ema_board, court]


def scene():
    s = Scene("shrine", "Sakura Hill Shrine", 130.0)
    h = COURT_H
    s.add("shrine/court")
    s.add("shrine/hall", 0, -18, 0, h)
    s.add("shrine/purification", -11.5, -3.5, 90, h)
    s.add("shrine/ema_board", 11.5, -5.0, -70, h)
    s.add("shrine/fox", -3.7, 4.6, 0, h)
    s.add("shrine/fox", 3.7, 4.6, 0, h)
    s.node("Torii", "torii", 11.3, 40.0, 0.0, False, ['size = "large"'])
    places = []
    for a, b in zip(APPROACH, APPROACH[1:]):
        yaw = math.degrees(math.atan2(a[0] - b[0], a[1] - b[1]))
        n = max(1, round(math.dist(a, b) / 2.4))
        places += [(a[0] + (b[0] - a[0]) * (i + 0.5) / n, 0, a[1] + (b[1] - a[1]) * (i + 0.5) / n, yaw, 1.0) for i in range(n)]
    s.add("shrine/torii_medium", copies=places[1:])
    s.node("Torii", "torii", 0.0, -5.0, h, False, ['size = "medium"'])
    lanterns = [(x, h, z, 0, 1) for x in (-5.0, 5.0) for z in (1.0, -5.5)] + [(x, h, -26.0, 0, 1) for x in (-14.0, 14.0)] \
        + [(-3.8, 0, 12.5, 0, 1), (3.8, 0, 12.5, 0, 1), (10.5, 0, 26.0, 20, 1), (3.0, 0, 33.0, 20, 1)]
    s.add("japan/stone_lantern", copies=lanterns, see=150.0)
    fence = line([(-3.2, 5.6), (-17.6, 5.6), (-17.6, -27.6), (17.6, -27.6), (17.6, 5.6), (3.2, 5.6)], 2.0, h)
    s.add("japan/fence_wood", copies=fence, see=120.0)
    s.add("japan/bench", -12.0, 1.5, 180, h, near=True, see=80.0)
    s.add("japan/barrels", 13.5, -15.0, -80, h, near=True, see=80.0)
    s.add("japan/lantern_post_lit", copies=[(-9.5, h, -10, 90, 1), (9.5, h, -10, -90, 1)], see=150.0)
    for x, z, y in ((-14, -8, h), (14, -11, h), (-13, -19, h), (13, -23, h), (-8, 14, 0), (13, 16, 0), (-4, 26, 0), (16, 30, 0),
                    (-22, 10, 0), (24, 4, 0), (-2, 40, 0)):
        s.marker("sakura", x, z, y)
    for x, z in ((-24, -6), (-26, -20), (24, -14), (25, -28), (-12, -34), (4, -35), (20, 16), (-18, 20), (-28, 2), (28, -2)):
        s.marker("pine", x, z)
    for cx, cz in ((-24, 24), (26, 24), (-30, -30), (20, -33)):
        for i in range(6):
            s.marker("bamboo", cx + math.cos(i * 2.4) * (1 + i * 0.6), cz + math.sin(i * 2.4) * (1 + i * 0.6))
    s.save()
