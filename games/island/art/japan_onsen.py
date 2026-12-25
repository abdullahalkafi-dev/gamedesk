"""The hot spring: a raised deck around a rock pool, the bath house and a bamboo screen."""
import math

import japan_furniture as fur
import japan_kit as kit
from japan_houses import ceiling, door, hanging_lantern, noren, rectangle, sign_board, win
from japan_lib import Model
from japan_scene import Scene, line

DECK = 0.9
WATER = 0.68
DECK_OUT = (-13.0, -14.0, 17.0, 9.0)      # x0, z0, x1, z1
POOL = (-4.0, -10.0, 12.0, 4.0)
HOUSE = (-17.0, -3.0)                     # its front faces the deck


def pool():
    """The deck with a hole for the water, its steps and the rocks around the bath."""
    m = Model("pool", "onsen", seed=60)
    x0, z0, x1, z1 = DECK_OUT
    a0, b0, a1, b1 = POOL
    for left, top, right, bottom in ((x0, z0, a0, z1), (a1, z0, x1, z1), (a0, z0, a1, b0), (a0, b1, a1, z1)):
        n = max(1, round((bottom - top) / 0.22))
        for i in range(n):
            z = top + (bottom - top) * (i + 0.5) / n
            m.box(((left + right) / 2, DECK - 0.035, z), (right - left, 0.07, (bottom - top) / n - 0.012), "boards", 0.008, grain=0)
        m.box(((left + right) / 2, DECK - 0.14, (top + bottom) / 2), (right - left - 0.02, 0.14, bottom - top - 0.02), "timber", skip="y")
        m.solid(((left + right) / 2, DECK / 2, (top + bottom) / 2), (right - left, DECK, bottom - top))
    for a, b in (((x0, z1), (x1, z1)), ((x1, z1), (x1, z0)), ((x1, z0), (x0, z0))):
        length = math.dist(a, b)
        yaw = math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))
        with m.at(((a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2), yaw):
            m.box((0, (DECK - 0.2) / 2, -0.06), (length, DECK - 0.18, 0.06), "yakisugi", grain=1)
            for i in range(int(length / 2) + 1):
                x = -length / 2 + 0.08 + i * (length - 0.16) / int(length / 2)
                m.box((x, DECK / 2 - 0.05, 0), (0.14, DECK - 0.1, 0.1), "timber", 0.012, grain=1)
    # the floor of the bath and the water
    nx, nz = 16, 14
    m.grid([[(a0 + (a1 - a0) * i / nx, 0.04, b0 + (b1 - b0) * j / nz) for i in range(nx + 1)] for j in range(nz + 1)], "stonecap", smooth=False)
    m.grid([[(a0 + (a1 - a0) * i / nx, WATER, b0 + (b1 - b0) * j / nz) for i in range(nx + 1)] for j in range(nz + 1)], "onsen_water", smooth=False)
    # steps down into the water, from the south
    for k in range(5):
        y = DECK * (5 - k) / 6
        m.box((3.0, y / 2, b1 - 0.2 - k * 0.36), (2.6, y, 0.37), "stonecap", 0.04)
    m.ramp((3.0, 0.02, b1 - 2.1), (3.0, DECK, b1 + 0.02), 2.6)
    _rocks(m)
    _stairs_up(m, (-7.0, z1), 0)
    _stairs_up(m, (x1, 4.0), 90)
    return m


def _rocks(m):
    """A crown of boulders: low on the deck side, a tall group at the back where the spring comes out."""
    a0, b0, a1, b1 = POOL
    edges = [((a0, b1), (a1, b1)), ((a1, b1), (a1, b0)), ((a1, b0), (a0, b0)), ((a0, b0), (a0, b1))]
    for side, (a, b) in enumerate(edges):
        length = math.dist(a, b)
        t = 0.0
        while t < length:
            size = 0.7 + m.rng.random() * 0.75
            x, z = a[0] + (b[0] - a[0]) * t / length, a[1] + (b[1] - a[1]) * t / length
            t += size * 0.68
            if side == 0 and 1.0 < x < 5.0:
                continue
            x += m.rng.uniform(-0.2, 0.2)
            z += m.rng.uniform(-0.2, 0.2)
            high = 0.45 + m.rng.random() * 0.45
            m.rock((x, DECK - 0.15, z), (size, high, size * 0.85), "rock", 2, 0.24)
            m.solid((x, DECK + high / 4, z), (size * 0.7, high / 2, size * 0.6))
            m.rock((x, 0.35, z), (size * 0.9, 0.9, size * 0.8), "rock", 1, 0.2)
    for x, y, z, sx, sy, sz in ((6.0, 1.2, -10.4, 2.8, 2.4, 2.0), (8.4, 0.9, -10.0, 2.0, 1.7, 1.8), (3.9, 0.9, -10.2, 1.8, 1.6, 1.5),
                                (7.2, 2.3, -10.8, 1.6, 1.4, 1.4), (11.6, 1.0, -9.4, 1.8, 1.8, 1.8), (-3.2, 0.9, -9.2, 1.6, 1.5, 1.7)):
        m.rock((x, y, z), (sx, sy, sz), "rock", 3, 0.2)
        m.solid((x, y, z), (sx * 0.75, sy * 0.75, sz * 0.75))
    # big stones in the corners break up the outline of the bath
    for x, z, size in ((a0 + 0.3, b1 - 0.3, 2.3), (a1 - 0.3, b1 - 0.4, 2.0), (a1 - 0.2, b0 + 0.5, 2.6), (a0 + 0.4, b0 + 0.3, 2.4),
                       (a0 + 0.2, -3.0, 1.5), (a1 - 0.2, -4.5, 1.7), (-0.5, b1 - 0.1, 1.2)):
        m.rock((x, 0.85, z), (size * 1.15, 1.1 + size * 0.3, size), "rock", 3, 0.24)
        m.solid((x, 0.9, z), (size * 0.8, 1.6, size * 0.7))
    m.tube([(6.3, 2.0, -9.8), (6.4, 1.85, -9.0)], 0.1, "bamboo", 10)
    m.tube([(6.4, 1.82, -9.0), (6.42, 1.5, -8.82), (6.43, WATER, -8.75)], [0.05, 0.04, 0.06], "onsen_water", 8)


def _stairs_up(m, edge, yaw):
    with m.at((edge[0], 0, edge[1]), yaw):
        for i in range(5):
            y = DECK * (i + 1) / 6
            m.box((0, y / 2, 0.3 * (5 - i - 0.5)), (2.4, y, 0.32), "stonecap", 0.03)
        m.ramp((0, -0.02, 1.8), (0, DECK, 0.02), 2.4)


def bath_house():
    """Changing room and rest room; the floor meets the deck."""
    w, d, h = 10.0, 8.0, 2.8
    m = Model("bath_house", "onsen", seed=61)
    kit.foundation(m, w, d, DECK)
    rectangle(m, w, d, h, "mixed", front=[door(2.5), win(5.0, 1.6, 0.9, 2.1), door(7.6)], right=[win(4.0, 1.4)],
              back=[win(2.5, 1.0, 1.5, 2.2), win(7.5, 1.0, 1.5, 2.2)], left=[door(4.0)], y=DECK)
    for x, slide in ((-w / 2 + 2.5, -1.0), (-w / 2 + 7.6, 1.0)):
        m.door("slide", "shoji", (x, DECK, d / 2 + 0.13), 0, slide)
    m.door("slide", "wood", (-w / 2 - 0.13, DECK, 0.0), -90, -1.0)
    kit.irimoya_roof(m, w, d, DECK + h, 2.6, 1.5)
    noren(m, "onsen", -w / 2 + 2.5, DECK + 2.34, d / 2 + 0.3, 1.2, 0.55)
    noren(m, "onsen", -w / 2 + 7.6, DECK + 2.34, d / 2 + 0.3, 1.2, 0.55)
    sign_board(m, "onsen", 0.0, DECK + 2.45, d / 2 + 0.16, 0.5, 0.5)
    for x in (-w / 2 + 0.7, w / 2 - 0.7):
        hanging_lantern(m, x, DECK + 2.5, d / 2 + 0.6, "lantern_red", 1.1, True)
    with m.at((-w / 2, 0, 0.0), -90):
        for i in range(5):
            y = DECK * (i + 1) / 6
            m.box((0, y / 2, 0.3 * (5 - i - 0.5) + 0.06), (2.0, y, 0.32), "stonecap", 0.03)
        m.ramp((0, -0.02, 1.86), (0, DECK, 0.05), 2.0)
    with m.inside():
        kit.boards_floor(m, -w / 2 + 0.07, -d / 2 + 0.07, w / 2 - 0.07, d / 2 - 0.07, DECK + 0.002, "hinoki")
        ceiling(m, w, d, DECK + h)
        kit.wall(m, (0.0, -d / 2), (0.0, d / 2), DECK, h, "plaster", [door(5.8)])
        m.door("slide", "fusuma", (0.1, DECK, -d / 2 + 5.8), 90, 1.0)
        # changing room on the left, resting room on the right
        for x in (-3.9, -2.3):
            fur.shelf(m, (x, DECK, -d / 2 + 0.08), 0, 1.5)
        fur.shelf(m, (-0.08, DECK, -1.9), -90, 1.8)
        for x in (-3.4, -1.8):
            m.box((x, DECK + 0.38, -1.2), (1.3, 0.08, 0.45), "hinoki", 0.012, grain=0)
            for s in (-0.55, 0.55):
                m.box((x + s, DECK + 0.18, -1.2), (0.09, 0.36, 0.4), "timber", 0.008)
            m.solid((x, DECK + 0.21, -1.2), (1.3, 0.42, 0.45))
            m.box((x + 0.2, DECK + 0.47, -1.2), (0.4, 0.09, 0.3), "cloth_white", 0.035)
        fur.kimono_stand(m, (-w / 2 + 0.35, DECK, -2.3), 90, "kimono_1")
        for i in range(3):
            m.lathe((-4.4 + i * 0.42, DECK, 2.8), [(0.0, 0.0), (0.16, 0.0), (0.2, 0.2), (0.17, 0.2), (0.14, 0.03)], "hinoki", 14)
        fur.seats(m, (2.6, DECK, 0.4), "cloth_red")
        fur.folding_screen(m, (2.6, DECK, -d / 2 + 0.2))
        fur.andon(m, (w / 2 - 0.5, DECK, d / 2 - 0.6))
        fur.andon(m, (0.5, DECK, -d / 2 + 0.6), False)
    return m


def screen():
    """2 m of tall bamboo screen that keeps the bath private."""
    m = Model("screen", "onsen", seed=62)
    for x in (-0.98, 0.98):
        m.cyl((x, 0, 0), 0.06, 2.15, "timber", 8)
    for i in range(22):
        x = -0.9 + i * 0.0857
        m.tube([(x, 0.05, 0), (x, 1.98 + m.rng.random() * 0.04, 0)], 0.043, "bamboo", 6)
    for y in (0.45, 1.6):
        for z in (-0.06, 0.06):
            m.tube([(-0.98, y, z), (0.98, y, z)], 0.03, "bamboo", 6)
    m.solid((0, 1.05, 0), (2.0, 2.1, 0.16))
    return m


def bucket_stack():
    m = Model("bucket_stack", "onsen", seed=63)
    for x, y, z in ((0.0, 0.0, 0.0), (0.45, 0.0, 0.05), (0.22, 0.21, 0.02), (-0.5, 0.0, 0.2)):
        m.lathe((x, y, z), [(0.0, 0.0), (0.17, 0.0), (0.2, 0.2), (0.175, 0.2), (0.15, 0.03), (0.0, 0.03)], "hinoki", 16)
        m.lathe((x, y + 0.05, z), [(0.178, 0.0), (0.186, 0.03)], "brass", 16)
    for i in range(2):
        x = -0.3 + i * 0.75
        m.box((x, 0.13, 0.6), (0.36, 0.05, 0.26), "hinoki", 0.015)
        for s in (-0.13, 0.13):
            m.box((x + s, 0.055, 0.6), (0.05, 0.11, 0.22), "hinoki", 0.008)
    m.solid((0, 0.2, 0.1), (1.2, 0.4, 0.5))
    return m


MODELS = [pool, bath_house, screen, bucket_stack]


def scene():
    s = Scene("onsen", "Mountain hot spring", 120.0)
    s.add("onsen/pool")
    s.add("onsen/bath_house", HOUSE[0], HOUSE[1], 90)
    for x, z in ((1.0, -5.0), (8.0, -6.0), (6.0, -1.0)):
        s.node("Steam", "steam", x, z, WATER)
    places = line([(-12.8, -14.2), (17.2, -14.2), (17.2, 1.8)], 2.0, DECK) + line([(17.2, 6.2), (17.2, 9.0)], 2.0, DECK) \
        + line([(-22.0, -13.5), (-13.0, -14.2)], 2.0)
    s.add("onsen/screen", copies=places, see=150.0)
    s.add("onsen/bucket_stack", -7.5, -4.0, 70, DECK, near=True, see=60.0)
    s.add("onsen/bucket_stack", 14.0, -7.5, -40, DECK, near=True, see=60.0)
    s.add("japan/bench", -6.0, -12.0, 0, DECK, near=True, see=80.0)
    s.add("japan/bench", 14.8, -1.0, -90, DECK, near=True, see=80.0)
    s.add("japan/flower_pots", -12.0, 7.8, 0, DECK, near=True, see=60.0)
    s.add("japan/barrels", -11.8, -12.6, 30, DECK, near=True, see=60.0)
    lanterns = [(-12.3, DECK, -13.2, 0, 1), (16.2, DECK, -13.2, 0, 1), (16.2, DECK, 8.2, 0, 1), (-9.3, 0, 12.0, 0, 1),
                (-13.0, 0, 20.0, 0, 1), (-18.0, 0, 27.0, 0, 1)]
    s.add("japan/stone_lantern", copies=lanterns, see=120.0)
    s.add("japan/lantern_post_lit", copies=[(-4.5, DECK, 8.4, 180, 1), (9.0, DECK, 8.4, 180, 1)], see=120.0)
    s.add("shrine/torii_small", -15.0, 29.0, -25)
    for i in range(3):
        s.add("japan/stepping_stones", -8.0 - i * 2.4, 13.0 + i * 5.0, -28, 0.02, near=True, see=60.0)
    for x, z in ((-22, 9), (-4, 16), (12, 15), (22, -4), (-24, -13), (22, 12)):
        s.marker("sakura", x, z)
    for x, z in ((-27, -2), (25, -16), (4, -22), (-14, -21), (16, -21), (-26, 16), (26, 6)):
        s.marker("pine", x, z)
    for cx, cz in ((2, -18), (-19, -18), (22, -10), (20, 20)):
        for i in range(6):
            s.marker("bamboo", cx + math.cos(i * 2.4) * (0.8 + i * 0.5), cz + math.sin(i * 2.4) * (0.8 + i * 0.5))
    s.save()
