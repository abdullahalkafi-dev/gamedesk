"""The houses of the village. Each is centred on its origin with the front towards +z."""
import math

import japan_furniture as fur
import japan_kit as kit
from japan_lib import Model

FLOOR = 0.42
WIN = 1.0       # sill height of windows


def rectangle(m, w, d, height, style, front=(), right=(), back=(), left=(), y=FLOOR):
    """Four framed walls; openings are measured along each wall, left to right as seen from outside."""
    hw, hd = w / 2, d / 2
    kit.wall(m, (-hw, hd), (hw, hd), y, height, style, front)
    kit.wall(m, (hw, hd), (hw, -hd), y, height, style, right)
    kit.wall(m, (hw, -hd), (-hw, -hd), y, height, style, back)
    kit.wall(m, (-hw, -hd), (-hw, hd), y, height, style, left)


def door(at, kind="door"):
    return (at, kit.DOOR_W, 0.0, kit.DOOR_H, kind)


def win(at, width=1.2, sill=WIN, head=2.05):
    return (at, width, sill, head, "window")


def wide(at, width):
    return (at, width, 0.0, kit.DOOR_H, "open")


def leaf(m, panel, x, z, yaw=0.0, slide=1.0, kind="slide"):
    m.door(kind, panel, (x, FLOOR, z), yaw, slide)


def ceiling(m, w, d, y):
    m.box((0, y + 0.03, 0), (w - 0.1, 0.03, d - 0.1), "boards", skip="Y", grain=0)
    for x in ([-w / 4, w / 4] if w > 7.0 else [0.0]):
        m.lamp((x, y - 0.55, 0.3), 1.1, max(5.5, d * 0.8))
    n = max(1, round(w / 1.4))
    for i in range(n):
        x = -w / 2 + w * (i + 0.5) / n
        m.box((x, y - 0.07, 0), (0.12, 0.17, d - 0.14), "timber", 0.012)


def hanging_lantern(m, x, y, z, mat="lantern_red", size=1.0, light=False):
    with m.at((x, y, z), scale=size):
        m.tube([(0, 0.02, 0), (0, 0.16, 0)], 0.008, "iron", 5)
        m.lathe((0, -0.38, 0), [(0.09, 0.0), (0.155, 0.07), (0.175, 0.19), (0.155, 0.31), (0.09, 0.38)], mat, 10)
        for y0 in (-0.42, -0.02):
            m.cyl((0, y0, 0), 0.098, 0.045, "lacquer", 8)
        if light:
            m.lamp((0, -0.3, 0), 1.0, 6.0, True)


def noren(m, cell, x, y, z, width, height):
    """A split cloth curtain across a door; `cell` is a part of the sign sheet or a painted curtain."""
    if cell not in fur.CELLS:
        for s, depth in ((1, z), (-1, z - 0.006)):
            fur.art(m, cell, [(x - s * width / 2, y - height, depth), (x + s * width / 2, y - height, depth),
                              (x + s * width / 2, y, depth), (x - s * width / 2, y, depth)])
        m.tube([(x - width / 2 - 0.12, y + 0.02, z - 0.01), (x + width / 2 + 0.12, y + 0.02, z - 0.01)], 0.022, "bamboo", 8)
        return
    fur.picture(m, cell, (x, y - height / 2, z), width, height, "noren")
    fur.picture(m, cell, (x, y - height / 2, z - 0.006), -width, height, "noren")
    m.tube([(x - width / 2 - 0.12, y + 0.02, z - 0.01), (x + width / 2 + 0.12, y + 0.02, z - 0.01)], 0.022, "bamboo", 8)


def sign_board(m, cell, x, y, z, width, height):
    m.box((x, y, z), (width + 0.12, height + 0.12, 0.06), "timber", 0.012)
    fur.picture(m, cell, (x, y, z + 0.034), width, height)


# ---- enterable ----

