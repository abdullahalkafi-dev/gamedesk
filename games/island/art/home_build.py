"""Builds the models of the shared house: the house, its garden and the jetty.

blender -b --factory-startup -P games/island/art/home_build.py
"""
import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

import japan_furniture as fur
import japan_kit as kit
from home_parts import Building, DOOR, east, gap, ground_height, kantha, north, path, pot, shika, south, tin_slope, west, win
from home_plan import *
from japan_houses import hanging_lantern, noren, rectangle
from japan_lib import Model

GROUND_H = UPPER - FLOOR


def slab(m, x0, x1, z0, z1, y, top="boards"):
    """A floor between the storeys: boards above and below, solid to stand on."""
    cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
    m.box((cx, y - 0.02, cz), (w, 0.04, d), top, skip="y", grain=0)
    m.box((cx, y - 0.17, cz), (w, 0.04, d), "boards", skip="Y", grain=0)
    m.solid((cx, y - 0.1, cz), (w, 0.2, d))


def radio(m, pos):
    with m.at(pos):
        m.box((0, 0.13, 0), (0.48, 0.26, 0.2), "boards", 0.025, grain=0)
        m.box((-0.11, 0.13, 0.101), (0.2, 0.18, 0.006), "cloth_white", 0.002)
        for i in range(6):
            m.box((-0.11, 0.06 + i * 0.028, 0.106), (0.2, 0.008, 0.004), "lacquer")
        m.box((0.09, 0.18, 0.102), (0.18, 0.075, 0.004), "brass")
        for x in (0.04, 0.15):
            m.tube([(x, 0.07, 0.1), (x, 0.07, 0.125)], 0.026, "brass", 10)
        m.tube([(0.18, 0.26, -0.05), (0.34, 0.62, -0.05)], 0.004, "iron", 5)


def lamp_stand(m, pos):
    """The wooden foot and cap of a switchable paper lamp; the glowing shade is made in the game."""
    x, y, z = pos
    m.cyl((x, y - 0.22, z), 0.15, 0.04, "lacquer", 10)
    m.cyl((x, y + 0.17, z), 0.14, 0.025, "lacquer", 10)
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        m.beam((x + 0.125 * math.cos(a), y - 0.2, z + 0.125 * math.sin(a)), (x + 0.125 * math.cos(a), y + 0.18, z + 0.125 * math.sin(a)), 0.016, 0.016, "lacquer")


def side_table(m, pos):
    x, y, z = pos
    m.box((x, y - 0.245, z), (0.45, 0.05, 0.45), "timber", 0.012)
    for dx in (-0.17, 0.17):
        for dz in (-0.17, 0.17):
            m.box((x + dx, (y - 0.27 + FLOOR if y < UPPER else y - 0.27 + UPPER) / 2, z + dz),
                  (0.045, y - 0.27 - (FLOOR if y < UPPER else UPPER), 0.045), "timber", 0.006)


def shell(m):
    """Foundations, walls, doors, roofs and verandas."""
    with m.at(((X0 + X1) / 2, 0, (Z0 + Z1) / 2)):
        kit.foundation(m, X1 - X0, Z1 - Z0, FLOOR)
    with m.at(((WING_X + X0) / 2, 0, (WING_Z0 + Z1) / 2)):
        kit.foundation(m, X0 - WING_X - 0.14, Z1 - WING_Z0, FLOOR)
    south(m, X0, X1, Z1, FLOOR, GROUND_H, "mixed", [(-2.6, *DOOR), gap(0.9, 2.6, 2.3), win(5.5, 1.8, 0.6)])
    north(m, X0, X1, Z0, FLOOR, GROUND_H, "mixed", [win(5.5, 1.2, 2.25, 2.85)])
    east(m, Z0, Z1, X1, FLOOR, GROUND_H, "mixed", [])
    west(m, Z0, Z1, X0, FLOOR, GROUND_H, "plaster", [gap(-0.2, 1.7, 2.25)])
    m.door("slide", "shoji", (-2.6, FLOOR, Z1 + 0.13), 0, -1.0)
    # upper storey
    south(m, X0, X1, Z1, UPPER, UPPER_WALL, "plaster", [win(x, 1.7, 0.75, 1.9) for x in (-3.0, 0.0, 3.0, 5.9)])
    north(m, X0, X1, Z0, UPPER, UPPER_WALL, "plaster", [win(x, 1.2, 1.0, 1.9) for x in (-1.4, 2.4, 6.3)])
    east(m, Z0, Z1, X1, UPPER, UPPER_WALL, "plaster", [win(-4.0, 1.1), win(-0.6, 1.8, 0.7, 1.95)])
    west(m, Z0, Z1, X0, UPPER, UPPER_WALL, "plaster", [win(-5.2, 0.8, 1.2, 2.0), win(0.9, 1.4, 0.9, 1.95)])
    for z in (Z0 - 0.02, Z1 + 0.02):
        m.box(((X0 + X1) / 2, UPPER - 0.09, z), (X1 - X0 + 0.2, 0.24, 0.12), "timber", 0.015)
    for x in (X0 - 0.02, X1 + 0.02):
        m.box((x, UPPER - 0.09, (Z0 + Z1) / 2), (0.12, 0.24, Z1 - Z0 + 0.2), "timber", 0.015)
    kit.irimoya_roof(m, X1 - X0, Z1 - Z0, UPPER + UPPER_WALL, 2.3, 1.05, 0.45, ((X0 + X1) / 2, 0, (Z0 + Z1) / 2))
    wing(m)
    verandas(m)


