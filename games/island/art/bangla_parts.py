"""Building parts shared by the village and bazaar models: walls with openings, tin roofs, windows, doors and posts."""
import math
from mathutils import Vector, noise

from bangla_lib import TAU, V

RIB, RIB_DEPTH = 0.17, 0.014  # corrugation of the tin sheets
ARCH_STEPS = 10
fine = [True]  # closed houses are seen from outside only and get half the ribs


def wall(a, start, end, z0, height, outer, inner=None, openings=(), thick=0.1, ribbed=False, col=True):
    """A wall from start to end (x, y). Outward is to the right of the direction of travel.
    openings: (from, to, bottom, top) in metres along the wall and above z0."""
    s, e = Vector((*start, z0)), Vector((*end, z0))
    length = (e - s).length
    along = (e - s) / length
    out = along.cross(Vector((0, 0, 1)))
    cuts = sorted({0.0, length, *(u for o in openings for u in o[:2])})
    at = lambda u, v, w: s + along * u + out * w + Vector((0, 0, v))
    for u0, u1 in zip(cuts, cuts[1:]):
        if u1 - u0 < 0.005:
            continue
        holes = sorted((o[2], o[3]) for o in openings if o[0] < (u0 + u1) / 2 < o[1])
        low, solid = 0.0, []
        for h0, h1 in holes:
            if h0 > low + 0.01:
                solid.append((low, h0))
            low = max(low, h1)
        if low < height - 0.01:
            solid.append((low, height))
        for v0, v1 in solid:
            if ribbed:
                _ribs(a, at, u0, u1, v0, v1, thick / 2, outer)
            else:
                a.quad(at(u0, v0, thick / 2), at(u1, v0, thick / 2), at(u1, v1, thick / 2), at(u0, v1, thick / 2), outer)
            a.quad(at(u1, v0, -thick / 2), at(u0, v0, -thick / 2), at(u0, v1, -thick / 2), at(u1, v1, -thick / 2), inner or outer)
            if v1 >= height - 0.01:
                a.quad(at(u0, v1, thick / 2), at(u1, v1, thick / 2), at(u1, v1, -thick / 2), at(u0, v1, -thick / 2), inner or outer)
            if col:
                mid = at((u0 + u1) / 2, (v0 + v1) / 2, 0)
                a.collider(mid, (u1 - u0, thick + (0.02 if ribbed else 0), v1 - v0), math.atan2(along.y, along.x))
    for u0, u1, v0, v1 in openings:
        r = thick / 2
        a.quad(at(u0, v0, -r), at(u0, v0, r), at(u0, v1, r), at(u0, v1, -r), inner or outer)
        a.quad(at(u1, v0, r), at(u1, v0, -r), at(u1, v1, -r), at(u1, v1, r), inner or outer)
        a.quad(at(u0, v1, r), at(u1, v1, r), at(u1, v1, -r), at(u0, v1, -r), inner or outer)
        if v0 > 0.01:
            a.quad(at(u0, v0, -r), at(u1, v0, -r), at(u1, v0, r), at(u0, v0, r), inner or outer)


def _ribs(a, at, u0, u1, v0, v1, r, mat):
    steps = max(1, round((u1 - u0) / (RIB / (4 if fine[0] else 2))))
    us = [u0 + (u1 - u0) * i / steps for i in range(steps + 1)]
    rows = max(1, math.ceil((v1 - v0) / (0.7 if fine[0] else 1.4)))
    vs = [v0 + (v1 - v0) * j / rows for j in range(rows + 1)]
    off = lambda u: r + RIB_DEPTH * (math.sin(u / RIB * TAU) if fine[0] else (-1) ** round((u - u0) / (u1 - u0) * steps))
    tile = 1.52
    for u, w in zip(us, us[1:]):
        for p, q in zip(vs, vs[1:]):
            a.face([at(u, p, off(u)), at(w, p, off(w)), at(w, q, off(w)), at(u, q, off(u))], mat,
                   [(u / tile, p / tile), (w / tile, p / tile), (w / tile, q / tile), (u / tile, q / tile)], True)


