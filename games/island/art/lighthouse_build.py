"""Builds the models of the lighthouse cape: the tower, the keeper's hut and the rocks with the path.

blender -b --factory-startup -P games/island/art/lighthouse_build.py
The stair and the gallery must match zones/lighthouse/stair.gd, which is what players walk on.
"""
import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

import japan_furniture as fur
import japan_kit as kit
from home_parts import DOOR, ground_height, path, pot, tin_slope, win
from japan_houses import hanging_lantern, rectangle
from japan_lib import Model
from lighthouse_plan import *

SIDES = 32
BANDS = ("lime", "lime_red", "lime", "lime_red")
DOOR_SIDES = (15, 16)              # the two wall pieces around the door, facing west


def polar(r, a, y):
    return (r * math.cos(a), y, r * math.sin(a))


def radius(y, low, high):
    return low + (high - low) * min(max((y - BOTTOM) / (TOP - BOTTOM), 0.0), 1.0)


def outer(y):
    return radius(y, 3.45, 2.55)


def inner(y):
    return radius(y, INNER_BOTTOM + 0.02, INNER_TOP + 0.02)


def ring(m, r0, r1, y0, y1, a0, a1, mat, n=1):
    """A solid piece of a round floor or band between two radii and two angles."""
    for i in range(n):
        a, b = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n
        p = [polar(r0, a, y1), polar(r0, b, y1), polar(r1, b, y1), polar(r1, a, y1)]
        q = [polar(r0, a, y0), polar(r1, a, y0), polar(r1, b, y0), polar(r0, b, y0)]
        m.face(p, mat)
        m.face(q, mat)
        m.face([polar(r1, a, y0), polar(r1, a, y1), polar(r1, b, y1), polar(r1, b, y0)], mat)
        if r0 > 0:
            m.face([polar(r0, b, y0), polar(r0, b, y1), polar(r0, a, y1), polar(r0, a, y0)], mat)
        if i == 0:
            m.face([polar(r0, a, y0), polar(r0, a, y1), polar(r1, a, y1), polar(r1, a, y0)], mat)
        if i == n - 1:
            m.face([polar(r1, b, y0), polar(r1, b, y1), polar(r0, b, y1), polar(r0, b, y0)], mat)


def tower_wall(m):
    step = math.tau / SIDES
    levels = sorted({0.0, DOOR_TOP, 4.5, 6.75, 9.0, 11.25, 13.5, 15.75, TOP - 0.25})
    for y0, y1 in zip(levels, levels[1:]):
        mat = BANDS[min(int((y0 + 0.01) / 4.5), 3)]
        for i in range(SIDES):
            a, b = i * step, (i + 1) * step
            if y1 <= DOOR_TOP and i in DOOR_SIDES:
                continue
            m.face([polar(outer(y0), b, y0), polar(outer(y0), a, y0), polar(outer(y1), a, y1), polar(outer(y1), b, y1)], mat, smooth=True)
            m.face([polar(inner(y0), a, y0), polar(inner(y0), b, y0), polar(inner(y1), b, y1), polar(inner(y1), a, y1)], "lime", smooth=True)
            mid = (outer(y0) + inner(y0) + outer(y1) + inner(y1)) / 4
            thick = outer(y1) - inner(y1)
            m.solid(polar(mid, (a + b) / 2, (y0 + y1) / 2), (mid * step + 0.06, y1 - y0, thick), yaw=90 - math.degrees((a + b) / 2))
    # the sides and head of the doorway
    for i, a in ((0, DOOR_SIDES[0] * step), (1, (DOOR_SIDES[1] + 1) * step)):
        pts = [polar(inner(0), a, 0), polar(outer(0), a, 0), polar(outer(DOOR_TOP), a, DOOR_TOP), polar(inner(DOOR_TOP), a, DOOR_TOP)]
        m.face(pts if i else pts[::-1], "stone")
    for y in (0.0, 4.5, 9.0, 13.5):
        if y:
            ring(m, outer(y) - 0.05, outer(y) + 0.09, y - 0.08, y + 0.08, 0, math.tau, "stonecap", SIDES)
    ring(m, 3.3, 3.62, 0.0, 0.55, DOOR_SIDES[1] * step + step, DOOR_SIDES[0] * step + math.tau, "stone", SIDES - 2)


