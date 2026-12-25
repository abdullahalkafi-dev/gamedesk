"""Builds the light transport helicopter that friends fly: vehicles/models/helicopter.glb.

blender -b --factory-startup -P art/helicopter.py
Coordinates below are the game's: x left, y up, z forward, origin on the ground in the middle.
"""
from math import sin, cos, asin, tau, pi
from pathlib import Path
import bmesh
import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[1] / "vehicles" / "models" / "helicopter.glb"

# Fuselage stations: z, half width, belly height, roof height.
HULL = [(-2.35, .34, 1.42, 2.22), (-1.9, .66, 1.00, 2.36), (-1.4, .96, .72, 2.44), (-.8, 1.08, .62, 2.48),
        (.2, 1.10, .60, 2.50), (.9, 1.09, .60, 2.46), (1.5, 1.02, .63, 2.33), (2.1, .88, .72, 2.06),
        (2.55, .62, .90, 1.72), (2.82, .28, 1.12, 1.45), (2.9, .03, 1.28, 1.32)]
SQUARE = 2.7                       # how square the cross section is: 2 is an ellipse
RINGS = 76
# height lines the mesh follows, so that paint and windows have straight edges: rows of quads below each one
ROWS = (6, 4, 1, 3, 7, 2, 1, 12)
AROUND = 2 * sum(ROWS)
EDGES_Z = (-1.62, -1.08, -.95, .38, .62, 1.42, 1.5, 2.02, 2.09, 2.62)
DOOR_Z, DOOR_Y = (-.95, .38), (.80, 2.12)
FLOOR = .80


def B(p):
    return Vector((p[0], -p[2], p[1]))


