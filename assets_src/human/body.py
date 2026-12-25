"""Arms with hands, torso, legs, clothes, shoes, racing suit, gloves and helmet, plus the joint positions.
Units: metres in (x to the left, f forward, z up). Arms and hands are shaped in millimetres in their own frame:
a along the arm, w towards the thumb, t towards the back of the hand."""
import numpy as np
import head
from sdf import (A, axis, bump, box, capsule, chain, cut, ellipsoid, fine, length, rot, smax, smin, sphere, step, surface)

HEAD_AT = A([0, 0, 1.660])                 # where the head's own origin sits
# ------------------------------------------------------------------ joints
SHOULDER = A([.184, -.020, 1.426])
ARM = A([np.sqrt(.5), 0, -np.sqrt(.5)])      # arms hang 45 degrees down in the rest pose
THUMBWARD = A([0, 1.0, 0])
BACK = A([np.sqrt(.5), 0, np.sqrt(.5)])
UPPER, FORE = 285.0, 255.0
HIP, KNEE, ANKLE = A([.092, .000, .925]), A([.103, .012, .495]), A([.110, -.018, .085])
BALL, TOE = A([.118, .110, .022]), A([.120, .200, .020])
WRIST = UPPER + FORE

FINGERS = {}


def _fingers():
    def run(start, splay, curls, lens):
        p, pts, down = A(start, float), [A(start, float)], 0
        for c, n in zip(curls, lens):
            down += np.radians(c)
            d = A([np.cos(down) * np.cos(splay), np.cos(down) * np.sin(splay), -np.sin(down)])
            p = p + d * n
            pts.append(p)
        return np.array(pts)
    FINGERS["Index"] = (run((90, 29.0, 1), .115, (5, 9, 7), (43, 26, 18)), (10.0, 9.0, 8.3, 7.3))
    FINGERS["Middle"] = (run((95, 9.0, 2), .025, (6, 9, 7), (47, 30, 19)), (10.2, 9.3, 8.5, 7.4))
    FINGERS["Ring"] = (run((90, -11.5, 1), -.065, (7, 10, 8), (44, 28, 19)), (9.7, 8.8, 8.0, 7.0))
    FINGERS["Little"] = (run((81, -30.0, -2), -.170, (8, 10, 8), (34, 20, 16)), (8.6, 7.7, 7.0, 6.1))
    FINGERS["Thumb"] = (A([(14, 22, -7), (51, 47, -16), (82, 62, -19), (103, 70, -18)], float), (13.5, 10.8, 9.9, 8.0))


_fingers()


def hand(p):
    """p relative to the wrist."""
    a, w, t = p[..., 0], p[..., 1], p[..., 2]
    squash = p * A([1, 1, 1.0])
    d = None
    for i, (name, foot, r) in enumerate((("Index", (-14, 11, 0), 13.5), ("Middle", (-14, 4, 0), 14), ("Ring", (-14, -5, 0), 14), ("Little", (-12, -11, 0), 13))):
        pts, rad = FINGERS[name]
        bone = capsule(squash, foot, pts[0], r, rad[0] + 1.4)
        d = bone if d is None else smin(d, bone, 13)
    d = smin(d, ellipsoid(p, (36, 27, -9), (33, 14, 13.5), rot(0, 0, 32)), 12)            # thumb muscle
    d = smin(d, ellipsoid(p, (38, -25, -6), (36, 12, 13)), 12)                            # little finger edge
    d = smin(d, ellipsoid(p, (78, 0, -7), (15, 34, 9)), 10)                              # pads under the fingers
    d = cut(d, ellipsoid(p, (52, -1, -21), (24, 15, 8)), 12)                             # hollow of the palm
    tips = None
    for name, (pts, rad) in FINGERS.items():
        f = chain(p, pts, rad, 3)
        for k in (1, 2):                                                                # knuckles and joint folds
            if name == "Thumb" and k == 2:
                continue
            f = smin(f, ellipsoid(p, pts[k] + A([0, 0, rad[k] * .38]), (6.5, rad[k] * .88, rad[k] * .68)), 5)
        pad = pts[3] * .72 + pts[2] * .28 - A([0, 0, rad[3] * .22])
        f = smin(f, ellipsoid(p, pad, (10, rad[3] * 1.02, rad[3] * .86), rot(0, 0, np.degrees(np.arctan2(*(pts[3] - pts[2])[1::-1])))), 4)
        if name == "Thumb":
            thumb = f
        else:
            tips = f if tips is None else smin(tips, f, 3.0)
    d = smin(d, tips, 7)
    d = smin(d, thumb, 9)
    for name in ("Index", "Middle", "Ring", "Little"):                                   # knuckles on the back
        q = FINGERS[name][0][0]
        d = smin(d, ellipsoid(p, q + A([-3, 0, 7.0]), (9, 7, 5.5)), 7)
    return d


