"""What makes the school look left in a hurry: signs, writing, damp, candles, the caretaker's corner,
rusty things in the yard, crows, and the moonlight, curtains and writing that go in a model of their own."""
import math

from mathutils import Vector

import school_furniture as fur

F0, F1, BACK, FRONT, CORRIDOR = 0.42, 3.82, -6.0, 6.0, 3.4
# Where the moonlight travels, in the house's own axes.
MOON = Vector((0.43, -0.67, -0.61))


def decal(fx, centre, yaw, width, height, u0, v0, u1, v1, mat="writing", size=(1024, 1024)):
    """A piece of an atlas on a wall that faces the way of `yaw`; u and v are pixels from the top left."""
    with fx.at(centre, yaw):
        x, y = width / 2, height / 2
        fx.face([(-x, -y, 0), (x, -y, 0), (x, y, 0), (-x, y, 0)], mat,
                [(u0 / size[0], v1 / size[1]), (u1 / size[0], v1 / size[1]), (u1 / size[0], v0 / size[1]), (u0 / size[0], v0 / size[1])])


def writing(fx, row, centre, yaw, width):
    decal(fx, centre, yaw, width, width * 192 / 1024, 0, row * 192, 1024, (row + 1) * 192)


def damp(fx, centre, yaw, width, height):
    k = fx.rng.randrange(4)
    decal(fx, centre, yaw, width, height, k * 256, 768, (k + 1) * 256, 1024)


def plate(fx, index, centre):
    """A room's name over its door: six names in two columns of the sign picture."""
    column, row = index % 2, index // 2
    decal(fx, centre, 0, 0.72, 0.2, column * 512, row * 144, (column + 1) * 512, (row + 1) * 144, "signs", (1024, 432))


def shaft(fx, x, y, width, sill, head):
    """Two sheets of moonlight from a front window down to the floor."""
    for top in (head, (head + sill) / 2):
        way = MOON * (top / -MOON.y)
        ends = [Vector((x - width / 2, y + top, FRONT - 0.1)), Vector((x + width / 2, y + top, FRONT - 0.1))]
        low = [p + way + Vector((0, 0.03, 0)) for p in reversed(ends)]
        fx.face(ends + low, "shaft", [(0, 0), (1, 0), (1, 1), (0, 1)])


def curtain(fx, centre, yaw, width, height):
    """Torn cloth for the draught shader; `centre` is the middle of its rail."""
    nu, nv = 8, 6
    torn = [fx.rng.uniform(0, 0.25) * height for _ in range(nu + 1)]
    rows, uvs = [], []
    for j in range(nv + 1):
        v = j / nv
        rows.append([((i / nu - 0.5) * width, -v * height + (torn[i] if j == nv else 0.0), math.sin(i / nu * math.pi * 5) * 0.05 * (0.3 + v)) for i in range(nu + 1)])
        uvs.append([(i / nu, v) for i in range(nu + 1)])
    with fx.at(centre, yaw):
        fx.grid(rows, "curtain", uvs)


def candle(m, mark, pos, height=0.16):
    with m.at(pos):
        m.lathe((0, 0, 0), [(0.0, 0.0), (0.07, 0.0), (0.08, 0.02), (0.03, 0.03)], "brass", 10)
        m.cyl((0, 0.02, 0), 0.022, height, "cloth_white", 8)
        m.lathe((0, height + 0.02, 0), [(0.001, 0.0), (0.017, 0.02), (0.008, 0.055), (0.001, 0.075)], "glow", 6)
    mark("Flame", (pos[0], pos[1] + height + 0.16, pos[2]))


