"""The bunker, the drain, the climb from the cove, the yard, the rail siding and the dock."""
import math

from mathutils import Vector, noise

from camp_things import *
from camp_buildings import plate

BUNKER_TOP = 3.6


def rough(m, x, y, z, amount=0.12):
    return (x + noise.noise(Vector((x, y, z)) * 0.6) * amount, y, z + noise.noise(Vector((z, y, x)) * 0.6) * amount)


def tuft(m, x, y, z):
    """A few blades of dry grass, seen from both sides."""
    for _ in range(5):
        a, lean = m.rng.random() * math.tau, m.rng.uniform(0.04, 0.14)
        dx, dz = math.cos(a), math.sin(a)
        foot = [(x - dz * 0.022, y - 0.02, z + dx * 0.022), (x + dz * 0.022, y - 0.02, z - dx * 0.022)]
        tip = (x + dx * lean, y + m.rng.uniform(0.14, 0.34), z + dz * lean)
        m.face([foot[0], foot[1], tip], "weed")
        m.face([foot[1], foot[0], tip], "weed")


def overgrow(m, a, b, c, d, count):
    """Grass and small stones over a slope with the lower edge a-b and the upper edge d-c."""
    a, b, c, d = map(Vector, (a, b, c, d))
    for k in range(count):
        u, v = m.rng.random(), m.rng.random()
        p = a.lerp(d, v).lerp(b.lerp(c, v), u)
        if k % 14 == 0:
            size = m.rng.uniform(0.08, 0.22)
            m.rock((p.x, p.y + 0.02, p.z), (size, size * 0.6, size), "rock", 1)
        else:
            tuft(m, p.x, p.y, p.z)


def bank(m, x0, x1, z0, z1, top, run_w, run_e, run_n, run_s, mat="turf", holes=()):
    """An earth mound: a flat top over x0..x1, z0..z1, round corners and soft shoulders and feet."""
    corners = [((x1, z1), (run_e, run_s), 0), ((x0, z1), (run_w, run_s), 90), ((x0, z0), (run_w, run_n), 180), ((x1, z0), (run_e, run_n), 270)]
    rim = []                                      # round the mound: (top point, its foot)
    for i, ((cx, cz), (rx, rz), start) in enumerate(corners):
        for k in range(8):                        # the quarter circle of this corner
            a = math.radians(start + 90 * k / 7)
            rim.append(((cx, cz), (cx + math.cos(a) * rx, cz + math.sin(a) * rz)))
        (nx, nz), (nrx, nrz), nstart = corners[(i + 1) % 4]
        a = math.radians(nstart)
        length = math.hypot(nx - cx, nz - cz)
        steps = max(1, int(length))
        for k in range(1, steps):                 # and the straight side to the next one
            x, z = cx + (nx - cx) * k / steps, cz + (nz - cz) * k / steps
            rim.append(((x, z), (x + math.cos(a) * nrx, z + math.sin(a) * nrz)))
    rim.append(rim[0])
    levels = 7
    rows = []
    for v in range(levels):
        t = v / (levels - 1)
        rise = t * 0.55 + t * t * (3 - 2 * t) * 0.45          # a soft foot and a soft shoulder
        row = []
        for u, ((tx, tz), (fx, fz)) in enumerate(rim):
            x, z = fx + (tx - fx) * t, fz + (tz - fz) * t
            lump = 0.0 if v in (0, levels - 1) else noise.noise(Vector((x * 0.7, v * 0.9, z * 0.7))) * 0.2
            row.append((x, top * rise + lump, z))
        row[-1] = row[0]
        rows.append(row)
    m.grid(rows, mat, smooth=True)
    for (ta, fa), (tb, fb) in zip(rim, rim[1:]):
        overgrow(m, (fa[0], 0, fa[1]), (fb[0], 0, fb[1]), (tb[0], top, tb[1]), (ta[0], top, ta[1]), max(3, int(math.dist(fa, fb) * top * 3)))
    m.slab(x0, x1, z0, z1, top, mat, 0.12, "concrete", holes, solid=False)


