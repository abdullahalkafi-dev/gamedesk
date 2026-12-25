"""The building kit of the military camp: walls with openings, floors, stairs, roofs and the data the game needs.

Coordinates are Godot's (x right, y up, z to the front, metres). Every model stands on its own origin.
"""
import math

from mathutils import Vector

import japan_lib
from japan_lib import Model, vec

japan_lib.CELL = 1.25
japan_lib.AO_RAYS = 16
japan_lib.GRAIN.update({"wood": "v", "planks": "u", "crate_wood": "u"})
japan_lib.MOSSY.update({"concrete": 0.25, "sandbag": 0.15, "rock": 0.6})
japan_lib.CLEAN.update({"win_lit", "glass", "lamp_glow", "red_glow", "mesh", "coil", "camo", "signs", "flag",
                        "screen", "beam_glow", "water", "weed"})

DOOR_W = 1.3
DOOR_H = 2.25


def along(a, b):
    """Length, yaw and unit direction of the line a -> b on the ground; with that yaw local +x runs along it."""
    dx, dz = b[0] - a[0], b[1] - a[1]
    length = math.hypot(dx, dz)
    return length, math.degrees(math.atan2(-dz, dx)), (dx / length, dz / length)


class Camp(Model):
    def __init__(self, name, seed=1):
        super().__init__(name, "camp", seed)
        self.extra.update({"markers": [], "props": [], "lamps": [], "doors": [], "hulls": []})

    # ---- game data ----
    def marker(self, name, pos, yaw=0.0):
        self.extra["markers"].append({"name": name, "pos": self.point(pos), "yaw": self.yaw(yaw)})

    def prop(self, kind, pos, yaw=0.0, scale=1.0, inside=None):
        inside = self.group == "inner" if inside is None else inside
        self.extra["props"].append({"kind": kind, "pos": self.point(pos), "yaw": self.yaw(yaw), "scale": scale, "inside": inside})

    def lamp(self, pos, energy=1.0, reach=6.0, kind="in", colour=None):
        self.extra["lamps"].append({"pos": self.point(pos), "energy": energy, "range": reach, "kind": kind,
                                    "colour": colour or [1.0, 0.82, 0.6]})

    def door(self, leaf, hinge, yaw=0.0, angle=100.0):
        self.extra["doors"].append({"leaf": leaf, "pos": self.point(hinge), "yaw": self.yaw(yaw), "angle": angle})

    def hull(self, points):
        """A convex solid through the given points, for slopes and mounds."""
        self.extra["hulls"].append([self.point(p) for p in points])

    def quad(self, a, b, c, d, mat, rect=None):
        """A flat picture: a bottom left, b bottom right, c top right, d top left; `rect` is (u0, v0, u1, v1)."""
        u0, v0, u1, v1 = rect or (0, 0, 1, 1)
        self.face([a, b, c, d], mat, [(u0, v1), (u1, v1), (u1, v0), (u0, v0)])

    def sign(self, centre, width, height, rect, yaw=0.0, mat="signs", board=True):
        with self.at(centre, yaw):
            if board:
                self.box((0, 0, -0.02), (width + 0.06, height + 0.06, 0.03), "metal_dark", skip="Z")
            w, h = width / 2, height / 2
            self.quad((-w, -h, 0.001), (w, -h, 0.001), (w, h, 0.001), (-w, h, 0.001), mat, rect)

    def solid_line(self, a, b, height, thick, base=0.0):
        length, yaw, _ = along(a, b)
        self.solid(((a[0] + b[0]) / 2, base + height / 2, (a[1] + b[1]) / 2), (length, height, thick), yaw)

    # ---- walls ----
    def wall(self, a, b, height, mat, inner="plaster_in", base=0.0, thick=0.26, openings=(), solid=True):
        """A wall from a to b (x, z). Its outside is to the local +z: walk round a house counter-clockwise on a map.

        openings: (distance along the wall to the middle, width, bottom, top, kind); kind is
        door_wood, door_steel, open, window, slit or bars.
        """
        length, yaw, _ = along(a, b)
        with self.at((a[0], base, a[1]), yaw):
            cuts = sorted(openings, key=lambda o: o[0])
            start = 0.0
            for u, w, y0, y1, kind in cuts:
                self._piece(start, u - w / 2, 0, height, thick, mat, inner, solid)
                if y0 > 0.01:
                    self._piece(u - w / 2, u + w / 2, 0, y0, thick, mat, inner, solid)
                if y1 < height - 0.01:
                    self._piece(u - w / 2, u + w / 2, y1, height, thick, mat, inner, solid)
                self._opening(u, w, y0, y1, kind, thick, solid)
                start = u + w / 2
            self._piece(start, length, 0, height, thick, mat, inner, solid)

    def _piece(self, x0, x1, y0, y1, thick, mat, inner, solid):
        if x1 - x0 < 0.02 or y1 - y0 < 0.02:
            return
        size = (x1 - x0, y1 - y0, thick / 2)
        centre = ((x0 + x1) / 2, (y0 + y1) / 2)
        self.box((*centre, thick / 4), size, mat, skip="z")
        self.box((*centre, -thick / 4), size, inner, skip="Z")
        if solid:
            self.solid((*centre, 0), (size[0], size[1], thick))

    def _opening(self, u, w, y0, y1, kind, t, solid):
        frame = "metal_dark" if kind in ("door_steel", "slit", "bars") else "wood"
        mid, h = (y0 + y1) / 2, y1 - y0
        for side in (-1, 1):
            self.box((u + side * (w / 2 - 0.03), mid, 0), (0.07, h, t + 0.06), frame, 0.008)
        self.box((u, y1 - 0.035, 0), (w, 0.07, t + 0.06), frame, 0.008)
        self.box((u, y1 + 0.09, t / 2 + 0.03), (w + 0.3, 0.14, 0.08), "concrete", 0.01)
        if kind.startswith("door"):
            self.door(kind, (u - DOOR_W / 2, y0, -0.02))
            return
        if kind == "open":
            return
        self.box((u, y0 + 0.02, t / 2), (w + 0.2, 0.06, 0.18), "concrete", 0.012)
        if kind == "slit":
            self.box((u, mid, -t * 0.2), (w, h, 0.02), "black")
        elif kind == "bars":
            x = u - w / 2 + 0.16
            while x < u + w / 2 - 0.1:
                self.cyl((x, y0, 0), 0.016, h, "metal_dark", 6)
                x += 0.16
        else:
            self.box((u, mid, -0.02), (w - 0.1, h - 0.07, 0.015), "win_lit")
            self.box((u, mid, 0.0), (0.055, h, 0.05), frame, 0.006)
            self.box((u, y0 + h * 0.62, 0.0), (w, 0.05, 0.05), frame, 0.006)
            self.box((u, y0 + 0.05, 0.0), (w, 0.07, 0.07), frame, 0.006)
        if solid:
            self.solid((u, mid, 0), (w, h, 0.08))

    # ---- floors, stairs, roofs ----
    def slab(self, x0, x1, z0, z1, top, mat="floor", thick=0.2, under="plaster_in", holes=(), solid=True):
        """A floor with rectangular holes (x0, x1, z0, z1) for stairs."""
        xs = sorted({x0, x1, *(v for h in holes for v in h[:2])})
        zs = sorted({z0, z1, *(v for h in holes for v in h[2:])})
        for i in range(len(xs) - 1):
            for j in range(len(zs) - 1):
                cx, cz = (xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2
                if not (x0 < cx < x1 and z0 < cz < z1) or any(h[0] < cx < h[1] and h[2] < cz < h[3] for h in holes):
                    continue
                size = (xs[i + 1] - xs[i], thick / 2, zs[j + 1] - zs[j])
                self.box((cx, top - thick / 4, cz), size, mat, skip="y")
                self.box((cx, top - thick * 0.75, cz), size, under, skip="Y")
                if solid:
                    self.solid((cx, top - thick / 2, cz), (size[0], thick, size[2]))

    def stairs(self, low, high, width, mat="concrete_floor", rails=(True, True), solid_under=False, step=0.19):
        """From the middle of the lowest edge to the middle of the top edge: steps to see, a slope to walk on."""
        low, high = vec(low), vec(high)
        d = high - low
        run = math.hypot(d.x, d.z)
        yaw = math.degrees(math.atan2(d.x, d.z))
        n = max(2, round(d.y / step))
        self.ramp(low, high, width)
        with self.at(low, yaw):
            for i in range(n):
                top = d.y * (i + 1) / n
                tall = top if solid_under else d.y / n + 0.04
                self.box((0, top - tall / 2 - 0.01, run * (i + 0.5) / n), (width, tall, run / n + 0.03), mat, 0.012)
            for side, on in zip((-1, 1), rails):
                x = side * (width / 2 + 0.02)
                if not solid_under:
                    self.beam((x, -0.12, 0), (x, d.y - 0.12, run), 0.06, 0.24, "metal_dark")
                if not on:
                    continue
                for k in range(int(run / 1.2) + 1):
                    t = min(1.0, k * 1.2 / run)
                    self.cyl((x, d.y * t, run * t), 0.022, 1.0, "metal_dark", 6)
                self.tube([(x, 1.0, 0), (x, d.y + 1.0, run)], 0.03, "metal_dark", 6)

    def rail(self, a, b, base, height=1.05, mat="metal_dark"):
        length, yaw, d = along(a, b)
        count = max(1, round(length / 1.4))
        for i in range(count + 1):
            t = i / count
            self.cyl((a[0] + (b[0] - a[0]) * t, base, a[1] + (b[1] - a[1]) * t), 0.025, height, mat, 6)
        for y in (0.55, height):
            self.tube([(a[0], base + y, a[1]), (b[0], base + y, b[1])], 0.03, mat, 6)
        self.solid_line(a, b, height, 0.08, base)

    def gable_roof(self, x0, x1, z0, z1, eave, rise, mat="roof", over=0.45, gable="corrugated"):
        """A pitched tin roof with its ridge along x."""
        cz, half = (z0 + z1) / 2, (z1 - z0) / 2
        slope = math.atan2(rise, half)
        reach = half + over
        low = eave - over * math.tan(slope)
        for side in (-1, 1):
            a = [(x0 - over, low, cz + side * reach), (x1 + over, low, cz + side * reach),
                 (x1 + over, eave + rise, cz), (x0 - over, eave + rise, cz)]
            if side < 0:
                a = [a[1], a[0], a[3], a[2]]
            steps = max(2, int((x1 - x0) / 2.5))
            length = math.hypot(reach, eave + rise - low)
            for k in range(steps):
                t0, t1 = k / steps, (k + 1) / steps
                pts = [vec(a[0]).lerp(vec(a[1]), t0), vec(a[0]).lerp(vec(a[1]), t1),
                       vec(a[3]).lerp(vec(a[2]), t1), vec(a[3]).lerp(vec(a[2]), t0)]
                across = (x1 - x0 + 2 * over) / steps
                uv = [(t0 * steps * across, length), (t1 * steps * across, length), (t1 * steps * across, 0), (t0 * steps * across, 0)]
                self.face(pts, mat, uv)
                self.face([p - Vector((0, 0.05, 0)) for p in pts][::-1], "roof_under", uv[::-1])
            # raised seams of the sheets, the board at the eave and the purlins under it
            x = x0 - over
            while x <= x1 + over:
                self.beam((x, low + 0.03, cz + side * reach), (x, eave + rise + 0.03, cz), 0.05, 0.035, mat)
                x += 0.7
            self.beam((x0 - over, low - 0.06, cz + side * reach), (x1 + over, low - 0.06, cz + side * reach), 0.06, 0.16, "metal_dark")
            for t in (0.35, 0.7):
                y, z = low + (eave + rise - low) * t - 0.11, cz + side * reach * (1 - t)
                self.beam((x0 - over, y, z), (x1 + over, y, z), 0.08, 0.1, "wood")
            mid = ((x0 + x1) / 2, (low + eave + rise) / 2, cz + side * reach / 2)
            self.solid(mid, (x1 - x0 + 2 * over, 0.1, length), 0.0, math.degrees(slope) * side)
        self.tube([(x0 - over, eave + rise + 0.05, cz), (x1 + over, eave + rise + 0.05, cz)], 0.11, "metal_dark", 8)
        for x, turn in ((x0, -1), (x1, 1)):
            tri = [(x, eave, z0), (x, eave, z1), (x, eave + rise, cz)]
            if turn > 0:
                tri = [tri[1], tri[0], tri[2]]
            self.face(tri, gable)
            self.face(tri[::-1], "plaster_in")

    def flat_roof(self, x0, x1, z0, z1, top, parapet=0.95, holes=(), mat="concrete", gaps=()):
        """A concrete roof to stand on, with a wall round it."""
        self.slab(x0 - 0.2, x1 + 0.2, z0 - 0.2, z1 + 0.2, top, "roof_flat", 0.26, holes=holes)
        for a, b in (((x0, z1), (x1, z1)), ((x1, z1), (x1, z0)), ((x1, z0), (x0, z0)), ((x0, z0), (x0, z1))):
            self.wall(a, b, parapet, mat, mat, top, 0.24)
            length, yaw, _ = along(a, b)
            with self.at((a[0], top + parapet, a[1]), yaw):
                self.box((length / 2, 0.05, 0), (length + 0.3, 0.1, 0.36), "concrete", 0.02)

    def downpipe(self, x, z, height):
        self.tube([(x, height, z), (x, 0.25, z), (x, 0.08, z + 0.2)], 0.05, "metal_dark", 8)
        for y in (0.7, height - 0.5):
            self.box((x, y, z), (0.14, 0.04, 0.14), "metal_dark")

    def ceiling_lamp(self, x, y, z, energy=1.3, reach=7.0):
        self.cyl((x, y - 0.12, z), 0.015, 0.12, "black", 5)
        self.cyl((x, y - 0.22, z), 0.2, 0.1, "metal_green", 10, 0.07)
        self.cyl((x, y - 0.26, z), 0.07, 0.05, "lamp_glow", 8)
        self.lamp((x, y - 0.45, z), energy, reach)

    def wall_lamp(self, pos, yaw=0.0, energy=2.6, reach=11.0, light=True):
        """A bulkhead lamp above a door; it looks to local +z."""
        with self.at(pos, yaw):
            self.box((0, 0, 0.04), (0.26, 0.2, 0.08), "metal_dark", 0.02)
            self.box((0, -0.01, 0.1), (0.16, 0.12, 0.05), "lamp_glow", 0.02)
            for x in (-0.07, 0, 0.07):
                self.box((x, -0.01, 0.135), (0.012, 0.17, 0.012), "metal_dark")
            if light:
                self.lamp((0, -0.15, 0.45), energy, reach, "out")
