"""Furniture, fortifications and other things that stand around the military camp."""
import math

from mathutils import Vector, noise

from camp_lib import Camp, along, vec


# ---------- sandbags, barriers, nets ----------
def bag(m, centre, yaw, length=0.62, height=0.19, depth=0.34):
    """One filled sack: a flattened, rounded pillow."""
    with m.at(centre, yaw + m.rng.uniform(-4, 4), 0, m.rng.uniform(-3, 3)):
        rows = []
        for j in range(6):
            v = -math.pi / 2 + math.pi * j / 5
            c, s = math.cos(v), math.sin(v)
            row = []
            for i in range(11):
                a = math.tau * (i % 10) / 10
                ca, sa = math.cos(a), math.sin(a)
                x = math.copysign(abs(ca) ** 0.45, ca) * max(c, 0) ** 0.35 * length / 2
                z = math.copysign(abs(sa) ** 0.7, sa) * max(c, 0) ** 0.6 * depth / 2
                y = math.copysign(abs(s) ** 0.6, s) * height / 2
                row.append((x, y, z))
            rows.append(row)
        m.grid(rows, "sandbag", smooth=True, flip=True)


def sandbags(m, a, b, rows=6, solid=True):
    """A wall of sacks laid in bond from a to b."""
    length, yaw, d = along(a, b)
    for row in range(rows):
        x = 0.3 + (0.3 if row % 2 else 0.0)
        while x <= length - 0.25:
            bag(m, (a[0] + d[0] * x, 0.09 + row * 0.175, a[1] + d[1] * x), yaw)
            x += 0.6
    if solid:
        m.solid_line(a, b, rows * 0.175 + 0.03, 0.34)


def barrier(m):
    """A concrete road block, 2 m long."""
    outline = [(-0.34, 0), (0.34, 0), (0.34, 0.14), (0.14, 0.36), (0.1, 1.05), (-0.1, 1.05), (-0.14, 0.36), (-0.34, 0.14)]
    with m.at((0, 0, 0), 90):
        m.prism(outline, -0.98, 0.98, "concrete")
    m.solid((0, 0.52, 0), (1.96, 1.04, 0.45))
    for x in (-0.6, 0.6):
        m.tube([(x - 0.08, 1.04, 0), (x - 0.06, 1.12, 0), (x + 0.06, 1.12, 0), (x + 0.08, 1.04, 0)], 0.012, "rust", 5)


def hesco(m):
    """A wire basket filled with earth, 1.2 x 1.35 x 1.1 m."""
    m.box((0, 0.66, 0), (1.14, 1.32, 1.02), "sandbag", 0.09)
    for i in range(5):
        x = -0.6 + 0.3 * i
        for z in (-0.53, 0.53):
            m.cyl((x, 0, z), 0.008, 1.38, "rust", 4)
    for y in (0.05, 0.46, 0.9, 1.35):
        m.tube([(-0.6, y, -0.53), (0.6, y, -0.53), (0.6, y, 0.53), (-0.6, y, 0.53), (-0.6, y, -0.53)], 0.008, "rust", 4, False)
    for k in range(9):
        m.rock((m.rng.uniform(-0.4, 0.4), 1.33, m.rng.uniform(-0.35, 0.35)), (0.3, 0.14, 0.3), "earth", 1)
    m.solid((0, 0.68, 0), (1.2, 1.36, 1.08))


def camo_net(m, width, depth, height, sag=0.45, poles=True):
    """A net on poles; the sheet hangs between them."""
    nx, nz = int(width / 0.7) + 1, int(depth / 0.7) + 1
    rows = []
    for j in range(nz + 1):
        row = []
        for i in range(nx + 1):
            u, v = i / nx, j / nz
            droop = math.sin(math.pi * u) * math.sin(math.pi * v)
            edge = min(u, 1 - u, v, 1 - v)
            y = height - sag * droop - (0.35 if edge == 0 else 0.0) + noise.noise(Vector((i * 0.7, j * 0.7, width))) * 0.18
            row.append(((u - 0.5) * width, y, (v - 0.5) * depth))
        rows.append(row)
    m.grid(rows, "camo", smooth=True)
    if not poles:
        return
    for x in (-width / 2, width / 2):
        for z in (-depth / 2, depth / 2):
            m.cyl((x * 0.97, 0, z * 0.97), 0.045, height - 0.3, "wood", 7)
            m.tube([(x * 0.97, height - 0.35, z * 0.97), (x * 1.3, 0.02, z * 1.3)], 0.006, "black", 4, False)


