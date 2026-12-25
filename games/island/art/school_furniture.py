"""Things inside the old school. Each stands on the floor at `pos`, facing +z unless turned."""
import math

from mathutils import Vector


def desk(m, pos, yaw=0.0, tipped=False):
    """A pupil's desk with an open shelf under the lid."""
    with m.at(pos, yaw):
        with m.at((0, 0.34 if tipped else 0.0, 0), 0, 0, 96 if tipped else 0):
            m.box((0, 0.68, 0), (0.64, 0.035, 0.46), "boards", 0.008, grain=0)
            m.box((0, 0.57, -0.02), (0.58, 0.015, 0.38), "timber")
            for x in (-0.29, 0.29):
                m.box((x, 0.62, -0.02), (0.018, 0.1, 0.4), "timber")
                for z in (-0.19, 0.19):
                    m.box((x, 0.33, z), (0.04, 0.66, 0.04), "timber", 0.006)
                m.box((x, 0.14, 0), (0.025, 0.035, 0.38), "timber")
        m.solid((0, 0.36, 0), (0.62, 0.72, 0.44))


def chair(m, pos, yaw=0.0, fallen=False):
    with m.at(pos, yaw):
        with m.at((0, 0.2 if fallen else 0.0, 0), 0, -92 if fallen else 0):
            m.box((0, 0.42, 0), (0.36, 0.03, 0.34), "boards", 0.006, grain=0)
            for x in (-0.15, 0.15):
                m.box((x, 0.21, 0.14), (0.035, 0.42, 0.035), "timber", 0.005)
                m.box((x, 0.39, -0.14), (0.035, 0.78, 0.035), "timber", 0.005)
            m.box((0, 0.7, -0.14), (0.33, 0.1, 0.022), "boards", 0.005, grain=0)


def teacher_desk(m, pos, yaw=0.0):
    """A wide desk with a closed front, big enough to crouch under."""
    with m.at(pos, yaw):
        m.box((0, 0.8, 0), (1.5, 0.05, 0.75), "boards", 0.012, grain=0)
        m.box((0, 0.42, 0.33), (1.4, 0.7, 0.03), "timber", 0.006)
        for x in (-0.7, 0.7):
            m.box((x, 0.39, 0), (0.05, 0.78, 0.68), "timber", 0.008)
        for i, x in enumerate((-0.45, -0.38, 0.4)):
            m.box((x, 0.845 + i * 0.012, -0.1 + i * 0.07), (0.3, 0.02, 0.22), "old_paper", yaw=12 * i - 9)
        m.cyl((0.55, 0.825, 0.15), 0.045, 0.1, "ceramic", 8)
        m.solid((0, 0.42, 0.33), (1.5, 0.84, 0.12))
        for x in (-0.7, 0.7):
            m.solid((x, 0.42, 0), (0.1, 0.84, 0.72))


def chalkboard(m, pos, yaw=0.0, width=3.4, seed=0):
    """A board on the wall with half wiped chalk marks. `pos` is on the floor below it."""
    with m.at(pos, yaw):
        m.box((0, 1.5, 0.02), (width, 1.15, 0.03), "chalkboard")
        for y in (0.9, 2.1):
            m.box((0, y, 0.035), (width + 0.12, 0.06, 0.06), "timber", 0.008)
        for x in (-width / 2 - 0.03, width / 2 + 0.03):
            m.box((x, 1.5, 0.035), (0.06, 1.2, 0.06), "timber", 0.008)
        m.box((0, 0.87, 0.07), (width, 0.02, 0.09), "timber")
        for i in range(3):
            m.box((-0.5 + i * 0.13, 0.9, 0.08), (0.08, 0.018, 0.018), "chalk", yaw=i * 30)
        rng = m.rng
        for column in range(5 + seed % 3):                    # old writing, top to bottom
            x = width / 2 - 0.3 - column * 0.24
            y = 1.98
            while y > 1.15 + rng.random() * 0.5:
                for _ in range(3):
                    a, b = rng.uniform(-0.06, 0.06), rng.uniform(-0.05, 0.05)
                    m.box((x + a * 0.5, y + b, 0.037), (rng.uniform(0.04, 0.11), 0.008, 0.002), "chalk",
                          roll=rng.choice((0, 0, 90, 35, -40)), skip="xXyYz")
                y -= 0.13