def arch(a, start, end, z0, u0, u1, spring, rise, thick, mat):
    """Fills the corners above a pointed or round arch inside a rectangular opening (u0..u1, up to spring + rise)."""
    s, e = Vector((*start, z0)), Vector((*end, z0))
    along = (e - s).normalized()
    out = along.cross(Vector((0, 0, 1)))
    at = lambda u, v, w: s + along * u + out * w + Vector((0, 0, v))
    half, mid, top, r = (u1 - u0) / 2, (u0 + u1) / 2, spring + rise, thick / 2
    curve = [(mid - half * math.cos(t), spring + rise * math.sin(t) ** 0.8) for t in (math.pi * i / ARCH_STEPS for i in range(ARCH_STEPS + 1))]
    for (ua, va), (ub, vb) in zip(curve, curve[1:]):
        a.face([at(ua, va, r), at(ub, vb, r), at(ub, top, r), at(ua, top, r)], mat)
        a.face([at(ub, vb, -r), at(ua, va, -r), at(ua, top, -r), at(ub, top, -r)], mat)
        a.face([at(ua, va, -r), at(ub, vb, -r), at(ub, vb, r), at(ua, va, r)], mat)


def arch_trim(a, start, end, z0, u0, u1, spring, rise, out_by, mat, radius=0.045):
    s, e = Vector((*start, z0)), Vector((*end, z0))
    along = (e - s).normalized()
    out = along.cross(Vector((0, 0, 1)))
    half, mid = (u1 - u0) / 2, (u0 + u1) / 2
    pts = [s + along * u0 + out * out_by]
    for i in range(ARCH_STEPS + 1):
        t = math.pi * i / ARCH_STEPS
        pts.append(s + along * (mid - half * math.cos(t)) + out * out_by + Vector((0, 0, spring + rise * math.sin(t) ** 0.8)))
    pts.append(s + along * u1 + out * out_by)
    a.tube(pts, radius, mat, 6)