# ---------------------------------------------------------------- bunker
def bunker(m):
    """A command bunker under an earth mound, entered from two huts on top; stairs lead down at both ends."""
    top, floor, ceil = BUNKER_TOP, 0.1, 3.1
    x0, x1, z0, z1 = -10.0, 10.0, -4.5, 4.5
    bank(m, x0 - 0.5, x1 + 0.5, z0 - 0.5, z1 + 0.5, top, 4.1, 4.1, 4.1, 4.1,
         holes=[(-10.2, -5.9, -0.95, 0.95), (5.9, 10.2, -0.95, 0.95)])
    # walkable slopes and top as solid shapes, with the two stair wells left open
    near, far = 2.9, 4.1                          # the round corners: along the middle of the quarter circle, and along its ends
    for s in (-1, 1):
        m.hull([(s * (10.5 + x), 0, e * (5.0 + z)) for x, z in ((far, 0), (near, near)) for e in (-1, 1)]
               + [(s * 10.5, y, e * 5.0) for y in (0, top) for e in (-1, 1)])
        m.hull([(e * (10.5 + x), 0, s * (5.0 + z)) for x, z in ((0, far), (near, near)) for e in (-1, 1)]
               + [(e * 10.5, y, s * 5.0) for y in (0, top) for e in (-1, 1)])
    for a0, a1, b0, b1 in ((-10.5, 10.5, -5.0, -0.95), (-10.5, 10.5, 0.95, 5.0), (-5.9, 5.9, -0.95, 0.95), (-10.5, -10.2, -0.95, 0.95), (10.2, 10.5, -0.95, 0.95)):
        m.solid(((a0 + a1) / 2, (ceil + top) / 2, (b0 + b1) / 2), (a1 - a0, top - ceil, b1 - b0))
    m.box((0, 0.05, 0), (20.6, 0.1, 9.6), "floor", solid=True)
    # outer walls
    for a, b in (((x0, z1), (x1, z1)), ((x1, z1), (x1, z0)), ((x1, z0), (x0, z0)), ((x0, z0), (x0, z1))):
        m.wall(a, b, ceil - floor, "concrete", "concrete", floor, 0.4)
    # the stairs: from the mound top inwards and down
    for s in (-1, 1):
        m.stairs((s * 5.6, floor, 0), (s * 10.0, top, 0), 1.6, "concrete_floor", rails=(True, True), solid_under=False)
        for z in (-0.98, 0.98):
            m.wall((s * 10.2, z), (s * 6.4, z), top - ceil + 0.15, "concrete", "concrete", ceil - 0.1, 0.16)
        m.solid((s * 10.1, top - 0.2, 0), (0.3, 0.4, 1.9))
        # hut over the stair well; its door looks outward down the slope
        with m.at((0, top, 0)):
            a, b = sorted((s * 6.1, s * 10.45))
            front = [(0, 2.5, 0.0, 2.3, "open")]
            m.wall((a, 1.2), (b, 1.2), 2.45, "concrete", "concrete", 0, 0.24)
            m.wall((b, -1.2), (a, -1.2), 2.45, "concrete", "concrete", 0, 0.24)
            if s < 0:
                m.wall((a, -1.2), (a, 1.2), 2.45, "concrete", "concrete", 0, 0.24, [(1.2, 1.5, 0.0, 2.25, "open")])
                m.wall((b, 1.2), (b, -1.2), 2.45, "concrete", "concrete", 0, 0.24)
            else:
                m.wall((b, 1.2), (b, -1.2), 2.45, "concrete", "concrete", 0, 0.24, [(1.2, 1.5, 0.0, 2.25, "open")])
                m.wall((a, -1.2), (a, 1.2), 2.45, "concrete", "concrete", 0, 0.24)
            m.box(((a + b) / 2, 2.58, 0), (b - a + 0.5, 0.26, 3.0), "concrete", 0.05, solid=True)
            m.box(((a + b) / 2, 2.78, 0), (b - a - 0.2, 0.16, 2.3), "turf", 0.06)
        plate(m, "bunker", (s * 10.6, top + 2.42, 0), 90 * s, 1.4)
        m.wall_lamp((s * 10.6, top + 2.05, 1.0), 90 * s, light=False)
        m.marker("Post_bunker_%s" % ("west" if s < 0 else "east"), (s * 11.6, 2.7, 0))
        with m.at((0, top - 0.05, 0)):            # sacks either side of the way in
            for e in (-1, 1):
                sandbags(m, (s * 10.3, e * 1.75), (s * 10.3, e * 3.5), 4)
    for x in (-3.0, 3.5):
        m.cyl((x, top, 2.5), 0.22, 0.8, "rust", 12)
        m.cyl((x, top + 0.8, 2.5), 0.36, 0.12, "metal_dark", 12)
    for a, b in (((-4.0, -4.3), (-1.2, -4.3)), ((1.2, -4.3), (4.0, -4.3)), ((-2.0, 4.3), (2.0, 4.3))):
        with m.at((0, top - 0.05, 0)):
            sandbags(m, a, b, 4)
    m.marker("Post_bunker_top", (0, top, -2.5))
    m.marker("Cover_bunker_top", (0, top, 3.6))
    # inside: a corridor between the stairs, two rooms north, two south
    h = ceil - floor
    m.wall((-4.7, -1.25), (4.7, -1.25), h, "concrete", "concrete", floor, 0.24, [(2.4, 1.45, 0, 2.3, "open"), (7.0, 1.45, 0, 2.3, "door_steel")])
    m.wall((4.7, 1.25), (-4.7, 1.25), h, "concrete", "concrete", floor, 0.24, [(2.4, 1.45, 0, 2.3, "open"), (7.0, 1.45, 0, 2.3, "open")])
    for x in (-4.7, 4.7):
        m.wall((x, -4.3), (x, -1.25), h, "concrete", "concrete", floor, 0.24)
        m.wall((x, 1.25), (x, 4.3), h, "concrete", "concrete", floor, 0.24)
    m.wall((0.2, -4.3), (0.2, -1.25), h, "concrete", "concrete", floor, 0.24)
    m.wall((0.0, 1.25), (0.0, 4.3), h, "concrete", "concrete", floor, 0.24)
    for x in (-3.0, 0.0, 3.0):
        m.lamp((x, 2.55, 0), 1.1, 5.5)
        m.box((x, ceil - 0.04, 0), (0.7, 0.06, 0.16), "lamp_glow", 0.02)
    for s in (-1, 1):
        m.lamp((s * 7.5, 2.55, -2.6), 1.0, 6.0)
        m.box((s * 7.5, ceil - 0.04, -2.6), (0.7, 0.06, 0.16), "lamp_glow", 0.02)
        m.lamp((s * 3.5, 2.5, 0.0), 1.6, 8.0, "red", [1.0, 0.12, 0.08])
        m.box((s * 3.5, 2.8, 1.08), (0.18, 0.12, 0.08), "red_glow", 0.02)
    for z in (-1.0, 1.0):
        m.tube([(-4.6, 2.72, z), (4.6, 2.72, z)], 0.05, "rust", 7)
        m.tube([(-4.6, 2.6, z), (4.6, 2.6, z)], 0.02, "black", 5)
    with m.inside():
        # control room (north west)
        for x in (-4.0, -2.3, -0.8):
            table(m, (x, floor, -3.75), 1.4, 0.85, mat="metal_green")
            computer(m, (x, floor + 0.76, -3.9))
            chair(m, (x, floor, -2.95), 180)
        wall_map(m, (-2.3, 1.95, -4.27), 0, 2.4, 1.2, "plan")
        for z in (-3.6, -2.8):
            m.box((-4.4, 1.0, z), (0.4, 1.8, 0.7), "beige", 0.02, solid=True)
            for y in (0.7, 1.1, 1.5):
                m.box((-4.18, y, z), (0.03, 0.22, 0.55), "metal_dark", 0.008)
                m.box((-4.16, y, z + 0.18), (0.012, 0.04, 0.04), "red_glow")
        # vault (north east): barred shelves and the open safe
        safe(m, (4.2, floor, -3.7), -90)
        m.marker("Secret_7", (4.15, floor + 0.55, -3.7), -90)
        shelves(m, (2.4, floor, -3.95), 2.8, load="ammo")
        crates(m, (1.0, floor, -2.4), 90, ((0, 0, 0), (0, 1, 0)))
        cabinet(m, (0.6, floor, -3.9))
        table(m, (3.0, floor, -2.3), 1.0, 0.6)
        papers(m, (3.0, floor + 0.76, -2.3), 5, 0.2)
        # bunk room (south west) and stores (south east)
        for x in (-3.5, -1.2):
            bunk(m, (x, floor, 3.75), 180)
        lockers(m, (-4.45, floor, 2.2), 3, 90)
        shelves(m, (2.4, floor, 4.0), 3.6, 180)
        for x, z in ((4.1, 2.0), (4.1, 2.8), (0.7, 3.6)):
            m.prop("barrel_green", (x, floor, z), x * 31)
        crates(m, (1.4, floor, 2.4), 30, kind="crate_wood")
        # behind the stairs
        for s in (-1, 1):
            shelves(m, (s * 7.4, floor, -4.0), 3.0)
            crates(m, (s * 7.8, floor, 3.3), s * 8)
        radio(m, (-4.0, floor + 0.76, -3.55), 20)
        m.marker("Patrol_bunker_1", (-3.4, floor, 0.0))
        m.marker("Patrol_bunker_2", (3.4, floor, 0.0))
        m.marker("Patrol_bunker_3", (-2.3, floor, -2.4))
        m.marker("Patrol_bunker_4", (2.8, floor, 1.85))
        m.marker("Patrol_bunker_5", (-7.6, floor, -2.4))
        m.marker("Patrol_bunker_6", (7.6, floor, -2.4))


