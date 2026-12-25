"""The head: shape, colors, and how the face moves.
Units here are millimetres: x to the character's left, f forward, z up; the origin is between the eyes on the
line through the ears. All functions take points as an N x 3 array."""
import numpy as np
from spec import V
from sdf import (A, bump, box, capsule, chain, cut, ellipsoid, fine, axis, length, relax, rot, smax, smin, sphere, step, surface)

EYE = A([31.5, 66.5, 0.0])
R = 12.6                       # eyeball radius
LID = 3.3                      # eyelid thickness
MOUTH = 25.5 * (.97 if V["female"] else 1.0)      # half width of the mouth


def side(p):
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    return q


# ---- the lines the face is drawn with
def brow_line(s):
    """Height of the eyebrow; s runs from 0 next to the nose to 1 at the outer end."""
    return 16.2 + 5.6 * np.sin(np.clip(s * 1.12, 0, 1) ** 1.35 * np.pi * .78) - 1.5 * s


def lid_upper(dx):
    s = np.clip((dx + .8) / 14.0, -1, 1)
    return 4.15 * V["eye_open"] * (1 - np.abs(s) ** 2.2) ** .75 + dx * .085


def lid_lower(dx):
    s = np.clip((dx - 1.0) / 14.0, -1, 1)
    return -4.7 * (.5 + .5 * V["eye_open"]) * (1 - np.abs(s) ** 2.4) ** .8 + dx * .075


def slit(x):
    s = np.minimum(np.abs(x) / MOUTH, 1.6)
    return -68.0 - 1.0 * bump(x, 0, 6) + 1.1 * bump(np.abs(x), 11, 7) - 1.2 * step(.7, 1.0, s)


def lip_top(x):
    s = np.clip(np.abs(x) / MOUTH, 0, 1)
    return slit(x) + 8.2 * (1 - s ** 1.9) - 1.7 * bump(x, 0, 3.6)


def lip_bottom(x):
    s = np.clip(np.abs(x) / MOUTH, 0, 1)
    return slit(x) - 10.2 * (1 - s ** 2.3)


def neck_form(q):
    """Neck, shoulder slope and upper chest; clothes use the same shape so that collars follow it."""
    n, wide = V["neck"], .86 if V["female"] else 1.0
    neck = smin(capsule(q, (0, -24, -55), (0, -32, -178), 46.0 * n, 52 * n), capsule(q, (12, -8, -80), (6, -10, -165), 35 * n, 38 * n), 24)
    neck = smin(neck, capsule(q, (54 * n, -30, -42), (10, 13, -184), 5.5 * n, 6), 34)        # neck muscle
    if not V["female"]:
        neck = smin(neck, ellipsoid(q, (0, 16, -128), (5, 7, 11)), 20)
    neck = smin(neck, capsule(q, (20, -55, -122), (118 * wide, -40, -212), 27 * n, 27), 46)   # shoulder slope
    neck = smin(neck, ellipsoid(q, (0, -25, -238), (150 * wide, 62 * wide, 52)), 40)
    neck = smin(neck, capsule(q, (18, 17, -192), (112 * wide, -4, -184), 7, 8), 30)           # collar bone
    return neck