def slit(m, angle, y):
    """A small deep window."""
    for r, out in ((outer(y), 1), (inner(y), -1)):
        yaw = 90 - math.degrees(angle) + (0 if out > 0 else 180)
        with m.at(polar(r + 0.02 * out, angle, y), yaw):
            kit.window(m, (0, 0, 0), 0, 0.55, 0.8, False)
            m.box((0, 0.4, 0.05), (0.035, 0.8, 0.03), "iron")
            if out > 0:
                m.box((0, 0.93, 0.1), (0.85, 0.09, 0.24), "stonecap", 0.02)
                m.box((0, -0.08, 0.12), (0.85, 0.08, 0.28), "stonecap", 0.02)


def doorway(m):
    step = math.tau / SIDES
    r = outer(1.2) * math.cos(step)
    m.box((-r - 0.05, BOTTOM + 2.28, 0), (0.45, 0.2, 1.75), "stonecap", 0.03)
    for z in (-0.74, 0.74):
        m.box((-r - 0.05, BOTTOM + 1.1, z), (0.4, 2.2, 0.2), "stonecap", 0.03)
    m.door("swing", "wood", (-r + 0.1, BOTTOM, 0), -90, 1.0)
    m.box((-r - 0.35, BOTTOM / 2, 0), (0.9, BOTTOM, 1.9), "stone", 0.04, solid=True)
    m.ramp((-r - 1.5, 0.0, 0), (-r - 0.8, BOTTOM, 0), 1.9)
    kit.pent_roof(m, 2.0, BOTTOM + 2.85, 0.8, (-outer(3.0) + 0.02, 0, 0), -90, 0.3)
    hanging_lantern(m, -r - 0.55, BOTTOM + 2.3, 0.95, "lantern_white", 0.7, True)


def stair(m):
    rise = (TOP - BOTTOM) / TURNS
    for i in range(TURNS * SLICES):
        a, b = START + math.tau * i / SLICES, START + math.tau * (i + 1) / SLICES
        y = BOTTOM + rise * (i + 0.5) / SLICES
        out = radius(y, INNER_BOTTOM, INNER_TOP)
        ring(m, COLUMN, out, y - 0.09, y, a, b, "boards")
        m.beam(polar(out - 0.06, a, y - 0.2), polar(out - 0.06, b, y - 0.2 + rise / SLICES), 0.08, 0.16, "timber")
        if i % 2 == 0:
            m.beam(polar(out - 0.1, a, y), polar(out - 0.1, a, y + 0.95), 0.03, 0.03, "iron")
    rail = [polar(radius(BOTTOM + rise * i / SLICES, INNER_BOTTOM, INNER_TOP) - 0.1, START + math.tau * i / SLICES,
                  BOTTOM + rise * i / SLICES + 0.95) for i in range(TURNS * SLICES + 1)]
    m.tube(rail, 0.035, "brass", 6)
    m.cyl((0, 0, 0), COLUMN + 0.02, TOP + 1.0, "iron", 14)
    m.solid((0, (TOP + 1.0) / 2, 0), (0.5, TOP + 1.0, 0.5))
    ring(m, 0.0, INNER_BOTTOM + 0.1, BOTTOM - 0.1, BOTTOM, 0, math.tau, "stone", SIDES)
    m.solid((0, BOTTOM - 0.1, 0), (4.4, 0.2, 4.4))


def ground_floor(m):
    """The oil store under the stair."""
    y = BOTTOM
    for a, r in ((0.4, 2.55), (0.8, 2.5), (5.9, 2.5)):
        with m.at(polar(r, a, y)):
            m.lathe((0, 0, 0), [(0.0, 0.0), (0.24, 0.0), (0.3, 0.3), (0.28, 0.56), (0.23, 0.72), (0.0, 0.72)], "boards", 12)
            for h in (0.12, 0.6):
                m.cyl((0, h, 0), 0.285, 0.035, "iron", 12)
    for a, r, s in ((1.45, 2.55, 0.6), (1.8, 2.6, 0.45)):
        m.box(polar(r, a, y + s / 2), (s, s, s), "boards", 0.02, yaw=25, solid=True)
    for k in range(3):
        m.tube([polar(2.75, 2.15 + k * 0.05, y + 0.05 + 0.02 * k), polar(2.75, 2.45 + k * 0.05, y + 0.05 + 0.02 * k)], 0.035, "rope", 6)