def arm_only(p):
    a, w, t = p[..., 0], p[..., 1], p[..., 2]
    r = np.interp(a, [-60, 0, 60, 130, 200, 262, 300, 345, 420, 490, 530, 560, 600], [54, 55, 51, 46.5, 42.5, 38, 40, 42.5, 36, 28.5, 26.0, 26, 27])
    kw = np.interp(a, [0, 240, 300, 440, 520, 640], [1.0, 1.0, 1.08, 1.06, 1.17, 1.17])
    kt = np.interp(a, [0, 240, 300, 440, 520, 545, 600], [1.0, 1.0, .95, .94, .80, .74, .42])
    r = r + 5.5 * bump(a, 150, 62) * step(5, -30, t) + 4.0 * bump(a, 120, 60) * step(-5, 30, t)      # biceps, triceps
    r = r + 4.0 * bump(a, 345, 50) * step(0, 30, w) + 2.2 * bump(a, 284, 15) * step(12, 30, t)        # forearm, elbow
    r = r + 2.6 * bump(a, 522, 11) * step(8, 24, t) * step(-4, -20, w)                               # wrist bone
    d = np.sqrt((w / kw) ** 2 + (t / kt) ** 2) - r
    return d * .86


def arm_hand(p):
    """Bare arm: a runs from the shoulder joint."""
    d = smax(arm_only(p), p[..., 0] - (WRIST + 48), 14)
    d = smin(d, hand(p - A([WRIST, 0, 0])), 24)
    return smax(d, 118 - p[..., 0], 4)                       # the rest is always under a sleeve


def arm_mesh():
    a = axis(95, 742, fine([(550, 740, 3.1)], 12, .09))
    w = axis(-64, 92, fine([(-46, 74, 2.5)], 6, .3))
    t = axis(-66, 66, fine([(-32, 14, 2.6)], 6, .22))
    return surface(arm_hand, a, w, t, 4)


def nails():
    out = []
    for name, (pts, rad) in FINGERS.items():
        d = pts[3] - pts[2]
        d = d / length(d)
        up = A([0, 0, 1.0]) if name != "Thumb" else A([-.10, .42, .90])
        up = up - d * (up @ d)
        up /= length(up)
        sd = np.cross(d, up)
        n, m, r = 7, 7, rad[3]
        c = pts[3] - d * r * .22
        L, W = r * .88, .92
        top, low = [], []
        for i in range(n):
            u = -1 + 2 * i / (n - 1)
            for j in range(m):
                s = -1 + 2 * j / (m - 1)
                uu = L * u * np.sqrt(1 - .30 * s * s) + (L * .10 * (1 - s * s) if u > 0 else 0)
                ang = s * W * np.sqrt(1 - .18 * u * u)
                ray = up * np.cos(ang) + sd * np.sin(ang)
                base = c + d * uu
                k = np.full(1, r + 4.0)
                for _ in range(40):
                    k = np.maximum(k - hand((base + ray * k[0])[None]) * .8, r * .55)
                q = base + ray * k[0]
                top.append(q + ray * (.55 + .25 * (u > .8)))
                low.append(q - ray * 1.2)
        idx = lambda i, j, o=0: i * m + j + o * n * m
        f = [(idx(i, j), idx(i + 1, j), idx(i + 1, j + 1), idx(i, j + 1)) for i in range(n - 1) for j in range(m - 1)]
        f += [tuple(x + n * m for x in q[::-1]) for q in f]
        ring = [idx(0, j) for j in range(m)] + [idx(i, m - 1) for i in range(1, n)] + [idx(n - 1, j) for j in range(m - 2, -1, -1)] + [idx(i, 0) for i in range(n - 2, 0, -1)]
        f += [(ring[k], ring[(k + 1) % len(ring)], ring[(k + 1) % len(ring)] + n * m, ring[k] + n * m) for k in range(len(ring))]
        out.append((np.array(top + low), f, name))
    return out