def shape(p):
    q = side(p)
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    # skull and face masses
    d = ellipsoid(q, (0, -10, 38), (75.5, 97, 79))
    d = smin(d, ellipsoid(q, (0, 34, 42), (62, 52, 46)), 24)
    d = smin(d, ellipsoid(q, (0, 32, -34), (55, 50, 58)), 30)
    jx, jr, ch, cz = V["jaw_x"], V["jaw_r"], V["chin"], V["chin_z"]
    d = smin(d, chain(q, [(54 * jx, 6, -44), (50 * jx, 14, -70 + cz), (29 * jx, 54, -96 + cz), (9.5 * jx, 71, -101 + cz)], [15 * jr, 13.6 * jr, 12.8 * jr, 13.4 * jr]), 26)   # jaw line
    d = smin(d, ellipsoid(q, (35, 39, -55), (19.5 * V["cheek"], 29, 25 * V["cheek"])), 26)                            # soft cheek
    d = smin(d, ellipsoid(q, (0, 73.2, -100.5 + cz), (20 * ch, 13 * ch, 13 * ch)), 15)                        # chin
    d = smin(d, ellipsoid(q, (43, 52.5, -24), (18.5, 21.5, 14), rot(0, 0, 25)), 30 if V["female"] else 22)          # cheekbone
    if V["female"]:
        d = smin(d, ellipsoid(q, (31, 49, -52), (21, 25, 25)), 30)                        # softer cheek
        d = smin(d, ellipsoid(q, (20, 56, -78), (13, 16, 13)), 26)
    b = V["brow"]
    d = smin(d, chain(q, [(7, 82.5 + b, 15), (24, 79.5 + 1.6 * b, 19), (43, 66 + 1.5 * b, 16)], [6.0, 6.2, 6.0]), 22)  # brow ridge
    # eye sockets, then the lids as a thin shell around the eyeball
    d = cut(d, ellipsoid(q, (32, 91, 0), (19, 15.5, 12.5)), 14)
    d = smin(d, sphere(q, EYE, R + LID), 5)
    # nose
    k = V["nose"]
    n = capsule(q, (0, 78.5, 10), (0, 97.5 + 1.5 * k, -29), 6.4 * k, 7.6 * k)
    n = smin(n, ellipsoid(q, (0, 101 + 1.5 * k, -33), (9.4 * k, 9.8 * k, 8.8 * k)), 6)
    n = smin(n, ellipsoid(q, (11.2 * k, 89.5, -37), (5.5 * k, 10 * k, 7.0 * k), rot(0, 0, 12)), 9)
    d = smin(d, n, 11)
    d = cut(d, ellipsoid(q, (15.5, 102, -25), (3, 6, 6)), 10)                              # above the nostril wing
    d = cut(d, ellipsoid(q, (6.3, 95.5, -45.5), (3.7, 6.2, 7.0), rot(-20, 0, 10)), 2.4)     # nostril
    # mouth: soft mound, lips
    d = smin(d, ellipsoid(q, (0, 62, -67), (33, 25, 27)), 16)
    d = cut(d, capsule(q, (0, 95, -47), (0, 94.5, -56), 3.0, 3.6), 5)                      # groove under the nose
    zs = slit(x)
    s = np.clip(x / MOUTH, 0, 1.2)
    front = 87.8 - 15.5 * s ** 2.2                                                        # lip line seen from above
    up = np.sqrt(((z - zs - 3.4 * (1 - s ** 2) - .7) / 1.15) ** 2 + (f - front + 1.0) ** 2) - (5.25 * V["lip"] * (1 - .74 * s ** 2.4))
    lo = np.sqrt(((z - zs + 4.7 * (1 - s ** 2) + .9) / 1.2) ** 2 + (f - front + 1.4) ** 2) - (5.85 * V["lip"] * (1 - .76 * s ** 2.4))
    ends = (x - MOUTH + .5)
    d = smin(d, smax(np.minimum(up, lo), ends, 3), 5.5)
    d = cut(d, ellipsoid(q, (0, 90, -86), (17, 6, 4.0)), 7)                                # below the lower lip
    d = cut(d, sphere(q, (29.5, 81 + (1.6 if V["female"] else 0), -69.5), 3.2), 7)                # mouth corner
    # ear
    e = q - A([72.5, -13, -8])
    e = e @ rot(0, 0, -13) @ rot(-12, 0, 0)
    ex, ef, ez = e[..., 0], e[..., 1], e[..., 2]
    wide = 16.5 + 3.3 * step(-22, 14, ez)
    disc = np.sqrt((ef / wide) ** 2 + (ez / 29.5) ** 2)
    ear = smax(np.abs(ex - 2.5 - 2.2 * disc ** 2) - 2.2, (disc - 1) * 16, 4)
    rim = np.sqrt(((disc - .90) * 17) ** 2 + (ex - 5.4) ** 2) - 2.5
    rim = smax(rim, -(ef + 5 - ez * -.35 + 30 * step(-6, 6, ez)), 3)
    ear = smin(ear, rim, 3)
    anti = np.sqrt((np.sqrt(((ef + 3) / 10.0) ** 2 + ((ez + 2) / 17.0) ** 2) * 13 - 13) ** 2 + (ex - 4.4) ** 2) - 2.1
    anti = smax(anti, ef - 4, 3)
    ear = smin(ear, anti, 3)
    ear = smin(ear, ellipsoid(e, (4.2, 13.5, -5), (3.0, 4, 6)), 3)                           # small flap before the ear hole
    ear = smin(ear, ellipsoid(e, (3.0, 5, -26), (3.6, 8.5, 8)), 5)                           # lobe
    d = smin(d, ellipsoid(q, (64, -5, -18), (11, 17, 32)), 15)                             # where the ear joins
    d = smin(d, ear, 5)
    d = cut(d, ellipsoid(e, (8.0, 4.5, -6), (5.2, 7, 10)), 3)
    # neck and the part of the chest that shows in a collar
    neck = neck_form(q)
    d = smin(d, neck, 16)
    # openings
    dx = x - EYE[0]
    hole = smax(z - lid_upper(dx), lid_lower(dx) - z, 1.0)
    hole = smax(hole, EYE[1] + 3.5 - f, 1.0)
    d = cut(d, hole, 1.3)
    d = np.maximum(d, -sphere(q, EYE, R + .35))
    gap = smax(np.abs(z - zs) - .32, x - MOUTH + 1.0, .5)
    gap = smax(gap, 60 - f, 2)
    cave = ellipsoid(q, (0, 58, -70), (25, 25, 15))
    d = np.maximum(cut(d, cave, 1.5), -gap)
    return smax(d, -226 - z, 6)


