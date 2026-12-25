"""The joint positions and the simple body forms that clothes and shoes are shaped around.
Units: metres in (x to the left, f forward, z up). Arms are measured in millimetres in their own frame:
a along the arm, w towards the thumb, t towards the back of the hand."""
import numpy as np
from spec import V
from sdf import A, capsule, chain, ellipsoid, length, smax, smin, step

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

# finger joints in the arm frame, millimetres from the wrist; mh.py measures them on the mesh
FINGERS = {}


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