def material(name, rgb, rough=.5, metal=0.0, alpha=1.0, glow=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    s = m.node_tree.nodes.get("Principled BSDF")
    linear = [(c / 12.92 if c < .04045 else ((c + .055) / 1.055) ** 2.4) for c in rgb]
    s.inputs["Base Color"].default_value = (*linear, 1)
    s.inputs["Roughness"].default_value = rough
    s.inputs["Metallic"].default_value = metal
    if alpha < 1:
        s.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
    if glow:
        s.inputs["Emission Color"].default_value = (*linear, 1)
        s.inputs["Emission Strength"].default_value = glow
    m.use_backface_culling = name != "GLASS"
    return m


bpy.ops.wm.read_factory_settings(use_empty=True)
TEAL = material("PAINT_TEAL", (.06, .36, .38), .32, .25)
CREAM = material("PAINT_CREAM", (.90, .86, .74), .34, .1)
PINK = material("PAINT_PINK", (.91, .45, .58), .4)
GLASS = material("GLASS", (.20, .34, .40), .05, .4, .24)
TRIM = material("TRIM", (.55, .53, .47), .85)
DARK = material("DARK", (.055, .06, .065), .6, .2)
METAL = material("METAL", (.56, .57, .58), .35, .9)
RUBBER = material("RUBBER", (.03, .03, .03), .9)
BLADE = material("BLADE", (.09, .095, .10), .45, .3)
TIP = material("TIP", (.93, .68, .12), .5)
SEAT = material("SEAT", (.16, .22, .30), .9)
BELT = material("BELT", (.55, .24, .12), .8)
PETAL = material("PETAL_WHITE", (.97, .96, .93), .45)
POLLEN = material("POLLEN", (.95, .76, .14), .5)
LEAF = material("LILY_LEAF", (.16, .42, .20), .5)
GAUGE = material("GAUGE", (.35, .9, .75), .4, 0, 1, .15)
SCREEN = material("SCREEN", (.05, .16, .2), .15, 0, 1, .2)
RED = material("LAMP_RED", (.95, .06, .04), .2, 0, 1, .3)
GREEN = material("LAMP_GREEN", (.06, .9, .2), .2, 0, 1, .3)
WHITE = material("LAMP_WHITE", (.95, .95, .9), .15, 0, 1, .3)
BEACON = material("LAMP_BEACON", (.95, .12, .05), .2, 0, 1, .3)

parts = {}                                   # object name -> (verts, faces, materials per face, smooth)


def add(obj, verts, faces, mat, smooth=True):
    v, f, m, s = parts.setdefault(obj, ([], [], [], []))
    base = len(v)
    v.extend(Vector(p) for p in verts)
    for face in faces:
        f.append([base + i for i in face])
        m.append(mat)
        s.append(smooth)


def lerp(a, b, t):
    return a + (b - a) * t


def station(z):
    """Half width, belly and roof at z, smoothly between the stations."""
    z = min(max(z, HULL[0][0]), HULL[-1][0])
    i = max(j for j in range(len(HULL) - 1) if HULL[j][0] <= z)
    p = [HULL[max(i - 1, 0)], HULL[i], HULL[i + 1], HULL[min(i + 2, len(HULL) - 1)]]
    t = (z - p[1][0]) / (p[2][0] - p[1][0])
    out = []
    for k in (1, 2, 3):
        m1 = (p[2][k] - p[0][k]) / (p[2][0] - p[0][0]) * (p[2][0] - p[1][0])
        m2 = (p[3][k] - p[1][k]) / (p[3][0] - p[1][0]) * (p[2][0] - p[1][0])
        t2, t3 = t * t, t * t * t
        out.append((2*t3 - 3*t2 + 1)*p[1][k] + (t3 - 2*t2 + t)*m1 + (-2*t3 + 3*t2)*p[2][k] + (t3 - t2)*m2)
    return max(out[0], .02), out[1], out[2]


def hull_point(z, a, shrink=0.0):
    w, low, high = station(z)
    cy, b = (low + high) / 2, (high - low) / 2
    c, s = cos(a), sin(a)
    x = (abs(c) ** (2 / SQUARE)) * max(w - shrink, .01) * (1 if c >= 0 else -1)
    y = cy + (abs(s) ** (2 / SQUARE)) * max(b - shrink, .01) * (1 if s >= 0 else -1)
    return (x, y, z)


def stripe(z):
    return 1.16 + .05 * z


def angles_at(z):
    """The angles around one station, with a mesh line on each height line."""
    _, low, high = station(z)
    cy, b = (low + high) / 2, (high - low) / 2
    lines = [-pi / 2]
    for y in (.80, stripe(z), stripe(z) + .075, 1.45, 2.02, 2.12, 2.2):
        q = min(max((y - cy) / b, -1), 1)
        lines.append(asin(abs(q) ** (SQUARE / 2) * (1 if q >= 0 else -1)))
    lines.append(pi / 2)
    half = [lerp(a, c, i / n) for a, c, n in zip(lines, lines[1:], ROWS) for i in range(n)] + [pi / 2]
    return half + [pi - a for a in half[-2:0:-1]]


def side_x(z, y):
    """How far out the skin is at height y."""
    w, low, high = station(z)
    cy, b = (low + high) / 2, (high - low) / 2
    q = min(abs(y - cy) / b, .999)
    return w * (1 - q ** SQUARE) ** (1 / SQUARE)


def kind_of(x, y, z):
    """What a piece of the skin is: a door opening, glass or a paint."""
    if DOOR_Z[0] < z < DOOR_Z[1] and DOOR_Y[0] < y < DOOR_Y[1] and abs(x) > .7:
        return "door"
    # nose glass: windscreen with a middle pillar and a roof bow
    if z > 1.5 and y > 1.45 and abs(x) > .07 and not (2.02 < z < 2.09 and y > 1.9):
        return GLASS
    if .62 < z < 1.42 and 1.45 < y < 2.2 and abs(x) > .75:          # front side windows
        return GLASS
    if 2.02 < z < 2.62 and y < stripe(z) and .16 < abs(x):                  # chin windows
        return GLASS
    if -1.62 < z < -1.08 and 1.45 < y < 2.02 and abs(x) > .6:          # rear quarter windows
        return GLASS
    if y < stripe(z):
        return CREAM
    if y < stripe(z) + .075:
        return PINK
    return TEAL


def build_hull():
    even = [lerp(HULL[0][0], HULL[-1][0], i / RINGS) for i in range(RINGS + 1)]
    zs = sorted([z for z in even if all(abs(z - e) > .025 for e in EDGES_Z)] + list(EDGES_Z))
    angles = [angles_at(z) for z in zs]
    rings = len(zs) - 1
    kinds = {}
    outer = [[hull_point(z, a) for a in angles[i]] for i, z in enumerate(zs)]
    inner = [[hull_point(z, a, .045) for a in angles[i]] for i, z in enumerate(zs)]
    for i in range(rings):
        for j in range(AROUND):
            corners = [outer[r][c % AROUND] for r in (i, i + 1) for c in (j, j + 1)]
            kinds[i, j] = kind_of(*(sum(c[k] for c in corners) / 4 for k in range(3)))

    def quad(rows, i, j):
        return [rows[i][j], rows[i][(j + 1) % AROUND], rows[i + 1][(j + 1) % AROUND], rows[i + 1][j]]

    for (i, j), kind in kinds.items():
        if kind == "door":
            continue
        if kind == GLASS:
            add("GLASS", quad(outer, i, j), [(0, 1, 2, 3)], GLASS)
            continue
        add("BODY", quad(outer, i, j), [(0, 1, 2, 3)], kind)
        add("CABIN_shell", quad(inner, i, j), [(3, 2, 1, 0)], TRIM)
    # rims close the gap between outside and inside, and frame every window and door
    for (i, j), kind in kinds.items():
        if kind == GLASS or kind == "door":
            continue
        for di, dj, a, b in ((-1, 0, (0, 0), (0, 1)), (1, 0, (1, 1), (1, 0)), (0, -1, (1, 0), (0, 0)), (0, 1, (0, 1), (1, 1))):
            other = kinds.get((i + di, (j + dj) % AROUND))
            if other != GLASS and other != "door":
                continue
            p = [rows[i + r][(j + c) % AROUND] for rows, (r, c) in
                 ((outer, a), (outer, b), (inner, b), (inner, a))]
            add("BODY", p, [(3, 2, 1, 0)], RUBBER, False)
    # close the two ends
    for i, flip in ((0, False), (rings, True)):
        ring = outer[i]
        face = list(range(AROUND))
        add("BODY", ring, [face if flip else face[::-1]], TEAL, False)


def build_door(side, name):
    """A sliding door cut from the skin, a little outside it, with a window and the flower motif."""
    ny, nz = 30, 30
    z0, z1, y0, y1 = DOOR_Z[0] - .04, DOOR_Z[1] + .04, DOOR_Y[0] - .03, DOOR_Y[1] + .03

    def at(z, y, out):
        return (side * (side_x(z, y) + out), y, z)

    def height(j, z):                       # rows bend with the stripe
        lines = [y0, stripe(z), stripe(z) + .075, 1.48, 1.98, y1]
        k, rows = 0, (7, 2, 5, 10, 6)
        while j > rows[k]:
            j -= rows[k]
            k += 1
        return lerp(lines[k], lines[k + 1], j / rows[k])

    for i in range(nz):
        for j in range(ny):
            za, zb = lerp(z0, z1, i / nz), lerp(z0, z1, (i + 1) / nz)
            corners = [(za, height(j, za)), (zb, height(j, zb)), (zb, height(j + 1, zb)), (za, height(j + 1, za))]
            zc, yc = (za + zb) / 2, sum(c[1] for c in corners) / 4
            window = 2 <= i < nz - 2 and 1.48 < yc < 1.98
            paint = CREAM if yc < stripe(zc) else PINK if yc < stripe(zc) + .075 else TEAL
            order = (0, 1, 2, 3) if side < 0 else (3, 2, 1, 0)
            if window:
                add(name, [at(z, y, .03) for z, y in corners], [order], GLASS)
                continue
            add(name, [at(z, y, .035) for z, y in corners], [order], paint)
            add(name, [at(z, y, .015) for z, y in corners], [order[::-1]], TRIM)
    mid = (z0 + z1) / 2
    left, right = lerp(z0, z1, 2 / nz), lerp(z0, z1, 1 - 2 / nz)
    frame = [at(left, 1.47, .042), at(right, 1.47, .042), at(right, 1.99, .042), at(left, 1.99, .042)]
    tube(name, frame, .014, RUBBER, 6, True)
    edge = [at(lerp(z0, z1, i / 8), y0, .03) for i in range(9)] + [at(z1, lerp(y0, y1, i / 8), .03) for i in range(1, 9)] \
        + [at(lerp(z1, z0, i / 8), y1, .03) for i in range(1, 9)] + [at(z0, lerp(y1, y0, i / 8), .03) for i in range(1, 8)]
    tube(name, edge, .016, DARK, 6, True)
    tube(name, [at(z1 - .16, 1.36, .045), at(z1 - .16, 1.36, .08), at(z1 - .34, 1.36, .08), at(z1 - .34, 1.36, .045)], .014, METAL, 6)

    def wrap(u, v, out):                    # u along the door towards the nose, v up
        return at(mid + u, v, out)

    sakura(name, wrap, side, .16, 1.00, .155)
    sakura(name, wrap, side, .40, 1.19, .085)
    shapla(name, wrap, side, -.28, .97, .17)


def petal(obj, wrap, side, cx, cy, angle, outline, mat, out):
    pts = [(cx, cy)]
    for r, t in outline:
        pts.append((cx + (r * cos(angle) - t * sin(angle)), cy + (r * sin(angle) + t * cos(angle))))
    verts = [wrap(u * -side, v, out) for u, v in pts]
    faces = [(0, i, i + 1) for i in range(1, len(pts) - 1)]
    add(obj, verts, faces, mat, False)


def sakura(obj, wrap, side, cx, cy, size):
    outline = [(size * r, size * t) for r, t in ((.25, -.2), (.62, -.36), (.97, -.22), (.85, 0), (.97, .22), (.62, .36), (.25, .2))]
    for k in range(5):
        petal(obj, wrap, side, cx, cy, pi / 2 + k * tau / 5, outline, PINK if wrap(0, cy, 0)[1] < 1.16 else PETAL, .047)
    for k in range(8):
        a = k * tau / 8
        petal(obj, wrap, side, cx, cy, a, [(size * .26, -size * .045), (size * .34, 0), (size * .26, size * .045)], POLLEN, .050)


def shapla(obj, wrap, side, cx, cy, size):
    pad = [(size * 1.15 * cos(a), size * .34 * sin(a)) for a in [k * tau / 20 for k in range(1, 20)]]
    verts = [wrap((cx + u) * -side, cy - size * .2 + v, .040) for u, v in [(0, 0)] + pad]
    add(obj, verts, [(0, i, i + 1) for i in range(1, len(pad))], LEAF, False)
    for row, (count, length, spread, out) in enumerate(((7, 1.0, 2.7, .046), (5, .78, 1.9, .050))):
        for k in range(count):
            a = pi / 2 + (k / (count - 1) - .5) * spread
            outline = [(size * length * r, size * length * t) for r, t in ((.3, -.14), (.62, -.17), (1.0, 0), (.62, .17), (.3, .14))]
            petal(obj, wrap, side, cx, cy - size * .12, a, outline, PETAL, out + .0004 * k)
    petal(obj, wrap, side, cx, cy - size * .12, pi / 2, [(size * .2, -size * .17), (size * .36, 0), (size * .2, size * .17)], POLLEN, .055)


def tube(obj, points, radius, mat, sides=10, closed=False, radii=None):
    pts = [Vector(p) for p in points]
    n = len(pts)
    verts = []
    for i, p in enumerate(pts):
        a = pts[(i - 1) % n] if closed or i > 0 else p
        b = pts[(i + 1) % n] if closed or i < n - 1 else p
        t = (b - a).normalized()
        ref = Vector((0, 1, 0)) if abs(t.y) < .9 else Vector((1, 0, 0))
        u = t.cross(ref).normalized()
        v = t.cross(u)
        r = radii[i] if radii else radius
        verts += [p + (u * cos(k * tau / sides) + v * sin(k * tau / sides)) * r for k in range(sides)]
    faces = []
    for i in range(n if closed else n - 1):
        for k in range(sides):
            a, b = i * sides, ((i + 1) % n) * sides
            faces.append((a + k, a + (k + 1) % sides, b + (k + 1) % sides, b + k))
    add(obj, verts, faces, mat)
    if not closed:
        add(obj, verts[:sides], [tuple(range(sides))[::-1]], mat, False)
        add(obj, verts[-sides:], [tuple(range(sides))], mat, False)


def box(obj, centre, size, mat, bevel=.02, turn=0.0):
    """A box with cut corners; `turn` tips it about the x axis (positive: top goes back)."""
    hx, hy, hz = (s / 2 for s in size)
    b = min(bevel, hx * .9, hy * .9, hz * .9)
    pts = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                pts += [(sx * hx, sy * (hy - b), sz * (hz - b)), (sx * (hx - b), sy * hy, sz * (hz - b)), (sx * (hx - b), sy * (hy - b), sz * hz)]
    bm = bmesh.new()
    for p in pts:
        bm.verts.new(p)
    bmesh.ops.convex_hull(bm, input=bm.verts)
    bm.verts.ensure_lookup_table()
    bm.normal_update()
    bm.verts.index_update()
    c, s = cos(turn), sin(turn)
    verts = [(centre[0] + v.co.x, centre[1] + v.co.y * c + v.co.z * s, centre[2] - v.co.y * s + v.co.z * c) for v in bm.verts]
    add(obj, verts, [[v.index for v in f.verts] for f in bm.faces], mat, False)
    bm.free()


def plate(obj, outline, thick, mat, axis=0, edge=None):
    """A flat shape pulled into a thin slab along x (axis 0) or y (axis 1)."""
    def at(p, d):
        return (d, p[1], p[0]) if axis == 0 else (p[0], d, p[1])
    n = len(outline)
    verts = [at(p, -thick / 2) for p in outline] + [at(p, thick / 2) for p in outline]
    sides = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    area = sum(outline[i][0] * outline[(i + 1) % n][1] - outline[(i + 1) % n][0] * outline[i][1] for i in range(n))
    front, back = list(range(n, 2 * n)), list(range(n))
    if (area > 0) == (axis == 0):
        front, back = front[::-1], back[::-1]
        sides = [f[::-1] for f in sides]
    add(obj, verts, [front, back[::-1]] + sides, mat, False)


def build_tail():
    zs = [-2.1, -2.8, -3.6, -4.4, -5.2, -5.9, -6.45]
    pts = [(0, 1.90 + .022 * (-z - 2.1) * 2, z) for z in zs]
    radii = [.40, .30, .25, .21, .18, .15, .09]
    tube("BODY", pts, 0, TEAL, 24, radii=radii)
    tube("BODY", [(0, pts[1][1], -3.05), (0, pts[1][1] + .004, -3.2)], .29, PINK, 24)
    tube("BODY", [(0, pts[1][1] + .005, -3.24), (0, pts[1][1] + .012, -3.5)], .275, CREAM, 24)
    # fin, lower fin and stabilisers
    plate("BODY", [(-5.55, 2.1), (-6.25, 3.35), (-6.72, 3.35), (-6.62, 2.45), (-6.5, 2.0)], .09, TEAL)
    plate("BODY", [(-5.8, 1.95), (-6.45, 1.95), (-6.55, 1.35), (-6.3, 1.35)], .06, CREAM)
    plate("BODY", [(-6.33, 3.35), (-6.72, 3.35), (-6.71, 3.21), (-6.27, 3.21)], .1, TIP)
    for side in (-1, 1):
        wing = [(side * .15, -4.3), (side * 1.2, -4.55), (side * 1.2, -4.85), (side * .15, -4.82)]
        add("BODY", [(x, 1.99, z) for x, z in wing], [(0, 1, 2, 3) if side > 0 else (3, 2, 1, 0)], TEAL, False)
        add("BODY", [(x, 1.95, z) for x, z in wing], [(3, 2, 1, 0) if side > 0 else (0, 1, 2, 3)], CREAM, False)
        tube("BODY", [(x, 1.97, z) for x, z in wing], .022, TEAL, 8, True)
        fin = [(-4.5, 1.78), (-4.68, 2.28), (-4.92, 2.28), (-4.86, 1.78)]
        base = len(parts["BODY"][0])
        plate("BODY", fin, .035, TEAL)
        for v in parts["BODY"][0][base:]:
            v.x += side * 1.21
        # flowers on both sides of the fin

        def wrap(u, v, out, s=side):
            return (s * (out + .002), v, -6.22 + u)

        sakura("BODY", wrap, side, -.05 * side, 2.78, .19)
        sakura("BODY", wrap, side, .2 * side, 2.47, .1)
    tube("BODY", [(0, 2.06, -6.2), (.2, 2.06, -6.2)], .07, DARK, 14)
    tube("BODY", [(0, 1.45, -5.95), (0, 1.12, -6.35), (0, 1.14, -6.55)], .022, METAL, 8)


def build_engine():
    """The cowling on the roof, intakes, exhausts and the rotor mast."""
    prof = [(1.05, .05, 2.45), (.75, .46, 2.72), (.2, .60, 2.90), (-.6, .62, 2.93), (-1.3, .52, 2.82), (-2.0, .34, 2.55), (-2.55, .16, 2.25)]
    n = 36
    rows = []
    for z, w, top in prof:
        low = min(top - .12, 2.30)
        row = []
        for k in range(n + 1):
            a = k / n * pi
            c, s = cos(a), sin(a)
            row.append((w * abs(c) ** .7 * (1 if c >= 0 else -1), low + (top - low) * abs(s) ** .7, z))
        rows.append(row)
    for i in range(len(rows) - 1):
        for k in range(n):
            add("BODY", [rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]], [(3, 2, 1, 0)], TEAL if i != 1 or not 6 < k < n - 7 else DARK)
    for side in (-1, 1):
        box("BODY", (side * .53, 2.62, .12), (.14, .26, .5), DARK, .05)
        for k in range(5):
            box("BODY", (side * .605, 2.53 + k * .048, .12), (.02, .014, .44), METAL, .004)
        tube("BODY", [(side * .3, 2.68, -1.45), (side * .38, 2.80, -1.9), (side * .42, 2.84, -2.12)], .11, METAL, 16)
        tube("BODY", [(side * .42, 2.84, -2.121), (side * .425, 2.842, -2.135)], .085, DARK, 16)
    tube("BODY", [(0, 2.85, -.2), (0, 3.22, -.2)], .12, METAL, 18)
    tube("BODY", [(0, 2.90, -.2), (0, 3.0, -.2)], .2, DARK, 18)
    for k in range(3):
        a = k * tau / 3
        tube("BODY", [(.3 * cos(a), 2.86, -.2 + .3 * sin(a)), (.09 * cos(a), 3.17, -.2 + .09 * sin(a))], .025, METAL, 8)