def arm_tint(p):
    a, w, t = p[..., 0] - WRIST, p[..., 1], p[..., 2]
    c = np.ones((len(p), 3))

    def mix(col, k):
        nonlocal c
        k = np.clip(k, 0, 1)[:, None]
        c = c * (1 - k) + c * A(col) * k
    mix((1.05, .90, .87), .8 * step(2, -10, t) * step(-10, 25, a))                          # palm
    for name, (pts, rad) in FINGERS.items():
        for k in (0, 1, 2):
            mix((1.0, .78, .73), .42 * np.exp(-length((p - A([WRIST, 0, 0]) - pts[k]) / (rad[k] * 1.25)) ** 2))
        mix((1.0, .80, .76), .5 * np.exp(-length((p - A([WRIST, 0, 0]) - pts[3]) / 11) ** 2))
    return c


def from_arm(p):
    """Arm frame in mm to body metres, left arm."""
    return SHOULDER + (p[..., :1] * ARM + p[..., 1:2] * THUMBWARD + p[..., 2:3] * BACK) / 1000


def to_arm(q):
    d = (q - SHOULDER) * 1000
    return np.stack([d @ ARM, d @ THUMBWARD, d @ BACK], -1)


# ------------------------------------------------------------------ torso and legs
def sided(p):
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    return q


def torso(q):
    d = ellipsoid(q, (0, -.008, 1.300), (.162, .111, .195))
    d = smin(d, ellipsoid(q, (0, .004, 1.105), (.146, .101, .150)), .07)
    d = smin(d, ellipsoid(q, (0, -.008, .965), (.160, .108, .115)), .07)
    d = smin(d, ellipsoid(q, (.070, .060, 1.362), (.086, .041, .055)), .055)           # chest
    d = smin(d, ellipsoid(q, (.080, -.068, 1.375), (.085, .046, .095)), .04)          # shoulder blades
    d = smin(d, ellipsoid(q, (.078, -.066, .930), (.080, .070, .085)), .04)           # seat
    d = smin(d, chain(q, [(.035, -.044, 1.483), (.10, -.034, 1.442), (.166, -.022, 1.418)], [.043, .037, .036]), .05)
    d = smin(d, ellipsoid(q, tuple(SHOULDER + A([-.002, 0, -.012])), (.040, .050, .040)), .05)
    return d


def leg(q):
    d = chain(q, [(.090, .000, .915), (.100, .010, .70), KNEE + A([0, -.002, 0])], [.090, .074, .057], .02)
    d = smin(d, ellipsoid(q, KNEE + A([0, .014, .004]), (.043, .044, .058)), .03)
    d = smin(d, chain(q, [KNEE, (.106, -.004, .36), (.110, -.016, .11)], [.055, .050, .037], .02), .02)
    d = smin(d, ellipsoid(q, (.106, -.030, .370), (.047, .044, .100)), .03)
    return d


def foot(q):
    d = chain(q, [(.110, -.044, .035), (.116, .070, .030), (.118, .120, .024)], [.034, .037, .026], .03)
    d = smin(d, capsule(q, ANKLE + A([0, .004, .01]), (.114, .085, .036), .038, .028), .035)
    for i, (x, f, r) in enumerate(((.097, .176, .0125), (.114, .180, .0095), (.127, .174, .0090), (.138, .165, .0085), (.148, .153, .0080))):
        d = smin(d, capsule(q, (x + .002, .115, .017), (x, f, r + .002), r + .001, r), .008)
    return smax(d, .001 - q[..., 2], .008)


def noise(p, scale, seed=0):
    """Smooth value noise, -1..1."""
    q = p * scale + seed * 17.3
    i = np.floor(q).astype(int)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                h = (i[..., 0] + dx) * 374761 + (i[..., 1] + dy) * 668265 + (i[..., 2] + dz) * 974711
                h = np.mod(np.sin(h * 12.9898) * 43758.5453, 1.0)
                out = out + h * np.where(dx, f[..., 0], 1 - f[..., 0]) * np.where(dy, f[..., 1], 1 - f[..., 1]) * np.where(dz, f[..., 2], 1 - f[..., 2])
    return out * 2 - 1


def fold(x, sharp=2.0):
    """Turns a running value into soft cloth ridges, 0..1."""
    return (.5 + .5 * np.sin(x)) ** sharp


def base_body(p):
    q = sided(p)
    d = smin(torso(q), leg(q), .03)
    d = smin(d, foot(q), .02)
    a = to_arm(q)
    stump = smax(arm_only(a), np.maximum(a[..., 0] - 150, -25 - a[..., 0]), 8) / 1000
    d = smin(d, stump, .03)
    neck = capsule(q, (0, -.030, 1.45), (0, -.022, 1.56), .048, .045)
    return smax(smin(d, neck, .04), z_top(q), .006)