# ---------------------------------------------------------------- the drain
def drain(m):
    """An earth bank over a concrete culvert that runs along x, under both fences. 2.8 m high, 16 m long."""
    top, half = 2.8, 8.0
    profile = [(-5.0, 0.0), (-3.7, 1.35), (-2.3, top), (0.0, top + 0.08), (2.3, top), (3.7, 1.35), (5.0, 0.0)]
    for side in (-1, 1):
        a, b = sorted((side * 0.86, side * half))
        rows = [[rough(m, x, y + (noise.noise(Vector((x, k, side))) * 0.14 if 0 < y else 0), a + (b - a) * k / 8) for k in range(9)] for x, y in profile]
        m.grid(rows, "turf", smooth=True, flip=True)
        for x in (-1, 1):
            overgrow(m, (x * 5.0, 0, a), (x * 5.0, 0, b), (x * 2.3, top, b), (x * 2.3, top, a), 130)
    for side in (-1, 1):
        a, b = sorted((side * 0.86, side * half))
        m.hull([(x, y, z) for z in (a, b) for x, y in ((-5.0, 0), (-2.3, top), (2.3, top), (5.0, 0))])
        # the ends of the bank are held by concrete walls
        length = [(-5.0, 0), (-2.3, top), (2.3, top), (5.0, 0)]
        pts = [(x, y, side * half) for x, y in length]
        m.face(pts[::-1] if side > 0 else pts, "concrete")
    rows = [[(x, y, -0.86), (x, y, 0.86)] for x, y in ((-2.45, 2.62), (0, top + 0.08), (2.45, 2.62))]
    m.grid(rows, "turf", smooth=True, flip=True)
    m.hull([(x, y, z) for z in (-0.86, 0.86) for x, y in ((-2.6, 2.2), (-2.3, top), (2.3, top), (2.6, 2.2))])
    # culvert: floor, walls, roof; ring joints every 1.2 m
    for z in (-0.78, 0.78):
        m.box((0, 1.08, z), (10.4, 2.16, 0.16), "concrete", 0.01, solid=True)
    m.box((0, 2.24, 0), (10.4, 0.16, 1.72), "concrete", 0.01)
    m.box((0, 0.015, 0), (10.4, 0.03, 1.4), "floor")
    m.box((0, 0.034, 0), (10.8, 0.006, 0.34), "water")
    x = -4.8
    while x <= 4.9:
        for z in (-0.69, 0.69):
            m.box((x, 1.07, z), (0.09, 2.12, 0.03), "concrete")
        m.box((x, 2.15, 0), (0.09, 0.03, 1.38), "concrete")
        x += 1.2
    for s in (-1, 1):
        for z in (-1.25, 1.25):
            m.box((s * 5.2, 1.2, z), (0.45, 2.4, 1.1), "concrete", 0.05, solid=True)
        m.box((s * 5.2, 2.42, 0), (0.55, 0.45, 3.7), "concrete", 0.05, solid=True)
        for k in range(14):
            m.rock((s * (5.6 + m.rng.random() * 1.2), 0.05, m.rng.choice([-1, 1]) * m.rng.uniform(0.8, 2.0)), (0.4, 0.28, 0.45), "rock", 1)
    # a grate that no longer closes
    with m.at((-5.5, 0, -0.7), 62):
        for k in range(8):
            m.cyl((0, 0.05, 0.1 + k * 0.17), 0.016, 1.9, "rust", 6)
        for y in (0.2, 1.0, 1.9):
            m.box((0, y, 0.7), (0.05, 0.06, 1.35), "rust", 0.008)
    m.lamp((0, 1.9, 0), 0.25, 3.5, "out", [0.5, 0.65, 0.75])


