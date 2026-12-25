"""Parts that the shared house and the lighthouse build with, beside the Japanese kit."""
import json
import math

import numpy as np

import japan_kit as kit
from japan_lib import ISLAND, Model, vec

DOOR = (kit.DOOR_W, 0.0, kit.DOOR_H, "door")


class Building(Model):
    """A model whose timbers out of reach get no bevels, which saves most of their triangles."""

    def box(self, centre, size, mat, bevel=0.0, *args, **more):
        high = (self.matrix @ vec(centre)).y > 2.4
        super().box(centre, size, mat, 0.0 if high else bevel, *args, **more)


def path(m, points, zone, width=1.3):
    """Irregular flat stepping stones that follow the ground."""
    for (ax, az), (bx, bz) in zip(points, points[1:]):
        count = max(1, int(math.dist((ax, az), (bx, bz)) / 0.62))
        for i in range(count):
            t = (i + 0.5) / count
            x, z = ax + (bx - ax) * t + m.rng.uniform(-0.1, 0.1), az + (bz - az) * t + m.rng.uniform(-0.05, 0.05)
            m.rock((x, ground_height(x, z, zone) + 0.005, z), (width * m.rng.uniform(0.6, 0.85), 0.1, m.rng.uniform(0.45, 0.62)),
                   "stonecap", 1, 0.16)


def south(m, x0, x1, z, y, h, style, holes):
    kit.wall(m, (x0, z), (x1, z), y, h, style, [(x - x0, *rest) for x, *rest in holes], True)


def north(m, x0, x1, z, y, h, style, holes):
    kit.wall(m, (x1, z), (x0, z), y, h, style, [(x1 - x, *rest) for x, *rest in holes], True)


def east(m, z0, z1, x, y, h, style, holes):
    kit.wall(m, (x, z1), (x, z0), y, h, style, [(z1 - z, *rest) for z, *rest in holes], True)


def west(m, z0, z1, x, y, h, style, holes):
    kit.wall(m, (x, z0), (x, z1), y, h, style, [(z - z0, *rest) for z, *rest in holes], True)


def win(at, width=1.3, sill=0.9, head=2.05):
    return (at, width, sill, head, "window")


def gap(at, width, head=kit.DOOR_H):
    return (at, width, 0.0, head, "open")


def kantha(m, pos, size, mat, yaw=0.0):
    """A stitched quilt or runner with a border and rows of running stitches."""
    w, d = size
    with m.at(pos, yaw):
        m.box((0, 0.006, 0), (w, 0.012, d), "cloth_white", 0.004, skip="y")
        m.box((0, 0.014, 0), (w - 0.12, 0.004, d - 0.12), mat, skip="y")
        for i in range(1, 6):
            z = -d / 2 + d * i / 6
            m.box((0, 0.0175, z), (w - 0.24, 0.002, 0.018), "kantha_yellow" if i % 2 else "cloth_white", skip="yxX")
        for x, z in ((-w / 4, -d / 4), (w / 4, d / 4), (0, 0)):
            m.box((x, 0.019, z), (0.16, 0.002, 0.16), "kantha_green", yaw=45, skip="y")


def pot(m, pos, size=1.0, mat="brass"):
    """A kolshi: the round-bellied water pot."""
    with m.at(pos, scale=size):
        m.lathe((0, 0, 0), [(0.0, 0.0), (0.09, 0.0), (0.17, 0.09), (0.18, 0.17), (0.12, 0.27), (0.06, 0.31),
                            (0.065, 0.35), (0.095, 0.37), (0.08, 0.375)], mat, 14)


def shika(m, pos, ceiling):
    """A pot hung from the roof in a rope net."""
    x, y, z = pos
    pot(m, (x, y, z), 0.75, "earth")
    for k in range(4):
        a = k * math.pi / 2
        out = (x + 0.14 * math.cos(a), y + 0.12, z + 0.14 * math.sin(a))
        m.tube([(x, y - 0.03, z), out, (x, y + 0.6, z)], 0.006, "rope", 4, False)
    m.tube([(x, y + 0.6, z), (x, ceiling, z)], 0.008, "rope", 4, False)


def tin_slope(m, x0, x1, top, eave, mat="tin_red"):
    """Corrugated sheets from the line at `top` (y, z) down to `eave`."""
    n = max(2, round((x1 - x0) / 0.075))
    xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
    wave = [0.022 * (i % 2) for i in range(n + 1)]
    rows = []
    for t in (0.0, 0.34, 0.67, 1.0):
        y, z = top[0] + (eave[0] - top[0]) * t, top[1] + (eave[1] - top[1]) * t
        rows.append([(x, y + w, z) for x, w in zip(xs, wave)])
    flip = eave[1] < top[1]
    m.grid(rows, mat, smooth=False, flip=flip)
    m.grid([[(x, y - 0.012, z) for x, y, z in row] for row in rows], "tin_rust", smooth=False, flip=not flip)


def ground_height(x, z, zone):
    """Height of the island's ground at (x, z) of a zone, seen from the zone's own height."""
    heights = np.fromfile(ISLAND / "world/terrain/height.r32", "<f4").reshape(1025, 1025)
    at = json.loads((ISLAND / "world/layout.json").read_text())["zones"][zone]
    u, v = (x + at["pos"][0] + 1024) / 2, (z + at["pos"][1] + 1024) / 2
    i, j = int(u), int(v)
    a, b = u - i, v - j
    top = heights[j, i] * (1 - a) + heights[j, i + 1] * a
    low = heights[j + 1, i] * (1 - a) + heights[j + 1, i + 1] * a
    return float(top * (1 - b) + low * b) - at["y"]
