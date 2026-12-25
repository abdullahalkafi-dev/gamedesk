"""The village: its lanes, terraces, pond and channel, and where every house and thing stands."""
import math
from mathutils import Vector

from japan_lib import Model
from japan_scene import Scene, line

MAIN = [(-30, 118), (-28, 75), (-18, 40), (-8, 14), (0, 0), (-10, -18), (-24, -55), (-30, -90), (-30, -116)]
EAST = [(0, 0), (20, -2), (48, -8), (80, -20), (118, -20)]
WEST = [(-8, 14), (-30, 18), (-55, 23), (-85, 30), (-118, 30)]
ALLEYS = [[(48, -8), (50, 20), (45, 46), (20, 56), (-6, 59), (-25, 61)], [(-19, -42), (6, -49), (30, -48), (55, -50), (74, -40), (80, -20)],
          [(-55, 23), (-59, 4), (-62, -28)]]
SQUARE = (1.0, 3.0, 15.0)
TERRACES = {"manor": (-63.0, -44.0, 22.0, 20.0, 1.4), "dojo": (48.0, -73.0, 24.0, 18.0, 1.2)}
CHANNEL_X = -95.0
POND = (22.0, 43.0)

# model, x, z, yaw (0 = the front faces south)
HOUSES = [
    ("machiya_tea", -38, 85, 90), ("long_dark", -19, 91, -90), ("minka_a", -36, 67, 90), ("machiya_bath", -30, 47, 90),
    ("kura", -13, 75, -90), ("minka_b", -5, 40, -90), ("long_white", 8, 71, 180), ("minka_b", 39, 17, 90),
    ("farmhouse", -68, 46, 180), ("cabin", -82, 15, 0), ("minka_a", -36, 2, 0), ("machiya_tea", 29, -15, 0),
    ("machiya_bath", 29, 12, 180), ("minka_b", 66, -30, 0), ("kura", 94, -35, 0), ("cabin", 9, -38, 180),
    ("long_white", -3, -66, 0), ("minka_a", -37, -47, 90), ("teahouse", 20, 29, 0), ("shed", -84, 49, 180),
]
ON_TERRACE = [("manor", "manor", -0.8, -2.0), ("dojo", "dojo", 0.0, -2.0)]


def lanes():
    m = Model("lanes", seed=40)
    for i, (points, width, mat) in enumerate(((MAIN, 4.6, "path"), (EAST, 4.6, "path"), (WEST, 4.0, "gravel"),
                                              *((a, 2.4, "gravel") for a in ALLEYS))):
        _ribbon(m, points, width, mat, 0.012 + i * 0.002)
        if mat == "path":
            _kerb(m, points, width)
    cx, cz, r = SQUARE
    rings = [[(cx + out * math.cos(a) * (1 + 0.05 * math.sin(a * 5)), 0.03, cz - out * math.sin(a) * (1 + 0.05 * math.sin(a * 5)))
              for a in (math.tau * j / 40 for j in range(41))] for out in (0.0, r * 0.2, r * 0.4, r * 0.6, r * 0.8, r - 0.4, r + 0.4)]
    m.rim.update(Vector(p).to_tuple(3) for p in rings[-1])
    m.grid(rings, "path_edge", smooth=False)
    return m


def _walk(points, step):
    """Positions and side directions every `step` metres along a line."""
    out = []
    for (ax, az), (bx, bz) in zip(points, points[1:]):
        length = math.dist((ax, az), (bx, bz))
        n = max(1, math.ceil(length / step))
        side = (-(bz - az) / length, (bx - ax) / length)
        out += [(ax + (bx - ax) * i / n, az + (bz - az) * i / n, side) for i in range(n)]
    out.append((points[-1][0], points[-1][1], side))
    return out


def _ribbon(m, points, width, mat, y):
    soft, rows = 0.45, []
    for x, z, (sx, sz) in _walk(points, 1.2):
        a, b = (width / 2 + m.rng.uniform(-0.1, 0.14) for _ in range(2))
        rows.append([(x + sx * o, y + lift, z + sz * o) for o, lift in
                     ((-a - soft / 2, 0.0), (-a + soft / 2, 0.0), (0.0, 0.012), (b - soft / 2, 0.0), (b + soft / 2, 0.0))])
    # smooth the side directions at corners
    for i in range(1, len(rows) - 1):
        rows[i] = [tuple((rows[i - 1][k][c] + 2 * rows[i][k][c] + rows[i + 1][k][c]) / 4 for c in range(3)) for k in range(5)]
    m.rim.update(Vector(row[k]).to_tuple(3) for row in rows for k in (0, 4))
    m.grid(rows, mat + "_edge", smooth=False, flip=True)