def wing(m):
    """The kitchen wing: painted walls under a red tin roof, as in a Bangladeshi village."""
    h = 2.7
    mid, half = (WING_Z0 + Z1) / 2, (Z1 - WING_Z0) / 2
    south(m, WING_X, X0, Z1, FLOOR, h, "plaster", [(-7.0, *DOOR)])
    north(m, WING_X, X0, WING_Z0, FLOOR, h, "plaster", [win(-5.6, 1.0)])
    west(m, WING_Z0, Z1, WING_X, FLOOR, h, "plaster", [win(-3.0, 1.0), win(-0.2, 1.2)])
    m.door("swing", "wood", (-7.0, FLOOR, Z1 + 0.04), 0, -1.0)
    for x, z, sx, sz in ((-8.55, Z1 + 0.06, 1.9, 0.025), (-5.45, Z1 + 0.06, 1.9, 0.025), (WING_X - 0.06, mid, 0.025, Z1 - WING_Z0)):
        m.box((x, FLOOR + 0.45, z), (sx, 0.9, sz), "paint_blue")
        m.box((x, FLOOR + 0.93, z), (sx + 0.02, 0.07, sz + 0.02), "kantha_red")
    for x, z in ((-5.6, WING_Z0 - 0.09), (WING_X - 0.09, -3.0), (WING_X - 0.09, -0.2)):
        yaw = 180 if z < WING_Z0 else -90
        for side in (-1, 1):
            with m.at((x, FLOOR + 0.9, z), yaw):
                m.box((side * 0.82, 0.58, 0.02), (0.46, 1.14, 0.04), "paint_green", 0.006)
                for k in range(5):
                    m.box((side * 0.82, 0.2 + k * 0.2, 0.046), (0.38, 0.03, 0.012), "kantha_green")
    ridge = FLOOR + h + 1.05
    for side in (-1, 1):
        tin_slope(m, WING_X - 0.45, X0 - 0.02, (ridge, mid), (FLOOR + h - 0.22, mid + side * (half + 0.55)))
    m.tube([(WING_X - 0.47, ridge + 0.03, mid), (X0, ridge + 0.03, mid)], 0.07, "tin_rust", 10)
    # gable end, and the carved wooden fringe along the eaves
    tri = [(WING_X, FLOOR + h, mid - half), (WING_X, FLOOR + h, mid + half), (WING_X, ridge - 0.08, mid)]
    m.face(tri, "tin_rust")
    m.face([(WING_X + 0.02, y, z) for _, y, z in tri[::-1]], "boards")
    for k in range(34):
        x = WING_X - 0.4 + k * 0.15
        for side in (-1, 1):
            z = mid + side * (half + 0.55)
            m.prism([(x - 0.06, FLOOR + h - 0.24), (x - 0.06, FLOOR + h - 0.33), (x, FLOOR + h - 0.4), (x + 0.06, FLOOR + h - 0.33), (x + 0.06, FLOOR + h - 0.24)], z - 0.012, z + 0.012, "paint_blue")