def z_top(q):
    return q[..., 2] - 1.555


# ------------------------------------------------------------------ clothes
# The cloth is shaped as solid forms; build.py cuts the openings with planes and folds the hems inwards.
NECK_CUT = (A([0, -.040, 1.524]), A([0, .42, .907]))            # point and direction (x, f, z)
SUIT_NECK_CUT = (A([0, -.040, 1.536]), A([0, .38, .925]))


def trousers(p, folds=True):
    q = sided(p)
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    d = smin(torso(q), leg(q), .02) - .0085
    tube = chain(q, [(.101, .001, .89), (.107, .010, .66), (.109, .008, .47), (.112, -.010, .10), (.113, -.014, .0)], [.083, .076, .069, .061, .061], .02)
    d = smin(d, tube, .022)
    d = smax(d, z - 1.03, .01)
    if folds:
        n1, n2 = noise(p, 8, 3), noise(p, 15, 4)
        d -= .0060 * fold(z * 150 - 10 * f + 3.4 * n1) * bump(z, .47, .085) * (.35 + .65 * step(.03, -.05, f))
        d -= .0058 * fold(z * 120 + 16 * f + 5.5 * n1 + 4 * n2) * step(.27, .13, z) * (.45 + .55 * step(-.4, .4, n1))
        crotch = np.exp(-length((q - A([.045, .06, .865])) / A([.09, .10, .07])) ** 2)
        d -= .0045 * fold((z * 1.0 + x * .9) * 120 + 2.6 * n1) * crotch
        d -= .0028 * n2 + .003 * n1
        d = d + .0016 * bump(f, -.004, .004) * step(.05, .09, x - .05 * step(.85, .7, z))     # side seam
    return smax(d, .02 - z, .006)


def collar(q):
    """The skin around the neck, in body metres."""
    return smax(head.neck_form((q - HEAD_AT) * 1000) / 1000, q[..., 2] - 1.63, .01)


def shirt(p):
    q = sided(p)
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    a = to_arm(q)
    d = torso(q) - .010
    d = smin(d, ellipsoid(q, (0, -.004, 1.08), (.170, .122, .30)), .05)                 # hangs loosely
    d = smin(d, smax(trousers(p, False) - .011, .84 - z, .02), .04)
    r = np.interp(a[..., 0], [-40, 40, 120, 200], [44, 55, 60, 62])
    sl = (np.sqrt(a[..., 1] ** 2 + ((a[..., 2] + 3) * .97) ** 2) - r) / 1000
    d = smin(d, smax(sl, np.maximum(a[..., 0] - 215, -25 - a[..., 0]) / 1000, .006), .030)
    d = smin(d, capsule(q, (.070, -.030, 1.450), (.172, -.022, 1.430), .043, .040), .045)          # the line from neck to shoulder
    n1, n2 = noise(p, 7.5, 1), noise(p, 13.0, 2)
    waist = bump(z, 1.07, .10)
    d -= .0042 * fold(z * 100 + 9 * f + 3.4 * n1) * waist * step(.03, .11, x + .25 * np.abs(f))
    pit = np.exp(-length((q - A([.150, .040, 1.335])) / A([.07, .10, .085])) ** 2)
    d -= .0050 * fold((x - z) * 105 + 3.0 * n1) * pit
    d -= .0035 * fold(a[..., 0] * .125 + 3.2 * n1 + a[..., 2] * .03) * step(60, 110, a[..., 0]) * step(200, 160, a[..., 0])
    d -= .0030 * n2 * step(.9, 1.0, z) + .004 * n1 * step(1.0, .90, z)
    return smin(d, collar(q) - .0062, .010)