def _kerb(m, points, width):
    for x, z, (sx, sz) in _walk(points, 1.25):
        for s in (-1, 1):
            px, pz = x + sx * s * (width / 2 + 0.14), z + sz * s * (width / 2 + 0.14)
            clear = math.dist((px, pz), SQUARE[:2]) > SQUARE[2] and not _on_lane(px, pz, width / 2 - 0.1)
            if clear and abs(px - CHANNEL_X) > 3.0:
                m.rock((px, 0.02, pz), (0.35 + m.rng.random() * 0.25, 0.14, 0.3), "rock", 0, 0.2)


def _on_lane(x, z, margin):
    for points in (MAIN, EAST, WEST, *ALLEYS):
        for (ax, az), (bx, bz) in zip(points, points[1:]):
            dx, dz = bx - ax, bz - az
            t = max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz)))
            if math.dist((x, z), (ax + dx * t, az + dz * t)) < margin:
                return True
    return False


def terrace(name):
    """A raised stone platform with stairs on its south side."""
    _, _, w, d, h = TERRACES[name]
    m = Model(f"terrace_{name}", seed=41)
    for yaw, length, depth in ((0, w, d), (180, w, d), (90, d, w), (-90, d, w)):
        with m.at((0, 0, 0), yaw):
            z = depth / 2
            m.face([(-length / 2 - 0.25, 0, z + 0.25), (length / 2 + 0.25, 0, z + 0.25), (length / 2, h, z), (-length / 2, h, z)], "stone")
            n = round(length / 0.9)
            for i in range(n):
                x = -length / 2 + length * (i + 0.5) / n
                if yaw == 0 and abs(x) < 1.8:
                    continue
                m.box((x, h - 0.04, z - 0.1), (length / n - 0.02, 0.14, 0.36), "stonecap", 0.03)
                if i % 2 == 0:
                    m.rock((x + 0.3, 0.06, z + 0.3), (0.55, 0.28, 0.4), "rock", 1, 0.2)
    nx, nz = round(w / 2), round(d / 2)
    m.grid([[(-w / 2 + w * i / nx, h, -d / 2 + d * j / nz) for i in range(nx + 1)] for j in range(nz + 1)], "soil", smooth=False)
    m.solid((0, h / 2, 0), (w, h, d))
    steps, tread = round(h / 0.19), 0.34
    for i in range(steps):
        top = h * (i + 1) / steps
        z = d / 2 + 0.25 + tread * (steps - i - 0.5)
        m.box((0, top / 2, z), (3.4, top, tread + 0.02), "stone", 0.025)
    m.box((0, h - 0.06, d / 2 + 0.1), (3.4, 0.14, 0.45), "stonecap", 0.025)
    m.ramp((0, -0.02, d / 2 + 0.25 + tread * (steps + 0.2)), (0, h, d / 2 + 0.2), 3.4)
    for x in (-1.95, 1.95):
        m.beam((x, 0.1, d / 2 + 0.25 + tread * steps), (x, h + 0.02, d / 2 + 0.1), 0.45, 0.3, "stonecap", 0.05)
    # flagstones from the stairs to the door
    for i in range(8):
        m.box((0, h + 0.012, d / 2 - 0.8 - i * 0.95), (1.3 + 0.2 * (i % 2), 0.03, 0.8), "stonecap", 0.01)
    return m