# ---------- furniture ----------
def table(m, pos, w=1.6, d=0.8, yaw=0.0, h=0.76, mat="wood"):
    with m.at(pos, yaw):
        m.box((0, h - 0.025, 0), (w, 0.05, d), mat, 0.008)
        for x in (-w / 2 + 0.07, w / 2 - 0.07):
            for z in (-d / 2 + 0.07, d / 2 - 0.07):
                m.box((x, (h - 0.05) / 2, z), (0.07, h - 0.05, 0.07), mat, 0.006)
        m.box((0, h - 0.1, -d / 2 + 0.07), (w - 0.14, 0.09, 0.02), mat)
        m.solid((0, h / 2, 0), (w, h, d))


def chair(m, pos, yaw=0.0):
    with m.at(pos, yaw + m.rng.uniform(-14, 14)):
        m.box((0, 0.45, 0), (0.42, 0.045, 0.42), "planks", 0.008)
        for x in (-0.18, 0.18):
            for z in (-0.18, 0.18):
                m.box((x, 0.22, z), (0.04, 0.44, 0.04), "metal_dark", 0.004)
            m.box((x, 0.7, -0.19), (0.035, 0.48, 0.035), "metal_dark", 0.004)
        m.box((0, 0.82, -0.19), (0.42, 0.18, 0.025), "planks", 0.006)


def computer(m, pos, yaw=0.0, on=True):
    """A deep old monitor with its keyboard; it looks to local +z."""
    with m.at(pos, yaw):
        m.box((0, 0.21, -0.09), (0.42, 0.34, 0.28), "beige", 0.03)
        m.box((0, 0.215, 0.056), (0.4, 0.33, 0.035), "beige", 0.012)
        m.quad((-0.165, 0.09, 0.075), (0.165, 0.09, 0.075), (0.165, 0.34, 0.075), (-0.165, 0.34, 0.075),
               "screen" if on else "black")
        m.box((0, 0.025, -0.06), (0.22, 0.05, 0.22), "beige", 0.008)
        m.box((0, 0.018, 0.27), (0.45, 0.03, 0.17), "beige", 0.008)
        for row in range(4):
            for col in range(13):
                m.box((-0.19 + col * 0.031, 0.038, 0.215 + row * 0.033), (0.024, 0.012, 0.025), "black")
        m.tube([(0, 0.05, -0.23), (0.05, 0.01, -0.3), (0.1, -0.4, -0.33)], 0.006, "black", 4, False)


def radio(m, pos, yaw=0.0):
    with m.at(pos, yaw):
        m.box((0, 0.14, 0), (0.5, 0.27, 0.26), "metal_green", 0.015)
        for i in range(3):
            m.cyl((-0.17 + i * 0.09, 0.2, 0.13), 0.001, 0.001, "black", 4)
            with m.at((-0.17 + i * 0.09, 0.19, 0.13), 0, 90):
                m.cyl((0, 0, 0), 0.028, 0.022, "black", 10)
        m.quad((0.07, 0.15, 0.132), (0.21, 0.15, 0.132), (0.21, 0.23, 0.132), (0.07, 0.23, 0.132), "screen")
        for i in range(8):
            m.box((-0.18 + i * 0.022, 0.07, 0.132), (0.008, 0.07, 0.006), "black")
        m.tube([(0.22, 0.27, -0.08), (0.24, 0.75, -0.1)], 0.005, "black", 4)
        m.tube([(-0.2, 0.05, 0.13), (-0.25, -0.02, 0.22), (-0.12, 0.02, 0.27)], 0.008, "black", 5)
        m.box((-0.09, 0.025, 0.28), (0.07, 0.05, 0.16), "black", 0.015)