def rooms(m, mark):
    """Things that are part of the house: candles, the toilets' mess and the caretaker's corner."""
    for pos in ((-12.1, F0 + 0.83, 0.3), (-8.9, F0 + 0.83, -1.8), (6.3, F0 + 0.83, -4.7), (-13.1, F1 + 0.83, -4.7), (9.4, F1 + 0.83, -4.7),
                (4.4, F1 + 0.86, -2.4), (-0.8, F1 + 0.02, -2.0), (-19.4, F0 + 0.82, -3.6), (-19.3, F0 + 0.02, 4.5), (19.3, F1 + 0.02, 4.5)):
        candle(m, mark, pos)
    # Toilets: towels on a rail, a fallen mop and broken tiles.
    m.tube([(15.85, F0 + 1.35, 0.6), (15.85, F0 + 1.35, 1.9)], 0.014, "iron", 6)
    for z in (0.85, 1.45):
        m.box((15.83, F0 + 1.08, z), (0.02, 0.52, 0.34), "cloth_white", 0.008)
    m.tube([(12.0, F0 + 0.05, 0.9), (13.3, F0 + 0.09, 1.5)], 0.018, "bamboo", 6)
    m.box((13.38, F0 + 0.07, 1.54), (0.2, 0.09, 0.3), "rope", 0.03, yaw=62)
    for _ in range(40):
        m.box((m.rng.uniform(10.0, 15.2), F0 + 0.02, m.rng.uniform(-3.9, 1.0)), (m.rng.uniform(0.04, 0.16), 0.012, m.rng.uniform(0.04, 0.14)),
              "ceramic", yaw=m.rng.uniform(0, 180))
    # The caretaker's corner behind the stair: cot, table with a kettle, brooms, keys and boots.
    m.box((-19.45, F0 + 0.32, -1.4), (0.85, 0.12, 1.9), "boards", 0.012, grain=2, solid=True)
    m.box((-19.45, F0 + 0.42, -1.3), (0.78, 0.08, 1.6), "cloth_indigo", 0.03)
    m.box((-19.45, F0 + 0.5, -2.1), (0.5, 0.11, 0.3), "cloth_white", 0.045, yaw=8)
    for z in (-2.25, -0.55):
        m.box((-19.45, F0 + 0.13, z), (0.8, 0.26, 0.08), "timber", 0.01)
    m.box((-19.4, F0 + 0.77, -3.6), (0.8, 0.06, 0.6), "timber", 0.012, solid=True)
    for x in (-19.72, -19.08):
        for z in (-3.82, -3.38):
            m.box((x, F0 + 0.37, z), (0.06, 0.74, 0.06), "timber")
    m.lathe((-19.2, F0 + 0.8, -3.6), [(0.0, 0.0), (0.11, 0.01), (0.13, 0.1), (0.08, 0.17), (0.02, 0.19)], "iron", 12)
    m.tube([(-19.1, F0 + 0.88, -3.6), (-19.0, F0 + 0.98, -3.6)], 0.014, "iron", 6)
    for i, x in enumerate((-19.75, -19.5, -19.28)):
        m.tube([(x, F0, BACK + 0.45), (x + 0.04, F0 + 1.45, BACK + 0.13)], 0.015, "bamboo", 6)
        m.box((x, F0 + 0.12, BACK + 0.42), (0.2, 0.24, 0.1), "rope", 0.03, roll=i * 4)
    m.box((-19.9, F0 + 1.55, -4.0), (0.03, 0.4, 0.8), "boards", 0.006)
    for i in range(7):
        z = -4.32 + i * 0.105
        m.box((-19.875, F0 + 1.6, z), (0.012, 0.03, 0.03), "iron")
        if i != 3:                                        # one key is gone
            m.box((-19.875, F0 + 1.52, z), (0.008, 0.11, 0.02), "brass", roll=0)
    for z in (-2.85, -2.65):
        m.box((-19.6, F0 + 0.13, z), (0.3, 0.26, 0.13), "rubber", 0.05)
    fur.cobweb(m, (-19.9, F0 + 3.1, BACK + 0.09), 1, 1, 1.0)
    mark("Drip", (15.4, F0 + 0.8, -0.6))
    mark("Clock", (15.9, F1 + 2.5, -1.0))
    for z, x, y in ((-18.0, 1.0, F1), (7.6, 4.6, F0), (-7.6, 3.6, F0)):
        mark("Creak", (z, y + 1.0, x))
    for x, y in ((-13.5, F0), (-7.6, F0), (6.0, F0), (-13.3, F1), (-2.0, F1), (4.1, F1), (13.7, F1)):
        mark("Dust", (x, y + 1.6, -1.0))