# ---------------------------------------------------------------- the climb over the eastern rocks
def ledge(m, x0, x1, z0, z1, top, bottom=-0.3):
    """A block of rock to stand on: ragged sides, flat top."""
    pts = [(x0, z1), (x1, z1), (x1, z0), (x0, z0)]
    ring = []
    for i in range(4):
        a, b = Vector((pts[i][0], 0, pts[i][1])), Vector((pts[(i + 1) % 4][0], 0, pts[(i + 1) % 4][1]))
        n = max(2, int((b - a).length / 0.55))
        ring += [a.lerp(b, k / n) for k in range(n)]
    ring.append(ring[0])
    centre = Vector(((x0 + x1) / 2, 0, (z0 + z1) / 2))
    rows = []
    levels = 5
    for j in range(levels + 1):
        y = bottom + (top - bottom) * j / levels
        row = []
        for p in ring:
            q = Vector((p.x, y, p.z))
            out = (p - centre).normalized()
            bulge = 0.0 if j == levels else max(0.0, noise.noise(q * 1.4) + 0.3) * 0.5 + (0.12 if j % 2 else 0.0)
            row.append(q + out * bulge)
        rows.append(row)
    m.grid(rows, "rock", smooth=False, flip=True)
    m.face([p for p in rows[-1][:-1]], "rock")
    m.solid((centre.x, (top + bottom) / 2, centre.z), (x1 - x0, top - bottom, z1 - z0))