def papers(m, pos, count=4, spread=0.35):
    for i in range(count):
        with m.at((pos[0] + m.rng.uniform(-spread, spread), pos[1] + 0.001 * (i + 1), pos[2] + m.rng.uniform(-spread, spread) * 0.5),
                  m.rng.uniform(0, 360)):
            m.quad((-0.105, 0, 0.15), (0.105, 0, 0.15), (0.105, 0, -0.15), (-0.105, 0, -0.15), "signs", RECTS["paper"])


def mug(m, pos):
    m.cyl(pos, 0.04, 0.1, "paint_white", 10)


def bunk(m, pos, yaw=0.0):
    """Two beds, one above the other; they lie along local x."""
    with m.at(pos, yaw):
        for x in (-1.0, 1.0):
            for z in (-0.44, 0.44):
                m.box((x, 0.9, z), (0.055, 1.8, 0.055), "metal_green", 0.008)
        for y in (0.4, 1.35):
            for z in (-0.44, 0.44):
                m.box((0, y, z), (2.0, 0.07, 0.035), "metal_green", 0.006)
            m.box((0, y + 0.1, 0), (1.96, 0.14, 0.84), "canvas", 0.045)
            m.box((-0.74, y + 0.2, 0), (0.36, 0.1, 0.62), "cloth_white", 0.04)
            m.box((0.35, y + 0.185, 0.0), (1.1, 0.05, 0.87), "cloth_blanket", 0.015)
        for k in range(4):
            m.box((1.0, 0.45 + k * 0.28, 0), (0.035, 0.03, 0.88), "metal_green")
        m.solid((0, 0.85, 0), (2.05, 1.7, 0.92))


def lockers(m, pos, count, yaw=0.0):
    """Steel cupboards in a row along local x; the doors look to +z."""
    with m.at(pos, yaw):
        for i in range(count):
            x = (i - (count - 1) / 2) * 0.45
            m.box((x, 0.95, 0), (0.44, 1.9, 0.5), "metal_green", 0.012)
            swing = m.rng.choice([0, 0, 0, 0, 55])
            with m.at((x - 0.2, 0.95, 0.255), -swing):
                m.box((0.2, 0, 0.008), (0.4, 1.8, 0.016), "metal_green", 0.005)
                for y in (0.68, 0.73, 0.78):
                    m.box((0.2, y, 0.02), (0.22, 0.016, 0.01), "black")
                m.box((0.34, 0.02, 0.025), (0.03, 0.12, 0.02), "metal_dark", 0.004)
        m.solid((0, 0.95, 0), (count * 0.45, 1.9, 0.52))


def shelves(m, pos, width=2.4, yaw=0.0, load="boxes"):
    with m.at(pos, yaw):
        for x in (-width / 2, 0, width / 2):
            for z in (-0.28, 0.28):
                m.box((x, 1.0, z), (0.045, 2.0, 0.045), "rust", 0.005)
        for y in (0.15, 0.85, 1.5, 1.98):
            m.box((0, y, 0), (width + 0.06, 0.035, 0.62), "planks", 0.006)
            if y > 1.9:
                continue
            x = -width / 2 + 0.25
            while x < width / 2 - 0.2:
                if m.rng.random() < 0.75:
                    if load == "boxes":
                        w, h = m.rng.uniform(0.25, 0.4), m.rng.uniform(0.16, 0.36)
                        m.box((x, y + 0.02 + h / 2, m.rng.uniform(-0.05, 0.05)), (w, h, 0.42),
                              m.rng.choice(["cardboard", "cardboard", "metal_green"]), 0.012)
                    else:
                        m.box((x, y + 0.11, 0), (0.34, 0.18, 0.44), "paint_olive", 0.02)
                        m.box((x, y + 0.205, 0), (0.1, 0.025, 0.3), "metal_dark", 0.004)
                x += 0.46
        m.solid((0, 1.0, 0), (width + 0.1, 2.0, 0.64))