def overlay(fx):
    """Moonlight, curtains, plates, writing and damp."""
    bays = [-18.6 + 2.0 * i for i in range(19)]
    for y in (F0, F1):
        for i, x in enumerate(bays):
            if y == F0 and -3.2 < x < 1.2:
                continue
            if i % 2 == 0:
                shaft(fx, x, y, 1.3, 0.85, 2.4)
            if i % 4 == 1:
                curtain(fx, (x + fx.rng.uniform(-0.4, 0.4), y + 2.5, FRONT - 0.17), 180, 0.8, 1.9)
    for x in (0.4, 3.6):
        curtain(fx, (x + 0.5, F1 + 2.5, BACK + 0.17), 0, 0.85, 2.0)
    for index, x, y in ((0, -12.2, F0), (1, -5.6, F0), (4, 10.9, F0), (3, -3.9, F1), (2, 2.7, F1), (5, -18.9, F0)):
        plate(fx, index, (x, y + 2.42, CORRIDOR + 0.17 if x > -16 else BACK + 0.14))
    writing(fx, 0, (-4.2 + 0.09, F0 + 1.7, -1.2), 90, 1.9)                    # go home
    writing(fx, 1, (13.12, F0 + 1.35, BACK + 1.66), 0, 1.0)                   # do not look, on the shut stall
    writing(fx, 2, (1.4 - 0.09, F1 + 1.9, -0.4), -90, 2.4)                    # it is behind you
    writing(fx, 3, (-13.3, F1 + 1.75, BACK + 0.15), 0, 3.0)                   # go home early, in chalk
    writing(fx, 0, (-16.0 - 0.09, F1 + 1.5, -1.6), -90, 1.5)
    for y, walls in ((F0, (-16.0, -11.0, -4.2, 2.4, 9.6, 16.0)), (F1, (-16.0, -10.6, -5.2, 1.4, 6.8, 11.4, 16.0))):
        for x in walls:
            for side in (-1, 1):
                if fx.rng.random() < 0.6:
                    damp(fx, (x + side * 0.085, y + fx.rng.uniform(1.9, 2.5), fx.rng.uniform(-4.6, 1.6)), side * 90,
                         fx.rng.uniform(0.9, 1.8), fx.rng.uniform(1.1, 1.8))


def paper(fx, cell, centre, yaw, width, tilt=0.0):
    """One of the four papers of the board picture, a little askew."""
    column, row = cell % 2, cell // 2
    with fx.at(centre, yaw, 0, tilt):
        decal(fx, (0, 0, 0), 0, width, width, column * 512, row * 512, (column + 1) * 512, (row + 1) * 512, "board")


def walls(m, fx):
    """What breaks the plaster panels: holes down to the laths, nailed boards, papers, clocks and coat hooks."""
    rng = m.rng
    for y, xs in ((F0, (-16.0, -11.0, -4.2, 2.4, 9.6, 16.0)), (F1, (-16.0, -10.6, -5.2, 1.4, 6.8, 11.4, 16.0))):
        for n, x in enumerate(xs):
            for side in (-1, 1):
                if abs(x + side * 6) > 21:
                    continue
                face, yaw = x + side * 0.085, side * 90
                kind = (n * 2 + (side > 0) + (y > 1)) % 5
                z = rng.uniform(-3.8, 0.6)
                if kind == 0:                                  # plaster fallen off: dark gap and broken laths
                    with m.at((face, y + 1.9, z), yaw):
                        m.face([(-0.5, -0.45, 0.001), (0.1, -0.62, 0.001), (0.55, -0.2, 0.001), (0.38, 0.5, 0.001), (-0.3, 0.42, 0.001)], "lacquer")
                        for i in range(9):
                            w = rng.uniform(0.5, 0.95)
                            m.box((rng.uniform(-0.08, 0.08), -0.42 + i * 0.11, 0.008), (w, 0.035, 0.012), "timber", roll=rng.uniform(-3, 3))
                        for i in range(14):
                            m.box((rng.uniform(-0.6, 0.6), -1.86, rng.uniform(0.04, 0.4)), (rng.uniform(0.04, 0.17), 0.03, rng.uniform(0.04, 0.13)), "plaster", yaw=rng.uniform(0, 180))
                elif kind == 1:                                # patched with boards nailed over
                    with m.at((face, y + 1.85, z), yaw):
                        for i in range(4):
                            roll = rng.uniform(-7, 7)
                            m.box((rng.uniform(-0.1, 0.1), -0.34 + i * 0.23, 0.018), (rng.uniform(0.9, 1.25), 0.17, 0.022), "boards", 0.004, roll=roll, grain=0)
                            for s in (-0.4, 0.4):
                                m.box((s, -0.34 + i * 0.23 + s * roll * 0.017, 0.033), (0.018, 0.018, 0.008), "iron")
                for i in range(rng.randrange(1, 4)):
                    paper(fx, (kind + i) % 4, (face + side * 0.004, y + rng.uniform(1.45, 2.0), z + 1.2 + i * 0.52), yaw, 0.44, rng.uniform(-9, 9))
                if kind in (2, 3):                             # coat hooks, one satchel left behind
                    with m.at((face, y + 1.35, z - 1.0), yaw):
                        m.box((0, 0, 0.015), (1.5, 0.11, 0.03), "timber", 0.006, grain=0)
                        for i in range(6):
                            m.tube([(-0.62 + i * 0.25, 0, 0.03), (-0.62 + i * 0.25, -0.02, 0.1), (-0.62 + i * 0.25, 0.04, 0.12)], 0.008, "iron", 5)
                        m.box((-0.12, -0.27, 0.11), (0.3, 0.34, 0.13), "lacquer", 0.04)
                        m.tube([(-0.2, -0.1, 0.1), (-0.12, -0.02, 0.1), (-0.04, -0.1, 0.1)], 0.012, "lacquer", 6)
                if kind == 4:                                  # a clock that stopped
                    with m.at((face, y + 2.55, z), yaw):
                        m.tube([(0, 0, 0), (0, 0, 0.05)], 0.2, "timber", 18)
                        m.tube([(0, 0, 0.05), (0, 0, 0.056)], 0.165, "old_paper", 18)
                        for i in range(12):
                            a = math.tau * i / 12
                            m.box((0.135 * math.sin(a), 0.135 * math.cos(a), 0.06), (0.01, 0.022, 0.003), "lacquer", roll=-30 * i)
                        m.box((0.028, 0.04, 0.062), (0.014, 0.1, 0.004), "lacquer", roll=-35)
                        m.box((-0.05, 0.0, 0.064), (0.12, 0.01, 0.004), "lacquer")
    for i, x in enumerate((-13.0, -7.6, 8.4, 13.6)):          # along the corridors too
        for y in (F0, F1):
            paper(fx, (i + (y > 1)) % 4, (x, y + 1.0, CORRIDOR + 0.17), 0, 0.42, rng.uniform(-10, 10))