def cliff_climb(m):
    """Three mantles up the outside of the rock rampart, a narrow top, and two steps down inside. Outside is +x."""
    ledge(m, 4.0, 5.8, -1.6, 1.6, 1.3)
    ledge(m, 2.2, 4.0, -1.4, 1.5, 2.6)
    ledge(m, -1.4, 2.2, -1.3, 1.3, 3.8)
    ledge(m, -3.2, -1.4, -1.5, 1.4, 2.6)
    ledge(m, -5.0, -3.2, -1.3, 1.6, 1.3)
    for s in (-1, 1):
        ledge(m, -2.6, 2.6, s * 1.45 if s > 0 else -3.4, 3.4 if s > 0 else -1.45, 4.9)
    for x, y, z in ((4.9, 1.3, 1.2), (3.0, 2.6, -1.1), (0.5, 3.8, 1.0)):
        m.cyl((x, y, z), 0.04, 0.9, "wood", 7)
    m.tube([(4.9, 2.05, 1.2), (3.0, 3.3, -1.1), (0.5, 4.55, 1.0)], 0.02, "rope", 6)
    for k in range(5):
        m.box((5.95, 0.25 + k * 0.02, -1.0 + k * 0.5), (0.25, 0.06, 0.45), "planks", 0.01)
    m.marker("Cut_path_top", (0, 3.8, 0))