def locker(m, pos, yaw=0.0):
    """A tall cleaning cupboard with one door standing open: room for one person."""
    with m.at(pos, yaw):
        for x in (-0.46, 0.46):
            m.box((x, 1.02, 0), (0.05, 2.04, 0.72), "boards", 0.008, grain=1, solid=True)
        m.box((0, 1.02, -0.36), (0.94, 2.04, 0.04), "boards", grain=1, solid=True)
        m.box((0, 2.06, 0), (1.04, 0.07, 0.8), "timber", 0.012)
        m.box((0, 0.03, 0), (0.9, 0.06, 0.7), "timber", 0.006)
        m.box((0.23, 1.04, 0.36), (0.44, 1.96, 0.035), "boards", 0.006, grain=1)
        for i in range(5):
            m.box((0.23, 1.55 + i * 0.07, 0.381), (0.3, 0.018, 0.008), "iron")
        with m.at((-0.46, 0, 0.36), -62):
            m.box((0.22, 1.04, 0.0), (0.44, 1.96, 0.035), "boards", 0.006, grain=1)
            m.tube([(0.37, 1.05, 0.02), (0.37, 1.05, 0.07)], 0.02, "brass", 8)
        m.tube([(0.3, 0.06, -0.2), (0.38, 1.5, -0.3)], 0.018, "bamboo", 6)
        m.box((0.3, 0.09, -0.19), (0.2, 0.09, 0.08), "rope", 0.02)


def shoe_lockers(m, pos, yaw=0.0, columns=8, seed=0):
    """Open pigeonholes with a few forgotten shoes."""
    rng = m.rng
    with m.at(pos, yaw):
        w, cell = columns * 0.3, 0.3
        for i in range(columns + 1):
            m.box((-w / 2 + cell * i, 0.66, 0), (0.025, 1.24, 0.36), "boards", grain=1)
        for j in range(5):
            m.box((0, 0.08 + j * 0.3, 0), (w, 0.025, 0.37), "boards", grain=0)
        m.box((0, 1.31, 0), (w + 0.08, 0.04, 0.42), "timber", 0.008)
        m.box((0, 0.66, -0.175), (w, 1.24, 0.012), "timber")
        for i in range(columns):
            for j in range(4):
                if rng.random() < 0.24:
                    x, y = -w / 2 + cell * (i + 0.5), 0.1 + j * 0.3
                    for s in (-0.055, 0.055):
                        m.box((x + s, y + 0.035, rng.uniform(-0.03, 0.08)), (0.085, 0.05, 0.22), rng.choice(("cloth_white", "cloth_indigo", "rubber", "cloth_red")), 0.02, yaw=rng.uniform(-14, 14))
        m.solid((0, 0.66, 0), (w, 1.32, 0.38))


def shelves(m, pos, yaw=0.0, width=1.8, content="books"):
    """An open rack with books, jars or boxes."""
    rng = m.rng
    with m.at(pos, yaw):
        for x in (-width / 2, width / 2):
            m.box((x, 0.95, 0), (0.05, 1.9, 0.38), "timber", 0.008)
        m.box((0, 0.95, -0.18), (width, 1.9, 0.02), "boards", grain=0)
        for y in (0.08, 0.52, 0.98, 1.44, 1.9):
            m.box((0, y, 0), (width, 0.035, 0.38), "boards", 0.005, grain=0)
        for y in (0.1, 0.54, 1.0, 1.46):
            x = -width / 2 + 0.1
            while x < width / 2 - 0.14:
                if content == "jars":
                    jar(m, (x + 0.06, y, 0.02), rng.uniform(0.75, 1.15))
                    x += rng.uniform(0.2, 0.34)
                elif content == "boxes":
                    size = rng.uniform(0.18, 0.34)
                    m.box((x + size / 2, y + 0.1, 0), (size, 0.19, 0.26), rng.choice(("boards", "rope", "cloth_green")), 0.01, yaw=rng.uniform(-8, 8))
                    x += size + rng.uniform(0.03, 0.2)
                else:
                    thick, tall = rng.uniform(0.03, 0.07), rng.uniform(0.2, 0.33)
                    m.box((x, y + tall / 2, 0.02), (thick, tall, 0.22), rng.choice(("cloth_red", "cloth_indigo", "cloth_green", "rope", "old_paper")), roll=-14 if rng.random() < 0.07 else 0)
                    x += thick + (0.18 if rng.random() < 0.08 else 0.006)
        m.solid((0, 0.95, 0), (width, 1.9, 0.38))