def verandas(m):
    kit.engawa(m, WING_X, Z1 + 0.06, X1, FRONT, FLOOR, "Z")
    kit.engawa(m, X1 + 0.06, Z0, EAST, FRONT, FLOOR, "X")
    top = FLOOR + 2.45
    tin_slope(m, WING_X - 0.3, X1 + 0.2, (FLOOR + 3.0, Z1 + 0.06), (top - 0.02, FRONT + 0.25))
    for i in range(10):
        x = WING_X + 0.08 + (X1 - WING_X - 0.16) * i / 9
        m.box((x, (FLOOR + top) / 2, FRONT - 0.1), (0.11, top - FLOOR, 0.11), "timber", 0.012, solid=True, grain=1)
        m.beam((x, FLOOR + 2.92, Z1 + 0.05), (x, top - 0.08, FRONT), 0.07, 0.11)
    m.box(((WING_X + X1) / 2, top - 0.08, FRONT - 0.1), (X1 - WING_X, 0.14, 0.11), "timber", 0.012)
    kit.pent_roof(m, FRONT - Z0 + 0.3, FLOOR + 2.95, EAST - X1 + 0.25, (X1 + 0.06, 0, (Z0 + FRONT) / 2), 90, 0.55)
    for i in range(6):
        z = Z0 + 0.1 + (FRONT - Z0 - 0.2) * i / 5
        m.box((EAST - 0.12, FLOOR + 1.12, z), (0.11, 2.24, 0.11), "timber", 0.012, solid=True, grain=1)
    m.box((EAST - 0.12, FLOOR + 2.2, (Z0 + FRONT) / 2), (0.11, 0.13, FRONT - Z0), "timber", 0.012)
    # a low rail on the river side, open towards the jetty path
    for z0, z1 in ((Z0, 4.6 - 3.2),):
        m.box((EAST - 0.12, FLOOR + 0.55, (z0 + z1) / 2), (0.09, 0.08, z1 - z0), "timber", 0.012)
        m.solid((EAST - 0.12, FLOOR + 0.3, (z0 + z1) / 2), (0.1, 0.6, z1 - z0))
        for k in range(int((z1 - z0) / 0.25)):
            m.box((EAST - 0.12, FLOOR + 0.28, z0 + 0.12 + k * 0.25), (0.035, 0.5, 0.035), "timber", skip="yY")
    noren(m, "noren_tea", -2.6, FLOOR + 2.34, Z1 + 0.27, 1.5, 0.55)
    for x in (-8.5, -4.6, -0.8, 4.0):
        hanging_lantern(m, x, FLOOR + 2.32, FRONT - 0.3, "lantern_red" if x in (-4.6, 4.0) else "lantern_white", 0.8, x in (-8.5, -0.8))
    hanging_lantern(m, EAST - 0.35, FLOOR + 2.15, -1.2, "lantern_white", 0.8, True)
    # sitting out: a bench bed with a quilt, cushions, pots of flowers
    m.box((4.6, FLOOR + 0.4, 2.75), (1.9, 0.09, 0.85), "boards", 0.012, grain=0, solid=True)
    for x in (3.75, 5.45):
        for z in (2.42, 3.08):
            m.box((x, FLOOR + 0.18, z), (0.08, 0.36, 0.08), "timber", 0.008)
    kantha(m, (4.6, FLOOR + 0.445, 2.75), (1.8, 0.8), "kantha_red")
    m.box((3.95, FLOOR + 0.55, 2.75), (0.3, 0.16, 0.55), "kantha_green", 0.07)
    fur.low_table(m, (8.65, FLOOR, -2.2), 90)
    fur.cushion(m, (8.65, FLOOR, -3.15), 6, "cloth_red")
    fur.cushion(m, (8.65, FLOOR, -1.25), -9, "cloth_red")
    for i, (x, z) in enumerate(((-9.1, 4.2), (-8.7, 4.3), (7.1, 4.25), (-5.9, 2.35), (1.9, 2.35))):
        m.lathe((x, FLOOR, z), [(0.0, 0.0), (0.11, 0.0), (0.16, 0.22), (0.18, 0.24), (0.15, 0.25)], "brick", 12)
        for k in range(7):
            a = k * 0.9 + i
            m.rock((x + 0.09 * math.cos(a), FLOOR + 0.3 + 0.03 * (k % 3), z + 0.09 * math.sin(a)), (0.13, 0.11, 0.13), "flower" if k % 3 == 0 else "leaf", 0, 0.3)