def minka(name, style="plaster", roof_height=1.9):
    """A one-storey family house: earth-floor entry, two tatami rooms, veranda on the front."""
    w, d, h = 8.4, 6.0, 2.75
    m = Model(name, seed=11)
    kit.foundation(m, w, d, FLOOR)
    rectangle(m, w, d, h, style,
              front=[door(2.0), win(4.5, 1.6, 0.45, 2.15), win(6.7, 1.6, 0.45, 2.15)],
              right=[win(3.0, 1.4)], back=[win(2.2, 1.0), win(6.2, 1.4)], left=[win(2.0, 1.0)])
    leaf(m, "shoji", -w / 2 + 2.0, d / 2 + 0.13, 0, -1.0)
    kit.gable_roof(m, w, d, FLOOR + h, roof_height, 1.75, 0.65)
    kit.engawa(m, -w / 2, d / 2 + 0.06, w / 2, d / 2 + 1.16, FLOOR, "Z")
    kit.veranda_posts(m, -w / 2 + 0.05, w / 2 - 0.05, d / 2 + 1.08, FLOOR, FLOOR + 2.34, 2.75)
    kit.step_stone(m, -w / 2 + 2.0, d / 2 + 1.16, FLOOR)
    for x in (-w / 2 - 0.2, w / 2 + 0.2):
        hanging_lantern(m, x * 0.93, FLOOR + 2.2, d / 2 + 1.1, "lantern_white", 0.9)
    with m.inside():
        kit.boards_floor(m, -w / 2 + 0.07, -d / 2 + 0.07, -w / 2 + 3.4, d / 2 - 0.07, FLOOR + 0.002)
        kit.tatami(m, -w / 2 + 3.4, -d / 2 + 0.07, w / 2 - 0.07, d / 2 - 0.07, FLOOR)
        kit.wall(m, (-w / 2 + 3.4, -d / 2), (-w / 2 + 3.4, d / 2), FLOOR, h, "earth", [door(3.4), win(1.3, 1.0, 0.9, 1.9)])
        leaf(m, "fusuma", -w / 2 + 3.3, -d / 2 + 3.4, 90, -1.0)
        ceiling(m, w, d, FLOOR + h)
        fur.kitchen(m, (-w / 2 + 1.55, FLOOR, -d / 2 + 0.08))
        fur.shelf(m, (-w / 2 + 0.08, FLOOR, 0.6), 90)
        fur.seats(m, (1.7, FLOOR, 0.4))
        fur.tokonoma(m, (2.9, FLOOR, -d / 2 + 0.08))
        fur.tansu(m, (0.2, FLOOR, -d / 2 + 0.08))
        fur.andon(m, (w / 2 - 0.45, FLOOR, d / 2 - 0.6))
        m.lamp((-2.6, FLOOR + 2.2, 0.0), 0.7, 5.0)
    return m


