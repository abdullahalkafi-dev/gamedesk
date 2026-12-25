"""The five-storey pagoda: stairs inside lead to a balcony under the top roof."""
import math

import japan_kit as kit
from japan_lib import Model
from japan_scene import Scene
from japan_shrine import railing

PLINTH = 0.6
STOREY = 3.6
HALVES = (4.4, 4.2, 4.0, 3.8, 3.6)     # half widths of the five storeys
STAIR_W = 1.45
STAIR_HALF = 2.2                      # half the length of a flight
TURNS = (0, 90, 180, 270)


def floor_y(i):
    return PLINTH + i * STOREY


def pagoda():
    m = Model("pagoda", "pagoda", seed=50)
    _plinth(m)
    for i, half in enumerate(HALVES):
        _storey(m, i, half)
        if i < 4:
            _skirt_roof(m, floor_y(i + 1) - 0.06, half)
    _balcony(m, floor_y(4), HALVES[4])
    _crown(m, floor_y(5), HALVES[4])
    return m


def _plinth(m):
    half = HALVES[0] + 1.3
    for i in range(3):
        grow = 0.5 * (2 - i)
        y = PLINTH * (i + 1) / 3
        m.box((0, y - 0.1, 0), ((half + grow) * 2, 0.2, (half + grow) * 2), "stonecap", 0.04, skip="y")
    m.solid((0, PLINTH / 2, 0), (half * 2, PLINTH, half * 2))
    for turn in TURNS:
        with m.at((0, 0, 0), turn):
            m.ramp((0, -0.02, half + 1.4), (0, PLINTH, half), half * 2)


def _storey(m, i, half):
    y = floor_y(i)
    w = half * 2
    height = STOREY - 0.16
    for turn in TURNS:
        openings = [(1.25, 1.0, 1.0, 2.3, "open"), (w - 1.25, 1.0, 1.0, 2.3, "open")]
        if i == 0 and turn == 0:
            openings.append((half, kit.DOOR_W, 0.0, kit.DOOR_H, "door"))
        elif i == 4 and turn != 0:
            openings.append((half, 1.5, 0.0, 2.4, "open"))
        with m.at((0, 0, 0), turn):
            kit.wall(m, (-half, half), (half, half), y, height, "plaster", openings, frame="vermilion", post=0.2)
            for centre in (-half + 1.25, half - 1.25):
                for k in range(1, 6):
                    m.box((centre - 0.5 + k / 6, y + 1.65, half), (0.035, 1.3, 0.05), "cloth_green", skip="yY")
            # brackets that carry the eaves
            for k in range(5):
                x = -half + 0.25 + k * (w - 0.5) / 4
                for step in range(3):
                    m.box((x, y + STOREY - 0.62 + step * 0.17, half + 0.1 + step * 0.17), (0.16, 0.15, 0.34 + step * 0.3), "vermilion", 0.015)
    if i == 0:
        m.door("slide", "wood", (0, y, half + 0.14), 0, 1.0)
    _floor(m, i, half)
    if i < 4:
        with m.at((0, 0, 0), TURNS[i % 4]):
            _stairs(m, y, half)
    # the great centre post
    m.cyl((0, y, 0), 0.28, STOREY, "timber", 14, solid=True)
    m.lamp((-1.2, y + 2.6, 1.2), 1.7, 8.0)


def _floor(m, i, half):
    """Boards with a hole above the flight that arrives here, and a rail round that hole."""
    y = floor_y(i)
    inner = half - 0.07
    if i == 0:
        kit.boards_floor(m, -inner, -inner, inner, inner, y + 0.004)
        return
    edge = inner - STAIR_W
    with m.at((0, 0, 0), TURNS[(i - 1) % 4]):
        for x0, z0, x1, z1 in ((-inner, -inner, edge, inner), (edge, -inner, inner, -STAIR_HALF), (edge, STAIR_HALF, inner, inner)):
            m.box(((x0 + x1) / 2, y - 0.07, (z0 + z1) / 2), (x1 - x0, 0.15, z1 - z0), "boards", grain=2)
            m.solid(((x0 + x1) / 2, y - 0.075, (z0 + z1) / 2), (x1 - x0, 0.15, z1 - z0))
        _rail(m, (edge, -STAIR_HALF + 0.5), (edge, STAIR_HALF + 0.05), y)
        _rail(m, (edge, STAIR_HALF + 0.05), (inner - 0.1, STAIR_HALF + 0.05), y)


def _rail(m, a, b, y):
    length = math.dist(a, b)
    n = max(1, round(length / 0.9))
    for i in range(n + 1):
        x, z = a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n
        m.box((x, y + 0.5, z), (0.08, 1.0, 0.08), "timber", 0.01, grain=1)
    for h in (0.55, 0.98):
        m.beam((a[0], y + h, a[1]), (b[0], y + h, b[1]), 0.07, 0.07, "timber", 0.01)
    yaw = math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))
    m.solid(((a[0] + b[0]) / 2, y + 0.55, (a[1] + b[1]) / 2), (length, 1.1, 0.08), yaw)