def top(m):
    """The gallery with its railing, the lamp room and the dome."""
    end = START + math.tau * TURNS
    ring(m, LAMP_ROOM - 0.04, GALLERY, TOP - 0.16, TOP, 0, math.tau, "stonecap", SIDES)
    ring(m, 0.0, LAMP_ROOM - 0.04, TOP - 0.14, TOP - 0.003, end, end + LANDING, "boards", 9)
    ring(m, 2.45, 3.15, TOP - 0.45, TOP - 0.16, 0, math.tau, "lime", SIDES)
    for i in range(16):
        a = math.tau * (i + 0.5) / 16
        m.beam(polar(2.6, a, TOP - 1.0), polar(3.45, a, TOP - 0.22), 0.16, 0.2, "stonecap")
    # rail round the hole in the lamp room floor
    edge = end + LANDING
    for k in range(9):
        r = COLUMN + (LAMP_ROOM - 0.1 - COLUMN) * k / 8
        m.beam(polar(r, edge, TOP), polar(r, edge, TOP + 1.0), 0.03, 0.03, "iron")
    m.beam(polar(COLUMN, edge, TOP + 1.0), polar(LAMP_ROOM - 0.1, edge, TOP + 1.0), 0.06, 0.06, "brass")
    m.solid(polar((COLUMN + LAMP_ROOM) / 2, edge, TOP + 0.55), (LAMP_ROOM - COLUMN, 1.1, 0.08), yaw=-math.degrees(edge))
    for i in range(32):
        a = math.tau * i / 32
        m.beam(polar(GALLERY - 0.1, a, TOP), polar(GALLERY - 0.1, a, TOP + 1.08), 0.04, 0.04, "iron")
        b = math.tau * (i + 1) / 32
        m.solid(polar(GALLERY - 0.08, (a + b) / 2, TOP + 0.6), (GALLERY * math.tau / 32 + 0.05, 1.2, 0.1), yaw=90 - math.degrees((a + b) / 2))
    for h, thick in ((1.1, 0.045), (0.6, 0.02), (0.2, 0.02)):
        m.tube([polar(GALLERY - 0.1, math.tau * i / 48, TOP + h) for i in range(49)], thick, "iron", 7, False)
    lamp_room(m)


def lamp_room(m):
    door = START + LAMP_DOOR
    half = math.asin(0.58 / LAMP_ROOM)
    n = 14
    a0, span = door + half, math.tau - 2 * half
    for i in range(n + 1):
        a = a0 + span * i / n
        m.beam(polar(LAMP_ROOM, a, TOP), polar(LAMP_ROOM, a, TOP + 2.5), 0.07, 0.07, "iron")
        if i == n:
            break
        b = a0 + span * (i + 1) / n
        ring(m, LAMP_ROOM - 0.05, LAMP_ROOM + 0.05, TOP, TOP + 0.75, a, b, "lime_red")
        m.face([polar(LAMP_ROOM, a, TOP + 0.75), polar(LAMP_ROOM, b, TOP + 0.75), polar(LAMP_ROOM, b, TOP + 2.45), polar(LAMP_ROOM, a, TOP + 2.45)], "glass")
        m.beam(polar(LAMP_ROOM, a, TOP + 1.65), polar(LAMP_ROOM, b, TOP + 1.65), 0.03, 0.03, "iron")
        mid = (a + b) / 2
        m.solid(polar(LAMP_ROOM, mid, TOP + 1.25), (LAMP_ROOM * (b - a) + 0.04, 2.5, 0.1), yaw=90 - math.degrees(mid))
    ring(m, LAMP_ROOM - 0.1, LAMP_ROOM + 0.14, TOP + 2.45, TOP + 2.7, 0, math.tau, "iron", SIDES)
    # the dome, its knob and the vane
    m.lathe((0, TOP + 2.7, 0), [(2.62, -0.04), (2.6, 0.06), (2.2, 0.55), (1.55, 1.05), (0.75, 1.42), (0.3, 1.55), (0.3, 1.9), (0.44, 1.98), (0.42, 2.2), (0.0, 2.35)], "tin_red", 32)
    m.face([polar(LAMP_ROOM, math.tau * i / SIDES, TOP + 2.66) for i in range(SIDES)], "boards")
    m.tube([(0, TOP + 5.0, 0), (0, TOP + 5.9, 0)], 0.035, "iron", 8)
    m.tube([(-0.55, TOP + 5.6, 0), (0.55, TOP + 5.6, 0)], 0.02, "iron", 6)
    m.prism([(0.35, TOP + 5.45), (0.75, TOP + 5.6), (0.35, TOP + 5.75)], -0.012, 0.012, "brass")
    # the lens on its pedestal
    m.cyl((0, TOP + 1.0, 0), 0.5, 0.1, "brass", 20)
    m.lathe((0, TOP + 1.12, 0), [(0.3, 0.0), (0.46, 0.18), (0.5, 0.42), (0.46, 0.66), (0.3, 0.86), (0.0, 0.92)], "lantern_white", 20)
    for h in (0.14, 0.3, 0.54, 0.72):
        r = 0.5 if 0.2 < h < 0.6 else 0.45
        m.tube([polar(r, math.tau * i / 20, TOP + 1.12 + h) for i in range(21)], 0.022, "brass", 6, False)
    for i in range(10):
        a = math.tau * i / 10
        m.tube([polar(r, a, TOP + 1.12 + h) for r, h in ((0.33, 0.02), (0.49, 0.2), (0.52, 0.42), (0.48, 0.66), (0.33, 0.86))], 0.014, "brass", 5, False)
    m.lamp((0, TOP + 2.3, 0), 1.6, 9.0, True)