def suit(p):
    q = sided(p)
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    a = to_arm(q)
    d = smin(torso(q) - .013, leg(q) - .013, .025)
    d = smin(d, ellipsoid(q, (0, -.004, 1.08), (.160, .118, .27)), .05)
    tube = chain(q, [(.101, .001, .89), (.107, .010, .66), (.109, .008, .47), (.112, -.012, .10), (.113, -.014, .0)], [.081, .073, .066, .060, .059], .02)
    d = smin(d, tube, .025)
    r = np.interp(a[..., 0], [-40, 0, 120, 260, 300, 420, 505, 560], [44, 54, 58, 54, 55, 48, 42, 41])
    sl = (np.sqrt(a[..., 1] ** 2 + ((a[..., 2] + 1) * 1.02) ** 2) - r) / 1000
    d = smin(d, smax(sl, np.maximum(a[..., 0] - 545, -25 - a[..., 0]) / 1000, .004), .03)
    d = smin(d, capsule(q, (.070, -.030, 1.450), (.172, -.022, 1.428), .043, .040), .045)          # the line from neck to shoulder
    n1, n2 = noise(p, 8, 5), noise(p, 15, 6)
    d -= .0050 * fold(a[..., 0] * .15 + a[..., 1] * .04 + 3.0 * n1) * bump(a[..., 0], 285, 60) * step(100, 180, a[..., 0])
    d -= .0045 * fold(a[..., 0] * .15 + 3.0 * n1) * step(400, 470, a[..., 0])
    d -= .0034 * fold(z * 130 - 10 * f + 4.5 * n1 + 2 * n2) * bump(z, .47, .085) * (.4 + .6 * step(.03, -.05, f))
    d -= .0036 * fold(z * 95 + 14 * f + 6 * n1 + 4 * n2) * step(.24, .11, z)
    d -= .0045 * fold(z * 130 + 9 * f + 3.4 * n1) * bump(z, 1.12, .06) * step(.03, .10, x + .25 * np.abs(f))
    crotch = np.exp(-length((q - A([.045, .06, .865])) / A([.09, .10, .07])) ** 2)
    d -= .0045 * fold((z + x * .9) * 120 + 2.6 * n1) * crotch + .0025 * n2
    d = np.minimum(d, smax(np.abs(z - 1.035) - .021, d - .0050, .003))                     # belt
    d = smin(d, collar(q) - .0085, .010)
    d = d + .0022 * bump(x, 0, .005) * step(-.02, .02, f) * step(1.0, 1.06, z)             # front zip
    d = smax(d, .0045 - x - 1.5 * np.maximum(z - .775, 0), .012)                          # the legs stay apart
    return smax(d, .02 - z, .005)


def _outline(q, grow=0.0):
    """Shoe print seen from above."""
    p2 = np.stack([q[..., 0], q[..., 1], 0 * q[..., 2]], -1)
    d = chain(p2, [(.109, -.047, 0), (.113, .020, 0), (.121, .105, 0), (.114, .163, 0)], [.036, .035, .0465, .039], .03)
    return d - grow


def shoe_sole(p):
    q = sided(p)
    z = q[..., 2]
    rise = .010 * step(.12, .21, q[..., 1]) + .004 * step(-.05, -.085, q[..., 1])
    d = smax(_outline(q, .0045 - .004 * step(.02, .0, z)), np.abs(z - .0155 - rise * .6) - .0155 + rise * .4, .007)
    groove = np.maximum(np.abs(z - .019 - rise * .6) - .0016, -_outline(q, .0030))
    return smax(d, -groove, .0015)


def _shoe_form(q):
    f, z = q[..., 1], q[..., 2]
    top = np.interp(f, [-.09, -.05, .0, .045, .09, .14, .185, .21], [.093, .094, .092, .086, .070, .057, .046, .034])
    side_ = _outline(q, .0) + .010 * step(.03, .09, z) + .05 * np.maximum(z - .05, 0)
    return smax(side_, z - top, .045)


def shoe_upper(p):
    q = sided(p)
    f, z = q[..., 1], q[..., 2]
    d = _shoe_form(q)
    d = smin(d, smax(chain(q, [(.110, -.028, .06), (.110, -.026, .13)], [.044, .046]), z - .125, .006), .018)
    toe = _shoe_form(q) - .0022                                                        # toe cap and heel patch
    d = np.minimum(d, smax(toe, .150 - f + .25 * np.maximum(z - .03, 0), .002))
    d = np.minimum(d, smax(toe, f + .062, .002))
    return smax(d, .018 - z, .004)


def shoe_laces():
    from face_parts import tube_faces
    out = []
    q = lambda x, f: A([x, f])
    for k in range(5):
        f0 = .048 + k * .0185
        pts = []
        for s in np.linspace(-1, 1, 11):
            x = .1155 + s * (.021 - .0008 * k)
            f = f0 + .006 * s * (1 if k % 2 else -1)
            z = np.full(1, .16)
            for _ in range(50):
                z -= np.minimum(_shoe_form(A([[x, f, z[0]]])), .03) * .8
            pts.append((x, f, z[0] + .0022 - .004 * (abs(s) > .95)))
        pts = np.array(pts)
        ring = []
        for i, c in enumerate(pts):
            for j in range(6):
                a = j * np.pi / 3
                ring.append(c + A([0, np.cos(a) * .0042, np.sin(a) * .0021]))
        out.append((np.array(ring), tube_faces(11, 6)))
    return out