def machiya(name, style="mixed", shop="noren_tea"):
    """A two-storey town house with a shop front, lattices and a small roof over the street."""
    w, d, low, high = 6.0, 7.6, 2.85, 2.1
    m = Model(name, seed=23)
    kit.foundation(m, w, d, FLOOR)
    rectangle(m, w, d, low, style,
              front=[(1.05, 1.5, 0.45, 2.15, "window"), door(3.0), (4.95, 1.5, 0.45, 2.15, "window")],
              right=[win(2.0, 1.1), win(5.6, 1.1)], back=[win(3.0, 1.6)], left=[win(2.0, 1.1), win(5.6, 1.1)])
    leaf(m, "lattice", 0.0, d / 2 + 0.2, 0, 1.0)
    upper = FLOOR + low
    m.box((0, upper + 0.05, 0), (w + 0.1, 0.12, d + 0.1), "timber", 0.012, skip="y")
    rectangle(m, w, d, high, "plaster",
              front=[(1.55, 2.0, 0.55, 1.65, "window"), (4.45, 2.0, 0.55, 1.65, "window")],
              right=[win(3.8, 1.0, 0.6, 1.6)], back=[win(3.0, 1.4, 0.6, 1.6)], left=[win(3.8, 1.0, 0.6, 1.6)], y=upper + 0.1)
    kit.pent_roof(m, w + 0.5, upper + 0.28, 1.05, (0, 0, d / 2 + 0.06))
    kit.gable_roof(m, w, d, upper + 0.1 + high, 1.55, 0.65, 0.4)
    kit.step_stone(m, 0.0, d / 2 + 0.05, FLOOR, 0.0, 1.9)
    noren(m, shop, 0.0, FLOOR + 2.32, d / 2 + 0.26, 1.35 if shop == "noren_2" else 1.7, 0.66)
    hanging_lantern(m, -1.25, FLOOR + 2.45, d / 2 + 0.62, "lantern_red", 1.1, True)
    hanging_lantern(m, 1.25, FLOOR + 2.45, d / 2 + 0.62, "lantern_red", 1.1)
    sign_board(m, "tea" if shop == "noren_tea" else "onsen", 2.25, FLOOR + 2.55, d / 2 + 0.16, 0.5, 0.5)
    for x in (-2.0, 2.0):
        m.box((x, FLOOR * 0.9, d / 2 + 0.42), (1.3, 0.06, 0.5), "boards", 0.01, grain=0)
        for s in (-0.55, 0.55):
            m.box((x + s, FLOOR * 0.45, d / 2 + 0.42), (0.07, FLOOR * 0.9, 0.42), "timber", 0.008)
        m.solid((x, FLOOR / 2, d / 2 + 0.42), (1.3, FLOOR, 0.5))
    with m.inside():
        kit.boards_floor(m, -w / 2 + 0.07, 0.6, w / 2 - 0.07, d / 2 - 0.07, FLOOR + 0.002)
        kit.tatami(m, -w / 2 + 0.07, -d / 2 + 0.07, w / 2 - 0.07, 0.6, FLOOR)
        ceiling(m, w, d, upper)
        fur.shelf(m, (-w / 2 + 0.08, FLOOR, 1.9), 90, 1.8)
        fur.shelf(m, (w / 2 - 0.08, FLOOR, 1.9), -90, 1.8)
        fur.tansu(m, (w / 2 - 0.08, FLOOR, -1.6), -90)
        fur.seats(m, (-0.5, FLOOR, -1.6), "cloth_red")
        fur.kitchen(m, (-0.9, FLOOR, -d / 2 + 0.08))
        fur.scroll(m, (1.8, FLOOR, -d / 2 + 0.08), 0, "scroll_2")
        fur.kimono_stand(m, (-2.0, FLOOR, -0.4), 70, "kimono_1")
        with m.at((w / 2 - 0.065, FLOOR, 0.0), -90):
            fur.framed_art(m, "poster_1", (0, 1.5, 0), 0.6, 0.9)
        fur.andon(m, (-w / 2 + 0.45, FLOOR, 0.0))
        m.lamp((0, FLOOR + 2.4, 1.8), 0.9, 5.5)
    return m


