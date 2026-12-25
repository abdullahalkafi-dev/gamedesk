"""Clothes as solid forms in body metres. build.py cuts the openings with planes and folds the hems inwards."""
import numpy as np
from spec import V
from body import ARM, HEAD_AT, SHOULDER, foot, leg, neck_form, noise, sided, to_arm, torso
from sdf import A, axis, box, bump, capsule, chain, ellipsoid, length, smax, smin, step

NECK_CUT = (A([0, -.040, 1.536]), A([0, .42, .907]))            # point and direction (x, f, z)


def fold(x, sharp=2.0):
    """Turns a running value into soft cloth ridges, 0..1."""
    return (.5 + .5 * np.sin(x)) ** sharp


def collar(q):
    """The skin around the neck, in body metres."""
    return smax(neck_form((q - HEAD_AT) * 1000) / 1000, q[..., 2] - 1.63, .01)


def legs_tube(q, radii, end=0.0):
    k = V["leg"]
    r = [a * k for a in radii]
    return chain(q, [(.101, .001, .89), (.107, .010, .66), (.109, .008, .47), (.112, -.010, .14), (.113, -.014, end)], r, .02)


def trousers(p, folds=True, radii=(.083, .076, .069, .060, .060), ease=.0085):
    q = sided(p)
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    d = smin(torso(q), leg(q), .02) - ease
    d = smin(d, legs_tube(q, radii), .022)
    d = smax(d, z - 1.03, .01)
    if folds:
        n1, n2 = noise(p, 8, 3), noise(p, 15, 4)
        d -= .0065 * fold(z * 130 - 10 * f + 3.4 * n1) * bump(z, .47, .085) * (.35 + .65 * step(.03, -.05, f))
        d -= .0064 * fold(z * 105 + 16 * f + 5.5 * n1 + 4 * n2) * step(.29, .13, z) * (.45 + .55 * step(-.4, .4, n1))
        crotch = np.exp(-length((q - A([.045, .06, .865])) / A([.09, .10, .07])) ** 2)
        d -= .0048 * fold((z * 1.0 + x * .9) * 110 + 2.6 * n1) * crotch
        d -= .0028 * n2 + .003 * n1
        d = d + .0016 * bump(f, -.004, .004) * step(.05, .09, x - .05 * step(.85, .7, z))     # side seam
    return smax(d, .02 - z, .006)


def salwar(p):
    """Loose at the thighs, gathered at the ankles."""
    q = sided(p)
    d = trousers(p, True, (.100, .098, .082, .052, .048), .010)
    gathers = fold(np.arctan2(q[..., 1] + .01, q[..., 0] - .11) * 11 + 3 * noise(p, 6, 8)) * step(.34, .12, q[..., 2])
    return d - .004 * gathers


def cargo(p):
    q = sided(p)
    d = trousers(p, True, (.088, .083, .074, .068, .064), .011)
    pocket = box(q, (.178 * V["leg"] + .006, .004, .605), (.017, .060, .085), .014)
    flap = box(q, (.183 * V["leg"] + .008, .004, .685), (.019, .064, .020), .007)
    return smin(d, np.minimum(pocket, flap), .012)


def sleeve(a, radii, at=(-40, 40, 120, 200), squash=.97):
    r = np.interp(a[..., 0], at, radii) * V["arm"]
    return (np.sqrt(a[..., 1] ** 2 + ((a[..., 2] + 3) * squash) ** 2) - r) / 1000


def upper(q, p, ease, hang=True, yoke=.040):
    """Body part of a top garment with the line from neck to shoulder."""
    d = torso(q) - ease
    if hang:
        d = smin(d, ellipsoid(q, (0, -.004, 1.08), (.168 * (V["waist_w"] + V["pelvis_w"]) / 2, .120 * V["depth"], .30)), .05)
    d = smin(d, capsule(q, (.070, -.030, 1.450), (SHOULDER[0] - .012, -.022, 1.430), .043 * V["neck"], yoke * V["arm"]), .045)
    return d


def creases(q, p, a, d, strength=1.0):
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    n1, n2 = noise(p, 7.5, 1), noise(p, 13.0, 2)
    d = d - .0048 * strength * fold(z * 90 + 9 * f + 3.4 * n1) * bump(z, 1.08, .10) * step(.03, .11, x + .25 * np.abs(f))
    pit = np.exp(-length((q - A([SHOULDER[0] - .034, .040, 1.335])) / A([.07, .10, .085])) ** 2)
    d = d - .0055 * strength * fold((x - z) * 95 + 3.0 * n1) * pit
    d = d - .0038 * strength * fold(a[..., 0] * .11 + 3.2 * n1 + a[..., 2] * .03) * step(60, 110, a[..., 0])
    return d - .0028 * strength * n2 * step(.9, 1.0, z) - .004 * strength * n1 * step(1.0, .90, z)


def with_sleeve(q, d, sl, end, k=.030):
    a = to_arm(q)
    return smin(d, smax(sl, np.maximum(a[..., 0] - end, -25 - a[..., 0]) / 1000, .006), k)


