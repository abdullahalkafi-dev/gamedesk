"""Reusable building parts: tiled and thatched roofs, post-and-beam walls, doors, floors and verandas."""
import math

from mathutils import Vector

from japan_lib import vec

TILE_PITCH = 0.34
TILE_ROW = 0.55
TILE_SECTION = ((0.0, 0.0), (0.5, -0.004), (0.66, 0.05), (0.86, 0.05), (1.0, 0.0))
CURVE = 0.3         # how much a roof slope sags; the eave ends up flatter than the ridge
DOOR_W, DOOR_H = 1.2, 2.15


# ---- roofs ----

class Slope:
    """One roof face. Local frame: the top line lies on z = 0 at y = 0, the eave at z = run, rise below."""

    def __init__(self, eave_half, top_half, run, rise, lift=0.12, curve=CURVE):
        self.eave_half, self.top_half = eave_half, top_half
        self.run, self.rise, self.lift, self.curve = run, rise, lift, curve

    def start(self, x):
        """How far down the slope the face begins at x (hips cut the corners off)."""
        if self.eave_half - self.top_half < 1e-3:
            return 0.0
        return self.run * max(0.0, abs(x) - self.top_half) / (self.eave_half - self.top_half)

    def point(self, x, d, above=0.0):
        t = d / self.run
        corner = max(0.0, (abs(x) - (self.eave_half - 1.5)) / 1.5) ** 2
        y = -self.rise * (t * (1 + self.curve) - self.curve * t * t) + self.lift * corner * t * t
        return (x, y + above, d)


def tiles(m, s, mat="kawara", ends=True):
    columns = max(1, round(2 * s.eave_half / TILE_PITCH))
    pitch = 2 * s.eave_half / columns
    rows = max(1, round(s.run / TILE_ROW))
    for c in range(columns):
        xs = [-s.eave_half + (c + u) * pitch for u, _ in TILE_SECTION]
        lows = [s.start(x) for x in xs]
        for r in range(rows):
            a, b = s.run * r / rows, s.run * (r + 1) / rows
            if min(lows) >= b - 1e-4:
                continue
            top = [s.point(x, min(b, max(a, low)), h) for x, low, (_, h) in zip(xs, lows, TILE_SECTION)]
            bottom = [s.point(x, max(b, low), h + 0.032) for x, low, (_, h) in zip(xs, lows, TILE_SECTION)]
            foot = [s.point(x, max(b, low), h - 0.004) for x, low, (_, h) in zip(xs, lows, TILE_SECTION)]
            uv = [[(x, -a) for x in xs], [(x, -b) for x in xs]]
            m.grid([top, bottom], mat, uv)
            m.grid([bottom, foot], mat, [uv[1], uv[1]], smooth=False)
        if ends:
            x, _, z = s.point(-s.eave_half + (c + 0.76) * pitch, s.run)
            y = s.point(x, s.run)[1] + 0.016
            m.tube([(x, y, z - 0.05), (x, y, z + 0.025)], 0.062, mat, 7)


def under(m, s, rafters=True):
    """Boards below the tiles, the eave board and the rafter ends."""
    columns = max(2, round(2 * s.eave_half / 0.75))
    rows = []
    for j in range(5):
        row = []
        for i in range(columns + 1):
            x = -s.eave_half + 2 * s.eave_half * i / columns
            low = s.start(x)
            row.append(s.point(x, low + (s.run - low) * j / 4, -0.07))
        rows.append(row)
    m.grid(rows, "boards", flip=True)
    edge = [[s.point(-s.eave_half + 2 * s.eave_half * i / columns, s.run, h) for i in range(columns + 1)] for h in (0.02, -0.11)]
    m.grid(edge, "timber", smooth=False)
    if not rafters:
        return
    count = max(2, round(2 * s.eave_half / 0.48))
    for k in range(count):
        x = -s.eave_half + 2 * s.eave_half * (k + 0.5) / count
        low = max(s.start(x), s.run - 1.0)
        if s.run - low > 0.2:
            m.beam(s.point(x, low, -0.13), s.point(x, s.run - 0.02, -0.13), 0.075, 0.1, "timber")