# ---------------------------------------------------------------- rail siding
def rail_yard(m):
    """A loading platform 30 m long with a track beside it on the +z side."""
    top = 1.05
    m.box((0, top - 0.09, 0), (30, 0.18, 4.6), "floor", 0.03, solid=True)
    for k in range(16):
        x = -14.7 + k * 1.96
        m.box((x, top / 2 - 0.1, 2.05), (0.4, top - 0.2, 0.4), "concrete", 0.03)
    m.box((0, top / 2 - 0.1, -0.3), (29.6, top - 0.18, 3.6), "brick", 0.02, solid=True)
    m.box((0, top + 0.004, 2.15), (30, 0.01, 0.16), "paint_yellow")
    for s in (-1, 1):
        m.stairs((s * 18.2, 0, 0), (s * 15.0, top, 0), 3.4, "concrete_floor", rails=(False, False), solid_under=True)
    # ramp for carts, from the camp side
    m.ramp((-6.0, 0, -5.2), (-6.0, top, -2.3), 3.0)
    m.face([(-7.5, 0, -5.2), (-7.5, top, -2.3), (-4.5, top, -2.3), (-4.5, 0, -5.2)][::-1], "floor")
    for x in (-7.5, -4.5):
        m.face([(x, 0, -5.2), (x, 0, -2.3), (x, top, -2.3)] if x > -6 else [(x, 0, -2.3), (x, 0, -5.2), (x, top, -2.3)], "concrete")
    # track: ballast, sleepers, two rails, a buffer at the western end
    z = 4.45
    m.face([(-24, 0.01, z + 1.7), (24, 0.01, z + 1.7), (24, 0.13, z + 1.0), (-24, 0.13, z + 1.0)], "ballast")
    m.face([(-24, 0.13, z - 1.0), (24, 0.13, z - 1.0), (24, 0.01, z - 1.7), (-24, 0.01, z - 1.7)], "ballast")
    m.face([(-24, 0.13, z + 1.0), (24, 0.13, z + 1.0), (24, 0.13, z - 1.0), (-24, 0.13, z - 1.0)], "ballast")
    x = -23.6
    while x < 24:
        m.box((x, 0.16, z + m.rng.uniform(-0.03, 0.03)), (0.24, 0.1, 2.3), "wood", 0.015)
        x += 0.62
    for dz in (-0.72, 0.72):
        for y, w in ((0.225, 0.12), (0.275, 0.045), (0.325, 0.07)):
            m.box((0, y, z + dz), (48, 0.05, w), "rust" if y < 0.3 else "steel")
    for dz in (-0.72, 0.72):
        m.box((-23.2, 0.6, z + dz), (0.3, 0.75, 0.16), "rust", 0.02)
        m.beam((-23.2, 0.85, z + dz), (-22.2, 0.2, z + dz), 0.12, 0.12, "rust")
    m.box((-23.1, 0.9, z), (0.25, 0.3, 2.0), "paint_red", 0.04, solid=True)
    # cargo on the platform
    crates(m, (-11.0, top, -0.8), 4, ((0, 0, 0), (1.15, 0, 0), (0.5, 1, 0), (2.6, 0, 0.6)), "crate_wood")
    crates(m, (3.0, top, -1.2), -6, ((0, 0, 0), (1.2, 0, 0.1), (0.6, 1, 0)), "crate_wood")
    for x, dz in ((-2.0, -1.4), (-1.3, -1.2), (-1.7, -0.5), (12.0, -1.3)):
        m.prop("barrel_green", (x, top, dz), x * 50)
    table(m, (9.0, top, -1.5), 1.4, 0.7)
    papers(m, (9.0, top + 0.76, -1.5), 3, 0.3)
    radio(m, (8.6, top + 0.76, -1.65))
    m.marker("Secret_6", (9.35, top + 0.85, -1.45))
    for x in (-13.0, 13.0):
        with m.at((x, top, -1.9)):
            lamp_post(m, x < 0)
    m.marker("Cover_rail_1", (-9.0, top, -1.4))
    m.marker("Cover_rail_2", (5.6, top, -1.4))
    m.marker("Post_platform", (6.0, top, 0.6))