def blade(obj, hub, direction, across, up, length, chord, root):
    """One aerofoil blade from the hub outwards."""
    d, a, u = Vector(direction), Vector(across), Vector(up)
    section = [(.5, 0), (.3, .055), (0, .075), (-.3, .045), (-.5, .006), (-.3, -.012), (0, -.02), (.3, -.018)]
    spans = [root + (length - root) * t for t in (0, .03, .09, .2, .35, .5, .65, .8, .9, .905, .97, 1.0)]
    rows = []
    for r in spans:
        t = (r - root) / (length - root)
        c = chord * (.55 + .45 * min(t / .08, 1)) * (1 - .35 * max(t - .95, 0) / .05)
        twist = .16 * (1 - t) - .02
        droop = -.11 * t * t * (length / 5)
        rows.append([Vector(hub) + d * r + a * (x * cos(twist) - y * sin(twist)) * c + u * ((x * sin(twist) + y * cos(twist)) * c + droop) for x, y in section])
    k = len(section)
    for i in range(len(rows) - 1):
        for j in range(k):
            f = [rows[i][j], rows[i][(j + 1) % k], rows[i + 1][(j + 1) % k], rows[i + 1][j]]
            add(obj, f, [(0, 1, 2, 3)], TIP if spans[i] > length * .9 else BLADE)
    add(obj, rows[0], [tuple(range(k))[::-1]], BLADE, False)
    add(obj, rows[-1], [tuple(range(k))], TIP, False)