def pond():
    """A koi pond with a rim of rocks."""
    m = Model("pond", seed=42)

    def edge(a, grow=0.0):
        r = 1.0 + 0.16 * math.sin(a * 2 + 0.6) + 0.09 * math.sin(a * 5)
        return (math.cos(a) * (5.6 * r + grow), -math.sin(a) * (3.3 * r + grow))

    n = 44
    for k, (y, grow, mat) in enumerate(((0.012, 0.1, "soil"), (0.16, 0.0, "water"))):
        rings = [[(edge(math.tau * j / n, grow)[0] * f, y, edge(math.tau * j / n, grow)[1] * f) for j in range(n + 1)] for f in (0.001, 0.5, 1.0)]
        m.grid(rings, mat, smooth=False)
    for j in range(n):
        x, z = edge(math.tau * j / n, 0.18)
        size = 0.55 + m.rng.random() * 0.45
        m.rock((x, 0.1, z), (size, 0.26 + m.rng.random() * 0.2, size * 0.8), "rock", 1, 0.25)
    for x, z, s in ((-6.4, 1.2, 1.5), (2.0, -3.9, 1.1), (6.0, 2.6, 0.9)):
        m.rock((x, 0.3 * s, z), (1.0 * s, 0.9 * s, 0.8 * s), "rock", 2, 0.3)
        m.solid((x, 0.4, z), (0.8 * s, 0.8, 0.7 * s))
    for i in range(14):
        a, r = i * 2.4, 0.4 + (i % 5) * 0.15
        cx, cz = -2.8 + r * math.cos(a) * 1.6, 0.6 + r * math.sin(a)
        m.lathe((cx, 0.168, cz), [(0.12 + (i % 3) * 0.04, 0.0), (0.0, 0.004)], "leaf", 9)
        if i % 4 == 0:
            m.rock((cx, 0.2, cz), (0.1, 0.07, 0.1), "cloth_white", 0, 0.3)
    return m


def channel():
    """An irrigation stream from north to south, past the water wheel."""
    m = Model("channel", seed=43)
    z0, z1 = -20.0, 85.0
    n = 70
    rows = []
    for i in range(n + 1):
        z = z0 + (z1 - z0) * i / n
        x = math.sin(z * 0.11) * 0.45
        rows.append([(x - 1.35, 0.07, z), (x, 0.07, z), (x + 1.35, 0.07, z)])
    m.grid(rows, "water", smooth=False)
    m.grid([[(a, 0.012, c) for a, _, c in ((row[0][0] - 0.1, 0, row[0][2]), (row[2][0] + 0.1, 0, row[2][2]))] for row in rows], "soil", smooth=False)
    z = z0
    while z < z1:
        for s in (-1, 1):
            x = math.sin(z * 0.11) * 0.45 + s * (1.5 + m.rng.random() * 0.15)
            if not 27.0 < z < 34.0:
                m.rock((x, 0.07, z + m.rng.random() * 0.3), (0.5 + m.rng.random() * 0.3, 0.24, 0.6), "rock", 0, 0.25)
        z += 0.62
    for z in (z0, z1):
        for i in range(5):
            m.rock((math.sin(z * 0.11) * 0.45 - 1.2 + i * 0.6, 0.15, z), (0.9, 0.5, 0.8), "rock", 1, 0.3)
    return m


def models():
    yield lanes(), False
    for name in TERRACES:
        yield terrace(name), True
    yield pond(), True
    yield channel(), True


def scene():
    s = Scene("japan", "Japanese village")
    s.add("japan/lanes")
    for model, x, z, yaw in HOUSES:
        s.add(f"japan/{model}", x, z, yaw)
    for name, (x, z, w, d, h) in TERRACES.items():
        s.add(f"japan/terrace_{name}", x, z)
    for model, name, dx, dz in ON_TERRACE:
        x, z, _, _, h = TERRACES[name]
        s.add(f"japan/{model}", x + dx, z + dz, 0, h)
    _square(s)
    _gardens(s)
    _walls(s)
    _lights(s)
    _clutter(s)
    _yards(s)
    _plants(s)
    s.save()


def _square(s):
    s.add("japan/well", -7, -4, 20)
    s.add("japan/stage", 11.5, 12.5, -138)
    s.add("japan/stall_ramen", -12.5, 6.5, 100)
    s.add("japan/stall_dango", 7.5, -10.5, -15)
    s.add("japan/signpost", -5.5, 13.5, 15)
    s.add("japan/notice_board", -9.5, -9.0, 40)
    s.add("japan/bench", -2, -11, 5)
    s.add("japan/bench", 15.5, -2, -100)