def slope(m, s, pos, yaw=0.0, mat="kawara", rafters=True):
    """Puts a slope with its top line at `pos`, facing `yaw`."""
    with m.at(pos, yaw):
        tiles(m, s, mat)
        under(m, s, rafters)


def hip_line(m, s, side, radius=0.1):
    """The round ridge along the slanted edge of a face, ending in a raised tile."""
    pts = []
    for i in range(7):
        d = s.run * i / 6
        x = side * (s.top_half + (s.eave_half - s.top_half) * i / 6)
        pts.append(s.point(x, d, 0.07))
    m.tube(pts, radius, "kawara", 8)
    end = vec(pts[-1])
    m.tube([end, end + Vector((side * 0.09, 0.12, 0.09))], [radius * 1.15, radius * 0.8], "kawara", 8)


def verge(m, s, side):
    """The finished edge of a gable end: round tiles and a barge board."""
    x = side * s.eave_half
    pts = [s.point(x, s.run * i / 8, 0.06) for i in range(9)]
    m.tube(pts, 0.075, "kawara", 8)
    inner = [s.point(x - side * 0.2, s.run * i / 8, 0.055) for i in range(9)]
    m.tube(inner, 0.055, "kawara", 7)
    for i in range(6):
        a = vec(s.point(x - side * 0.02, s.run * i / 6, -0.12))
        b = vec(s.point(x - side * 0.02, s.run * (i + 1) / 6, -0.12))
        m.beam(a, b, 0.06, 0.22, "timber")


def onigawara(m, pos, yaw, size=1.0):
    """The guardian tile at the end of a ridge."""
    with m.at(pos, yaw, scale=size):
        outline = [(-0.3, -0.12), (-0.17, -0.1), (0.17, -0.1), (0.3, -0.12), (0.2, 0.06), (0.22, 0.2), (0.1, 0.24),
                   (0.0, 0.34), (-0.1, 0.24), (-0.22, 0.2), (-0.2, 0.06)]
        m.prism(outline, -0.06, 0.05, "kawara")
        m.rock((0, 0.08, 0.06), (0.2, 0.18, 0.1), "kawara", 1, 0.2)
        for side in (-1, 1):
            m.tube([(side * 0.07, 0.19, 0.04), (side * 0.15, 0.31, 0.07), (side * 0.13, 0.39, 0.07)], [0.035, 0.024, 0.006], "kawara", 6)
        m.tube([(0, 0.3, -0.05), (0, 0.33, 0.11)], 0.05, "kawara", 8)


def ridge(m, half, y, z=0.0, oni=1.0, courses=3):
    """A main ridge along x: stacked flat tiles, a round cap, and ends that curve up."""
    n = max(2, math.ceil(2 * half / 0.6))

    def rise(x):
        return 0.14 * (abs(x) / half) ** 4

    for i in range(n):
        a, b = -half + 2 * half * i / n, -half + 2 * half * (i + 1) / n
        for c in range(courses):
            m.beam((a, y + 0.02 + c * 0.075 + rise(a), z), (b, y + 0.02 + c * 0.075 + rise(b), z), 0.3 - c * 0.04, 0.065, "kawara")
    top = y + courses * 0.075 + 0.03
    pts = [(-half + 2 * half * i / n, top + rise(-half + 2 * half * i / n), z) for i in range(n + 1)]
    m.tube(pts, 0.095, "kawara", 9)
    if oni:
        for side in (-1, 1):
            onigawara(m, (side * (half + 0.05), y + 0.18 + rise(half), z), 90 * side, oni)