def _stairs(m, y, half):
    """Up along the east wall, from +z to -z."""
    x = half - 0.07 - STAIR_W / 2
    steps = 17
    run = 2 * STAIR_HALF / steps
    for k in range(steps):
        top = y + STOREY * (k + 1) / steps
        z = STAIR_HALF - run * (k + 0.5)
        m.box((x, top - 0.03, z), (STAIR_W - 0.06, 0.06, run + 0.06), "boards", 0.012, grain=0)
    for side in (-1, 1):
        m.beam((x + side * (STAIR_W / 2 - 0.04), y - 0.05, STAIR_HALF + 0.05),
               (x + side * (STAIR_W / 2 - 0.04), y + STOREY - 0.13, -STAIR_HALF), 0.07, 0.3, "timber", 0.01)
    m.ramp((x, y, STAIR_HALF + 0.12), (x, y + STOREY, -STAIR_HALF + 0.12), STAIR_W - 0.06)
    inside = x - STAIR_W / 2 + 0.04
    m.beam((inside, y + 0.95, STAIR_HALF), (inside, y + STOREY + 0.95, -STAIR_HALF), 0.06, 0.07, "timber", 0.01)
    for k in range(6):
        t = k / 5
        z = STAIR_HALF - 2 * STAIR_HALF * t
        m.box((inside, y + STOREY * t + 0.48, z), (0.06, 0.95, 0.06), "timber", 0.008, grain=1)


def _skirt_roof(m, top, half):
    """The four-sided eaves between two storeys, with wind bells at the corners."""
    over = 1.85
    s = kit.Slope(half + over, half + 0.1, over - 0.1, 0.82, 0.34, 0.28)
    for turn in TURNS:
        with m.at((0, 0, 0), turn):
            with m.at((0, top, half + 0.1)):
                kit.tiles(m, s)
                kit.under(m, s)
                kit.hip_line(m, s, 1, 0.12)
                m.tube([(-half - 0.1, 0.07, 0.02), (half + 0.1, 0.07, 0.02)], 0.09, "kawara", 8)
                x, y, z = s.point(s.eave_half, s.run)
                m.lathe((x - 0.05, y - 0.42, z - 0.05), [(0.09, 0.0), (0.075, 0.13), (0.03, 0.19), (0.0, 0.2)], "brass", 10)
                m.tube([(x - 0.05, y - 0.24, z - 0.05), (x - 0.05, y - 0.05, z - 0.05)], 0.007, "iron", 4)


def _balcony(m, y, half):
    out = half + 1.3
    for turn in TURNS:
        with m.at((0, 0, 0), turn):
            m.box((-0.65, y - 0.07, half + 0.65), (2 * half, 0.14, 1.3), "boards", 0.01, grain=2)
            m.box((half + 0.65, y - 0.07, half + 0.65), (1.3, 0.138, 1.3), "boards", 0.01, grain=2)
            m.solid((0.0, y - 0.075, half + 0.65), (2 * out, 0.15, 1.3))
            m.box((0, y - 0.2, out - 0.08), (2 * out, 0.14, 0.12), "vermilion", 0.015)
            railing(m, (-out + 0.07, out - 0.07), (out - 0.07, out - 0.07), y, 1.05)


def _crown(m, y, half):
    """The pyramid roof and the bronze spire with its nine rings."""
    top = y + 2.25
    s = kit.Slope(half + 2.1, 0.0, half + 2.1, 2.45, 0.42, 0.34)
    for turn in TURNS:
        with m.at((0, top, 0), turn):
            kit.tiles(m, s)
            kit.under(m, s)
            kit.hip_line(m, s, 1, 0.13)
    m.box((0, y + 0.02, 0), (2 * half, 0.06, 2 * half), "boards", skip="Y", grain=0)
    m.box((0, top + 0.12, 0), (0.9, 0.34, 0.9), "iron", 0.05)
    m.lathe((0, top + 0.28, 0), [(0.46, 0.0), (0.4, 0.2), (0.2, 0.3), (0.34, 0.44), (0.1, 0.52)], "brass", 16)
    m.tube([(0, top + 0.6, 0), (0, top + 5.2, 0)], [0.09, 0.05], "iron", 10)
    for k in range(9):
        h = top + 1.15 + k * 0.33
        r = 0.42 - k * 0.022
        m.tube([(r * math.cos(a), h, r * math.sin(a)) for a in (math.tau * i / 18 for i in range(19))], 0.05, "brass", 6, False)
        for turn in TURNS:
            a = math.radians(turn)
            m.tube([(0, h, 0), (r * math.cos(a), h, r * math.sin(a))], 0.018, "brass", 4, False)
    for turn in TURNS:
        with m.at((0, top + 4.3, 0), turn):
            m.prism([(0.06, 0.0), (0.45, 0.12), (0.3, 0.35), (0.42, 0.55), (0.06, 0.72)], -0.015, 0.015, "brass")
    m.lathe((0, top + 5.05, 0), [(0.04, 0.0), (0.17, 0.12), (0.11, 0.24), (0.05, 0.3), (0.12, 0.42), (0.0, 0.58)], "gold", 16)


MODELS = [pagoda]


def scene():
    s = Scene("pagoda", "Pagoda lookout", 140.0)
    s.add("pagoda/pagoda")
    lanterns = [(x, 0, z, 0, 1) for x in (-3.2, 3.2) for z in (9.5, 14.5)]
    s.add("japan/stone_lantern", copies=lanterns, see=150.0)
    for i in range(3):
        s.add("japan/stepping_stones", 0.2, 10.0 + i * 4.6, 0, 0.02, near=True, see=60.0)
    s.add("japan/bench", -9.5, 6.0, 50, near=True, see=90.0)
    s.add("shrine/torii_small", 0, 19.5)
    for x, z in ((-12, 8), (12, 10), (-15, -6), (14, -8), (-8, 17), (9, 18), (0, -16)):
        s.marker("sakura", x, z)
    for x, z in ((-19, 6), (19, 2), (-13, -15), (12, -17), (18, -14), (-18, 14)):
        s.marker("pine", x, z)
    s.save()