def cabinet(m, pos, yaw=0.0):
    with m.at(pos, yaw):
        m.box((0, 0.66, 0), (0.46, 1.32, 0.6), "metal_green", 0.012)
        for i in range(4):
            y = 0.17 + i * 0.32
            out = 0.22 if i == 2 and m.rng.random() < 0.5 else 0.0
            m.box((0, y, 0.305 + out / 2), (0.42, 0.29, 0.02 + out), "metal_green", 0.006)
            m.box((0, y + 0.04, 0.325 + out), (0.14, 0.025, 0.025), "metal_dark", 0.005)
        m.solid((0, 0.66, 0), (0.48, 1.32, 0.62))


def safe(m, pos, yaw=0.0):
    """An open safe with a shelf; its door looks to local +z."""
    with m.at(pos, yaw):
        for c, s in (((0, 0.05, 0), (0.7, 0.1, 0.6)), ((0, 0.95, 0), (0.7, 0.1, 0.6)), ((-0.31, 0.5, 0), (0.08, 0.8, 0.6)),
                     ((0.31, 0.5, 0), (0.08, 0.8, 0.6)), ((0, 0.5, -0.27), (0.54, 0.8, 0.06)), ((0, 0.5, 0), (0.54, 0.03, 0.54))):
            m.box(c, s, "metal_dark", 0.012)
        with m.at((-0.33, 0.5, 0.3), -115):
            m.box((0.33, 0, 0.045), (0.66, 0.96, 0.09), "metal_dark", 0.02)
            with m.at((0.36, 0.05, 0.095), 0, 90):
                m.cyl((0, 0, 0), 0.07, 0.04, "steel", 14)
            m.box((0.5, -0.1, 0.12), (0.18, 0.04, 0.04), "steel", 0.01)
        m.solid((0, 0.5, 0), (0.72, 1.0, 0.6))


def wall_map(m, pos, yaw=0.0, w=2.2, h=1.4, kind="map"):
    m.sign(pos, w, h, RECTS[kind], yaw)


def crates(m, pos, yaw=0.0, stack=((0, 0, 0), (1.15, 0, 0.1), (0.5, 1, 0.0)), kind="crate"):
    """Crates piled up; each entry is (x, level, z)."""
    with m.at(pos, yaw):
        for x, level, z in stack:
            m.prop(kind, (x, level * PROP_HEIGHT[kind], z), m.rng.uniform(-9, 9))


def jerrycan(m, pos, yaw=0.0, mat="paint_olive"):
    with m.at(pos, yaw):
        m.box((0, 0.21, 0), (0.34, 0.42, 0.14), mat, 0.035)
        for z in (-0.074, 0.074):
            m.beam((-0.12, 0.06, z), (0.12, 0.34, z), 0.03, 0.012, mat)
            m.beam((0.12, 0.06, z), (-0.12, 0.34, z), 0.03, 0.012, mat)
        for z in (-0.04, 0, 0.04):
            m.tube([(-0.11, 0.42, z), (-0.09, 0.47, z), (0.02, 0.47, z), (0.04, 0.42, z)], 0.012, mat, 6)
        m.cyl((0.11, 0.42, 0), 0.03, 0.06, "metal_dark", 8)