def _gardens(s):
    px, pz = POND
    s.add("japan/pond", px, pz)
    s.add("japan/bridge", px + 2.6, pz, 90, 0.0, 1.15)
    s.node("Koi", "koi", px - 0.6, pz, 0.115)
    for x, z, yaw in ((15.0, 36.6, 15), (13.5, 40.0, -5)):
        s.add("japan/stepping_stones", x, z, yaw, 0.03, near=True)
    s.add("japan/bench", 30.5, 35.5, -55)
    s.add("japan/stone_lantern", 15.0, 46.5)
    s.add("japan/stone_lantern", 29.0, 38.0, 30)
    s.add("japan/channel", CHANNEL_X, 0)
    s.add("japan/bridge", CHANNEL_X, 30, 0)
    wheel = CHANNEL_X + math.sin(52 * 0.11) * 0.45
    s.add("japan/wheel_stand", wheel, 52, 90)
    s.add("japan/water_wheel", wheel, 52, 90, 1.35, script="spin")
    for x, z, yaw in ((-68, 39.5, 0), (-37.5, 8.0, 0), (-78, 20, 10)):
        s.add("japan/stepping_stones", x, z, yaw, 0.02, near=True)
    s.add("shrine/torii_medium", -30, -104)


def _walls(s):
    stone, wood, bamboo = [], [], []
    for points in ([(-25.0, 113), (-23.5, 99)], [(-23, 83), (-20, 72)], [(-33.5, 37), (-29, 24)], [(-24.5, 9), (-27, 13.5), (-49, 16)],
                   [(6, -6.5), (8, -5.5)], [(44, -13), (40, -12)], [(58, -16), (74, -22.5)], [(84, -24.5), (112, -24.5)], [(84, -15.5), (112, -15.5)],
                   [(-34, -60), (-36, -82), (-36, -106)], [(-22, -62), (-24, -84), (-24, -106)], [(-34, 112), (-32.5, 93)]):
        stone += line(points, 2.0)
    for points in ([(13, 24), (13, 50), (33, 50), (33, 40)], [(-58, 54), (-78, 54), (-78, 38)], [(-90, 8), (-74, 8), (-74, 20)],
                   [(54, 12), (58, 38), (52, 56)]):
        bamboo += line(points, 2.0)
    for points in ([(-45, 74), (-45, 58)], [(-45, -56), (-45, -36)], [(16, -30), (40, -30)], [(72, -36), (72, -46), (88, -44)],
                   [(-10, -74), (10, -74), (12, -60)], [(-58, 57), (-90, 57), (-92, 44)], [(0, 80), (20, 78), (24, 66)]):
        wood += line(points, 2.0)
    for name, (x, z, w, d, h) in TERRACES.items():
        rim = [(x - 2.4, z + d / 2 - 0.35), (x - w / 2 + 0.35, z + d / 2 - 0.35), (x - w / 2 + 0.35, z - d / 2 + 0.35),
               (x + w / 2 - 0.35, z - d / 2 + 0.35), (x + w / 2 - 0.35, z + d / 2 - 0.35), (x + 2.4, z + d / 2 - 0.35)]
        wood += line(rim, 2.0, h)
    for model, places in (("stone_wall", stone), ("fence_wood", wood), ("fence_bamboo", bamboo)):
        s.add(f"japan/{model}", copies=places, see=220.0)


def _lights(s):
    posts = [(-33.2, 0, 104, 90, 1), (-25.4, 0, 70, -90, 1), (-16.0, 0, 53, -90, 1), (-12.5, 0, 17, 0, 1), (13.0, 0, -6, -60, 1),
             (-15.0, 0, -35, 75, 1), (24.0, 0, -5.0, 0, 1), (-31.0, 0, 21.5, 180, 1)]
    plain = [(52.0, 0, -13.0, 0, 1), (-62, 0, 21.0, 0, 1), (48, 0, 8, -90, 1), (-28, 0, -78, 90, 1), (-28, 0, -96, 90, 1), (38, 0, 52, 120, 1)]
    s.add("japan/lantern_post_lit", copies=posts, see=200.0)
    s.add("japan/lantern_post", copies=plain, see=160.0)
    lamps = [(-27.4, 0, 112, 0, 1), (-33.0, 0, 58, 0, 1), (-18.5, 0, -26, 0, 1), (-33.0, 0, -100, 0, 1), (-27.0, 0, -100, 0, 1),
             (4.0, 0, 62.0, 0, 1), (68, 0, -12.0, 0, 1), (100, 0, -23.0, 0, 1), (-100, 0, 27.0, 0, 1), (-56, 0, -30, 0, 1), (-68, 0, -30, 0, 1),
             (41, 0, -59, 0, 1), (55, 0, -59, 0, 1)]
    s.add("japan/stone_lantern", copies=lamps, see=180.0)
    s.add("japan/lantern_string", -23.0, 57, 17)
    s.add("japan/lantern_string", -29.0, 98, 1)