def follow_lips(g):
    out = g.copy()
    out[..., 2] += (slit(g[..., 0]) + 68.0) * bump(g[..., 2], -68, 11) * step(45, 65, g[..., 1])
    return out


def mesh():
    xs = axis(0, 175, fine([(0, 47, 2.3), (68, 84, 3.0)], 13, .24), True)
    fs = axis(-125, 122, fine([(56, 112, 2.3), (-32, 4, 3.6)], 12, .24))
    zs = axis(-238, 130, fine([(-9, 9, 1.9), (-69.5, -66.5, .42), (-74, -62, 1.5), (-50, 24, 2.6), (-90, -50, 2.4)], 12, .20))
    v, q = surface(shape, xs, fs, zs, warp=follow_lips)
    return v, q


# ------------------------------------------------------------------ colors (multiplied with the skin color)
def tint(p):
    q = side(p)
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    c = np.ones((len(p), 3))

    def mix(col, w):
        nonlocal c
        w = np.clip(w, 0, 1)[:, None]
        c = c * (1 - w) + c * A(col) * w
    front = step(60, 75, f)
    mix((1.0, .78, .74), (.65 if V["female"] else .55) * np.exp(-length((q - A([42, 66, -30])) / A([19, 30, 16])) ** 2))       # cheeks
    mix((1.0, .78, .74), .55 * np.exp(-length((q - A([0, 105, -34])) / A([14, 14, 12])) ** 2))       # nose tip
    mix((1.0, .74, .70), .6 * step(70, 78, x) * step(-60, -20, f) * step(25, 5, f) * step(-45, -30, z) * step(35, 20, z))
    mix((.90, .84, .84), .5 * np.exp(-length((q - A([31, 80, -9])) / A([17, 14, 6])) ** 2))          # under the eyes
    beard = step(-40, -60, z) * step(-20, 20, f) * step(-122, -104, z) * (1 - .5 * step(-58, -50, z) * step(20, 30, x))
    mix((.79, .78, .80), (0 if V["female"] else .38) * beard)
    mix((.82, .80, .82), .45 * np.exp(-((z - slit(x) - 12.5) / 4.5) ** 2) * step(34, 18, x) * step(76, 84, f))   # upper lip shadow
    top, bot, zs = lip_top(x), lip_bottom(x), slit(x)
    lip = step(1.0, -.7, z - top) * step(1.2, -1.0, bot - z) * step(MOUTH + 1, MOUTH - 2.5, x) * step(66, 72, f)
    mix((.76, .33, .38) if V["female"] else (.80, .50, .49), lip * .97)
    mix((.90, .84, .86), lip * step(.5, -1.5, z - zs))                                            # the upper lip is darker
    mix((.42, .24, .24), step(1.3, .1, np.abs(z - zs)) * step(MOUTH + 2, MOUTH - 1, x) * front * .75)
    cave = step(84, 78, f + .35 * x) * step(1.25, .95, length((q - A([0, 58, -70])) / A([25, 25, 15])))
    mix((.40, .13, .12), cave)
    dx = x - EYE[0]
    near = length(q - EYE)
    rim = step(R + 2.3, R + 1.2, near) * step(EYE[1] - 2, EYE[1] + 3, f)
    mix((.95, .66, .62), rim * .8)
    mix((.55, .32, .30), step(R + 1.1, R + .5, near))
    crease = bump(z, lid_upper(np.clip(dx, -13, 13)) + 3.6, 1.0) * step(17, 11, np.abs(dx)) * step(70, 76, f)
    mix((.62, .45, .41), crease * .85)
    lash_line = bump(z, lid_upper(np.clip(dx, -12, 13)) + .7, 1.0) * step(15.5, 11, np.abs(dx)) * step(70, 76, f)
    mix((.45, .30, .27), lash_line * .8)
    s = np.clip((x - 11.5) / 38.0, 0, 1)
    soft = (2.6 * (1 - s) ** .5 + .9) * V["brow_thick"]
    brow_at = step(1.5, -.3, np.abs(z - brow_line(s) - V["brow_up"]) - soft) * step(9, 14, x) * step(51.5, 46, x) * step(55, 68, f)
    mix((.50, .39, .34), brow_at * .72 * V["brow_thick"])
    mix((.28, .15, .13), step(3.8, 2.2, length((q - A([6.3, 95.5, -46])) / A([1, 1.6, 1.6]))))          # nostrils
    mix((.62, .42, .38), .7 * np.exp(-length((q - A([79, -8, -14])) / A([6, 6, 9])) ** 2))
    return c