def living(m):
    """The open living room with its low tables, and the stair up to the bedrooms."""
    kit.boards_floor(m, X0 + 0.07, Z0 + 0.07, RELICS_AT - 0.07, Z1 - 0.07, FLOOR + 0.002)
    kit.tatami(m, -4.3, -3.6, 0.4, 1.2, FLOOR)
    for x, mat in ((-2.9, "cloth_indigo"), (-0.9, "cloth_red")):
        fur.seats(m, (x, FLOOR + 0.022, -1.2), mat)
    m.box((2.0, FLOOR + 0.008, -1.3), (1.9, 0.012, 3.2), "mat", 0.004, skip="y")
    for z in (-2.85, 0.25):
        m.box((2.0, FLOOR + 0.016, z), (1.9, 0.004, 0.12), "kantha_red", skip="y")
    kantha(m, (2.0, FLOOR + 0.014, -1.3), (1.2, 2.0), "kantha_green")
    for x, z, mat, yaw in ((1.4, -2.3, "kantha_red", 15), (2.7, -0.5, "kantha_yellow", -20), (1.5, -0.2, "kantha_green", 40)):
        fur.cushion(m, (x, FLOOR + 0.02, z), yaw, mat)
    fur.tansu(m, (RADIO[0], FLOOR, Z0 + 0.08))
    radio(m, (RADIO[0] + 0.02, FLOOR + 1.02, RADIO[2] - 0.02))
    fur.folding_screen(m, (-4.05, FLOOR, -2.3), 90)
    fur.scroll(m, (X0 + 0.08, FLOOR, 1.35), 90, "scroll_b")
    fur.framed_art(m, "screen_1", (RELICS_AT - 0.09, FLOOR + 1.6, 0.9), 0.01, 0.01)
    with m.at((RELICS_AT - 0.085, FLOOR + 1.65, 0.6), -90):
        m.box((0, 0, -0.01), (1.62, 0.86, 0.03), "timber", 0.008)
        fur.framed_art(m, "screen_1", (0, 0, 0.012), 1.5, 0.74)
    side_table(m, LAMPS[0][:3])
    lamp_stand(m, LAMPS[0][:3])
    fur.shelf(m, (RELICS_AT - 0.09, FLOOR, -3.3), -90, 1.2)
    stair(m)
    ceiling(m)


def stair(m):
    """A stepped chest of drawers carries the stair, as in old Japanese houses."""
    steps, width = 16, STAIR_Z1 - STAIR_Z0
    zc = (STAIR_Z0 + STAIR_Z1) / 2
    run, rise = (STAIR_FOOT - STAIR_HEAD) / steps, (UPPER - FLOOR) / steps
    for i in range(steps):
        x, y = STAIR_FOOT - run * (i + 0.5), FLOOR + rise * (i + 1)
        m.box((x, y - 0.03, zc), (run + 0.04, 0.055, width), "hinoki", 0.008, grain=2)
        if i < 11:
            m.box((x, (FLOOR + y - 0.06) / 2, zc - 0.05), (run - 0.006, y - 0.06 - FLOOR, width - 0.14), "timber", 0.008)
            front = STAIR_Z1 - 0.11
            for k in range(int((y - FLOOR - 0.06) / 0.3)):
                m.box((x, FLOOR + 0.17 + k * 0.3, front), (run - 0.05, 0.25, 0.012), "boards", 0.004)
                m.tube([(x - 0.04, FLOOR + 0.17 + k * 0.3, front + 0.02), (x + 0.04, FLOOR + 0.17 + k * 0.3, front + 0.02)], 0.009, "iron", 5)
    m.ramp((STAIR_FOOT, FLOOR, zc), (STAIR_HEAD, UPPER, zc), width)
    m.solid((-1.9, FLOOR + 0.75, STAIR_Z1 - 0.1), (2.4, 1.5, 0.08))
    m.beam((STAIR_FOOT, FLOOR + 0.95, STAIR_Z1 - 0.03), (STAIR_HEAD, UPPER + 0.95, STAIR_Z1 - 0.03), 0.06, 0.06, "lacquer")
    for i in (0, 4, 8, 12):
        x, y = STAIR_FOOT - run * (i + 0.5), FLOOR + rise * (i + 1)
        m.box((x, y + 0.46, STAIR_Z1 - 0.03), (0.04, 0.92, 0.04), "timber", 0.006)


def ceiling(m):
    for x in (-3.0, -1.5, 0.0, 1.5, 3.0, 4.5, 6.0):
        z0 = STAIR_Z1 if STAIR_HEAD < x < OPEN_END else Z0 + 0.07
        m.box((x, UPPER - 0.26, (z0 + Z1) / 2), (0.13, 0.16, Z1 - z0 - 0.07), "timber", 0.012)
    for x, z in ((-2.2, -1.2), (2.0, -1.2), (5.4, -1.6)):
        m.tube([(x, UPPER - 0.2, z), (x, UPPER - 0.55, z)], 0.008, "iron", 5)
        m.lathe((x, UPPER - 0.86, z), [(0.1, 0.0), (0.22, 0.09), (0.23, 0.2), (0.12, 0.31)], "lantern_white", 14)
        m.lamp((x, UPPER - 0.95, z), 1.1, 6.5)


