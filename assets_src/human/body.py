"""Arms with hands, torso, legs and feet, plus the joint positions.
Units: metres in (x to the left, f forward, z up). Arms and hands are shaped in millimetres in their own frame:
a along the arm, w towards the thumb, t towards the back of the hand."""
import numpy as np
from spec import V
from sdf import (A, axis, bump, box, capsule, chain, cut, ellipsoid, fine, length, rot, smax, smin, sphere, step, surface)

HEAD_AT = A([0, 0, 1.660])                 # where the head's own origin sits
# ------------------------------------------------------------------ joints
SHOULDER = A([V["shoulder"], -.020, 1.426])
ARM = A([np.sqrt(.5), 0, -np.sqrt(.5)])      # arms hang 45 degrees down in the rest pose
THUMBWARD = A([0, 1.0, 0])
BACK = A([np.sqrt(.5), 0, np.sqrt(.5)])
UPPER, FORE = 285.0, 255.0
HIP, KNEE, ANKLE = A([V["hip"], .000, .925]), A([.103, .012, .495]), A([.110, -.018, .085])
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
    r = r * np.interp(a, [440, 520, 600], [V["arm"], .5 + .5 * V["arm"], .5 + .5 * V["arm"]])
    d = np.sqrt((w / kw) ** 2 + (t / kt) ** 2) - r
    return d * .86


def arm_hand(p):
    """Bare arm: a runs from the shoulder joint."""
    d = smax(arm_only(p), p[..., 0] - (WRIST + 48), 14)
    d = smin(d, hand(p - A([WRIST, 0, 0])), 24)
    return smax(d, 118 - p[..., 0], 4)                       # the rest is always under a sleeve


def arm_mesh():
    """The whole bare arm with its hand."""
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
    c, w, h, z = V["chest_w"], V["waist_w"], V["pelvis_w"], V["depth"]
    d = ellipsoid(q, (0, -.008, 1.300), (.162 * c, .111 * z, .195))
    d = smin(d, ellipsoid(q, (0, .004, 1.105), (.146 * w, .101 * z, .150)), .07)
    d = smin(d, ellipsoid(q, (0, -.008, .965), (.160 * h, .108, .115)), .07)
    if V["bust"]:
        d = smin(d, ellipsoid(q, (.064, .058, 1.305), (.060, .046, .056)), .045)
    else:
        d = smin(d, ellipsoid(q, (.070, .060, 1.362), (.086, .041, .055)), .055)     # chest
    d = smin(d, ellipsoid(q, (.080 * c, -.068 * z, 1.375), (.085 * c, .046 * z, .095)), .04)          # shoulder blades
    d = smin(d, ellipsoid(q, (.078 * h, -.066, .930), (.080 * h, .070 * h, .085)), .04)           # seat
    sx = SHOULDER[0]
    d = smin(d, chain(q, [(.035, -.044, 1.483), (.10 * c, -.034, 1.442), (sx - .018, -.022, 1.418)], [.043 * V["neck"], .037 * c, .036 * c]), .05)
    d = smin(d, ellipsoid(q, tuple(SHOULDER + A([-.002, 0, -.012])), (.040 * V["arm"], .050 * V["arm"], .040)), .05)
    return d


def leg(q):
    k = V["leg"]
    d = chain(q, [(.090 * V["pelvis_w"], .000, .915), (.100, .010, .70), KNEE + A([0, -.002, 0])], [.090 * V["pelvis_w"] * k, .074 * k, .057 * k], .02)
    d = smin(d, ellipsoid(q, KNEE + A([0, .014, .004]), (.043, .044, .058)), .03)
    d = smin(d, chain(q, [KNEE, (.106, -.004, .36), (.110, -.016, .11)], [.055 * k, .050 * k, .037 * k], .02), .02)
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


def bare_leg(p):
    q = sided(p)
    return smax(smin(leg(q), foot(q), .02), q[..., 2] - .60, .01)