def gable_wall(m, x, half, y, height, side, mat="plaster", curve=CURVE, frame=True):
    """The triangle under a gable end, at x, facing `side`."""
    def top(z):
        t = abs(z) / half
        return y + height * (1 - (t * (1 + curve) - curve * t * t))

    n = 10
    zs = [-half + 2 * half * i / n for i in range(n + 1)]
    for i in range(n):
        pts = [(x, y, zs[i]), (x, y, zs[i + 1]), (x, top(zs[i + 1]), zs[i + 1]), (x, top(zs[i]), zs[i])]
        m.face(pts[::-1] if side > 0 else pts, mat)
    if not frame:
        return
    fx = x + side * 0.04
    m.beam((fx, y + 0.06, -half * 0.96), (fx, y + 0.06, half * 0.96), 0.1, 0.16)
    m.beam((fx, y + height * 0.45, -half * 0.45), (fx, y + height * 0.45, half * 0.45), 0.09, 0.12)
    for z in (-half * 0.4, 0.0, half * 0.4):
        m.beam((fx, y, z), (fx, top(z) - 0.06, z), 0.11, 0.09)
    # gegyo: the carved pendant under the ridge
    with m.at((x + side * 0.48, y + height - 0.28, 0), 90 * side):
        m.prism([(0.0, -0.32), (0.13, -0.16), (0.2, 0.02), (0.07, 0.06), (0.05, 0.2), (-0.05, 0.2), (-0.07, 0.06), (-0.2, 0.02), (-0.13, -0.16)], -0.03, 0.03, "timber")


def gable_roof(m, w, d, wall_top, height, over=0.75, side_over=0.6, oni=1.0, gable="plaster", pos=(0, 0, 0), yaw=0.0):
    """Ridge along x. `height` is from the eave to the ridge."""
    with m.at(pos, yaw):
        eave = wall_top - 0.14
        s = Slope(w / 2 + side_over, w / 2 + side_over, d / 2 + over, height)
        for facing in (0, 180):
            with m.at((0, eave + height, 0), facing):
                tiles(m, s)
                under(m, s)
                for side in (-1, 1):
                    verge(m, s, side)
        ridge(m, w / 2 + side_over - 0.1, eave + height, oni=oni)
        for side in (-1, 1):
            gable_wall(m, side * w / 2, d / 2, wall_top, height - 0.32, side, gable)


def hip_roof(m, w, d, wall_top, height, over=0.85, oni=0.8, pos=(0, 0, 0), yaw=0.0, finial=False):
    with m.at(pos, yaw):
        eave = wall_top - 0.14
        half_x, half_z = w / 2 + over, d / 2 + over
        top = max(0.0, half_x - half_z)
        front = Slope(half_x, top, half_z, height, 0.16)
        side = Slope(half_z, 0.0, half_x - top, height, 0.16)
        for facing in (0, 180):
            slope(m, front, (0, eave + height, 0), facing)
        for facing in (90, -90):
            slope(m, side, (math.copysign(top, facing), eave + height, 0), facing)
        for facing in (0, 180):
            with m.at((0, eave + height, 0), facing):
                for s in (-1, 1):
                    hip_line(m, front, s)
        if top > 0.2:
            ridge(m, top + 0.15, eave + height, oni=oni)
        elif finial:
            m.lathe((0, eave + height - 0.05, 0), [(0.28, 0), (0.18, 0.14), (0.08, 0.2), (0.16, 0.36), (0.03, 0.56), (0.0, 0.6)], "kawara")


def irimoya_roof(m, w, d, wall_top, height, over=0.95, skirt=0.45, pos=(0, 0, 0), yaw=0.0, oni=1.0):
    """A hip skirt below, a gable above."""
    with m.at(pos, yaw):
        eave = wall_top - 0.14
        half_x, half_z = w / 2 + over, d / 2 + over
        run = half_z * skirt
        low = height * 0.36
        front = Slope(half_x, half_x - run, run, low, 0.2, 0.22)
        side = Slope(half_z, half_z - run, run, low, 0.2, 0.22)
        for facing in (0, 180):
            slope(m, front, (0, eave + low, (half_z - run) * (1 if facing == 0 else -1)), facing)
        for facing in (90, -90):
            slope(m, side, (math.copysign(half_x - run, facing), eave + low, 0), facing)
        for facing in (0, 180):
            with m.at((0, eave + low, (half_z - run) * (1 if facing == 0 else -1)), facing):
                for s in (-1, 1):
                    hip_line(m, front, s)
        in_x, in_z = half_x - run, half_z - run
        up = height - low
        upper = Slope(in_x + 0.3, in_x + 0.3, in_z + 0.06, up, 0.0, 0.24)
        for facing in (0, 180):
            with m.at((0, eave + height + 0.04, 0), facing):
                tiles(m, upper, ends=False)
                under(m, upper, False)
                for s in (-1, 1):
                    verge(m, upper, s)
        ridge(m, in_x + 0.2, eave + height + 0.04, oni=oni)
        for s in (-1, 1):
            gable_wall(m, s * (in_x - 0.05), in_z, eave + low - 0.05, up - 0.22, s, "plaster", 0.24)
            with m.at((s * (in_x - 0.02), eave + low + 0.04, 0), 90 * s):
                m.tube([(-in_z - 0.05, 0, 0.05), (in_z + 0.05, 0, 0.05)], 0.09, "kawara", 8)