def rifle_rack(m, pos, yaw=0.0, count=6):
    """A wooden rack with plain training rifles standing in it."""
    with m.at(pos, yaw):
        width = count * 0.22 + 0.1
        for y in (0.08, 0.72):
            m.box((0, y, 0), (width, 0.08, 0.3), "wood", 0.01)
        for x in (-width / 2, width / 2):
            m.box((x, 0.45, 0), (0.06, 0.9, 0.34), "wood", 0.01)
        for i in range(count):
            x = -width / 2 + 0.16 + i * 0.22
            with m.at((x, 0.1, 0.03), 0, -7):
                m.box((0, 0.2, 0), (0.05, 0.4, 0.12), "wood", 0.015)
                m.box((0, 0.55, 0.01), (0.055, 0.32, 0.09), "black", 0.008)
                m.box((0, 0.5, 0.09), (0.035, 0.2, 0.06), "black", 0.008)
                m.cyl((0, 0.71, 0.02), 0.014, 0.42, "black", 7)
        m.solid((0, 0.55, 0), (width, 1.1, 0.36))


def extinguisher(m, pos):
    m.cyl(pos, 0.08, 0.42, "paint_red", 12)
    m.cyl((pos[0], pos[1] + 0.42, pos[2]), 0.05, 0.07, "black", 8)


def bench(m, pos, length=2.4, yaw=0.0):
    with m.at(pos, yaw):
        m.box((0, 0.45, 0), (length, 0.05, 0.28), "planks", 0.008)
        for x in (-length / 2 + 0.15, length / 2 - 0.15):
            m.box((x, 0.22, 0), (0.05, 0.44, 0.24), "metal_dark", 0.006)


# ---------- fences, towers, lamps ----------
def fence_panel(m, cut=False):
    """3 m of chain link with posts, barbed strands and a coil on top."""
    for x in (-1.5,):
        m.box((x, 0.1, 0), (0.3, 0.2, 0.3), "concrete", 0.02)
        m.cyl((x, 0.2, 0), 0.045, 2.75, "metal_dark", 7)
        for side in (-1, 1):
            m.tube([(x, 2.9, 0), (x, 3.3, side * 0.32)], 0.028, "metal_dark", 5)
    for y in (0.22, 2.72):
        if not (cut and y < 1):
            m.tube([(-1.5, y, 0), (1.5, y, 0)], 0.022, "metal_dark", 5, False)
    if cut:
        # the mesh is slit and rolled back, leaving a way through 1.4 m wide and 1.9 m high
        m.quad((-1.5, 0.15, 0), (-0.75, 0.15, 0), (-0.75, 2.75, 0), (-1.5, 2.75, 0), "mesh", (0, 0, 0.75, 2.6))
        m.quad((0.75, 0.15, 0), (1.5, 0.15, 0), (1.5, 2.75, 0), (0.75, 2.75, 0), "mesh", (0, 0, 0.75, 2.6))
        m.quad((-0.75, 2.05, 0), (0.75, 2.05, 0), (0.75, 2.75, 0), (-0.75, 2.75, 0), "mesh", (0, 0, 1.5, 0.7))
        for side in (-1, 1):
            m.quad((side * 0.75, 0.15, 0), (side * 0.95, 0.1, 0.5), (side * 0.9, 1.7, 0.42), (side * 0.75, 2.05, 0), "mesh", (0, 0, 0.55, 1.9))
    else:
        m.quad((-1.5, 0.15, 0), (1.5, 0.15, 0), (1.5, 2.75, 0), (-1.5, 2.75, 0), "mesh", (0, 0, 3.0, 2.6))
    for y, z in ((2.95, 0.05), (3.12, 0.18), (3.28, 0.3)):
        for side in (-1, 1):
            m.tube([(-1.5, y, side * z), (1.5, y, side * z)], 0.006, "metal_dark", 3, False)
            for k in range(8):
                x = -1.4 + k * 0.38
                m.tube([(x - 0.03, y - 0.03, side * z), (x + 0.03, y + 0.03, side * z)], 0.004, "metal_dark", 3, False)
    coil(m, (-1.5, 3.02, 0), (1.5, 3.02, 0), 0.24)