def tshirt(p):
    q = sided(p)
    z = q[..., 2]
    a = to_arm(q)
    d = upper(q, p, .009, yoke=.031)
    d = smin(d, smax(trousers(p, False) - .011, .89 - z, .02), .04)
    d = with_sleeve(q, d, sleeve(a, [37, 49, 58, 57]), 215)
    d = creases(q, p, a, d, .75)
    return smin(d, collar(q) - .0062, .010)


def rashguard(p):
    q = sided(p)
    z = q[..., 2]
    a = to_arm(q)
    d = upper(q, p, .006, False)
    d = smin(d, ellipsoid(q, (0, -.004, 1.08), (.150 * V["waist_w"], .107 * V["depth"], .24)), .05)
    d = smax(smin(d, trousers(p, False) - .006, .03), .90 - z, .02)
    d = with_sleeve(q, d, sleeve(a, [42, 53, 52, 45, 43, 36, 31], (-40, 40, 120, 260, 330, 450, 520)), 505)
    d = creases(q, p, a, d, .45)
    return smin(d, collar(q) - .004, .010)


def long_top(p, hem, flare, sleeve_end, ease=.012):
    """Panjabi or kameez: shirt above, an open bell down to the hem."""
    q = sided(p)
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    a = to_arm(q)
    d = upper(q, p, ease)
    t = np.clip((1.02 - z) / (1.02 - hem), 0, 1)
    rx = (.196 + flare * t) * (V["pelvis_w"] + .02 * t)
    ry = .134 + flare * .45 * t
    bell = (np.sqrt((x / rx) ** 2 + ((f + .008) / ry) ** 2) - 1) * ry
    ang = np.arctan2(f, x)
    bell = bell - .007 * t * fold(ang * 13 + 2.5 * noise(p, 5, 9))
    bell = smax(bell, np.maximum(z - 1.05, hem - .06 - z), .03)
    d = smin(d, bell, .05)
    wide = [46, 57, 58, 50, 47, 40, 36]
    d = with_sleeve(q, d, sleeve(a, wide, (-40, 40, 120, 260, 330, 450, 540)), sleeve_end)
    d = creases(q, p, a, d, .7)
    return smin(d, collar(q) - .0065, .010)


def panjabi(p):
    return long_top(p, .50, .035, 505)


def kameez(p):
    return long_top(p, .52, .060, 430, .010)


def happi(p):
    """Short open coat with wide straight sleeves, worn over a shirt."""
    q = sided(p)
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    a = to_arm(q)
    d = upper(q, p, .019)
    t = np.clip((1.05 - z) / .27, 0, 1)
    ry = .130 + .016 * t
    bell = (np.sqrt((x / (.180 * V["pelvis_w"] + .02 * t)) ** 2 + ((f + .008) / ry) ** 2) - 1) * ry
    d = smin(d, smax(bell, np.maximum(z - 1.08, .72 - z), .03), .04)
    drop = a[..., 2] + 3 + 16 * step(150, 330, a[..., 0])                          # the sleeve hangs below the arm
    r = np.interp(a[..., 0], [-40, 40, 150, 340], [48, 62, 68, 74]) * V["arm"]
    sl = (np.sqrt((a[..., 1] * 1.25) ** 2 + (drop * .9) ** 2) - r) / 1000
    d = with_sleeve(q, d, sl, 340, .026)
    n1 = noise(p, 6, 11)
    d -= .004 * fold(z * 60 + 3 * n1 + 6 * f) * bump(z, .98, .13)
    d = np.minimum(d, smax(np.abs(z - 1.02) - .030, d - .007, .004))              # sash
    return smin(d, collar(q) - .010, .010)


def vest(p):
    q = sided(p)
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    d = upper(q, p, .027, False)
    d = smin(d, ellipsoid(q, (0, -.004, 1.12), (.168 * (V["waist_w"] + V["pelvis_w"]) / 2 + .012, .138 * V["depth"], .24)), .03)
    hole = capsule(q, (SHOULDER[0] + .055, -.02, 1.45), (SHOULDER[0] + .045, -.02, 1.27), .082, .074)
    d = smax(d, -hole, .012)
    d = smax(d, np.maximum(z - 1.50, 1.035 - z), .012)
    front = .138 * V["depth"] + .002
    for cx in (.052, .128):
        d = smin(d, box(q, (cx * V["chest_w"], front - .012 * (cx > .1), 1.115), (.030, .024, .052), .012), .008)
    d = smin(d, box(q, (.078 * V["chest_w"], front - .004, 1.335), (.040, .016, .032), .009), .008)
    return d - .0015 * fold(z * 420) * step(1.20, 1.23, z) * step(1.30, 1.27, z)


def swim_shorts(p):
    return trousers(p, False, (.084, .075, .064, .055, .055), .008)