def thatch_roof(m, w, d, wall_top, height, over=0.7, thick=0.42):
    """A steep thatched roof with the ridge along x (farmhouse)."""
    half_x, half_z = w / 2 + 0.55, d / 2 + over
    eave = wall_top - 0.1
    s = Slope(half_x, half_x, half_z, height, 0.0, -0.08)
    nx, nz = 22, 12

    def bump(x, d_):
        return 0.035 * math.sin(x * 5.1 + d_ * 3.3) * math.sin(d_ * 7.7 - x * 2.9) + 0.03 * math.sin(d_ * 13.0)

    for facing in (0, 180):
        with m.at((0, eave + height, 0), facing):
            xs = [-half_x + 2 * half_x * i / nx for i in range(nx + 1)]
            ds = [half_z * j / nz for j in range(nz + 1)]
            top = [[s.point(x, d_, thick * (1 - 0.3 * (d_ / half_z) ** 6) + bump(x, d_) - 0.1 * (abs(x) / half_x) ** 12) for x in xs] for d_ in ds]
            uv = [[(x * 0.8, -d_ * 1.2) for x in xs] for d_ in ds]
            m.grid(top, "thatch", uv)
            # cut face of the straw along the eave and the two ends
            bottom = [s.point(x, half_z - 0.16, -0.02) for x in xs]
            m.grid([top[-1], bottom], "thatch", [[(x, 0) for x in xs], [(x, -thick * 1.4) for x in xs]], smooth=False)
            for i, flip in ((0, False), (nx, True)):
                x = xs[i]
                edge = [[top[j][i], s.point(x, min(ds[j], half_z - 0.16), -0.02)] for j in range(nz + 1)]
                m.grid(edge, "thatch", smooth=False, flip=flip)
            under(m, Slope(half_x - 0.04, half_x - 0.04, half_z - 0.18, height * (1 - 0.2 / half_z), 0.0, -0.08), False)
    y = eave + height + thick * 0.8
    m.tube([(-half_x + 0.1, y, 0), (half_x - 0.1, y, 0)], 0.3, "thatch", 12)
    for k in range(int(2 * half_x / 0.9)):
        x = -half_x + 0.55 + k * 0.9
        for side in (-1, 1):
            m.tube([(x, y - 0.25, side * 0.55), (x, y + 0.55, -side * 0.2)], 0.055, "timber", 7)
    m.tube([(-half_x, y + 0.34, 0), (half_x, y + 0.34, 0)], 0.075, "timber", 8)
    for side in (-1, 1):
        gable_wall(m, side * w / 2, d / 2, wall_top, height + 0.02, side, "plaster", -0.08, False)
        x = side * (w / 2 + 0.05)
        for level in (0.06, 0.34, 0.62):
            half = d / 2 * (1 - level) * 0.92
            m.beam((x, wall_top + height * level, -half), (x, wall_top + height * level, half), 0.1, 0.16)
        for z in (-d * 0.3, -d * 0.1, d * 0.1, d * 0.3):
            m.beam((x, wall_top, z), (x, wall_top + height * (1 - abs(z) / (d / 2)) - 0.1, z), 0.11, 0.09)
        for z in (-d * 0.2, 0.0, d * 0.2):
            window(m, (x + side * 0.02, wall_top + 0.35, z), 90 * side, 0.7, 0.9)