def coil(m, a, b, radius):
    """A roll of wire: a tube whose shader draws the loops."""
    a, b = vec(a), vec(b)
    d = (b - a).normalized()
    side = d.cross(Vector((0, 1, 0))).normalized()
    up = side.cross(d)
    rows, uvs = [], []
    for end, t in ((a, 0.0), (b, (b - a).length)):
        ring = [end + (side * math.cos(math.tau * k / 8) + up * math.sin(math.tau * k / 8)) * radius for k in range(9)]
        rows.append(ring)
        uvs.append([(t, k / 8) for k in range(9)])
    m.grid(rows, "coil", uvs, smooth=True)


def lamp_post(m, light=True):
    """A pole with one hooded lamp over local +z."""
    m.box((0, 0.2, 0), (0.45, 0.4, 0.45), "concrete", 0.04)
    m.cyl((0, 0.4, 0), 0.09, 5.4, "wood", 9, 0.07)
    m.tube([(0, 5.6, 0), (0, 5.95, 0.35), (0, 5.95, 0.8)], 0.035, "metal_dark", 7)
    m.cyl((0, 5.82, 0.82), 0.26, 0.14, "metal_green", 12, 0.1)
    m.cyl((0, 5.79, 0.82), 0.11, 0.05, "lamp_glow", 10)
    m.solid((0, 2.9, 0), (0.22, 5.8, 0.22))
    if light:
        m.lamp((0, 5.45, 0.9), 3.4, 15.0, "out")


def flag_pole(m, height=9.0):
    m.box((0, 0.2, 0), (1.0, 0.4, 1.0), "concrete", 0.05)
    m.cyl((0, 0.4, 0), 0.07, height, "steel", 10, 0.045)
    m.cyl((0, height + 0.4, 0), 0.08, 0.1, "brass", 10)
    rows = []
    for j in range(7):
        y = height + 0.25 - 1.3 * j / 6
        rows.append([(0.06 + 2.1 * i / 14, y, 0.0) for i in range(15)])
    uvs = [[(i / 14, j / 6) for i in range(15)] for j in range(7)]
    m.grid(rows, "flag", uvs, smooth=True)
    m.tube([(0.06, height + 0.3, 0), (0.08, 1.3, 0.04)], 0.006, "black", 4, False)
    m.solid((0, height / 2, 0), (0.16, height, 0.16))


def tower(m):
    """A watchtower 5.2 m up, with a stair on its local -x side that starts towards +z."""
    deck = 5.2
    for x in (-1.6, 1.6):
        for z in (-1.6, 1.6):
            m.box((x, 0.15, z), (0.6, 0.3, 0.6), "concrete", 0.04)
            m.box((x, 4.0, z), (0.2, 7.9, 0.2), "wood", 0.02, solid=True)
    for a, b in (((-1.6, -1.6), (1.6, -1.6)), ((1.6, -1.6), (1.6, 1.6)), ((1.6, 1.6), (-1.6, 1.6))):
        m.beam((a[0], 0.5, a[1]), (b[0], 2.6, b[1]), 0.08, 0.12, "wood")
        m.beam((b[0], 0.5, b[1]), (a[0], 2.6, a[1]), 0.08, 0.12, "wood")
        m.beam((a[0], 2.7, a[1]), (b[0], 4.8, b[1]), 0.08, 0.12, "wood")
        m.beam((b[0], 2.7, b[1]), (a[0], 4.8, a[1]), 0.08, 0.12, "wood")
        m.beam((a[0], 2.65, a[1]), (b[0], 2.65, b[1]), 0.1, 0.14, "wood")
    for k in range(17):
        x = -1.76 + k * 0.22
        m.box((x, deck - 0.04, 0), (0.205, 0.08, 3.6), "planks", 0.008)
    for z in (-1.6, 0, 1.6):
        m.box((0, deck - 0.17, z), (3.7, 0.18, 0.14), "wood", 0.01)
    m.solid((0, deck - 0.1, 0), (3.6, 0.2, 3.6))
    # chest-high walls with a gap where the stair arrives
    for a, b in (((-1.75, 1.75), (1.75, 1.75)), ((1.75, 1.75), (1.75, -1.75)), ((1.75, -1.75), (-1.75, -1.75)), ((-1.75, -0.45), (-1.75, 1.75))):
        length, yaw, _ = along(a, b)
        with m.at((a[0], deck, a[1]), yaw):
            for row in range(4):
                m.box((length / 2, 0.16 + row * 0.25, 0), (length, 0.23, 0.05), "planks", 0.008)
            m.box((length / 2, 1.14, 0), (length + 0.1, 0.07, 0.14), "wood", 0.012)
            m.solid((length / 2, 0.58, 0), (length, 1.18, 0.1))
    for a, b in (((-1.55, 1.95), (1.55, 1.95)), ((1.95, 1.55), (1.95, -1.55))):
        length, yaw, d = along(a, b)
        x = 0.3
        row_at = deck
        while x < length:
            bag(m, (a[0] + d[0] * x, row_at + 0.02, a[1] + d[1] * x), yaw)
            x += 0.6
    # stair and landing
    m.slab(-3.05, -1.75, -1.75, -0.45, deck, "planks", 0.12, "wood")
    m.stairs((-2.4, 0, 6.6), (-2.4, deck, -0.45), 1.15, "planks")
    m.box((-2.95, deck / 2, -1.65), (0.16, deck, 0.16), "wood", 0.015, solid=True)
    m.rail((-3.05, -0.45), (-3.05, -1.75), deck)
    m.rail((-3.05, -1.75), (-1.75, -1.75), deck)
    for x in (-1.6, 1.6):
        for z in (-1.6, 1.6):
            m.beam((x, 6.9, z), (x, 7.6, z), 0.12, 0.12, "wood")
    m.gable_roof(-1.8, 1.8, -1.8, 1.8, 7.55, 0.6, "roof", 0.45)
    m.box((1.2, deck + 0.2, -1.3), (0.5, 0.4, 0.3), "paint_olive", 0.02)