def roof_slope(a, eave_a, eave_b, ridge_a, ridge_b, mat, sag=0.04, curve=0.0, under="wood_dark", fringe=None, rows=4):
    rows = rows if fine[0] else 2
    """One corrugated slope. eave_a to eave_b runs left to right seen from outside; ridge_a is above eave_a."""
    ea, eb, ra, rb = (Vector(p) for p in (eave_a, eave_b, ridge_a, ridge_b))
    length = (eb - ea).length
    e = (eb - ea) / length
    n = e.cross((ra + rb) / 2 - (ea + eb) / 2).normalized()
    if n.z < 0:
        n = -n
    xa, xb = (ra - ea).dot(e), (rb - ea).dot(e)

    def column(x):
        if x < xa - 1e-6:
            top = ea.lerp(ra, x / xa)
        elif x > xb + 1e-6:
            top = eb.lerp(rb, (length - x) / (length - xb))
        else:
            top = ra.lerp(rb, 0 if xb - xa < 1e-6 else (x - xa) / (xb - xa))
        low = ea + e * x
        bend = math.sin(math.pi * x / length)
        low = low + Vector((0, 0, -sag * bend + curve * bend + noise.noise(low * 1.9) * 0.018))
        high = top + Vector((0, 0, curve * bend - sag * 0.5 * bend))
        return low, high

    def point(cols, j, count, lift):
        low, high = cols
        v = j / count
        return low.lerp(high, v) - Vector((0, 0, sag * 0.6 * math.sin(math.pi * v))) + n * lift

    steps = max(1, round(length / (RIB / (4 if fine[0] else 2))))
    xs = [length * i / steps for i in range(steps + 1)]
    cols = [column(x) for x in xs]
    lift = [RIB_DEPTH * (math.sin(x / RIB * TAU) if fine[0] else (-1) ** i) + 0.02 for i, x in enumerate(xs)]
    for i in range(steps):
        rise = [(c[1] - c[0]).length for c in cols[i:i + 2]]
        for j in range(rows):
            ring = [point(cols[i], j, rows, lift[i]), point(cols[i + 1], j, rows, lift[i + 1]),
                    point(cols[i + 1], j + 1, rows, lift[i + 1]), point(cols[i], j + 1, rows, lift[i])]
            uv = [(xs[i] / 1.52, rise[0] * j / rows / 1.52), (xs[i + 1] / 1.52, rise[1] * j / rows / 1.52),
                  (xs[i + 1] / 1.52, rise[1] * (j + 1) / rows / 1.52), (xs[i] / 1.52, rise[0] * (j + 1) / rows / 1.52)]
            a.face(ring, mat, uv, True)
    coarse = max(2, round(length / 0.55))
    under_cols = [column(length * i / coarse) for i in range(coarse + 1)]
    for i in range(coarse):
        for j in range(rows):
            a.face([point(under_cols[i + 1], j, rows, -0.012), point(under_cols[i], j, rows, -0.012),
                    point(under_cols[i], j + 1, rows, -0.012), point(under_cols[i + 1], j + 1, rows, -0.012)], under, smooth=True)
    # the thin front edge and the rafters seen from below
    a.tube([point(c, 0, rows, 0.0) for c in under_cols], 0.022, "bamboo", 6)
    for i in range(1, coarse, 2):
        a.tube([point(under_cols[i], 0, rows, -0.05), point(under_cols[i], 1, rows, -0.05), point(under_cols[i], rows, rows, -0.05)], 0.028, "bamboo", 5)
    if fringe:
        pieces = round(length / (0.11 if fine[0] else 0.22))
        for i in range(pieces):
            p, q = point(column(length * i / pieces), 0, rows, 0.0), point(column(length * (i + 1) / pieces), 0, rows, 0.0)
            m = p.lerp(q, 0.5)
            low = [p + Vector((0, 0, -0.07)), m + Vector((0, 0, -0.14)), q + Vector((0, 0, -0.07))]
            a.face([low[0], low[1], low[2], q, p], fringe)
            a.face([p, q, low[2], low[1], low[0]], fringe)


def ridge_cap(a, p, q, mat="tin_silver", radius=0.07, curve=0.0, sag=0.0):
    p, q = Vector(p), Vector(q)
    pts = []
    for i in range(9):
        bend = math.sin(math.pi * i / 8)
        pts.append(p.lerp(q, i / 8) + Vector((0, 0, (curve - sag * 0.5) * bend + 0.015)))
    a.tube(pts, radius, mat, 8)


def finial(a, pos, mat="tin_silver"):
    a.lathe([(0.05, 0), (0.08, 0.05), (0.035, 0.11), (0.06, 0.17), (0.02, 0.24), (0.006, 0.42), (0, 0.43)], mat, 8, pos)


def hip_roof(a, w, d, z, rise, eave, mat, fringe="tin_silver", sag=0.04, under="wood_dark"):
    """Chouchala: four slopes over a w by d footprint."""
    x, y = w / 2 + eave, d / 2 + eave
    half = max(0.05, x - y)
    ze, zr = z - 0.06, z + rise
    c = [(-x, -y, ze), (x, -y, ze), (x, y, ze), (-x, y, ze)]
    ra, rb = (-half, 0, zr), (half, 0, zr)
    roof_slope(a, c[0], c[1], ra, rb, mat, sag, under=under, fringe=fringe)
    roof_slope(a, c[2], c[3], rb, ra, mat, sag, under=under, fringe=fringe)
    roof_slope(a, c[1], c[2], rb, rb, mat, sag, under=under, fringe=fringe)
    roof_slope(a, c[3], c[0], ra, ra, mat, sag, under=under, fringe=fringe)
    ridge_cap(a, ra, rb, sag=sag)
    for corner, top in ((c[0], ra), (c[1], rb), (c[2], rb), (c[3], ra)):
        ridge_cap(a, Vector(corner) + Vector((0, 0, 0.02)), top, radius=0.05, sag=sag)
    finial(a, ra)
    finial(a, rb)