def manor(name):
    """The headman's house: hip-and-gable roof, verandas on two sides, a study and a sleeping room."""
    w, d, h = 10.2, 7.4, 2.85
    m = Model(name, seed=31)
    kit.foundation(m, w, d, FLOOR)
    rectangle(m, w, d, h, "plaster",
              front=[wide(2.4, 2.5), door(5.2), win(8.4, 2.0, 0.45, 2.15)],
              right=[win(2.2, 1.8, 0.45, 2.15), win(5.4, 1.4)], back=[win(2.0, 1.2), win(5.1, 1.2), win(8.2, 1.2)],
              left=[win(3.7, 1.4)])
    leaf(m, "shoji", 0.1, d / 2 + 0.13, 0, 1.0)
    kit.irimoya_roof(m, w, d, FLOOR + h, 2.7, 1.75)
    kit.engawa(m, -w / 2, d / 2 + 0.06, w / 2 + 1.16, d / 2 + 1.16, FLOOR, "Z")
    kit.engawa(m, w / 2 + 0.06, -d / 2, w / 2 + 1.16, d / 2 + 0.06, FLOOR, "X")
    kit.veranda_posts(m, -w / 2 + 0.05, w / 2 + 1.05, d / 2 + 1.06, FLOOR, FLOOR + 2.34, 2.8)
    for z in (-d / 2 + 0.1, -1.0, 1.4):
        m.box((w / 2 + 1.06, FLOOR + 1.17, z), (0.12, 2.34, 0.12), "timber", 0.012, solid=True, grain=1)
    m.box((w / 2 + 1.06, FLOOR + 2.27, 0.1), (0.11, 0.14, d + 0.2), "timber", 0.012)
    kit.step_stone(m, -w / 2 + 5.2, d / 2 + 1.16, FLOOR, 0.0, 2.0)
    for x in (-1.4, 1.6):
        hanging_lantern(m, x, FLOOR + 2.2, d / 2 + 1.08, "lantern_white")
    with m.inside():
        kit.tatami(m, -w / 2 + 0.07, -d / 2 + 0.07, w / 2 - 0.07, d / 2 - 0.07, FLOOR)
        kit.wall(m, (-1.6, -d / 2), (-1.6, d / 2), FLOOR, h, "earth", [door(5.2)])
        leaf(m, "fusuma", -1.5, -d / 2 + 5.2, 90, 1.0)
        kit.wall(m, (1.9, -d / 2), (1.9, 0.0), FLOOR, h, "earth", [door(2.7)])
        leaf(m, "fusuma", 2.0, -d / 2 + 2.7, 90, 1.0)
        ceiling(m, w, d, FLOOR + h)
        fur.seats(m, (1.4, FLOOR, 1.5), "cloth_green")
        fur.tokonoma(m, (0.0, FLOOR, -d / 2 + 0.08), 0, 2.2, "scroll_2")
        fur.folding_screen(m, (0.3, FLOOR, -1.7), 8)
        fur.kimono_stand(m, (w / 2 - 0.5, FLOOR, 1.6), -90)
        fur.irori(m, (-3.5, FLOOR, 0.3))
        for a, x, z in ((0, -3.5, 1.45), (90, -4.6, 0.3), (0, -3.5, -0.85)):
            fur.cushion(m, (x, FLOOR, z), a, "cloth_red")
        fur.tansu(m, (-w / 2 + 0.08, FLOOR, -2.4), 90)
        fur.futon(m, (3.3, FLOOR, -2.2))
        fur.futon(m, (4.5, FLOOR, -2.2), 0, "cloth_indigo")
        fur.tansu(m, (w / 2 - 0.08, FLOOR, -0.8), -90)
        fur.andon(m, (2.4, FLOOR, -0.4))
        fur.andon(m, (4.6, FLOOR, 3.2), False)
    return m


def farmhouse(name):
    """A tall thatched farmhouse with a big hearth."""
    w, d, h = 9.6, 7.6, 2.6
    m = Model(name, seed=41)
    kit.foundation(m, w, d, FLOOR)
    rectangle(m, w, d, h, "earth",
              front=[win(1.8, 1.8, 0.5, 2.1), door(4.8), win(7.8, 1.8, 0.5, 2.1)],
              right=[win(3.8, 1.6)], back=[win(2.4, 1.2), win(7.2, 1.2)], left=[win(3.8, 1.6)])
    leaf(m, "wood", 0.0, d / 2 + 0.13, 0, 1.0)
    kit.thatch_roof(m, w, d, FLOOR + h, 4.4, 1.05)
    kit.step_stone(m, 0.0, d / 2 + 0.05, FLOOR, 0.0, 2.0)
    for x, z in ((-3.6, d / 2 + 0.55), (3.6, d / 2 + 0.55)):
        for i in range(5):
            m.tube([(x - 0.7, 0.15 + i * 0.14, z - 0.2 + (i % 2) * 0.08), (x + 0.7, 0.15 + i * 0.14, z - 0.2 + (i % 2) * 0.08)], 0.07, "timber", 7)
        m.solid((x, 0.4, z - 0.16), (1.4, 0.8, 0.3))
    for i in range(7):
        x = 1.5 + i * 0.22
        m.tube([(x, FLOOR + 2.2, d / 2 + 0.16), (x, FLOOR + 1.75, d / 2 + 0.2)], 0.008, "timber", 5)
        for k in range(3):
            m.rock((x, FLOOR + 1.98 - k * 0.11, d / 2 + 0.2), (0.11, 0.1, 0.11), "flower", 0, 0.1)
    with m.inside():
        kit.boards_floor(m, -w / 2 + 0.07, -d / 2 + 0.07, w / 2 - 0.07, d / 2 - 0.07, FLOOR + 0.002)
        kit.tatami(m, 1.7, -d / 2 + 0.1, w / 2 - 0.1, -0.1, FLOOR + 0.004)
        ceiling(m, w, d, FLOOR + h)
        fur.irori(m, (-0.6, FLOOR, -0.3))
        for a, x, z in ((0, -0.6, 0.95), (90, -1.85, -0.3), (-90, 0.65, -0.3), (0, -0.6, -1.55)):
            fur.cushion(m, (x, FLOOR, z), a, "cloth_indigo")
        fur.kitchen(m, (-w / 2 + 0.08, FLOOR, -1.6), 90)
        fur.shelf(m, (-w / 2 + 0.08, FLOOR, 1.7), 90, 1.8)
        fur.tansu(m, (0.4, FLOOR, -d / 2 + 0.08))
        fur.futon(m, (2.7, FLOOR, -2.5))
        fur.futon(m, (3.9, FLOOR, -2.5), 0, "cloth_indigo")
        fur.low_table(m, (2.9, FLOOR, 1.7), 90)
        fur.cushion(m, (2.0, FLOOR, 1.7), 90, "cloth_red")
        fur.andon(m, (w / 2 - 0.5, FLOOR, d / 2 - 0.6))
    return m