def telescope(m):
    with m.at((TELESCOPE[0], TOP, TELESCOPE[1])):
        for a in (0.3, 2.4, 4.5):
            m.tube([(0.28 * math.cos(a), 0.0, 0.28 * math.sin(a)), (0, 1.1, 0)], 0.022, "timber", 6)
        m.tube([(-0.32, 1.12, 0), (0.0, 1.2, 0), (0.42, 1.31, 0)], [0.04, 0.055, 0.075], "brass", 14)
        for x, r in ((0.4, 0.085), (-0.3, 0.048)):
            m.tube([(x, 1.13 + (x + 0.32) * 0.25, 0), (x + 0.04, 1.14 + (x + 0.32) * 0.25, 0)], r, "lacquer", 14)


def tower():
    m = Model("tower", "lighthouse", seed=3)
    tower_wall(m)
    for i, y in enumerate((3.4, 5.6, 7.9, 10.1, 12.4, 14.7)):
        slit(m, math.radians((20, 140, 260, 20, 140, 260)[i]), y)
    doorway(m)
    top(m)
    with m.inside():
        stair(m)
        ground_floor(m)
        telescope(m)
        for k in range(TURNS * 2):
            a = START + math.tau * (k * 0.5 + 0.4)
            y = 2.3 + (TOP - BOTTOM) / TURNS * (k * 0.5 - 0.1)
            at = polar(inner(y) - 0.18, a, y)
            hanging_lantern(m, at[0], at[1] + 0.3, at[2], "lantern_white", 0.6)
            m.lamp(polar(inner(y) - 0.7, a, y), 1.3, 5.0)
    return m


def hut():
    """The keeper's house: whitewashed walls, a red tin roof and one warm room."""
    w, d, h, floor = 6.4, 5.0, 2.7, 0.3
    m = Model("hut", "lighthouse", seed=4)
    m.box((0, floor / 2, 0), (w + 0.3, floor, d + 0.3), "stone", 0.04, solid=True)
    rectangle(m, w, d, h, "plaster", front=[(2.0, *DOOR), win(4.6, 1.3)], right=[win(2.5, 1.0)],
              back=[win(3.2, 1.0)], left=[win(1.5, 1.0)], y=floor)
    m.door("swing", "wood", (-w / 2 + 2.0, floor, d / 2), 0, -1.0)
    m.box((-1.2, floor / 2 - 0.02, d / 2 + 0.55), (1.6, floor - 0.06, 0.6), "stone", 0.04)
    m.ramp((-1.2, 0.0, d / 2 + 1.2), (-1.2, floor, d / 2 + 0.15), 1.6)
    ridge = floor + h + 1.5
    for side in (-1, 1):
        tin_slope(m, -w / 2 - 0.4, w / 2 + 0.4, (ridge, 0.0), (floor + h - 0.15, side * (d / 2 + 0.5)))
    m.tube([(-w / 2 - 0.42, ridge + 0.03, 0), (w / 2 + 0.42, ridge + 0.03, 0)], 0.08, "tin_rust", 10)
    for x in (-w / 2, w / 2):
        tri = [(x, floor + h, d / 2), (x, floor + h, -d / 2), (x, ridge - 0.1, 0)]
        m.face(tri if x > 0 else tri[::-1], "lime")
        m.beam((x * 1.01, floor + h, -d / 2), (x * 1.01, floor + h, d / 2), 0.12, 0.14)
    m.box((2.2, ridge - 0.1, -1.0), (0.55, 1.4, 0.55), "brick", 0.02)
    m.box((2.2, ridge + 0.65, -1.0), (0.7, 0.12, 0.7), "stonecap", 0.02)
    hanging_lantern(m, -0.2, floor + 2.2, d / 2 + 0.3, "lantern_white", 0.8, True)
    with m.inside():
        kit.boards_floor(m, -w / 2 + 0.07, -d / 2 + 0.07, w / 2 - 0.07, d / 2 - 0.07, floor + 0.002)
        m.box((0, floor + h - 0.02, 0), (w - 0.1, 0.03, d - 0.1), "boards", skip="Y", grain=0)
        for x in (-1.6, 0.0, 1.6):
            m.box((x, floor + h - 0.11, 0), (0.13, 0.16, d - 0.14), "timber", 0.012)
        fur.futon(m, (2.45, floor + 0.3, -1.35), 0, "cloth_indigo")
        m.box((2.45, floor + 0.15, -1.35), (1.1, 0.3, 2.1), "timber", 0.015, solid=True)
        fur.kitchen(m, (-1.55, floor, -d / 2 + 0.08))
        fur.shelf(m, (-w / 2 + 0.09, floor, 0.9), 90, 1.4)
        fur.tansu(m, (0.55, floor, -d / 2 + 0.08))
        fur.low_table(m, (1.55, floor, 1.2))
        for x, z in ((0.55, 1.2), (2.55, 1.3)):
            fur.cushion(m, (x, floor, z), x * 7, "cloth_red")
        fur.scroll(m, (w / 2 - 0.09, floor, 0.9), -90, "scroll_b")
        with m.at((-w / 2 + 0.08, floor + 1.55, -0.9), 90):
            m.box((0, 0, 0), (1.1, 0.75, 0.02), "cloth_white", 0.004)
            for k in range(5):
                m.box((-0.4 + k * 0.2, -0.2 + 0.12 * (k % 3), 0.013), (0.16, 0.11, 0.004), "cloth_green" if k % 2 else "cloth_indigo")
            m.box((0, 0.42, 0.01), (1.2, 0.05, 0.05), "timber", 0.008)
        pot(m, (-2.8, floor, 2.0), 1.1, "earth")
        m.box((1.55, floor + 0.39, 1.1), (0.34, 0.04, 0.26), "cloth_red", 0.008, yaw=20)
        m.lamp((0.2, floor + 2.2, 0.2), 0.9, 6.0)
    return m