def pent_roof(m, width, wall_y, depth, pos=(0, 0, 0), yaw=0.0, drop=0.35):
    """A narrow tiled roof that leans against a wall (over shop fronts and doors)."""
    s = Slope(width / 2, width / 2, depth, drop, 0.05, 0.15)
    with m.at(pos, yaw):
        with m.at((0, wall_y, 0)):
            tiles(m, s)
            under(m, s, False)
            for side in (-1, 1):
                verge(m, s, side)
            m.tube([(-width / 2, 0.1, 0.06), (width / 2, 0.1, 0.06)], 0.09, "kawara", 8)
            x = -width / 2 + 0.25
            while x < width / 2:
                m.beam((x, -drop - 0.2, 0.05), (x, -drop * 0.5 - 0.16, depth - 0.12), 0.08, 0.1)
                x += 1.5


# ---- walls, windows, doors ----

def window(m, pos, yaw, width, height, lattice=True):
    """A lit paper window in a timber frame; `pos` is the middle of its sill, on the wall face."""
    with m.at(pos, yaw):
        m.face([(-width / 2, 0, 0.005), (width / 2, 0, 0.005), (width / 2, height, 0.005), (-width / 2, height, 0.005)], "paper")
        for y in (0.0, height):
            m.box((0, y, 0.035), (width + 0.16, 0.08, 0.1), "timber", 0.008)
        for x in (-width / 2 - 0.03, width / 2 + 0.03):
            m.box((x, height / 2, 0.035), (0.07, height, 0.09), "timber", 0.008)
        if lattice:
            n = max(2, round(width / 0.14))
            for i in range(1, n):
                m.box((-width / 2 + width * i / n, height / 2, 0.045), (0.028, height, 0.035), "timber", skip="yYz")
            for y in (height * 0.33, height * 0.66):
                m.box((0, y, 0.035), (width, 0.028, 0.025), "timber", skip="xXz")


def wall(m, p0, p1, y0, height, style="plaster", openings=(), end_post=False, post=0.14):
    """A framed wall from p0 to p1 (x, z). The outside is on the left when walking from p1 to p0.
    openings: (centre from p0, width, sill, head, kind); kind is door, window, open or blank."""
    a, b = Vector((p0[0], 0, p0[1])), Vector((p1[0], 0, p1[1]))
    d = b - a
    length = d.length
    yaw = math.degrees(math.atan2(-d.z, d.x))
    with m.at(((a.x + b.x) / 2, y0, (a.z + b.z) / 2), yaw):
        spans, at = [], 0.0
        for centre, width, sill, head, kind in sorted(openings):
            spans.append((at, centre - width / 2, None))
            spans.append((centre - width / 2, centre + width / 2, (sill, head, kind)))
            at = centre + width / 2
        spans.append((at, length, None))
        posts = [0.0] + ([length] if end_post else [])
        for s0, s1, hole in spans:
            if s1 - s0 < 0.02:
                continue
            mid, wide = (s0 + s1) / 2 - length / 2, s1 - s0
            if hole is None:
                _panel(m, mid, wide, 0.0, height, style)
                m.solid((mid, height / 2, 0), (wide, height, 0.14))
                n = max(1, math.ceil(wide / 1.85))
                posts += [s0 + wide * i / n for i in range(1, n)]
                if height > DOOR_H + 0.2:
                    m.box((mid, DOOR_H + 0.06, 0.05), (wide, 0.1, 0.06), "timber", 0.008)
                continue
            sill, head, kind = hole
            if sill > 0.01:
                _panel(m, mid, wide, 0.0, sill, style)
                m.solid((mid, sill / 2, 0), (wide, sill, 0.14))
            if height - head > 0.01:
                _panel(m, mid, wide, head, height, style)
                m.solid((mid, (head + height) / 2, 0), (wide, height - head, 0.14))
            posts += [s0, s1]
            if kind == "window":
                window(m, (mid, sill, 0.05), 0, wide - 0.08, head - sill)
                m.solid((mid, (sill + head) / 2, 0), (wide, head - sill, 0.08))
                m.box((mid, sill - 0.05, 0.09), (wide + 0.16, 0.05, 0.16), "timber", 0.01)
            elif kind == "door":
                m.box((mid, 0.015, 0.04), (wide, 0.03, 0.22), "timber", 0.008)
                m.box((mid, head + 0.06, 0.06), (wide + 0.2, 0.12, 0.2), "timber", 0.01)
        for s in posts:
            m.box((s - length / 2, height / 2, 0.01), (post, height, post), "timber", 0.012, grain=1)
        m.box((0, height - 0.08, 0.02), (length, 0.17, 0.17), "timber", 0.012)
        m.box((0, 0.06, 0.02), (length, 0.12, 0.17), "timber", 0.012)