def cabin(name, style="yakisugi"):
    """A small charred-wood house with one room."""
    w, d, h = 5.6, 4.8, 2.6
    m = Model(name, seed=53)
    kit.foundation(m, w, d, FLOOR)
    rectangle(m, w, d, h, style,
              front=[door(1.5), win(3.9, 1.6, 0.6, 2.05)], right=[win(2.4, 1.2)], back=[win(2.8, 1.0)], left=[win(2.4, 0.9)])
    leaf(m, "wood", -w / 2 + 1.5, d / 2 + 0.13, 0, 1.0)
    kit.hip_roof(m, w, d, FLOOR + h, 1.8, 0.8, 0.7)
    kit.step_stone(m, -w / 2 + 1.5, d / 2 + 0.05, FLOOR)
    kit.pent_roof(m, 1.9, FLOOR + 2.45, 0.8, (-w / 2 + 1.5, 0, d / 2 + 0.06), 0, 0.22)
    hanging_lantern(m, -w / 2 + 2.45, FLOOR + 2.2, d / 2 + 0.3, "lantern_white", 0.8, True)
    m.box((1.2, 0.4, d / 2 + 0.45), (1.6, 0.06, 0.45), "boards", 0.012, grain=0)
    for s in (0.55, 1.85):
        m.box((s, 0.19, d / 2 + 0.45), (0.08, 0.38, 0.38), "timber", 0.008)
    m.solid((1.2, 0.22, d / 2 + 0.45), (1.6, 0.44, 0.45))
    with m.inside():
        kit.boards_floor(m, -w / 2 + 0.07, -d / 2 + 0.07, -0.8, d / 2 - 0.07, FLOOR + 0.002)
        kit.tatami(m, -0.8, -d / 2 + 0.07, w / 2 - 0.07, d / 2 - 0.07, FLOOR)
        ceiling(m, w, d, FLOOR + h)
        fur.low_table(m, (0.9, FLOOR, 0.3))
        fur.cushion(m, (0.9, FLOOR, 1.15), 5, "cloth_red")
        fur.cushion(m, (-0.1, FLOOR, 0.3), 90, "cloth_red")
        fur.futon(m, (w / 2 - 0.65, FLOOR, -1.2))
        fur.shelf(m, (-w / 2 + 0.08, FLOOR, -0.8), 90, 1.4)
        fur.tansu(m, (-0.7, FLOOR, -d / 2 + 0.08))
        fur.scroll(m, (0.6, FLOOR, -d / 2 + 0.08), 0, "scroll_3")
        fur.andon(m, (-w / 2 + 0.45, FLOOR, 1.5))
    return m