def build_rotors():
    hub = (0, 3.30, -.2)
    tube("ROTOR_MAIN", [(0, 3.20, -.2), (0, 3.36, -.2)], .17, DARK, 20)
    tube("ROTOR_MAIN", [(0, 3.36, -.2), (0, 3.44, -.2), (0, 3.47, -.2)], 0, METAL, 20, radii=[.12, .07, .02])
    for k in range(4):
        a = k * tau / 4 + pi / 4
        d = (cos(a), 0, sin(a))
        c = (sin(a), 0, -cos(a))
        tube("ROTOR_MAIN", [Vector(hub) + Vector(d) * .1, Vector(hub) + Vector(d) * .62], .045, METAL, 10)
        blade("ROTOR_MAIN", hub, d, c, (0, 1, 0), 5.0, .29, .58)
        tube("ROTOR_MAIN", [Vector(hub) + Vector(d) * .42 + Vector(c) * .1, Vector((0, 3.12, -.2)) + Vector(d) * .24 + Vector(c) * .12], .016, METAL, 6)
    tail = (.26, 2.06, -6.2)
    tube("ROTOR_TAIL", [(.19, 2.06, -6.2), (.32, 2.06, -6.2)], .055, METAL, 14)
    for k in range(2):
        a = k * pi + .5
        d = (0, sin(a), cos(a))
        c = (0, cos(a), -sin(a))
        blade("ROTOR_TAIL", tail, d, c, (1, 0, 0), .88, .15, .08)