def relics(m):
    """The room of finds: shelves on two walls and three plinths."""
    kit.boards_floor(m, RELICS_AT + 0.07, Z0 + 0.07, X1 - 0.07, Z1 - 0.07, FLOOR + 0.002, "hinoki")
    west(m, Z0, Z1, RELICS_AT, FLOOR, GROUND_H - 0.2, "earth", [gap(-0.9, 1.4, 2.25)])
    for level in (0.45, 1.0, 1.55):
        y = FLOOR + level - 0.022
        m.box((5.1, y, -5.68), (2.95, 0.044, 0.46), "hinoki", 0.008, grain=0, solid=True)
        m.box((7.2, y, -2.37), (0.46, 0.044, 6.5), "hinoki", 0.008, grain=2, solid=True)
    for i in range(5):
        m.box((3.66 + 0.72 * i, FLOOR + 0.8, -5.88), (0.035, 1.6, 0.05), "timber", 0.006)
    for i in range(10):
        m.box((7.42, FLOOR + 0.8, -5.61 + 0.72 * i), (0.05, 1.6, 0.035), "timber", 0.006)
    for x, y, z, _ in shelves()[36:]:
        m.box((x, (y + FLOOR) / 2 - 0.02, z), (0.5, y - FLOOR - 0.04, 0.5), "timber", 0.014, solid=True)
        m.box((x, y - 0.022, z), (0.62, 0.044, 0.62), "lacquer", 0.012)
        m.box((x, y + 0.002, z), (0.46, 0.004, 0.46), "cloth_red", skip="y")
    for x, y, z, yaw in shelves()[:36]:
        with m.at((x, y, z), yaw):
            m.box((0, -0.022, 0.235), (0.16, 0.045, 0.006), "brass")
    for z in (-4.0, -0.4):
        m.lamp((5.6, FLOOR + 2.4, z), 0.9, 4.5)
    fur.andon(m, (4.0, FLOOR, 1.5))


def kitchen(m):
    """A clay stove, hanging pots, water jars and a mat to eat on."""
    kit.boards_floor(m, WING_X + 0.07, WING_Z0 + 0.07, X0 - 0.07, Z1 - 0.07, FLOOR + 0.002)
    fur.kitchen(m, (-7.6, FLOOR, WING_Z0 + 0.08))
    fur.shelf(m, (WING_X + 0.09, FLOOR, -1.7), 90, 1.6)
    for x, z, s in ((-9.0, -4.4, 1.2), (-8.55, -4.55, 1.0), (-5.0, -4.5, 1.35)):
        pot(m, (x, FLOOR, z), s, "brass" if s < 1.3 else "earth")
    for i, z in enumerate((-4.0, -3.4)):
        shika(m, (-9.05, FLOOR + 1.55 - i * 0.3, z), FLOOR + 2.7)
    m.box((-7.0, FLOOR + 0.008, -1.0), (2.2, 0.012, 1.8), "mat", 0.004, skip="y")
    for z in (-1.86, -0.14):
        m.box((-7.0, FLOOR + 0.016, z), (2.2, 0.004, 0.08), "kantha_red", skip="y")
    for x, z in ((-7.6, -1.45), (-6.4, -1.45), (-7.6, -0.55), (-6.4, -0.55)):
        m.lathe((x, FLOOR + 0.015, z), [(0.0, 0.0), (0.15, 0.0), (0.17, 0.025), (0.14, 0.012), (0.0, 0.01)], "brass", 16)
        pot(m, (x + 0.24, FLOOR + 0.015, z), 0.28)
    m.lathe((-7.0, FLOOR + 0.015, -1.0), [(0.0, 0.0), (0.12, 0.0), (0.19, 0.11), (0.17, 0.11), (0.0, 0.08)], "ceramic", 14)
    for x, z in ((-8.3, -0.9), (-5.7, -1.1)):
        m.box((x, FLOOR + 0.11, z), (0.38, 0.05, 0.28), "timber", 0.012)
        for dx in (-0.14, 0.14):
            m.box((x + dx, FLOOR + 0.045, z), (0.05, 0.09, 0.26), "timber", 0.008)
    for x, z, s in ((-5.0, -3.3, 1.0), (-5.05, -2.75, 0.85)):
        m.lathe((x, FLOOR, z), [(0.0, 0.0), (0.18 * s, 0.01), (0.23 * s, 0.16 * s), (0.2 * s, 0.38 * s), (0.08 * s, 0.48 * s), (0.11 * s, 0.56 * s), (0.0, 0.54 * s)], "rope", 10)
        m.cyl((x, FLOOR + 0.465 * s, z), 0.09 * s, 0.03, "kantha_red", 10)
    side_table(m, LAMPS[1][:3])
    lamp_stand(m, LAMPS[1][:3])
    for x in (-8.8, -7.0, -5.2):
        m.box((x, FLOOR + 2.7, -1.5), (0.12, 0.14, 7.0), "timber", 0.012)
    m.lamp((-7.2, FLOOR + 2.3, -2.4), 1.0, 5.5)