# ------------------------------------------------------------------ movement
def lower_part(p):
    """1 for what hangs on the jaw, 0 for what stays on the skull."""
    q = side(p)
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    out = step(MOUTH - 3, MOUTH + 26, x) * 16 + step(72, 40, f) * 7 + .28
    w = .5 + .5 * np.tanh((slit(x) - z) / out)
    w = w * step(-28, 22, f + .12 * x) * step(-140, -112, z + .40 * np.maximum(f - 25, 0))
    return np.where(w < .02, 0, np.where(w > .985, 1, w))


JAW_PIVOT = A([0, 4.0, -24.0])


def turn(p, pivot, deg):
    """Turn about the left-right axis; positive opens the jaw."""
    t = np.radians(deg)
    q = p - pivot
    c, s = np.cos(t), np.sin(t)
    return np.stack([q[..., 0], q[..., 1] * c + q[..., 2] * s, -q[..., 1] * s + q[..., 2] * c], -1) + pivot


def lid_angle(z, dx):
    r = np.sqrt(np.maximum((R + 1.4) ** 2 - dx ** 2, 16))
    return np.degrees(np.arcsin(np.clip(z / r, -.95, .95)))


def blink(p, sgn, amount=1.0, squint=0.0, angle_only=False):
    """The upper lid slides down over the ball; the lower lid rises a little."""
    c = EYE * A([sgn, 1, 1])
    q = p - c
    dx = np.clip(q[..., 0] * sgn, -13.2, 13.2)
    rad = length(q)
    ang = np.degrees(np.arctan2(q[..., 2], q[..., 1]))
    up, lo = lid_angle(lid_upper(dx), dx), lid_angle(lid_lower(dx), dx)
    meet = lo + (up - lo) * (.16 + .30 * squint)
    top, low = 74.0, -62.0
    new = np.where(ang > (up + lo) / 2,
                   np.where(ang < top, meet - .7 + (np.maximum(ang, up - 6) - up) * (top - meet) / (top - up), ang),
                   np.where(ang > low, meet + .7 + (np.minimum(ang, lo + 6) - lo) * (low - meet) / (low - lo), ang))
    w = step(R + 8.5, R + 3.0, rad) * step(-4, 3, q[..., 1]) * step(19, 13.5, np.abs(q[..., 0])) * amount
    t = np.radians((new - ang) * w)
    if angle_only:
        return t
    out = q.copy()
    co, si = np.cos(t), np.sin(t)
    out[..., 1] = q[..., 1] * co - q[..., 2] * si
    out[..., 2] = q[..., 1] * si + q[..., 2] * co
    grow = np.maximum(0, (R + .5) - length(out)) * (w > 0) * (rad > R + .2)
    out = out * (1 + grow / np.maximum(length(out), 1))[..., None]
    return np.where((rad > R + .2)[..., None], out - q, 0)