def jar(m, pos, size=1.0):
    """A specimen jar: a pale shape hangs in cloudy liquid."""
    with m.at(pos, scale=size):
        m.lathe((0, 0, 0), [(0.0, 0.006), (0.075, 0.01), (0.078, 0.19), (0.06, 0.215), (0.062, 0.235)], "glass_dirty", 10)
        m.cyl((0, 0.235, 0), 0.066, 0.025, "lacquer", 10)
        m.rock((0.008, 0.09, 0), (0.06, 0.1, 0.05), m.rng.choice(("specimen", "specimen", "cloth_green")), 1, 0.35)
        m.tube([(0.008, 0.13, 0), (0, 0.235, 0)], 0.003, "rope", 4, False)


def piano(m, pos, yaw=0.0):
    """A small grand piano with its lid propped open. The keyboard faces +z."""
    with m.at(pos, yaw):
        outline = [(-0.74, 0.0), (0.74, 0.0), (0.74, 0.55), (0.56, 0.9), (0.2, 1.05), (-0.04, 1.55), (-0.38, 1.82), (-0.74, 1.74)]
        with m.at((0, 0.68, 0.0), 0, -90):
            m.prism(outline, 0.0, 0.3, "piano_black")
        with m.at((-0.74, 0.99, 0.0), 0, 0, 34):
            with m.at((0.74, 0, 0), 0, -90):
                m.prism(outline, 0.0, 0.03, "piano_black")
        m.tube([(0.5, 0.98, -0.45), (0.16, 1.72, -0.45)], 0.012, "brass", 6)
        for x, z in ((-0.62, -0.12), (0.62, -0.12), (-0.4, -1.6)):
            m.lathe((x, 0.0, z), [(0.035, 0.0), (0.045, 0.06), (0.04, 0.3), (0.075, 0.66), (0.085, 0.68)], "piano_black", 10)
        m.box((0, 0.7, 0.14), (1.48, 0.07, 0.3), "piano_black", 0.012)
        for i in range(42):
            x = -0.69 + i * 0.033
            drop = 0.016 if m.rng.random() < 0.06 else 0.0
            m.box((x, 0.745 - drop, 0.17), (0.031, 0.02, 0.17), "ivory", 0.002)
            if i % 7 not in (2, 6):
                m.box((x + 0.0165, 0.765, 0.135), (0.018, 0.022, 0.1), "piano_black", 0.002)
        m.box((0, 0.86, 0.02), (1.2, 0.2, 0.02), "piano_black", pitch=-12)
        m.box((0, 0.9, 0.035), (0.34, 0.22, 0.004), "old_paper", pitch=-12, roll=5)
        m.solid((0, 0.55, -0.7), (1.5, 1.1, 1.9))
        m.box((0.05, 0.45, 0.62), (0.7, 0.08, 0.34), "piano_black", 0.012)
        for x in (-0.24, 0.34):
            for z in (0.5, 0.74):
                m.box((x, 0.2, z), (0.045, 0.42, 0.045), "piano_black", 0.008)


def anatomy_model(m, pos, yaw=0.0):
    """The classroom torso: half skin, half painted organs, on a wooden stand."""
    with m.at(pos, yaw):
        m.box((0, 0.42, 0), (0.6, 0.84, 0.45), "boards", 0.012, grain=1, solid=True)
        m.lathe((0, 0.84, 0), [(0.0, 0.0), (0.17, 0.01), (0.15, 0.2), (0.2, 0.42), (0.22, 0.55), (0.12, 0.64), (0.055, 0.68), (0.055, 0.76)], "specimen", 16)
        m.rock((0, 1.71, 0), (0.2, 0.26, 0.22), "specimen", 3, 0.05)
        for x in (-0.042, 0.042):
            m.rock((x, 1.73, 0.1), (0.035, 0.03, 0.02), "ivory", 1, 0.0)
            m.rock((x, 1.73, 0.114), (0.014, 0.014, 0.008), "lacquer", 0, 0.0)
        m.rock((0.075, 1.31, 0.14), (0.12, 0.17, 0.1), "anat_pink", 2, 0.12)
        m.rock((0.03, 1.24, 0.17), (0.09, 0.1, 0.07), "anat_red", 2, 0.12)
        m.rock((0.04, 1.11, 0.14), (0.2, 0.1, 0.09), "anat_red", 2, 0.2)
        for i in range(4):
            pts = [(0.02 + 0.09 * math.sin(i * 1.9 + k * 1.3), 1.05 - i * 0.035 - k * 0.008, 0.15 + 0.01 * math.cos(k)) for k in range(5)]
            m.tube(pts, 0.022, "anat_pink", 6)
        for i in range(5):
            y = 1.42 - i * 0.055
            m.tube([(-0.005, y, 0.2), (-0.1, y - 0.015, 0.17), (-0.17, y - 0.05, 0.09)], 0.011, "ivory", 6)
        m.tube([(0, 1.02, 0.17), (0, 1.47, 0.19)], 0.013, "anat_blue", 6)