def upstairs(m):
    """Two bedrooms with four beds each, the corridor and the wardrobe."""
    slab(m, X0, STAIR_HEAD, Z0, Z1, UPPER)
    slab(m, STAIR_HEAD, OPEN_END, STAIR_Z1, Z1, UPPER)
    slab(m, OPEN_END, X1, Z0, Z1, UPPER)
    for (x0, z0), (x1, z1) in (((STAIR_HEAD, STAIR_Z1), (OPEN_END, STAIR_Z1)), ((OPEN_END, Z0 + 0.1), (OPEN_END, STAIR_Z1))):
        m.beam((x0, UPPER + 0.98, z0), (x1, UPPER + 0.98, z1), 0.07, 0.07, "lacquer")
        m.solid(((x0 + x1) / 2, UPPER + 0.5, (z0 + z1) / 2), (abs(x1 - x0) + 0.08, 1.0, abs(z1 - z0) + 0.08))
        n = round(math.dist((x0, z0), (x1, z1)) / 0.16)
        for k in range(n + 1):
            t = k / n
            m.box((x0 + (x1 - x0) * t, UPPER + 0.48, z0 + (z1 - z0) * t), (0.03, 0.96, 0.03), "timber", skip="yY")
    h = UPPER_WALL - 0.04
    south(m, X0, X1, CORRIDOR, UPPER, h, "plaster", [(-1.5, *DOOR), (4.4, *DOOR)])
    east(m, CORRIDOR, Z1, ROOMS_AT, UPPER, h, "earth", [])
    m.door("slide", "fusuma", (-1.5, UPPER, CORRIDOR + 0.11), 0, 1.0)
    m.door("slide", "fusuma", (4.4, UPPER, CORRIDOR + 0.11), 0, -1.0)
    kit.tatami(m, X0 + 0.07, CORRIDOR + 0.07, ROOMS_AT - 0.07, Z1 - 0.07, UPPER)
    kit.tatami(m, ROOMS_AT + 0.07, CORRIDOR + 0.07, X1 - 0.07, Z1 - 0.07, UPPER)
    quilts = ("cloth_red", "cloth_indigo", "kantha_green", "kantha_yellow", "cloth_indigo", "kantha_red", "cloth_green", "cloth_red")
    for (x, z), mat in zip(BEDS, quilts):
        fur.futon(m, (x, UPPER + 0.02, z), 180, mat)
        for i in (-0.55, -0.15, 0.25):
            m.box((x, UPPER + 0.202, z - i), (0.9, 0.004, 0.02), "cloth_white", skip="y")
    for x in (-3.07, 0.12, 2.93, 6.12):
        fur.andon(m, (x, UPPER, 1.65), False)
    for side, x in ((1, LAMPS[2][0]), (1, LAMPS[3][0])):
        side_table(m, (x, UPPER + 0.62, LAMPS[2][2]))
        lamp_stand(m, (x, UPPER + 0.62, LAMPS[2][2]))
    fur.low_table(m, (-0.2, UPPER + 0.02, -2.1))
    fur.cushion(m, (0.75, UPPER + 0.02, -1.9), 20, "kantha_red")
    fur.tansu(m, (ROOMS_AT + 0.09, UPPER, -1.2), 90)
    fur.tansu(m, (ROOMS_AT - 0.09, UPPER, -0.9), -90)
    fur.kimono_stand(m, (X1 - 0.3, UPPER, -1.5), -90)
    fur.scroll(m, (X0 + 0.08, UPPER, -1.0), 90, "scroll_a")
    wardrobe(m, (WARDROBE[0], UPPER, WARDROBE[1]))
    fur.shelf(m, (2.4, UPPER, Z0 + 0.09), 0, 1.6)
    kantha(m, (2.2, UPPER, -3.75), (4.2, 0.75), "kantha_red")
    for x in (-2.0, 3.5):
        m.lamp((x, UPPER + 2.0, -3.7), 0.7, 5.0)
    for x in (-1.5, 4.5):
        m.tube([(x, UPPER + 2.45, -0.4), (x, UPPER + 2.15, -0.4)], 0.008, "iron", 5)
        m.lathe((x, UPPER + 1.88, -0.4), [(0.09, 0.0), (0.19, 0.08), (0.2, 0.18), (0.1, 0.27)], "lantern_white", 12)
        m.lamp((x, UPPER + 1.75, -0.4), 1.0, 5.5)
    m.box(((X0 + X1) / 2, UPPER + UPPER_WALL + 0.02, (Z0 + Z1) / 2), (X1 - X0 - 0.1, 0.03, Z1 - Z0 - 0.1), "boards", skip="Y", grain=0)
    for x in (-3.0, 0.0, 3.0, 5.9):
        m.box((x, UPPER + UPPER_WALL - 0.08, (Z0 + Z1) / 2), (0.13, 0.17, Z1 - Z0 - 0.14), "timber", 0.012)