# ------------------------------------------------------------------ gloves and helmet
def glove(p):
    d = arm_hand(p) - 2.1
    a = p[..., 0]
    cuff = (np.sqrt((p[..., 1] / 1.12) ** 2 + (p[..., 2] / .88) ** 2) - np.interp(a, [470, 520, 556, 580], [35.5, 32.5, 29.5, 28])) * .9
    cuff = smax(cuff, np.abs(a - 523) - 40, 3)
    d = smin(d, cuff, 5)
    band = smax(np.abs(a - 534) - 9, d - 1.4, 1.2)
    return smax(np.minimum(d, band), 484 - a, 3)


def glove_mesh():
    return surface(glove, axis(470, 744, fine([(562, 742, 3.4)], 8, .15)), axis(-64, 96, fine([(-46, 74, 2.7)], 6, .3)), axis(-56, 56, fine([(-32, 14, 2.8)], 6, .22)), 4)


def _helmet_outer(q):
    """Millimetres in the head frame."""
    d = ellipsoid(q, (0, -2, 34), (117, 138, 122))
    d = smin(d, ellipsoid(q, (0, 38, -58), (82, 95, 62)), 45)                          # chin guard
    return smin(d, ellipsoid(q, (0, -14, -62), (103, 110, 110)), 40)


def helmet_window(q):
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    w = smax(np.abs(z - 4 + .06 * (100 - f)) - 36 + .00035 * x ** 2, 18 - f + 0 * x, 14)
    return w


def helmet(p):
    q = sided(p)
    o = _helmet_outer(q)
    d = smax(o, -(o + 14), 3)
    d = smax(d, -101 - q[..., 2] - .10 * q[..., 1], 7)                                 # open at the bottom, with a rounded rim
    return cut(d, helmet_window(q), 5)


def visor_mesh(n=44, m=13):
    """A bent sheet that follows the helmet and overlaps the window all round."""
    out = []
    for lift in (3.4, -1.0):
        for i in range(n):
            az = np.radians(-79 + 158 * i / (n - 1))
            for j in range(m):
                x, f = np.sin(az), np.cos(az)
                k = np.full(1, 210.0)
                z = 0.0
                for _ in range(60):
                    pt = A([[k[0] * x, k[0] * f, z]])
                    c = 4 - .06 * (100 - pt[0, 1])
                    half = 42.5 - .00035 * pt[0, 0] ** 2 - 6 * (abs(i / (n - 1) - .5) * 2) ** 8
                    z = c - half + 2 * half * j / (m - 1)
                    pt = A([[k[0] * x, k[0] * f, z]])
                    k = np.maximum(k - (_helmet_outer(pt) - lift) * .7, 20)
                out.append((k[0] * x, k[0] * f, z))
    idx = lambda i, j, o: i * m + j + o * n * m
    fc = [(idx(i, j, 0), idx(i + 1, j, 0), idx(i + 1, j + 1, 0), idx(i, j + 1, 0)) for i in range(n - 1) for j in range(m - 1)]
    fc += [tuple(v + n * m for v in q[::-1]) for q in fc]
    ring = [idx(0, j, 0) for j in range(m)] + [idx(i, m - 1, 0) for i in range(1, n)] + [idx(n - 1, j, 0) for j in range(m - 2, -1, -1)] + [idx(i, 0, 0) for i in range(n - 2, 0, -1)]
    fc += [(ring[k], ring[(k + 1) % len(ring)], ring[(k + 1) % len(ring)] + n * m, ring[k] + n * m) for k in range(len(ring))]
    return A(out), fc


def helmet_mesh():
    xs, fs, zs = axis(0, 132, lambda x: 5.6, True), axis(-160, 166, lambda x: 5.6), axis(-134, 176, lambda x: 5.4)
    return surface(helmet, xs, fs, zs, 4)



# ------------------------------------------------------------------ meshes in body metres
def cloth_mesh(fn, h, x1, f0, f1, z0, z1, detail=None):
    hz = detail or (lambda z: h)
    return surface(fn, axis(0, x1, lambda x: h, True), axis(f0, f1, lambda f: h), axis(z0, z1, hz), 3)