def skeleton(m, pos, yaw=0.0):
    """A teaching skeleton hanging on its stand."""
    with m.at(pos, yaw):
        m.cyl((0, 0, 0), 0.26, 0.05, "timber", 14)
        m.tube([(0, 0.05, -0.14), (0, 1.9, -0.14), (0, 1.9, 0)], 0.015, "iron", 6)
        m.rock((0, 1.7, 0.02), (0.17, 0.2, 0.19), "ivory", 3, 0.04)
        m.rock((0, 1.6, 0.06), (0.11, 0.07, 0.1), "ivory", 2, 0.05)
        for x in (-0.036, 0.036):
            m.rock((x, 1.71, 0.1), (0.045, 0.045, 0.03), "lacquer", 1, 0.0)
        m.tube([(0, 0.98, -0.02), (0, 1.3, -0.04), (0, 1.56, 0.0)], 0.022, "ivory", 8)
        for i in range(7):
            y, r = 1.44 - i * 0.05, 0.11 + 0.035 * math.sin((i + 1) * 0.4)
            for s in (-1, 1):
                m.tube([(0, y, -0.04), (s * r, y - 0.02, -0.0), (s * r * 0.75, y - 0.05, 0.09), (s * 0.02, y - 0.055, 0.11)], 0.009, "ivory", 5, False)
        m.tube([(-0.19, 1.47, 0), (0.19, 1.47, 0)], 0.015, "ivory", 6)
        for s in (-1, 1):
            m.tube([(s * 0.2, 1.46, 0), (s * 0.23, 1.16, -0.01), (s * 0.25, 0.86, 0.03)], [0.018, 0.015, 0.012], "ivory", 6)
            for f in range(3):
                m.tube([(s * 0.25, 0.86, 0.03), (s * (0.25 + 0.012 * f), 0.77, 0.03 + 0.012 * f)], 0.006, "ivory", 4)
            m.rock((s * 0.06, 0.98, -0.01), (0.12, 0.13, 0.06), "ivory", 1, 0.2)
            m.tube([(s * 0.08, 0.93, 0), (s * 0.1, 0.52, 0.02), (s * 0.1, 0.13, 0.0)], [0.022, 0.017, 0.014], "ivory", 6)
            m.box((s * 0.1, 0.1, 0.06), (0.06, 0.035, 0.16), "ivory", 0.012)
        m.solid((0, 0.95, -0.04), (0.5, 1.9, 0.3))


def bed(m, pos, yaw=0.0):
    """An iron sickbed with a thin mattress and a grey blanket."""
    with m.at(pos, yaw):
        for x in (-0.44, 0.44):
            for z, h in ((-0.95, 0.95), (0.95, 0.75)):
                m.tube([(x, 0, z), (x, h, z)], 0.022, "white_paint", 8)
            m.tube([(x, 0.42, -0.95), (x, 0.42, 0.95)], 0.02, "white_paint", 6)
        for z, h in ((-0.95, 0.95), (0.95, 0.75)):
            m.tube([(-0.44, h, z), (0.44, h, z)], 0.022, "white_paint", 8)
            for i in range(1, 6):
                m.tube([(-0.44 + i * 0.147, 0.42, z), (-0.44 + i * 0.147, h, z)], 0.009, "white_paint", 5)
        m.box((0, 0.5, 0), (0.86, 0.12, 1.86), "cloth_white", 0.04)
        m.box((0.02, 0.575, 0.24), (0.9, 0.06, 1.3), "cloth_green", 0.025, yaw=2)
        m.box((-0.03, 0.6, -0.68), (0.55, 0.1, 0.34), "cloth_white", 0.045, yaw=-9)
        m.solid((0, 0.32, 0), (0.92, 0.64, 1.92))


def sheet_hung(m, pos, width, height, mat="cloth_white", folds=7, depth=0.07):
    """A curtain in soft folds with a torn lower edge; `pos` is the middle of its rail."""
    cx, cy, cz = pos
    n = folds * 4
    rows = []
    for j in range(5):
        row = []
        for i in range(n + 1):
            s, t = j / 4, i / n
            torn = m.rng.uniform(0, 0.16) if j == 4 else 0.0
            row.append((cx + (t - 0.5) * width, cy - height * s + torn, cz + depth * math.sin(t * folds * math.tau) * (0.4 + s)))
        rows.append(row)
    m.grid(rows, mat)
    m.grid(rows, mat, flip=True)
    m.tube([(cx - width / 2 - 0.05, cy, cz), (cx + width / 2 + 0.05, cy, cz)], 0.012, "iron", 6)


