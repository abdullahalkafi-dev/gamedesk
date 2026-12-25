"""The army truck and the helicopter under repair. Both look to +z."""
import math

from mathutils import Vector

from camp_things import *
from camp_outdoor import wheel


def loft(m, sections, mat, sides=20, power=0.75, ends=True):
    """A body through rounded cross sections (z, half width, bottom, top)."""
    rows = []
    for z, w, y0, y1 in sections:
        cy, h = (y0 + y1) / 2, (y1 - y0) / 2
        row = []
        for i in range(sides + 1):
            a = math.tau * (i % sides) / sides
            c, s = math.cos(a), math.sin(a)
            row.append((math.copysign(abs(c) ** power, c) * w, cy + math.copysign(abs(s) ** power, s) * h, z))
        rows.append(row)
    m.grid(rows, mat, smooth=True, flip=True)
    if ends:
        m.face(rows[0][:-1][::-1], mat)
        m.face(rows[-1][:-1], mat)


def panel(m, points, mat):
    m.face(points, mat)


# ---------------------------------------------------------------- truck
def truck(m):
    """A six wheeled cargo truck with a canvas roof, 7.4 m long."""
    for x in (-1.04, 1.04):
        for z in (2.35, -1.35, -2.65):
            wheel(m, (x, 0.56, z), 0.56, 0.38, "rubber", "paint_olive")
    for x in (-0.5, 0.5):
        m.box((x, 0.82, -0.2), (0.14, 0.24, 6.8), "metal_dark", 0.02)
    for z in (2.35, -1.35, -2.65):
        m.tube([(-0.9, 0.56, z), (0.9, 0.56, z)], 0.09, "metal_dark", 8)
    # bonnet with its grille, mudguards and bumper
    loft(m, [(2.0, 0.78, 0.95, 1.85), (3.2, 0.7, 0.95, 1.72), (3.45, 0.66, 1.0, 1.66)], "paint_olive", 24, 0.3)
    m.box((0, 1.33, 3.47), (1.0, 0.55, 0.06), "black", 0.015)
    for k in range(9):
        m.box((-0.44 + k * 0.11, 1.33, 3.51), (0.035, 0.55, 0.03), "paint_olive", 0.008)
    for s in (-1, 1):
        rows = []
        for j in range(9):
            a = math.radians(-10 + 200 * j / 8)
            y, z = 0.56 + math.sin(a) * 0.72, 2.35 + math.cos(a) * 0.72
            rows.append([(s * 0.76, y, z), (s * 1.27, y, z)])
        m.grid(rows, "paint_olive", smooth=True, flip=s < 0)
        m.grid(rows, "paint_olive", smooth=True, flip=s > 0)
        with m.at((s * 0.95, 1.38, 3.2)):
            with m.at((0, 0, 0), 0, 90):
                m.cyl((0, 0, 0), 0.14, 0.12, "paint_olive", 14)
                m.cyl((0, 0.125, 0), 0.11, 0.015, "glass", 14)
        m.box((s * 1.2, 1.02, 2.0), (0.34, 0.05, 0.75), "metal_dark", 0.01)
    m.box((0, 0.82, 3.68), (2.4, 0.26, 0.22), "metal_dark", 0.05)
    for x in (-0.75, 0.75):
        m.tube([(x - 0.08, 0.82, 3.8), (x - 0.06, 0.82, 3.9), (x + 0.06, 0.82, 3.9), (x + 0.08, 0.82, 3.8)], 0.025, "metal_dark", 7)
    m.sign((0, 0.83, 3.8), 0.52, 0.2, RECTS["number"], board=False)
    # cab
    cab = [(0.75, 1.1), (2.0, 1.1), (2.0, 2.05), (1.82, 2.75), (0.75, 2.82)]
    for i in range(len(cab)):
        (z0, y0), (z1, y1) = cab[i], cab[(i + 1) % len(cab)]
        if i == 0:
            continue
        m.face([(-1.15, y0, z0), (1.15, y0, z0), (1.15, y1, z1), (-1.15, y1, z1)], "paint_olive")
    m.face([(-1.15, y, z) for z, y in cab][::-1], "paint_olive")
    m.face([(1.15, y, z) for z, y in cab], "paint_olive")
    m.face([(-1.15, 1.1, 2.0), (-1.15, 1.1, 0.75), (1.15, 1.1, 0.75), (1.15, 1.1, 2.0)], "metal_dark")
    # windscreen in two panes, side windows, doors
    for s in (-1, 1):
        m.face([(s * 0.06, 2.12, 2.0), (s * 1.02, 2.12, 2.0), (s * 1.02, 2.66, 1.862), (s * 0.06, 2.66, 1.862)][::s], "glass")
        for x in (s * 0.05, s * 1.04):
            m.beam((x, 2.09, 2.015), (x, 2.69, 1.86), 0.06, 0.035, "paint_olive")
        for y, z in ((2.09, 2.015), (2.69, 1.86)):
            m.beam((s * 0.03, y, z), (s * 1.06, y, z), 0.035, 0.055, "paint_olive")
        x = s * 1.158
        pane = [(x, 2.0, 1.05), (x, 2.0, 1.85), (x, 2.58, 1.73), (x, 2.58, 1.05)]
        m.face(pane if s < 0 else pane[::-1], "glass")
        for y0, y1, z0, z1 in ((1.2, 1.2, 0.95, 1.95), (2.64, 2.64, 0.95, 1.76), (1.2, 2.64, 0.95, 0.95), (1.2, 1.95, 1.95, 1.95), (1.95, 2.64, 1.95, 1.76)):
            m.tube([(x, y0, z0), (x, y1, z1)], 0.012, "black", 4, False)
        m.box((s * 1.17, 1.82, 1.15), (0.03, 0.04, 0.16), "metal_dark", 0.006)
        m.tube([(s * 1.15, 2.1, 1.95), (s * 1.42, 2.15, 2.05), (s * 1.42, 2.45, 2.05)], 0.015, "metal_dark", 5)
        m.box((s * 1.44, 2.42, 2.05), (0.06, 0.34, 0.2), "metal_dark", 0.02)
    m.cyl((-0.9, 2.82, 0.9), 0.05, 0.18, "metal_dark", 8)
    m.tube([(1.0, 1.0, 0.7), (1.0, 3.0, 0.62)], 0.09, "rust", 10)
    m.tube([(1.22, 0.72, 0.9), (1.22, 0.72, 0.1)], 0.3, "paint_olive", 18)
    with m.at((-1.22, 1.45, 0.45), 90, 90):
        wheel(m, (0, 0, 0), 0.5, 0.3, "rubber", "paint_olive")
    # cargo bed
    m.box((0, 1.18, -1.55), (2.44, 0.1, 4.3), "planks", 0.015)
    for s in (-1, 1):
        for k in range(3):
            m.box((s * 1.2, 1.36 + k * 0.23, -1.55), (0.06, 0.2, 4.3), "paint_olive", 0.012)
        for z in (-3.66, -2.3, -0.9, 0.52):
            m.box((s * 1.245, 1.6, z), (0.05, 0.82, 0.09), "metal_dark", 0.008)
        m.box((s * 0.85, 1.55, -1.55), (0.42, 0.07, 4.0), "planks", 0.012)
        m.box((s * 1.0, 0.95, -3.78), (0.25, 0.14, 0.06), "paint_red", 0.02)
    for k in range(3):
        m.box((0, 1.36 + k * 0.23, 0.58), (2.4, 0.2, 0.06), "paint_olive", 0.012)
    m.box((0, 1.36, -3.72), (2.4, 0.2, 0.06), "paint_olive", 0.012)
    m.sign((0, 1.36, -3.76), 0.52, 0.2, RECTS["number"], 180, board=False)
    # canvas on hoops, sagging between them
    profile = [(-1.22, 1.85), (-1.24, 2.45), (-1.05, 2.92), (-0.55, 3.14), (0, 3.2), (0.55, 3.14), (1.05, 2.92), (1.24, 2.45), (1.22, 1.85)]
    rows = []
    for k in range(17):
        z = -3.68 + 4.22 * k / 16
        sag = 0.0 if k % 4 == 0 else 0.05 if k % 2 == 0 else 0.035
        rows.append([(x * (1 - sag * 0.4), y - (sag if y > 2.5 else 0), z) for x, y in profile])
    m.grid(rows, "canvas", smooth=True)
    for k in range(0, 17, 4):
        m.tube(rows[k], 0.022, "metal_dark", 5, False)
    front = [(x, y, 0.54) for x, y in profile]
    m.face(front, "canvas")
    m.solid((0, 1.2, 2.6), (2.1, 1.5, 2.0))
    m.solid((0, 1.9, 1.35), (2.35, 1.9, 1.3))
    m.solid((0, 2.15, -1.55), (2.5, 2.2, 4.3))
    m.solid((0, 0.65, -0.3), (2.3, 0.9, 6.9))