def gable_roof(a, w, d, z, rise, eave, mat, gable_mat, fringe="tin_silver", curve=0.12, under="wood_dark"):
    """Dochala: two slopes with a gently curved ridge, and the two gable walls under them."""
    x, y = w / 2 + eave * 0.8, d / 2 + eave
    ze, zr = z - 0.06, z + rise
    roof_slope(a, (-x, -y, ze), (x, -y, ze), (-x, 0, zr), (x, 0, zr), mat, 0.03, curve, under, fringe)
    roof_slope(a, (x, y, ze), (-x, y, ze), (x, 0, zr), (-x, 0, zr), mat, 0.03, curve, under, fringe)
    ridge_cap(a, (-x, 0, zr), (x, 0, zr), curve=curve, sag=0.03)
    finial(a, (-x + 0.05, 0, zr))
    finial(a, (x - 0.05, 0, zr))
    for side in (-1, 1):
        gx = side * w / 2
        steps = 14
        for i in range(steps):
            y0, y1 = -d / 2 + d * i / steps, -d / 2 + d * (i + 1) / steps
            top = lambda yy: z + (rise - 0.07) * (1 - abs(yy) / y) - 0.02
            bump = 0.012 if i % 2 else -0.004
            ring = [(gx + side * bump, y0, z), (gx + side * bump, y1, z), (gx + side * bump, y1, top(y1)), (gx + side * bump, y0, top(y0))]
            if side < 0:
                ring.reverse()
            a.face(ring, gable_mat)
            a.face([(p[0] - side * 0.05, p[1], p[2]) for p in ring][::-1], gable_mat)


def shed_roof(a, x0, x1, y_low, y_high, z_low, z_high, mat, fringe="tin_silver", under="wood_dark"):
    """A lean-to that falls towards -y."""
    roof_slope(a, (x0, y_low, z_low), (x1, y_low, z_low), (x0, y_high, z_high), (x1, y_high, z_high), mat, 0.035, 0.0, under, fringe, 3)


def post(a, x, y, z0, z1, mat="bamboo", radius=0.055, col=True):
    lean = a.rng.uniform(-0.015, 0.015)
    a.pole((x, y, z0), (x + lean, y, z1), radius, mat, 8)
    if col:
        a.collider((x, y, (z0 + z1) / 2), (radius * 2, radius * 2, z1 - z0))


def window(a, at, z, width, height, frame="wood_dark", shutter="wood_green", grill="p:iron", swing=True, glow=False):
    """A frame, an iron grill with a diamond in it and two shutters folded out. `at` is (x, y, yaw) on the wall face."""
    x, y, yaw = at
    with a.push((x, y, z), yaw):
        w, h = width / 2, height
        for sx in (-w, w):
            a.box((sx, -0.04, h / 2), (0.07, 0.12, h + 0.07), frame)
        for sz in (0, h):
            a.box((0, -0.04, sz), (width + 0.07, 0.13, 0.07), frame)
        bars = max(3, int(width / 0.14))
        for i in range(1, bars):
            bx = -w + width * i / bars
            a.tube([(bx, -0.03, 0.02), (bx, -0.03, h - 0.02)], 0.008, grill, 5, False)
        for sz in (h * 0.3, h * 0.7):
            a.tube([(-w, -0.035, sz), (w, -0.035, sz)], 0.008, grill, 5, False)
        a.tube([(0, -0.045, h * 0.3), (min(w, h * 0.2), -0.045, h * 0.5), (0, -0.045, h * 0.7), (-min(w, h * 0.2), -0.045, h * 0.5), (0, -0.045, h * 0.3)], 0.008, grill, 5, False)
        if glow:
            a.quad((-w, 0.05, 0), (w, 0.05, 0), (w, 0.05, h), (-w, 0.05, h), "glow_window", 0)
        if swing:
            for side in (-1, 1):
                turn = side * math.radians(a.rng.uniform(150, 168))
                with a.push((side * (w + 0.035), -0.1, h / 2), turn):
                    leaf = -side * w / 2
                    a.box((leaf, 0, 0), (w - 0.02, 0.035, h - 0.03), shutter, 0.006)
                    for sz in (-h * 0.22, h * 0.22):
                        for face in (-0.022, 0.022):
                            a.box((leaf, face, sz), (w - 0.16, 0.012, h * 0.3), shutter, 0.005)