def wardrobe(m, pos):
    """A tall painted almirah with two doors and a mirror."""
    with m.at(pos):
        m.box((0, 1.02, 0.3), (1.3, 1.94, 0.56), "paint_green", 0.015, solid=True)
        m.box((0, 2.02, 0.3), (1.42, 0.09, 0.64), "timber", 0.02)
        for x in (-0.6, 0.6):
            m.box((x, 0.03, 0.3), (0.1, 0.07, 0.5), "timber", 0.012)
        for x in (-0.32, 0.32):
            m.box((x, 1.06, 0.585), (0.58, 1.72, 0.022), "boards", 0.008, grain=1)
            m.box((x, 1.35, 0.6), (0.4, 0.9, 0.008), "kantha_red" if x < 0 else "kantha_yellow", 0.003)
            m.box((x, 1.35, 0.606), (0.3, 0.8, 0.004), "brass" if x > 0 else "paint_green")
            m.tube([(x * 0.18, 0.95, 0.615), (x * 0.18, 1.1, 0.615)], 0.014, "brass", 8)


def house():
    kit.TILE_ROW, kit.TILE_PITCH = 0.8, 0.4      # a large roof seen from the ground needs fewer pieces
    m = Building("house", "home", seed=5)
    shell(m)
    with m.inside():
        living(m)
        relics(m)
        kitchen(m)
        upstairs(m)
    return m


# ---- outside ----

def seat_log(m, x, z, yaw):
    with m.at((x, 0, z), yaw):
        m.tube([(-0.65, 0.22, 0), (0.65, 0.22, 0)], 0.2, "timber", 12)
        for s in (-0.45, 0.45):
            m.box((s, 0.05, 0), (0.14, 0.1, 0.36), "boards", 0.02)
        m.box((0, 0.425, 0), (0.7, 0.025, 0.3), "kantha_red" if int(abs(x + z) * 3) % 2 else "kantha_green", 0.01)
        m.solid((0, 0.22, 0), (1.3, 0.42, 0.4))


def garden():
    m = Model("garden", "home", seed=8)
    bx, bz = BONFIRE
    for i in range(14):
        a = i * math.tau / 14
        m.rock((bx + 0.62 * math.cos(a), 0.07, bz + 0.62 * math.sin(a)), (0.3, 0.22, 0.27), "rock", 1, 0.22)
    m.cyl((bx, 0.005, bz), 0.55, 0.015, "ash", 16)
    for i in range(6):
        a = i * math.tau / 6 + 0.3
        m.tube([(bx + 0.45 * math.cos(a), 0.06, bz + 0.45 * math.sin(a)), (bx - 0.05 * math.cos(a), 0.42, bz - 0.05 * math.sin(a))], 0.065, "yakisugi" if i % 2 else "timber", 8)
    m.solid((bx, 0.2, bz), (1.2, 0.4, 1.2))
    for i in range(5):
        a = i * math.tau / 6 + 0.55
        seat_log(m, bx + 2.3 * math.cos(a), bz + 2.3 * math.sin(a), -math.degrees(a) + 90)
    for i in range(70):
        a, d = m.rng.uniform(0, math.tau), m.rng.uniform(0.9, 3.3)
        m.rock((bx + d * math.cos(a), 0.0, bz + d * math.sin(a)), (0.12, 0.04, 0.1), "stonecap", 0, 0.3)
    # chopped wood and a pot of tea by the fire
    pot(m, (bx + 0.95, 0.0, bz - 0.55), 0.7, "iron")
    for row in range(3):
        for i in range(6 - row):
            x = bx - 3.9 + i * 0.19 + row * 0.095
            m.tube([(x, 0.09 + row * 0.16, bz + 0.9), (x, 0.09 + row * 0.16, bz + 1.45)], 0.09, "timber", 8)
    path(m, [(-11.0, 26.0), (-9.0, 18.0), (-7.2, 11.0), (-6.8, 5.6), (-6.6, 3.4)], "home", 1.5)
    path(m, [(-7.0, 11.0), (-2.0, 12.4), (-0.9, 12.3)], "home", 0.9)
    path(m, [(-5.5, 5.2), (4.5, 5.0), (10.0, 4.4), (18.0, 4.0), (26.2, 4.0)], "home", 1.2)
    # the gate
    for x in (-12.4, -9.6):
        m.box((x, 1.15, 25.0), (0.2, 2.3, 0.2), "vermilion", 0.02, solid=True, grain=1)
    m.box((-11.0, 2.32, 25.0), (3.6, 0.16, 0.2), "vermilion", 0.02)
    m.box((-11.0, 1.96, 25.0), (3.0, 0.1, 0.12), "vermilion", 0.015)
    kit.pent_roof(m, 3.8, 2.62, 0.45, (-11.0, 0, 25.0), 0, 0.18)
    kit.pent_roof(m, 3.8, 2.62, 0.45, (-11.0, 0, 25.0), 180, 0.18)
    hanging_lantern(m, -11.0, 1.9, 25.0, "lantern_red", 1.1, True)
    return m