def build_skids():
    for side in (-1, 1):
        x = side * 1.12
        tube("BODY", [(x, .34, 2.45), (x, .17, 2.28), (x, .075, 2.0), (x, .065, 1.6), (x, .065, -1.35), (x, .09, -1.65)], .062, DARK, 14)
        for z in (1.15, -.85):
            tube("BODY", [(x, .07, z), (side * 1.02, .36, z), (side * .78, .66, z), (side * .4, .72, z), (0, .72, z)], .05, DARK, 12)
            box("BODY", (x, .09, z), (.11, .07, .22), METAL, .02)
        box("BODY", (side * 1.13, .42, -.29), (.26, .05, 1.5), METAL, .015)        # step below the door
        for z in (.3, -.9):
            tube("BODY", [(side * 1.12, .1, z), (side * 1.13, .41, z)], .022, DARK, 8)


def seat(x, z, back_to=1.98):
    box("CABIN_seats", (x, 1.13, z + .05), (.5, .11, .50), SEAT, .045)
    box("CABIN_seats", (x, 1.53, z - .25), (.48, back_to - 1.2, .09), SEAT, .04, .12)
    box("CABIN_seats", (x, back_to - .02, z - .31), (.3, .14, .08), SEAT, .04, .12)
    for dx in (-.19, .19):
        tube("CABIN_seats", [(x + dx, FLOOR, z + .2), (x + dx, 1.08, z + .16), (x + dx, 1.08, z - .16), (x + dx, FLOOR, z - .2)], .02, METAL, 8)
    for dx in (-.11, .11):
        tube("CABIN_seats", [(x + dx, 1.19, z - .15), (x + dx, 1.5, z - .18), (x + dx, 1.85, z - .22)], .018, BELT, 6)