def teahouse(name):
    """An open tea room with a wide deck towards the pond."""
    w, d, h = 6.4, 5.0, 2.6
    m = Model(name, seed=61)
    kit.foundation(m, w, d, FLOOR)
    rectangle(m, w, d, h, "earth",
              front=[wide(1.7, 2.6), wide(4.7, 2.6)], right=[wide(2.5, 2.4)], back=[win(1.6, 1.0), win(4.8, 1.0)],
              left=[door(3.4)])
    leaf(m, "shoji", -w / 2 - 0.13, 0.9, -90, -1.0)
    kit.hip_roof(m, w, d, FLOOR + h, 2.0, 1.75, 0.6, finial=False)
    kit.engawa(m, -w / 2, d / 2 + 0.06, w / 2 + 1.16, d / 2 + 1.5, FLOOR, "Z")
    kit.engawa(m, w / 2 + 0.06, -d / 2, w / 2 + 1.16, d / 2 + 0.06, FLOOR, "X")
    kit.veranda_posts(m, -w / 2 + 0.05, w / 2 + 1.05, d / 2 + 1.4, FLOOR, FLOOR + 2.3, 3.6)
    m.box((w / 2 + 1.05, FLOOR + 1.15, -d / 2 + 0.1), (0.12, 2.3, 0.12), "timber", 0.012, solid=True, grain=1)
    kit.step_stone(m, -w / 2 - 0.05, 0.9, FLOOR, -90)
    for x in (-2.6, 0.0, 2.6):
        hanging_lantern(m, x, FLOOR + 2.18, d / 2 + 1.42, "lantern_white", 0.8, x == 0.0)
    sign_board(m, "tea", -w / 2 - 0.09 + 0.5, FLOOR + 2.4, d / 2 + 0.1, 0.45, 0.35)
    with m.inside():
        kit.tatami(m, -w / 2 + 0.07, -d / 2 + 0.07, w / 2 - 0.07, d / 2 - 0.07, FLOOR)
        ceiling(m, w, d, FLOOR + h)
        fur.tokonoma(m, (-1.7, FLOOR, -d / 2 + 0.08), 0, 1.7, "scroll_3")
        fur.folding_screen(m, (1.5, FLOOR, -d / 2 + 0.2))
        fur.irori(m, (0.9, FLOOR, -0.6))
        fur.seats(m, (0.0, FLOOR, 1.2), "cloth_green")
        fur.andon(m, (w / 2 - 0.4, FLOOR, -d / 2 + 0.5))
        for x in (-2.0, 2.0):
            fur.cushion(m, (x, FLOOR, d / 2 + 0.7), 0, "cloth_red")
    return m


def dojo(name):
    """A training hall with a wide open front."""
    w, d, h = 12.0, 8.6, 3.2
    m = Model(name, seed=71)
    kit.foundation(m, w, d, FLOOR)
    rectangle(m, w, d, h, "mixed",
              front=[wide(3.0, 3.2), door(6.0), wide(9.0, 3.2)],
              right=[win(2.2, 1.6), win(6.4, 1.6)], back=[win(2.0, 1.2, 1.5, 2.3), win(10.0, 1.2, 1.5, 2.3)],
              left=[win(2.2, 1.6), win(6.4, 1.6)])
    leaf(m, "wood", 0.0, d / 2 + 0.13, 0, 1.0)
    kit.irimoya_roof(m, w, d, FLOOR + h, 3.2, 1.6, oni=1.25)
    kit.engawa(m, -w / 2, d / 2 + 0.06, w / 2, d / 2 + 1.06, FLOOR, "Z")
    for x in (-4.5, -1.4, 1.4, 4.5):
        m.box((x, FLOOR + 1.3, d / 2 + 0.98), (0.17, 2.6, 0.17), "timber", 0.02, solid=True, grain=1)
    m.box((0, FLOOR + 2.55, d / 2 + 0.98), (w - 0.4, 0.2, 0.15), "timber", 0.015)
    kit.step_stone(m, 0.0, d / 2 + 1.06, FLOOR, 0.0, 3.0)
    sign_board(m, "dojo", 0.0, FLOOR + 2.86, d / 2 + 0.17, 1.6, 0.55)
    for x in (-2.0, 2.0):
        hanging_lantern(m, x, FLOOR + 2.45, d / 2 + 1.0, "lantern_white", 1.2, x > 0)
    with m.inside():
        kit.boards_floor(m, -w / 2 + 0.07, -d / 2 + 0.07, w / 2 - 0.07, d / 2 - 0.07, FLOOR + 0.002, "hinoki")
        ceiling(m, w, d, FLOOR + h)
        fur.tokonoma(m, (0.0, FLOOR, -d / 2 + 0.08), 0, 2.4, "scroll_b")
        for x in (-4.2, -3.0, 3.0, 4.2):
            fur.scroll(m, (x, FLOOR, -d / 2 + 0.08), 0, "scroll_a" if x < 0 else "scroll_b")
        for side in (-1, 1):
            x = side * (w / 2 - 0.2)
            for y in (0.75, 1.55):
                m.box((x, FLOOR + y, -1.9), (0.14, 0.09, 1.6), "timber", 0.012)
            for i in range(6):
                z = -2.55 + i * 0.26
                m.tube([(x - side * 0.09, FLOOR + 0.55, z), (x - side * 0.09, FLOOR + 1.85, z)], [0.022, 0.016], "hinoki", 7)
            for i in range(4):
                fur.cushion(m, (side * 4.9, FLOOR, -0.4 + i * 1.1), 0, "cloth_indigo")
        m.lamp((-2.8, FLOOR + 2.8, 0), 0.9, 7.0)
        m.lamp((2.8, FLOOR + 2.8, 0), 0.9, 7.0)
    return m