def jetty():
    m = Model("jetty", "home", seed=13)
    y, z, x0, x1 = JETTY_Y, JETTY_Z, JETTY_X0, JETTY_X1
    n = round((x1 - x0) / 0.22)
    for i in range(n):
        x = x0 + (x1 - x0) * (i + 0.5) / n
        m.box((x, y - 0.035, z + m.rng.uniform(-0.03, 0.03)), ((x1 - x0) / n - 0.012, 0.06, 2.2), "boards", 0.008, grain=2)
    m.solid(((x0 + x1) / 2, y - 0.1, z), (x1 - x0, 0.2, 2.2))
    m.ramp((x0 - 1.2, ground_height(x0 - 1.2, z, "home"), z), (x0, y, z), 2.0)
    for side in (-0.9, 0.9):
        m.box(((x0 + x1) / 2, y - 0.16, z + side), (x1 - x0, 0.18, 0.14), "timber", 0.015)
    for i in range(6):
        x = x0 + 0.4 + (x1 - x0 - 0.6) * i / 5
        for side in (-1.05, 1.05):
            top = y + (0.55 if i in (1, 3, 5) else 0.04)
            m.cyl((x, -5.0, z + side), 0.11, top + 5.0, "timber", 10)
            if top > y + 0.1:
                m.tube([(x, top - 0.14, z + side), (x, top - 0.08, z + side)], 0.135, "rope", 10)
                m.solid((x, y + 0.3, z + side), (0.2, 0.6, 0.2))
    # a lamp at the far end, a bench, a bucket and a fishing rod
    m.box((x1 - 0.35, y + 1.0, z - 0.85), (0.1, 2.0, 0.1), "timber", 0.012, solid=True, grain=1)
    m.beam((x1 - 0.35, y + 1.9, z - 0.85), (x1 - 0.35, y + 1.9, z - 0.45), 0.06, 0.06)
    hanging_lantern(m, x1 - 0.35, y + 1.72, z - 0.45, "lantern_white", 0.9, True)
    m.box((x1 - 3.5, y + 0.42, z - 0.75), (1.4, 0.07, 0.4), "boards", 0.012, grain=0, solid=True)
    for s in (-0.55, 0.55):
        m.box((x1 - 3.5 + s, y + 0.2, z - 0.75), (0.09, 0.4, 0.36), "timber", 0.008)
    m.lathe((x1 - 2.2, y, z - 0.8), [(0.0, 0.0), (0.12, 0.0), (0.15, 0.3), (0.135, 0.3), (0.11, 0.03)], "iron", 12)
    m.tube([(x1 - 2.6, y + 0.5, z - 0.7), (x1 - 1.0, y + 1.1, z + 0.4), (x1 + 0.6, y + 1.35, z + 1.4)], [0.022, 0.012, 0.004], "bamboo", 6)
    for r in (0.2, 0.15, 0.1):
        m.tube([(x1 - 5.5 + r * math.cos(a), y + 0.03, z + 0.7 + r * math.sin(a)) for a in (math.tau * k / 14 for k in range(15))], 0.025, "rope", 5, False)
    return m


house().save()
garden().save()
jetty().save(ground=False)