def wheel(m, pos, radius, width, mat="rubber", hub="metal_dark"):
    """A wheel on an axle along x."""
    with m.at(pos, 0, 0, 90):
        r, w = radius, width / 2
        m.lathe((0, 0, 0), [(r * 0.55, -w * 0.8), (r * 0.7, -w), (r * 0.93, -w), (r, -w * 0.7), (r, w * 0.7),
                            (r * 0.93, w), (r * 0.7, w), (r * 0.55, w * 0.8)], mat, 18)
        for s in (-1, 1):
            m.lathe((0, 0, 0), [(r * 0.56, s * w * 0.8), (r * 0.45, s * w * 0.4), (r * 0.18, s * w * 0.55), (0.001, s * w * 0.9)][::s], hub, 18)
            for k in range(6):
                a = math.tau * k / 6
                m.cyl((math.cos(a) * r * 0.32, s * w * 0.45 - 0.02, math.sin(a) * r * 0.32), 0.028, 0.06, "steel", 6)


def wagon(m, covered):
    """A two axle goods wagon 8 m long, its track along x, wheels standing on the rails."""
    rail = 0.35
    for x in (-2.7, 2.7):
        for z in (-0.72, 0.72):
            with m.at((x, rail + 0.45, z), 90):
                wheel(m, (0, 0, 0), 0.45, 0.14, "rust", "rust")
        with m.at((x, rail + 0.45, 0), 90):
            m.tube([(-0.8, 0, 0), (0.8, 0, 0)], 0.07, "metal_dark", 8)
    for z in (-0.95, 0.95):
        m.box((0, 1.05, z), (8.0, 0.24, 0.16), "metal_dark", 0.02)
    m.box((0, 1.22, 0), (8.2, 0.1, 2.6), "planks", 0.02)
    for x in (-4.15, 4.15):
        for z in (-0.75, 0.75):
            m.tube([(x, 1.08, z), (x + math.copysign(0.3, x), 1.08, z)], 0.07, "metal_dark", 8)
            m.tube([(x + math.copysign(0.3, x), 1.08, z), (x + math.copysign(0.38, x), 1.08, z)], 0.19, "steel", 14)
    m.solid((0, 1.05, 0), (8.2, 0.45, 2.6))
    if covered:
        for z in (-1.25, 1.25):
            m.box((0, 2.35, z), (8.0, 2.15, 0.08), "paint_rust", 0.02)
            for k in range(11):
                m.box((-3.9 + k * 0.78, 2.35, z + math.copysign(0.06, z)), (0.09, 2.15, 0.06), "metal_dark", 0.01)
            m.box((0.4, 2.3, z + math.copysign(0.11, z)), (2.2, 2.0, 0.05), "rust", 0.02)
        for x in (-4.0, 4.0):
            m.box((x, 2.35, 0), (0.08, 2.15, 2.5), "paint_rust", 0.02)
        rows = []
        for j in range(9):
            z = -1.32 + 2.64 * j / 8
            y = 3.42 + 0.35 * (1 - (z / 1.32) ** 2)
            rows.append([(-4.08, y, z), (4.08, y, z)])
        m.grid(rows, "roof", smooth=True)
        m.sign((-2.4, 2.6, 1.34), 0.8, 0.44, RECTS["number"], board=False)
        m.solid((0, 2.35, 0), (8.0, 2.3, 2.6))
    else:
        for z in (-1.27, 1.27):
            for y in (1.45, 1.68, 1.91):
                m.box((0, y, z), (8.1, 0.2, 0.06), "planks", 0.012)
            for x in (-3.9, -1.3, 1.3, 3.9):
                m.box((x, 1.7, z + math.copysign(0.05, z)), (0.09, 0.85, 0.05), "metal_dark", 0.01)
            m.solid((0, 1.65, z), (8.1, 0.75, 0.1))
        for x in (-4.05, 4.05):
            m.box((x, 1.68, 0), (0.07, 0.66, 2.5), "planks", 0.012, solid=True)
        for x, yaw in ((-2.6, 0), (-1.1, 8), (2.2, -5)):
            m.prop("crate_wood", (x, 1.27, m.rng.uniform(-0.3, 0.3)), yaw)
        for x in (0.5, 1.0, 3.3):
            m.prop("barrel_green", (x, 1.27, m.rng.uniform(-0.6, 0.6)), x * 80)