def _face(p):
    q = side(p)
    sg = np.where(p[..., 0] < 0, -1.0, 1.0)
    return q, sg, step(35, 62, q[..., 1])


def lips_weight(p, soft=9.0):
    """How much a point belongs to the lip ring; upper and lower part separately."""
    q, sg, fr = _face(p)
    x, z = q[..., 0], q[..., 2]
    zs = slit(x)
    low = .5 + .5 * np.tanh((zs - z) / .3)
    reach = np.where(z > zs, z - lip_top(x), lip_bottom(x) - z)
    ring = step(soft, 0, reach) * step(MOUTH + 14, MOUTH - 3, x) * step(52, 72, q[..., 1] + .35 * x)
    return ring * (1 - low), ring * low, fr


def corner_weight(p, wx=15.0, wz=13.0):
    q, sg, fr = _face(p)
    return np.exp(-((q[..., 0] - MOUTH) / wx) ** 2 - ((q[..., 2] + 69) / wz) ** 2) * fr, sg


def vec(x, f, z):
    return np.stack(np.broadcast_arrays(x, f, z), -1).astype(float)


def pucker(p, amount, forward):
    up, lo, fr = lips_weight(p, 15)
    q, sg, _ = _face(p)
    w = np.maximum(up, lo)
    near = np.exp(-(q[..., 0] / 30) ** 2)
    x = np.maximum(w, .55 * corner_weight(p, 18, 16)[0])
    return vec(-p[..., 0] * amount * x, forward * w * near, 0 * w)


def lip_open(p, up_mm, low_mm):
    up, lo, _ = lips_weight(p, 12)
    q = side(p)
    arch = np.clip(1 - (q[..., 0] / (MOUTH + 1)) ** 2, 0, 1) ** .6
    return vec(0 * up, 0 * up, (up * up_mm - lo * low_mm) * arch)


def jaw(p, deg):
    return (turn(p, JAW_PIVOT, deg) - p) * lower_part(p)[..., None]


def smile(p, sgn=0, a=1.0):
    w, sg = corner_weight(p, 17, 15)
    q, _, fr = _face(p)
    if sgn:
        w = w * step(-6, 6, p[..., 0] * sgn)
    cheek = np.exp(-length((q - A([39, 66, -33])) / A([16, 26, 15])) ** 2)
    if sgn:
        cheek = cheek * step(-6, 6, p[..., 0] * sgn)
    return a * vec(sg * (w * 6.2 + cheek * 1.2), -w * 4.6 + cheek * 2.6, w * 5.6 + cheek * 3.2)


def frown(p, sgn=0):
    w, sg = corner_weight(p, 14, 14)
    if sgn:
        w = w * step(-6, 6, p[..., 0] * sgn)
    return vec(sg * w * 1.2, -w * 1.0, -w * 5.6)


def brow(p, inner, outer, squeeze=0.0, sgn=0):
    q, sg, fr = _face(p)
    x, z = q[..., 0], q[..., 2]
    line = 20 - .004 * (x - 28) ** 2
    w = np.where(z > line, np.exp(-((z - line) / 19) ** 2), np.exp(-((z - line) / 7.0) ** 2)) * step(64, 44, x) * step(48, 66, q[..., 1])
    if sgn:
        w = w * step(-9, 9, p[..., 0] * sgn)
    k = step(8, 44, x)
    lift = inner * (1 - k) + outer * k
    return vec(-sg * squeeze * w * (1 - k) * step(0, 6, x), 0 * w, w * lift)