# ---- closed houses ----

def kura(name):
    """A fireproof storehouse with thick white walls and a lattice of tiles on the lower part."""
    w, d, h = 5.0, 5.6, 4.3
    m = Model(name, seed=83)
    for side in (-1, 1):
        for i in range(8):
            m.rock((-w / 2 + 0.35 + i * (w - 0.7) / 7, 0.18, side * d / 2), (0.75, 0.42, 0.45), "stone", 1, 0.12)
            m.rock((side * w / 2, 0.18, -d / 2 + 0.35 + i * (d - 0.7) / 7), (0.45, 0.42, 0.8), "stone", 1, 0.12)
    m.box((0, 0.35 + h / 2, 0), (w, h, d), "plaster", 0.05, skip="y")
    m.solid((0, (h + 0.35) / 2, 0), (w + 0.1, h + 0.35, d + 0.1))
    for yaw, width, depth in ((0, w, d), (180, w, d), (90, d, w), (-90, d, w)):
        with m.at((0, 0.35, 0), yaw):
            z = depth / 2 + 0.03
            m.box((0, 0.72, z - 0.012), (width + 0.06, 1.45, 0.045), "lacquer")
            reach = width / 2
            for s in (-1, 1):
                k = -int(reach / 0.34) - 4
                while k < int(reach / 0.34) + 4:
                    k += 1
                    x0, y0, y1 = k * 0.62, 0.02, 1.44
                    x1 = x0 + s * (y1 - y0)
                    lo, hi = sorted((x0, x1))
                    if hi < -reach or lo > reach:
                        continue
                    a = max(0.0, min(1.0, (max(-reach, min(reach, x0)) - x0) / (x1 - x0)))
                    b = max(0.0, min(1.0, (max(-reach, min(reach, x1)) - x0) / (x1 - x0)))
                    if b - a > 0.03:
                        m.tube([(x0 + (x1 - x0) * a, y0 + (y1 - y0) * a, z + 0.008), (x0 + (x1 - x0) * b, y0 + (y1 - y0) * b, z + 0.008)],
                               0.028, "plaster", 6)
            m.box((0, 1.5, z), (width + 0.16, 0.12, 0.12), "kawara", 0.02)
    z = d / 2 + 0.06
    m.box((0, 1.5, z), (1.5, 2.3, 0.14), "plaster", 0.04)
    m.box((0, 1.45, z + 0.08), (1.1, 2.0, 0.05), "boards", 0.01, grain=1)
    for y in (0.75, 1.45, 2.15):
        m.box((0, y, z + 0.11), (1.0, 0.07, 0.02), "iron")
    m.box((0.1, 1.35, z + 0.13), (0.16, 0.2, 0.05), "iron", 0.02)
    kit.pent_roof(m, 2.2, 3.05, 0.75, (0, 0, d / 2), 0, 0.25)
    for yaw, dist in ((0, d / 2), (180, d / 2), (90, w / 2), (-90, w / 2)):
        with m.at((0, 0, 0), yaw):
            y = 3.55
            m.box((0, y + 0.3, dist + 0.04), (0.8, 0.78, 0.1), "plaster", 0.03)
            m.box((0, y + 0.3, dist + 0.095), (0.55, 0.55, 0.02), "lacquer")
            for s in (-0.5, 0.5):
                with m.at((s * 0.86, y + 0.3, dist + 0.09), -s * 70):
                    m.box((0, 0, 0), (0.3, 0.7, 0.08), "plaster", 0.02)
    with m.at((0, 0, 0), 90):
        kit.gable_roof(m, d, w, h + 0.4, 1.5, 0.5, 0.35, 0.9)
    return m