def cape():
    """Rocks round the headland and the paths over it."""
    m = Model("cape", "lighthouse", seed=21)
    for i in range(46):
        a = math.tau * i / 46 + m.rng.uniform(-0.05, 0.05)
        if abs(a - math.pi) < 0.75:
            continue
        r = m.rng.uniform(17.5, 23.0)
        x, z = r * math.cos(a), r * math.sin(a)
        s = m.rng.uniform(0.7, 2.6)
        y = ground_height(x, z, "lighthouse")
        m.rock((x, y + s * 0.12, z), (s * 1.3, s * 0.9, s), "rock", 2 if s > 1.6 else 1, 0.26)
        if s > 1.2:
            m.solid((x, y + s * 0.2, z), (s, s * 0.8, s * 0.8), yaw=m.rng.uniform(0, 90))
        for _ in range(2):
            dx, dz = m.rng.uniform(-1.8, 1.8), m.rng.uniform(-1.8, 1.8)
            m.rock((x + dx, ground_height(x + dx, z + dz, "lighthouse") + 0.08, z + dz), (0.5, 0.3, 0.45), "rock", 0, 0.3)
    path(m, [(-25.0, -5.0), (-17.0, -3.0), (-10.0, -0.6), (-5.0, 0.0)], "lighthouse", 1.5)
    path(m, [(-10.0, -0.6), (-11.2, -4.6)], "lighthouse", 1.1)
    # a bench that looks out to sea, and a flag pole
    for x, z in ((6.5, -6.0), (8.0, 5.0)):
        with m.at((x, 0, z), 90):
            m.box((0, 0.45, 0), (1.7, 0.08, 0.45), "boards", 0.012, grain=0, solid=True)
            m.box((0, 0.82, -0.22), (1.7, 0.3, 0.05), "boards", 0.012, grain=0)
            for s in (-0.7, 0.7):
                m.box((s, 0.22, 0), (0.12, 0.44, 0.4), "stone", 0.02)
    m.tube([(-9.0, 0.0, 6.0), (-9.0, 7.0, 6.0)], [0.09, 0.05], "lime", 10)
    m.solid((-9.0, 1.5, 6.0), (0.2, 3.0, 0.2))
    m.grid([[(-9.0 + k * 0.28, 6.9 - 0.03 * k, 6.0 + 0.1 * math.sin(k * 1.3)) for k in range(7)],
            [(-9.0 + k * 0.28, 6.0 - 0.03 * k, 6.0 + 0.1 * math.sin(k * 1.3)) for k in range(7)]], "cloth_red", smooth=True)
    return m


tower().save()
hut().save()
cape().save(ground=False)