# ---------------------------------------------------------------- helicopter
def helicopter(m):
    """An old utility helicopter in the workshop: engine cover off, one blade on trestles."""
    paint = "paint_heli"
    loft(m, [(3.35, 0.12, 1.05, 1.35), (3.05, 0.62, 0.82, 1.75), (2.4, 0.95, 0.66, 2.25), (1.5, 1.08, 0.6, 2.48),
             (0.0, 1.12, 0.6, 2.55), (-1.3, 1.05, 0.66, 2.5), (-2.2, 0.62, 1.15, 2.35), (-2.9, 0.34, 1.55, 2.2)], paint, 28, 0.62)
    # windows, a touch proud of the skin
    for s in (-1, 1):
        m.face([(s * 0.08, 1.62, 3.075), (s * 0.55, 1.6, 2.93), (s * 0.68, 2.08, 2.5), (s * 0.08, 2.17, 2.56)][::s], "glass")
        for z0, z1, w in ((1.25, 2.05, 1.075), (0.1, 0.85, 1.14), (-0.95, -0.2, 1.125)):
            pane = [(s * w, 1.45, z0), (s * w, 1.45, z1), (s * (w - 0.08), 2.05, z1), (s * (w - 0.08), 2.05, z0)]
            m.face(pane[::-1] if s > 0 else pane, "glass")
            for a, b in zip(pane, pane[1:] + pane[:1]):
                m.tube([a, b], 0.022, "black", 4, False)
    # tail boom, fins and tail rotor
    loft(m, [(-2.9, 0.33, 1.56, 2.2), (-4.6, 0.22, 1.72, 2.18), (-6.6, 0.13, 1.92, 2.18)], paint, 16, 0.85)
    m.face([(0, 2.1, -5.9), (0, 3.45, -6.75), (0, 3.45, -7.1), (0, 1.95, -6.75)], paint)
    m.face([(0, 1.95, -6.75), (0, 3.45, -7.1), (0, 3.45, -6.75), (0, 2.1, -5.9)], paint)
    for s in (-1, 1):
        fin = [(s * 0.15, 1.98, -4.9), (s * 1.3, 1.98, -5.05), (s * 1.3, 1.98, -5.45), (s * 0.15, 1.98, -5.5)]
        m.face(fin, paint)
        m.face(fin[::-1], paint)
    m.tube([(0.02, 2.9, -6.75), (0.3, 2.9, -6.75)], 0.06, "metal_dark", 8)
    for k in range(2):
        with m.at((0.28, 2.9, -6.75), 0, 25 + 180 * k):
            m.box((0, 0.55, 0), (0.025, 0.95, 0.16), "metal_dark", 0.008)
            m.box((0, 1.0, 0), (0.028, 0.12, 0.165), "paint_yellow")
    # skids
    for s in (-1, 1):
        m.tube([(s * 1.25, 0.34, 2.6), (s * 1.3, 0.14, 2.2), (s * 1.3, 0.1, -1.4), (s * 1.3, 0.14, -1.9)], 0.055, "metal_dark", 9)
        for z in (1.3, -0.7):
            m.tube([(s * 1.3, 0.1, z), (s * 0.95, 0.62, z), (s * 0.5, 0.78, z)], 0.05, "metal_dark", 8)
    # engine deck, open: the turbine shows
    for x in (-0.55, 0.55):
        m.box((x, 2.62, -0.95), (0.05, 0.42, 1.5), paint, 0.012)
    m.tube([(0, 2.72, -1.75), (0, 2.72, -0.35)], 0.27, "steel", 18)
    for z in (-1.6, -1.25, -0.9, -0.55):
        m.tube([(0, 2.72, z), (0, 2.72, z + 0.07)], 0.31, "rust", 18)
    m.tube([(0, 2.72, -1.75), (0, 2.85, -2.3)], [0.22, 0.17], "rust", 14)
    for k, mat in enumerate(("black", "paint_red", "black", "brass")):
        m.tube([(-0.4 + k * 0.26, 2.5, -1.5), (-0.3 + k * 0.2, 3.05, -1.1 + k * 0.1), (-0.1 + k * 0.1, 2.9, -0.45)], 0.018, mat, 5)
    loft(m, [(-0.3, 0.5, 2.45, 2.95), (0.9, 0.55, 2.4, 3.0), (1.6, 0.35, 2.4, 2.65)], paint, 16, 0.6)
    # mast and rotor head; one blade fitted, one on trestles
    m.tube([(0, 2.9, 0.15), (0, 3.55, 0.15)], 0.1, "steel", 12)
    m.tube([(-0.45, 3.5, 0.15), (0.45, 3.5, 0.15)], 0.08, "metal_dark", 10)
    m.tube([(0, 3.66, -0.5), (0, 3.66, 0.8)], 0.025, "metal_dark", 6)
    with m.at((0, 3.5, 0.15), 118):
        m.box((0, -0.02, 3.6), (0.4, 0.045, 6.4), "metal_dark", 0.012)
        m.box((0, -0.02, 6.6), (0.41, 0.05, 0.4), "paint_yellow", 0.01)
    with m.at((3.4, 0, 0.2), 4):
        m.box((0, 0.86, 0), (0.4, 0.045, 6.4), "metal_dark", 0.012)
        for z in (-2.3, 2.3):
            for x in (-0.3, 0.3):
                m.beam((x * 1.6, 0, z), (x * 0.4, 0.8, z), 0.06, 0.06, "wood")
            m.box((0, 0.82, z), (0.7, 0.05, 0.1), "wood", 0.01)
    # the cover that was taken off, a ladder and a tool trolley
    with m.at((-2.3, 0.04, -1.9), 25, -8):
        loft(m, [(-0.7, 0.42, 0, 0.22), (0.7, 0.5, 0, 0.26)], paint, 14, 0.6)
    for s in (-1, 1):
        m.tube([(-1.95, 0, -0.95 + s * 0.3), (-1.3, 2.55, -0.95 + s * 0.25)], 0.028, "paint_yellow", 6)
    for k in range(1, 9):
        t = k / 9
        m.tube([(-1.95 + 0.65 * t, 2.55 * t, -1.23), (-1.95 + 0.65 * t, 2.55 * t, -0.67)], 0.016, "paint_yellow", 5)
    m.box((2.1, 0.7, 2.4), (0.95, 0.06, 0.55), "paint_red", 0.012)
    m.box((2.1, 0.25, 2.4), (0.95, 0.04, 0.55), "paint_red", 0.012)
    for x in (1.66, 2.54):
        for z in (2.16, 2.64):
            m.box((x, 0.4, z), (0.035, 0.66, 0.035), "metal_dark")
            m.cyl((x, 0, z), 0.05, 0.08, "black", 8)
    for k in range(7):
        m.box((1.8 + k * 0.1, 0.745, 2.4), (0.035, 0.025, 0.32), "steel", 0.006)
    m.sign((1.02, 1.3, -2.15), 0.55, 0.3, RECTS["number"], 74, board=False)
    m.solid((0, 1.6, 0.6), (2.2, 2.2, 5.2))
    m.solid((0, 1.95, -4.6), (0.6, 0.7, 4.6))
    m.solid((3.4, 0.5, 0.2), (0.7, 1.0, 5.0))
    m.solid((2.1, 0.4, 2.4), (1.0, 0.8, 0.6))