def belt(p):
    """A duty belt over the shirt, with a radio on the right hip and two pouches."""
    body = tshirt(p)
    d = smax(smax(body - .008, -(body + .006), .002), np.abs(p[..., 2] - 1.0) - .022, .004)
    side_ = .172 * V["pelvis_w"]
    radio = box(p, (-side_, .012, .985), (.020, .031, .062), .008)
    radio = np.minimum(radio, capsule(p, (-side_ - .006, -.006, 1.04), (-side_ - .008, -.006, 1.13), .0065, .0055))
    for x, f in ((side_ - .006, .045), (.075, .128 * V["depth"])):
        radio = np.minimum(radio, box(p, (x, f, .992), (.026, .022, .034), .008))
    buckle = box(p, (0, .122 * V["depth"], 1.0), (.028, .016, .020), .004)
    return np.minimum(d, np.minimum(radio, buckle))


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


def shoe_laces(form=None, first=.048, last=.122):
    """Five crossing laces laid on the top of a shoe or boot form."""
    form = form or _shoe_form
    out = []
    q = lambda x, f: A([x, f])
    for k in range(5):
        f0 = first + k * (last - first) / 4
        pts = []
        for s in np.linspace(-1, 1, 11):
            x = .1155 + s * (.021 - .0008 * k)
            f = f0 + .006 * s * (1 if k % 2 else -1)
            z = np.full(1, .16)
            for _ in range(50):
                z -= np.minimum(form(A([[x, f, z[0]]])), .03) * .8
            pts.append((x, f, z[0] + .0022 - .004 * (abs(s) > .95)))
        pts = np.array(pts)
        ring = []
        for i, c in enumerate(pts):
            for j in range(6):
                a = j * np.pi / 3
                ring.append(c + A([0, np.cos(a) * .0042, np.sin(a) * .0021]))
        sides = [(i * 6 + j, (i + 1) * 6 + j, (i + 1) * 6 + (j + 1) % 6, i * 6 + (j + 1) % 6) for i in range(10) for j in range(6)]
        out.append((np.array(ring), sides + [tuple(range(6)), tuple(60 + j for j in reversed(range(6)))]))
    return out


def boot(p):
    q = sided(p)
    z = q[..., 2]
    d = smax(_outline(q, .006) + .012 * step(.03, .09, z), z - np.interp(q[..., 1], [-.09, .02, .08, .14, .21], [.19, .19, .10, .072, .048]), .03)
    d = smin(d, chain(q, [(.112, -.020, .06), (.111, -.018, .185)], [.051, .056]), .025)
    d = smax(d, z - .19, .006)
    d = d - .0025 * fold(z * 260 + 3 * noise(p, 20, 5)) * step(.075, .10, z) * step(.14, .12, z)
    return smax(d, .022 - z, .004)


def boot_sole(p):
    q = sided(p)
    z = q[..., 2]
    d = smax(_outline(q, .010), np.abs(z - .016) - .016, .006)
    lugs = np.maximum(z - .006, -np.abs(np.sin(q[..., 1] * 190)) * .006 + .002)
    return smax(d, -lugs, .002)


def sandal_sole(p):
    q = sided(p)
    z = q[..., 2]
    return smax(_outline(q, .004), np.abs(z - .006) - .010, .005)


def sandal_straps(p):
    """Bands over the instep that follow the bare foot."""
    q = sided(p)
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    shell = np.abs(foot(q) - .0045) - .0028
    front = np.abs(f - .098 + .25 * np.abs(x - .112)) - .013
    back = np.abs(f - .040 - .4 * (z - .04)) - .009
    d = np.maximum(shell, np.minimum(front, back))
    return np.maximum(d, .013 - z)


def cap_form(p):
    """Millimetres in the head frame: a soft cap with a stiff peak."""
    q = sided(p)
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    dome = ellipsoid(q, (0, -9, 44), (87, 108, 86))
    edge = 50 + .16 * f
    d = smax(dome, edge - z, 5)
    d = smax(d, -(dome + 9), 2)
    peak = smax(np.sqrt((x / 66) ** 2 + ((f - 72) / 84) ** 2) * 66 - 66, np.abs(z - (66 + .02 * (f - 60) - .0045 * x ** 2)) - 4.5, 3)
    peak = smax(peak, 70 - f, 4)
    d = smin(d, peak, 5)
    return smin(d, ellipsoid(q, (0, -9, 130), (8, 8, 5)), 3)


def orna_path():
    """Centre line and width of the scarf: down the back, over each shoulder, a soft U across the chest."""
    s = SHOULDER[0] - .055
    half = [((.085, -.14, .98), .15), ((.095, -.145, 1.22), .14), ((s, -.11, 1.43), .095), ((s + .01, -.02, 1.52), .075),
            ((s - .005, .09, 1.40), .11), ((.085, .17, 1.27), .15), ((0, .19, 1.21), .16)]
    pts = half + [((-p[0], p[1], p[2]), w) for p, w in half[-2::-1]]
    return A([p for p, _ in pts], float), A([w for _, w in pts], float)