def papers(m, x0, z0, x1, z1, y, count):
    """Loose pages on the floor."""
    rng = m.rng
    for _ in range(count):
        x, z, a = rng.uniform(x0, x1), rng.uniform(z0, z1), rng.uniform(0, math.tau)
        u, v = Vector((math.cos(a), 0, math.sin(a))) * 0.105, Vector((-math.sin(a), 0, math.cos(a))) * 0.148
        c = Vector((x, y + rng.uniform(0.004, 0.012), z))
        m.face([c - u + v, c + u + v + Vector((0, rng.uniform(0, 0.03), 0)), c + u - v, c - u - v], "old_paper")


def cobweb(m, corner, out_x, out_z, size=0.7):
    """Threads across a top corner; `out_x` and `out_z` are the directions away from the two walls."""
    c = Vector(corner)
    spokes = [Vector((out_x, -0.05, 0.02 * out_z)), Vector((out_x * 0.8, -0.45, out_z * 0.45)), Vector((out_x * 0.55, -0.7, out_z * 0.6)),
              Vector((out_x * 0.3, -0.45, out_z * 0.85)), Vector((0.02 * out_x, -0.05, out_z))]
    spokes = [s.normalized() * size * m.rng.uniform(0.75, 1.1) for s in spokes]
    for s in spokes:
        _thread(m, c, c + s)
    for ring in (0.3, 0.45, 0.62, 0.8, 0.95):
        for a, b in zip(spokes, spokes[1:]):
            mid = (a + b) * 0.5 * ring * 0.9
            _thread(m, c + a * ring, c + mid)
            _thread(m, c + mid, c + b * ring)


def _thread(m, a, b):
    side = (b - a).cross(Vector((0.3, 0.5, 0.8))).normalized() * 0.0016
    m.face([a - side, b - side, b + side, a + side], "web")
    m.face([a + side, b + side, b - side, a - side], "web")


def altar(m, pos, yaw=0.0):
    """The little shrine where the lost things are brought."""
    with m.at(pos, yaw):
        m.box((0, 0.44, 0), (1.5, 0.06, 0.6), "lacquer", 0.012)
        for x in (-0.68, 0.68):
            for z in (-0.24, 0.24):
                m.box((x, 0.21, z), (0.08, 0.42, 0.08), "lacquer", 0.012)
        m.box((0, 0.482, 0.02), (1.3, 0.012, 0.42), "cloth_red")
        m.box((0, 0.84, -0.2), (0.52, 0.66, 0.18), "hinoki", 0.012, grain=1)
        for s in (-1, 1):
            m.box((s * 0.18, 1.21, -0.2), (0.44, 0.04, 0.3), "hinoki", 0.008, roll=-s * 24)
            m.box((s * 0.09, 0.8, -0.1), (0.14, 0.44, 0.02), "timber", 0.004)
            m.lathe((s * 0.56, 0.49, -0.08), [(0.0, 0.0), (0.05, 0.0), (0.02, 0.05), (0.02, 0.2), (0.06, 0.23)], "brass", 12)
            m.cyl((s * 0.56, 0.72, -0.08), 0.02, 0.12, "cloth_white", 8)
            m.rock((s * 0.56, 0.865, -0.08), (0.028, 0.055, 0.028), "glow", 1, 0.1)
        m.tube([(-0.62, 1.32, -0.18), (-0.25, 1.24, -0.12), (0.25, 1.24, -0.12), (0.62, 1.32, -0.18)], 0.022, "rope", 8)
        for x in (-0.3, 0.0, 0.3):
            m.face([(x - 0.035, 1.23, -0.11), (x, 1.12, -0.1), (x + 0.03, 1.13, -0.1), (x + 0.035, 1.23, -0.11)], "old_paper")
        m.lathe((0, 0.49, 0.14), [(0.0, 0.0), (0.07, 0.0), (0.1, 0.06), (0.09, 0.065), (0.0, 0.03)], "iron", 14)
        for i in range(3):
            m.tube([(-0.02 + i * 0.02, 0.5, 0.14), (-0.035 + i * 0.035, 0.68, 0.14)], 0.003, "timber", 4)
        m.lamp((0, 0.95, 0.25), 0.9, 4.0)
        m.solid((0, 0.45, 0), (1.5, 0.9, 0.6))