def _panel(m, mid, wide, y0, y1, style):
    """The infill between posts."""
    split = 1.05
    if style == "yakisugi":
        m.box((mid, (y0 + y1) / 2, 0), (wide, y1 - y0, 0.09), "yakisugi", grain=1)
        x = mid - wide / 2 + 0.3
        while x < mid + wide / 2 - 0.1:
            m.box((x, (y0 + y1) / 2, 0.055), (0.045, y1 - y0, 0.025), "yakisugi", skip="zyY", grain=1)
            x += 0.45
        return
    if style == "mixed" and y0 < split:
        top = min(split, y1)
        m.box((mid, (y0 + top) / 2, 0.012), (wide, top - y0, 0.1), "yakisugi", grain=1)
        m.box((mid, top, 0.05), (wide, 0.07, 0.07), "timber", 0.008)
        y0 = top
    if y1 - y0 > 0.01:
        m.box((mid, (y0 + y1) / 2, 0), (wide, y1 - y0, 0.09), "earth" if style == "earth" else "plaster")


def door_panel(m, kind):
    """One sliding or swinging leaf, its bottom middle at the origin."""
    w, h = DOOR_W + 0.04, DOOR_H
    body = {"shoji": "paper", "lattice": "paper", "wood": "boards", "fusuma": "fusuma"}[kind]
    m.box((0, h / 2, 0), (w - 0.08, h - 0.08, 0.018), body, grain=1)
    for x in (-w / 2 + 0.03, w / 2 - 0.03):
        m.box((x, h / 2, 0), (0.06, h, 0.045), "timber", 0.008)
    for y in (0.04, h - 0.03):
        m.box((0, y, 0), (w, 0.07, 0.045), "timber", 0.008)
    if kind == "shoji":
        m.box((0, 0.36, 0), (w - 0.1, 0.62, 0.028), "boards", grain=0)
        m.box((0, 0.68, 0), (w, 0.05, 0.04), "timber", 0.006)
        for i in range(1, 6):
            m.box((-w / 2 + w * i / 6, 1.41, 0), (0.016, 1.45, 0.03), "timber", skip="yY")
        for j in range(1, 6):
            m.box((0, 0.68 + 1.45 * j / 6, 0), (w - 0.08, 0.016, 0.027), "timber", skip="xX")
    elif kind == "lattice":
        for i in range(1, 11):
            m.box((-w / 2 + w * i / 11, h / 2, 0.002), (0.03, h - 0.1, 0.042), "timber", skip="yY")
        for y in (0.55, 1.1, 1.65):
            m.box((0, y, 0), (w - 0.08, 0.05, 0.035), "timber", skip="xX")
    elif kind == "wood":
        for y in (0.3, 1.05, 1.8):
            m.box((0, y, 0), (w - 0.1, 0.08, 0.055), "timber", 0.008)
        for x in (-0.3, 0.0, 0.3):
            m.box((x, h / 2, 0.012), (0.012, h - 0.14, 0.006), "iron", skip="yY")
    for side in (-1, 1):
        m.tube([(w / 2 - 0.16, 1.02, side * 0.012), (w / 2 - 0.16, 1.02, side * 0.03)], 0.04, "iron", 10)


# ---- floors ----