def build_cabin():
    # floor, fitted to the hull, and the wall behind the rear bench
    zs = [-1.45 + i * .185 for i in range(21)]
    for a, b in zip(zs, zs[1:]):
        wa, wb = side_x(a, FLOOR) - .04, side_x(b, FLOOR) - .04
        add("CABIN_shell", [(-wa, FLOOR, a), (wa, FLOOR, a), (wb, FLOOR, b), (-wb, FLOOR, b)], [(3, 2, 1, 0)], DARK, False)
    for k in range(-4, 5):
        box("CABIN_shell", (k * .19, FLOOR + .006, -.15), (.02, .012, 2.4), METAL, .003)
    wall = [(side_x(-1.45, y) - .04, y) for y in (FLOOR, 1.1, 1.5, 1.9, 2.15, 2.32)]
    ring = [(x, y, -1.45) for x, y in wall] + [(-x, y, -1.45) for x, y in reversed(wall)]
    add("CABIN_shell", ring, [tuple(range(len(ring)))], TRIM, False)
    seat(-.46, .93)
    seat(.46, .93)
    for x in (-.62, 0, .62):
        seat(x, -.98, 1.96)
    # instrument panel, glare shield and centre console
    box("CABIN_dash", (0, 1.27, 1.95), (1.5, .40, .16), DARK, .05, -.18)
    box("CABIN_dash", (0, 1.50, 1.98), (1.6, .05, .34), RUBBER, .02, .08)
    box("CABIN_dash", (0, 1.0, 1.72), (.24, .38, .5), DARK, .03)
    box("CABIN_dash", (0, .9, 1.9), (1.5, .08, .3), DARK, .02)
    for side in (-.46, .46):
        for i, (dx, dy) in enumerate(((-.2, .08), (-.04, .08), (.12, .08), (-.2, -.08), (-.04, -.08), (.12, -.08))):
            x, y = side + dx, 1.29 + dy
            z = 1.862 + (y - 1.27) * .18
            tube("CABIN_dash", [(x, y, z), (x, y, z - .012)], .062, METAL, 16)
            tube("CABIN_dash", [(x, y, z - .006), (x, y, z - .016)], .052, SCREEN, 16)
            a = i * 1.3
            box("CABIN_dash", (x + .02 * cos(a), y + .02 * sin(a), z - .019), (.008 + .034 * abs(cos(a)), .008 + .034 * abs(sin(a)), .004), GAUGE, .002)
    for i in range(3):
        box("CABIN_dash", (0, 1.36 - i * .1, 1.852 - i * .018), (.16, .07, .012), SCREEN, .004)
        for k in range(4):
            box("CABIN_dash", (-.075 + k * .05, 1.2, 1.55 + i * .07), (.025, .02, .025), [GAUGE, BELT, METAL][i], .004)
    for k in range(7):
        box("CABIN_dash", (-.24 + k * .08, 2.36, .95), (.035, .025, .06), METAL, .008)
    box("CABIN_dash", (0, 2.39, .95), (.66, .04, .26), DARK, .015)
    # sticks and pedals for both front seats; the pilot's (x below zero) move
    for x, stick, lever in ((-.46, "STICK", "COLLECTIVE"), (.46, "CABIN_dash", "CABIN_dash")):
        tube(stick, [(x, FLOOR, 1.36), (x, 1.05, 1.34), (x, 1.30, 1.27), (x, 1.40, 1.25)], .019, METAL, 10)
        tube(stick, [(x, 1.36, 1.255), (x, 1.47, 1.245)], .032, RUBBER, 12)
        box(stick, (x, 1.48, 1.245), (.05, .03, .05), BELT, .01)
        tube(lever, [(x + .31, .92, .72), (x + .31, 1.12, 1.02), (x + .31, 1.22, 1.14)], .022, METAL, 10)
        tube(lever, [(x + .31, 1.19, 1.11), (x + .31, 1.26, 1.19)], .034, RUBBER, 12)
        for dx in (-.11, .11):
            tube("CABIN_dash", [(x + dx, FLOOR, 1.72), (x + dx, .92, 1.66)], .016, METAL, 8)
            box("CABIN_dash", (x + dx, .95, 1.66), (.1, .13, .025), RUBBER, .008, -.3)
    # grab handles, a first aid box and a fire bottle
    for side in (-1, 1):
        tube("CABIN_shell", [(side * .72, 2.27, .25), (side * .68, 2.17, .18), (side * .68, 2.17, -.28), (side * .72, 2.27, -.35)], .016, BELT, 8)
    box("CABIN_shell", (0, 1.95, -1.39), (.4, .28, .1), PETAL, .03)
    box("CABIN_shell", (0, 1.95, -1.33), (.16, .05, .01), LEAF, .004)
    box("CABIN_shell", (0, 1.95, -1.33), (.05, .16, .01), LEAF, .004)
    tube("CABIN_shell", [(.34, .95, 1.55), (.34, 1.25, 1.55)], .055, BELT, 14)