def cheek_puff(p):
    q, sg, _ = _face(p)
    w = np.exp(-length((q - A([44, 58, -62])) / A([20, 26, 20])) ** 2)
    return vec(sg * w * 6, w * 3, 0 * w)


def nose_sneer(p):
    q, sg, _ = _face(p)
    w = np.exp(-length((q - A([13, 90, -34])) / A([10, 16, 13])) ** 2)
    return vec(sg * w * 1.0, -w * .6, w * 3.4)


# how far the jaw itself turns in each shape, so teeth and tongue can follow
JAW_DEG = {"jawOpen": 19, "viseme_A": 14.5, "viseme_E": 6.0, "viseme_I": 3.2, "viseme_O": 9.5, "viseme_U": 2.6, "viseme_FV": 2.2, "viseme_L": 6.8}

SHAPES = {
    # one move each; the names follow the common 52-shape face capture set
    "eyeBlinkLeft": lambda p: blink(p, 1), "eyeBlinkRight": lambda p: blink(p, -1),
    "eyeSquintLeft": lambda p: blink(p, 1, .45, 1), "eyeSquintRight": lambda p: blink(p, -1, .45, 1),
    "eyeWideLeft": lambda p: blink(p, 1, -.22), "eyeWideRight": lambda p: blink(p, -1, -.22),
    "browInnerUp": lambda p: brow(p, 7.0, 0.5), "browOuterUpLeft": lambda p: brow(p, 2.0, 7.0, 0, 1),
    "browOuterUpRight": lambda p: brow(p, 2.0, 7.0, 0, -1), "browDownLeft": lambda p: brow(p, -5.0, -1.8, 2.6, 1),
    "browDownRight": lambda p: brow(p, -5.0, -1.8, 2.6, -1),
    "jawOpen": lambda p: jaw(p, JAW_DEG["jawOpen"]), "mouthSmileLeft": lambda p: smile(p, 1), "mouthSmileRight": lambda p: smile(p, -1),
    "mouthFrownLeft": lambda p: frown(p, 1), "mouthFrownRight": lambda p: frown(p, -1),
    "mouthPucker": lambda p: pucker(p, .42, 6.5), "mouthFunnel": lambda p: pucker(p, .30, 6.0) + lip_open(p, 3.2, 3.4),
    "cheekPuff": cheek_puff, "noseSneer": nose_sneer,
    # talking shapes
    "viseme_rest": lambda p: 0 * p,
    "viseme_A": lambda p: jaw(p, JAW_DEG["viseme_A"]) + lip_open(p, 1.2, 1.0),
    "viseme_E": lambda p: jaw(p, JAW_DEG["viseme_E"]) + smile(p, 0, .55) + lip_open(p, 1.5, 1.2),
    "viseme_I": lambda p: jaw(p, JAW_DEG["viseme_I"]) + smile(p, 0, .85) + lip_open(p, 1.9, 1.7),
    "viseme_O": lambda p: jaw(p, JAW_DEG["viseme_O"]) + pucker(p, .30, 4.5) + lip_open(p, 1.0, .6),
    "viseme_U": lambda p: jaw(p, JAW_DEG["viseme_U"]) + pucker(p, .46, 7.0) + lip_open(p, 1.2, 1.2),
    "viseme_MBP": lambda p: pucker(p, -.03, -1.8) + lip_open(p, -1.0, -1.0),
    "viseme_FV": lambda p: jaw(p, JAW_DEG["viseme_FV"]) + lip_open(p, 2.3, -1.6) + vec(*(np.zeros(len(p)), -4.4 * lips_weight(p, 9)[1], np.zeros(len(p)))),
    "viseme_L": lambda p: jaw(p, JAW_DEG["viseme_L"]) + lip_open(p, 1.2, .9),
}