def _clutter(s):
    put = {
        "vending_machine": [(15.0, -9.0, -35), (-33.0, 92.5, 90)], "bicycle": [(-33.4, 80.5, 100), (24.0, -10.0, 4), (-9.6, 36.0, -88)],
        "barrels": [(-14.5, 1.0, 100), (33.5, -10.0, 0), (-9.5, 79.0, -90), (-33, 51.5, 90), (-77, 42.0, 180)],
        "cart": [(-60.0, 36.0, 25), (-40.0, 24.5, -12), (60.0, -23.0, 160)],
        "flower_pots": [(-33.8, 87.8, 90), (-31.4, 70.5, 90), (-26.0, 44.3, 90), (25.0, -10.6, 0), (33.0, 7.8, 180), (-33.5, 6.4, 0),
                        (44.0, 20.0, 90), (61.0, -24.9, 0), (-8.8, 42.5, -90), (-32.0, -44.0, 90), (6.0, -41.2, 180), (-0.5, -61.0, 0),
                        (-22.0, 86.0, -90), (-64.0, 41.3, 180)],
    }
    for model, places in put.items():
        for x, z, yaw in places:
            s.add(f"japan/{model}", x, z, yaw, near=True, see=70.0)


def _yards(s):
    for x, z, yaw in ((-46, 103, 90), (-50, 40, 10), (-45, 80, 90), (18, 84, 0), (66, 14, 100), (-74, 66, 5), (-18, -76, 80), (60, -46, 10),
                      (-30, -12, 0), (80, 4, -5), (-56, 68, 90), (8, -24, -10)):
        s.add("japan/vegetable_plot", x, z, yaw)
    for x, z, yaw in ((-10.5, 92, -90), (-42.6, 66, 90), (-73.6, 44, 90), (-82, 10, 0), (66, -34.6, 0), (-3, -70.2, 0), (39, 22.2, 180),
                      (-41.8, -51, 90)):
        s.add("japan/woodpile", x, z, yaw, near=True, see=90.0)
    for x, z, yaw in ((-44, 92, 90), (-12, 34, 0), (-76, 52, 30), (60, -38, 0), (14, 74, 0), (-44, -2, 90)):
        s.add("japan/laundry", x, z, yaw, near=True, see=90.0)


def _plants(s):
    sakura = [(-12, -9), (16, 4), (-14, 20), (3, 21), (-33, 101), (-22, 78), (-38, 55), (-22, 27), (11, 32), (8, 48), (30, 46), (13, 52),
              (32, 24), (38, -2), (52, -18), (86, -10), (100, -30), (108, -11), (-10, -28), (-28, -38), (-14, -55), (-48, -8), (-46, 34),
              (-58, 12), (-104, 22), (-104, 40), (-88, 62), (-72, -18), (-52, -18), (28, -62), (68, -62), (-55, -34), (-72, -52.5),
              (57, -66), (39, -66), (-16, 104), (5, 90), (60, 30)]
    terraced = {(-55, -34): 1.4, (-72, -52.5): 1.4, (57, -66): 1.2, (39, -66): 1.2}
    for x, z in sakura:
        s.marker("sakura", x, z, terraced.get((x, z), 0.0))
    for x, z in ((-20, -82), (-40, -92), (-80, -44), (-80, -58), (68, -76), (26, -78), (96, -52), (102, 6), (90, 22), (-100, -20),
                 (-96, -6), (40, 74), (-50, 92), (-60, 80), (6, -90), (-12, -96), (62, -92), (33, 30), (14, 24.5), (-104, 62)):
        s.marker("pine", x, z)
    for cx, cz in ((-76, -72), (-48, -76), (78, 44), (70, 62), (-92, -36), (80, -58), (-70, 88), (30, 92)):
        for i in range(6):
            a = i * 2.4
            s.marker("bamboo", cx + math.cos(a) * (1.0 + i * 0.7), cz + math.sin(a) * (1.0 + i * 0.7))