def lamp(obj, p, r, mat):
    tube(obj, [(p[0], p[1] - r, p[2]), (p[0], p[1] - r * .5, p[2]), (p[0], p[1] + r * .5, p[2]), (p[0], p[1] + r, p[2])], 0, mat, 12,
         radii=[r * .3, r, r, r * .3])


def build_details():
    lamp("BODY", (1.22, 1.99, -4.68), .05, RED)     # red on the left (port side)
    lamp("BODY", (-1.22, 1.99, -4.68), .05, GREEN)
    lamp("BODY", (0, 2.03, -6.56), .045, WHITE)
    lamp("BODY", (0, 3.4, -6.5), .055, BEACON)
    tube("BODY", [(0, .66, 1.95), (0, .55, 1.98)], .1, DARK, 18)          # search light under the nose
    tube("BODY", [(0, .55, 1.98), (0, .535, 1.985)], .08, WHITE, 18)
    for side in (-1, 1):                                                  # wipers, handles, door rails
        tube("BODY", [(side * .15, 1.55, 2.66), (side * .34, 1.82, 2.45)], .01, DARK, 6)
        rail = [(side * (side_x(z, 2.17) + .035), 2.17, z) for z in (-1.75, -1.4, -1.0, -.5, 0, .4)]
        tube("BODY", rail, .022, METAL, 8)
        rail = [(side * (side_x(z, .76) + .03), .76, z) for z in (-1.7, -1.0, -.4, .4)]
        tube("BODY", rail, .016, METAL, 8)
        tube("BODY", [(side * (side_x(.72, 1.2) + .02), 1.2, .72), (side * (side_x(.86, 1.2) + .02), 1.2, .86)], .015, METAL, 8)
        seam = [(side * (side_x(z, y) + .004), y, z) for z, y in ((.48, .78), (.48, 1.4), (.5, 2.2), (.9, 2.24), (1.45, 2.12), (1.52, 1.4), (1.5, .9), (1.2, .72), (.48, .78))]
        tube("BODY", seam, .008, DARK, 6)
    tube("BODY", [(.3, 2.45, 1.0), (.3, 2.75, .85)], .012, DARK, 6)
    tube("BODY", [(0, 2.36, -3.4), (0, 2.66, -3.55)], .012, DARK, 6)