def yard(m, mark):
    """Rusty things that were left out, and the crows."""
    with m.at((-4.0, 0, -12.0), 24):                                  # exercise bars, one bent
        for i, high in enumerate((1.1, 1.4, 1.7)):
            x = i * 1.3 - 1.9
            for dx in (0.0, 1.2):
                m.tube([(x + dx, 0, 0), (x + dx, high, 0)], 0.035, "iron", 8)
            m.tube([(x, high, 0), (x + 0.6, high - (0.16 if i == 1 else 0.0), 0), (x + 1.2, high, 0)], 0.025, "iron", 8)
        m.solid((0, 0.7, 0), (3.9, 1.4, 0.1))
    with m.at((-15.9, 0, -20.0), 8, 0, -12):                          # a bicycle leaning where it was left
        for x in (-0.55, 0.55):
            ring = [(x + 0.34 * math.cos(i / 16 * math.tau), 0.34 + 0.34 * math.sin(i / 16 * math.tau), 0) for i in range(17)]
            m.tube(ring, 0.022, "rubber", 6, False)
            for i in range(0, 16, 2):
                m.tube([(x, 0.34, 0), ring[i]], 0.004, "iron", 4)
        for a, b in (((-0.55, 0.34), (-0.1, 0.34)), ((-0.1, 0.34), (-0.3, 0.8)), ((-0.3, 0.8), (-0.55, 0.34)), ((-0.1, 0.34), (0.36, 0.78)),
                     ((-0.3, 0.8), (0.36, 0.78)), ((0.36, 0.78), (0.55, 0.34)), ((0.36, 0.78), (0.33, 0.98))):
            m.tube([(a[0], a[1], 0), (b[0], b[1], 0)], 0.018, "iron", 6)
        m.box((-0.3, 0.84, 0), (0.22, 0.05, 0.1), "rubber", 0.02)
        m.tube([(0.33, 0.98, -0.22), (0.33, 0.98, 0.22)], 0.012, "iron", 6)
    for x, z, a in ((-16.4, 8.0, 0), (-16.3, 8.9, 1), (-5.0, -31.0, 1)):
        with m.at((x, 0.34 if a else 0.0, z), 30 * a, 0, 90 * a):     # oil drums, some on their side
            m.cyl((0, -0.32 if a else 0.0, 0), 0.32, 0.86, "iron", 14)
    for pos, a in (((1.5, 2.83, 4.5), 80), ((-9.0, 2.62, 18.2), 20), ((-7.0, 2.6, 28.0), 140), ((-12.4, 0.36, 27.6), 60)):
        with m.at(pos, a):
            m.rock((0, 0.1, 0), (0.16, 0.14, 0.3), "rubber", 2, 0.08)
            m.rock((0, 0.21, 0.13), (0.1, 0.1, 0.11), "rubber", 2, 0.06)
            m.tube([(0, 0.21, 0.17), (0, 0.19, 0.27)], [0.018, 0.004], "rubber", 5)
            m.prism([(-0.05, 0.1), (0.05, 0.1), (0.0, 0.07)], -0.34, -0.1, "rubber")
    mark("Crow", (1.5, 3.0, 4.5), 0, False)
    mark("Crow", (-20.0, 7.0, 15.0), 0, False)
    for x, z in ((-7.0, 8.0), (-9.0, -14.0), (-8.0, 27.0), (-27.0, 27.0), (-27.0, -28.0)):
        mark("Fog", (x, 0.4, z), 0, False)