# ---------------------------------------------------------------- dock
def dock(m):
    """A wooden pier on steel piles. Its land end is the origin, it runs along +z, 1 m higher than the sea by 1.2 m."""
    deck, sea = 0.0, -1.2
    for k in range(84):
        z = k * 0.25 + 0.12
        m.box((0, deck - 0.05, z), (3.2 + m.rng.uniform(-0.04, 0.08), 0.09, 0.235), "planks", 0.012, yaw=m.rng.uniform(-0.6, 0.6))
    for k in range(14):
        x = 3.0 + k * 0.25
        m.box((x, deck - 0.05, 19.0), (0.235, 0.09, 4.0), "planks", 0.012)
    m.solid((0, deck - 0.1, 10.5), (3.2, 0.2, 21.0))
    m.solid((3.2, deck - 0.1, 19.0), (3.4, 0.2, 4.0))
    for x in (-1.3, 1.3):
        m.box((x, deck - 0.22, 10.5), (0.16, 0.24, 21.0), "wood", 0.02)
        z = 0.6
        while z < 21:
            m.cyl((x * 1.12, sea - 3.2, z), 0.14, 4.6 if z % 8 < 4 else 4.4, "rust", 10)
            z += 3.3
    for z in (17.4, 20.6):
        m.cyl((6.2, sea - 3.2, z), 0.14, 4.4, "rust", 10)
    for z in (4.0, 10.5, 16.5):
        m.cyl((-1.45, deck - 0.1, z), 0.09, 0.42, "metal_dark", 10)
        m.cyl((-1.45, deck + 0.32, z), 0.13, 0.07, "metal_dark", 10)
    for z in (8.0, 14.0, 20.0):
        with m.at((-1.75, deck - 0.45, z), 0, 0, 90):
            m.lathe((0, -0.1, 0), [(0.18, 0), (0.34, 0.02), (0.36, 0.1), (0.34, 0.18), (0.18, 0.2)], "rubber", 14)
    crates(m, (0.8, deck, 3.0), 12, ((0, 0, 0), (0, 1, 0)), "crate_wood")
    m.prop("barrel_green", (-0.9, deck, 7.0), 10)
    with m.at((1.35, deck, 12.0), -90):
        lamp_post(m, True)
    plate(m, "restricted", (-1.4, deck + 1.2, 0.3), 180, 1.3)
    m.cyl((-1.4, deck, 0.28), 0.05, 1.4, "metal_dark", 8)
    m.marker("Exit_dock", (1.0, deck + 0.02, 18.0))