ORIGINS = {"ROTOR_MAIN": (0, 3.30, -.2), "ROTOR_TAIL": (.26, 2.06, -6.2), "STICK": (-.46, FLOOR, 1.36), "COLLECTIVE": (-.15, .92, .72)}


def finish():
    total = 0
    for name, (verts, faces, mats, smooth) in parts.items():
        origin = Vector(ORIGINS.get(name, (0, 0, 0)))
        index = {}
        points, remap = [], []
        for v in verts:                       # weld, so that the smooth skin shades smoothly
            key = (round(v.x, 4), round(v.y, 4), round(v.z, 4))
            if key not in index:
                index[key] = len(points)
                points.append(B(v - origin))
            remap.append(index[key])
        data = bpy.data.meshes.new(name)
        used = []
        clean = []
        for i, f in enumerate(faces):
            g = []
            for k in f:
                if remap[k] not in g:
                    g.append(remap[k])
            if len(g) >= 3:
                clean.append(g)
                used.append(i)
        data.from_pydata(points, [], clean)
        slots = []
        for poly, i in zip(data.polygons, used):
            if mats[i] not in slots:
                slots.append(mats[i])
                data.materials.append(mats[i])
            poly.material_index = slots.index(mats[i])
            poly.use_smooth = smooth[i]
        data.update()
        data.set_sharp_from_angle(angle=.75)
        obj = bpy.data.objects.new(name, data)
        obj.location = B(origin)
        bpy.context.collection.objects.link(obj)
        tris = sum(len(p.vertices) - 2 for p in data.polygons)
        total += tris
        print(f"{name:14s} {tris}")
    print("triangles", total)
    OUT.parent.mkdir(exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_yup=True, export_apply=True, export_animations=False)


build_hull()
build_door(1, "DOOR_L")
build_door(-1, "DOOR_R")
build_tail()
build_engine()
build_rotors()
build_skids()
build_cabin()
build_details()
finish()