def searchlight(m):
    """The turning head; its beam looks to local +z."""
    m.cyl((0, 0, 0), 0.06, 0.28, "metal_dark", 10)
    for x in (-0.3, 0.3):
        m.beam((0, 0.26, 0), (x, 0.3, 0), 0.05, 0.05, "metal_dark")
        m.beam((x, 0.28, 0), (x, 0.56, 0), 0.04, 0.07, "metal_dark")
    with m.at((0, 0.55, 0), 0, 90):
        m.cyl((0, -0.22, 0), 0.19, 0.18, "metal_green", 16, 0.27)
        m.cyl((0, -0.04, 0), 0.27, 0.2, "metal_green", 16)
        m.cyl((0, 0.15, 0), 0.29, 0.035, "metal_dark", 16)
        m.cyl((0, 0.155, 0), 0.24, 0.035, "lamp_glow", 16)


def camera_head(m):
    """A small watching camera that looks to local +z."""
    m.box((0, 0, 0.06), (0.16, 0.15, 0.34), "beige", 0.03)
    m.box((0, 0.09, 0.09), (0.2, 0.025, 0.42), "metal_dark", 0.008)
    with m.at((0, 0, 0.23), 0, 90):
        m.cyl((0, 0, 0), 0.05, 0.05, "black", 12)
    m.box((0.055, -0.055, 0.232), (0.018, 0.018, 0.006), "red_glow")
    m.cyl((0, -0.14, 0), 0.025, 0.07, "metal_dark", 8)


def siren(m):
    m.cyl((0, 0, 0), 0.09, 0.06, "metal_dark", 10)
    m.cyl((0, 0.06, 0), 0.07, 0.14, "red_dome", 12, 0.05)
    with m.at((0, -0.18, 0.12), 0, 90):
        m.cyl((0, -0.1, 0), 0.05, 0.22, "paint_red", 12, 0.17)


RECTS = {}
PROP_HEIGHT = {"crate": 0.33, "crate_wood": 0.62}


def use_rects(rects):
    RECTS.update(rects)


__all__ = [n for n in dir() if not n.startswith("_")] + ["Camp"]