def foundation(m, w, d, floor):
    """Posts on footing stones with a recessed skirt: the raised floor of a Japanese house."""
    nx, nz = max(1, round(w / 1.85)), max(1, round(d / 1.85))
    points = {(-w / 2 + w * i / nx, side * d / 2) for i in range(nx + 1) for side in (-1, 1)}
    points |= {(side * w / 2, -d / 2 + d * j / nz) for j in range(nz + 1) for side in (-1, 1)}
    for x, z in sorted(points):
        m.rock((x, 0.05, z), (0.36, 0.2, 0.36), "rock", 1, 0.16)
        m.box((x, floor / 2 + 0.04, z), (0.14, floor - 0.08, 0.14), "timber", 0.01)
    for side in (-1, 1):
        m.box((0, floor / 2, side * (d / 2 - 0.09)), (w - 0.1, floor - 0.06, 0.04), "yakisugi", grain=1)
        m.box((side * (w / 2 - 0.09), floor / 2, 0), (0.04, floor - 0.06, d - 0.1), "yakisugi", grain=1)
    m.box((0, floor - 0.075, 0), (w + 0.12, 0.13, d + 0.12), "timber", 0.012, skip="y")
    m.solid((0, floor / 2, 0), (w + 0.12, floor, d + 0.12))


def boards_floor(m, x0, z0, x1, z1, y, mat="boards"):
    m.box(((x0 + x1) / 2, y - 0.01, (z0 + z1) / 2), (x1 - x0, 0.022, z1 - z0), mat, skip="y", grain=0 if x1 - x0 > z1 - z0 else 2)


def tatami(m, x0, z0, x1, z1, y):
    """Mats in pairs, each edged with dark cloth."""
    nx = max(1, round((x1 - x0) / 0.95))
    nz = max(1, round((z1 - z0) / 1.85))
    w, d = (x1 - x0) / nx, (z1 - z0) / nz
    for i in range(nx):
        for j in range(nz):
            cx, cz = x0 + (i + 0.5) * w, z0 + (j + 0.5) * d
            m.box((cx, y + 0.004, cz), (w - 0.012, 0.022, d - 0.012), "tatami", skip="y")
            for side in (-1, 1):
                m.box((cx + side * (w / 2 - 0.028), y + 0.016, cz), (0.045, 0.002, d - 0.014), "tatami_edge", skip="yxXzZ")


def engawa(m, x0, z0, x1, z1, floor, side):
    """A plank veranda. `side` is the walkable outer side: "z", "Z", "x" or "X". It gets a slope to step up."""
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    along_x = side in "zZ"
    length = (x1 - x0) if along_x else (z1 - z0)
    width = (z1 - z0) if along_x else (x1 - x0)
    with m.at((cx, 0, cz), {"Z": 0, "z": 180, "X": 90, "x": -90}[side]):
        n = max(1, round(width / 0.16))
        for k in range(n):
            z = -width / 2 + width * (k + 0.5) / n
            m.box((0, floor - 0.03, z), (length - 0.01, 0.045, width / n - 0.008), "boards", 0.006, grain=0)
        m.box((0, floor - 0.11, width / 2 - 0.05), (length, 0.11, 0.09), "timber", 0.01)
        count = max(1, round(length / 1.85))
        for i in range(count + 1):
            x = -length / 2 + 0.07 + (length - 0.14) * i / count
            m.rock((x, 0.04, width / 2 - 0.08), (0.28, 0.14, 0.28), "rock", 1, 0.15)
            m.box((x, (floor - 0.16) / 2 + 0.05, width / 2 - 0.08), (0.1, floor - 0.2, 0.1), "timber", 0.008)
        m.solid((0, floor - 0.1, 0), (length, 0.2, width))
        m.ramp((0, 0, width / 2 + floor * 1.5), (0, floor, width / 2), length)


def veranda_posts(m, x0, x1, z, floor, top, spacing=1.9):
    n = max(1, round((x1 - x0) / spacing))
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        m.box((x, (floor + top) / 2, z), (0.12, top - floor, 0.12), "timber", 0.012, solid=True, grain=1)
    m.box(((x0 + x1) / 2, top - 0.07, z), (x1 - x0 + 0.3, 0.14, 0.11), "timber", 0.012)


def step_stone(m, x, z, floor, facing=0.0, width=1.5):
    """A shoe stone before a door, with a slope that lets players walk up."""
    with m.at((x, 0, z), facing):
        m.box((0, floor * 0.27, 0.28), (width * 0.8, floor * 0.54, 0.46), "stone", 0.04)
        m.ramp((0, 0, floor * 1.7), (0, floor, 0.0), width)