def long_house(name, style="yakisugi", roof_height=1.7, curtain="noren_2"):
    """An L-shaped closed house with a store wing."""
    m = Model(name, seed=97 + len(style))
    h = 2.7
    for cx, cz, w, d, yaw, front in ((-0.8, -1.2, 8.0, 4.6, 0, [win(1.6, 1.4, 0.55, 2.1), door(3.7), win(5.4, 0.9)]),
                                     (4.9, 0.4, 7.8, 3.6, 90, [win(1.7, 1.2), win(4.8, 2.4, 0.55, 2.1)])):
        with m.at((cx, 0, cz), yaw):
            kit.foundation(m, w, d, FLOOR)
            rectangle(m, w, d, h, style, front=front, right=[win(d / 2, 1.0)], back=[win(w * 0.3, 1.2), win(w * 0.72, 1.2)],
                      left=[win(d / 2, 1.0)])
            kit.gable_roof(m, w, d, FLOOR + h, roof_height + (0.15 if yaw else 0.0), 0.75, 0.45, 0.85)
    with m.at((-0.8, 0, -1.2)):
        leaf_x, leaf_z = -8.0 / 2 + 3.7, 4.6 / 2
        with m.at((leaf_x, FLOOR, leaf_z + 0.1)):
            kit.door_panel(m, "lattice")
        m.solid((leaf_x, FLOOR + 1.07, leaf_z), (1.2, 2.15, 0.12))
        kit.step_stone(m, leaf_x, leaf_z + 0.05, FLOOR)
        noren(m, curtain, leaf_x, FLOOR + 2.3, leaf_z + 0.22, 1.25, 0.66)
        hanging_lantern(m, leaf_x + 1.1, FLOOR + 2.2, leaf_z + 0.3, "lantern_red", 0.9, True)
    return m


def shed(name):
    """A barn with a plank door, used for tools."""
    w, d, h = 4.4, 3.6, 2.4
    m = Model(name, seed=103)
    rectangle(m, w, d, h, "yakisugi", front=[(2.2, 2.0, 0.0, 2.1, "open")], right=[win(1.8, 0.8, 1.2, 1.9)], y=0.12)
    m.box((0, 0.06, 0), (w + 0.2, 0.12, d + 0.2), "stone", 0.03, skip="y")
    m.solid((0, 0.06, 0), (w + 0.2, 0.12, d + 0.2))
    with m.at((-0.5, 0.12, d / 2 + 0.11)):
        kit.door_panel(m, "wood")
    m.solid((-0.5, 1.2, d / 2), (1.2, 2.1, 0.12))
    kit.gable_roof(m, w, d, h + 0.12, 1.1, 0.6, 0.4, 0.7)
    for i in range(9):
        x = 0.3 + (i % 5) * 0.14
        m.tube([(x, 0.2 + i // 5 * 0.14, -d / 2 + 0.2), (x, 0.2 + i // 5 * 0.14, d / 2 - 0.3)], 0.065, "bamboo", 8)
    return m


HOUSES = {
    "minka_a": lambda: minka("minka_a"), "minka_b": lambda: minka("minka_b", "mixed", 2.1),
    "machiya_tea": lambda: machiya("machiya_tea"), "machiya_bath": lambda: machiya("machiya_bath", "yakisugi", "noren_2"),
    "manor": lambda: manor("manor"), "farmhouse": lambda: farmhouse("farmhouse"), "cabin": lambda: cabin("cabin"),
    "teahouse": lambda: teahouse("teahouse"), "dojo": lambda: dojo("dojo"), "kura": lambda: kura("kura"),
    "long_dark": lambda: long_house("long_dark"), "long_white": lambda: long_house("long_white", "plaster", 1.9, "noren_1"),
    "shed": lambda: shed("shed"),
}
DOORS = ("shoji", "wood", "lattice", "fusuma")


def door_models():
    for kind in DOORS:
        m = Model(f"door_{kind}")
        kit.door_panel(m, kind)
        yield m