def door_frame(a, at, z, width, height, mat="wood_dark"):
    x, y, yaw = at
    with a.push((x, y, z), yaw):
        for sx in (-width / 2 - 0.04, width / 2 + 0.04):
            a.box((sx, -0.02, height / 2), (0.09, 0.17, height), mat)
        a.box((0, -0.02, height + 0.05), (width + 0.26, 0.19, 0.11), mat)
        a.box((0, -0.11, height + 0.12), (width + 0.4, 0.06, 0.04), mat)
        a.box((0, -0.04, 0.02), (width, 0.14, 0.04), mat, col=False)


def door_leaf(a, width, height, mat, trim, carved=True):
    """Hinge at the origin, the leaf runs along +x. Carved panels on both faces."""
    a.box((width / 2, 0, height / 2 + 0.02), (width, 0.05, height - 0.02), mat, 0.008)
    for face in (-1, 1):
        y = face * 0.032
        for sx in (0.07, width / 2, width - 0.07):
            a.box((sx, y, height / 2 + 0.02), (0.075, 0.016, height - 0.08), trim, 0.006)
        for sz in (0.12, 0.72, 1.45, height - 0.07):
            a.box((width / 2, y, sz), (width - 0.06, 0.018, 0.09), trim, 0.006)
        for sx in (width * 0.29, width * 0.71) if carved else ():
            for sz, h in ((0.42, 0.4), (1.085, 0.52), (1.77, 0.46)):
                a.box((sx, y * 0.95, sz), (width * 0.26, 0.012, h), mat, 0.005)
                with a.push((sx, face * 0.038, sz), 0, math.pi / 2 if face < 0 else -math.pi / 2):
                    a.lathe([(0.075, 0), (0.06, 0.012), (0.028, 0.009), (0.02, 0.022), (0, 0.025)], trim, 10)
                    for k in range(8):
                        t = k / 8 * TAU
                        a.box((math.cos(t) * 0.09, math.sin(t) * 0.09, 0.006), (0.022, 0.022, 0.012), trim, 0, yaw=t)
        a.tube([(width - 0.1, face * 0.05, 1.02), (width - 0.1, face * 0.075, 1.07), (width - 0.1, face * 0.05, 1.14)], 0.01, "p:brass", 6)


def plinth(a, x0, x1, y0, y1, height, mat="mud", wobble=0.05, col=True):
    a.moss = 0.5
    a.prism([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], 0.0, height, mat, wobble=wobble, bevel=min(0.07, height / 3), col=col)
    a.moss = 0.0


def steps(a, x, y_edge, height, width, mat="mud", count=2):
    """Steps up to a plinth edge at y_edge, approached from -y, with a smooth slope to walk on."""
    rise = height / (count + 1)
    for i in range(count):
        depth = 0.3 * (count - i)
        a.prism([(x - width / 2, y_edge - depth), (x + width / 2, y_edge - depth), (x + width / 2, y_edge + 0.03), (x - width / 2, y_edge + 0.03)],
                i * rise, (i + 1) * rise, mat, wobble=0.025, bevel=0.035)
    a.ramp((x, y_edge - 0.3 * count - 0.3, 0.0), (x, y_edge + 0.02, height), width)
