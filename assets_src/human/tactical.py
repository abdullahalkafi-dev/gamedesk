"""The tactical outfit and the high ponytail: clothes as solid forms, gloves and hair as plain meshes."""
import numpy as np

import clothes as C
from body import SHOULDER, from_arm, sided, to_arm, torso, leg, noise
from spec import V
from sdf import A, axis, box, chain, smax, smin, step

THIGH = .205          # how far out the outer side of a thigh is, under the shorts


# ------------------------------------------------------------------ clothes
def socks(p):
    return smax(C.trousers(p, False, (.074, .065, .056, .047, .046), .0025), np.maximum(p[..., 2] - .50, .11 - p[..., 2]), .004)


def leg_line(p):
    """The bare leg, for what is strapped round it."""
    return C.trousers(p, False, (.074, .065, .056, .047, .046), .002)


def shorts(p):
    q = sided(p)
    z = q[..., 2]
    d = C.trousers(p, True, (.083, .078, .072, .064, .060), .009)
    pocket = box(q, (THIGH - .016, .008, .825), (.012, .042, .046), .010)
    flap = box(q, (THIGH - .014, .008, .868), (.014, .046, .013), .006)
    d = smin(d, np.minimum(pocket, flap), .010)
    return smax(d, .735 - z, .006)


def belt(p):
    d = smax(np.abs(shorts(p) - .005) - .0055, np.abs(p[..., 2] - .985) - .024, .003)
    buckle = box(p, (0, .118 * V["depth"], .985), (.030, .020, .022), .004)
    return np.minimum(d, buckle)


def _behind(x, z, off):
    """How far back the surface lies that stands off from the back at (x, z)."""
    f = np.linspace(-.30, 0, 601)
    d = torso(np.stack([np.full(601, x), f, np.full(601, z)], 1)) - off
    return float(f[np.argmax(d < 0)])


def jacket(p):
    """A bomber jacket slid off the shoulders: bulky sleeves on the arms, the body of it hanging behind."""
    q = sided(p)
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    a = to_arm(q)
    s, up = a[..., 0], a[..., 2]
    n = noise(p, 14, 21)
    r = np.interp(s, [150, 190, 250, 300, 355, 395], [55, 74, 70, 74, 76, 52]) * V["arm"]
    r = r + 7 * C.fold(s * .12 + 4 * n + up * .03) * step(180, 240, s) + 5 * np.exp(-((s - 372) / 17) ** 2)
    tube = (np.sqrt(a[..., 1] ** 2 + (up + 3) ** 2) - r) / 1000
    start = 155 + 40 * step(-20, 40, up)                       # lower on top of the arm than in the armpit
    sl = smax(tube, np.maximum(start - s, s - 395) / 1000, .010)

    shell = np.abs(torso(q) - .024) - .0085
    top = 1.195 + 3.0 * np.maximum(x - .04, 0) ** 2 + .020 * np.minimum(x / .15, 1)
    panel = smax(shell, np.maximum(np.maximum(1.055 - z, z - top), np.maximum(f + .012, x - .185)), .012)
    panel = panel - .004 * C.fold(z * 150 + x * 60 + 4 * n)

    pts = [(0, _behind(0, 1.19, .034), 1.190), (.075, _behind(.075, 1.215, .034), 1.215), (.135, _behind(.11, 1.25, .032), 1.252)]
    pts.append(tuple(from_arm(A([200.0, -24.0, 28.0]))))
    roll = chain(q, pts, [.034, .033, .030, .026], .012) - .003 * C.fold(x * 260 + 5 * n)
    return smin(smin(sl, panel, .022), roll, .020)


def gear(p):
    """Holster on the right thigh, a pouch at each hip and the thigh straps. Right is -x."""
    x, z = p[..., 0], p[..., 2]
    body = smin(leg_line(p), shorts(p), .004)
    d = smax(np.abs(body - .006) - .0055, np.abs(z - .690) - .015, .003)
    d = np.minimum(d, smax(smax(np.abs(body - .006) - .0055, np.abs(z - .645) - .012, .003), x, .003))
    d = np.minimum(d, box(p, (-THIGH - .008, .006, .710), (.020, .037, .078), .014))        # holster
    d = np.minimum(d, box(p, (-THIGH - .006, -.010, .800), (.014, .022, .030), .007))       # pistol grip
    d = np.minimum(d, box(p, (-THIGH - .004, .006, .870), (.006, .016, .105), .004))        # strap to the belt
    for side, high in ((THIGH - .010, .945), (-THIGH + .012, .950)):
        d = np.minimum(d, box(p, (side, -.030, high), (.022, .034, .046), .010))
        d = np.minimum(d, box(p, (side * 1.02, -.030, high + .036), (.024, .037, .012), .005))
    return d


# red tabs on the left boot: (middle, half size) at the heel, the tongue and the outer side
BOOT_TABS = [(A([.111, -.078, .160]), A([.012, .006, .026])), (A([.112, .040, .176]), A([.010, .005, .013])),
             (A([.168, -.004, .088]), A([.004, .024, .007]))]


# ------------------------------------------------------------------ gloves
def glove(v, faces, bone, along, wrist):
    """Fingerless gloves: which points and faces of the skin they cover, and a strap (slot 1) round the wrist."""
    held = np.array([("Hand" in b) or ("Proximal" in b) or ("Metacarpal" in b) or ("Arm" in b) for b in bone])
    held &= along > wrist - 42
    held &= ~np.array([("Intermediate" in b) or ("Distal" in b) for b in bone])
    picked = [f for f in faces if held[list(f)].all()]
    ids = np.unique([i for f in picked for i in f])
    at = {int(i): n for n, i in enumerate(ids)}
    out = [tuple(at[i] for i in f) for f in picked]
    slot = [1 if wrist - 34 < along[list(f)].mean() < wrist - 8 else 0 for f in picked]
    lift = np.where((along[ids] > wrist - 34) & (along[ids] < wrist - 8), .0045, .0018)
    return ids, out, slot, lift


# ------------------------------------------------------------------ hair
def hair_picture(w=1024, h=512):
    """Strands running down the picture (v = 0 at the root), thinning out one by one towards the tip."""
    rng = np.random.default_rng(7)
    light = np.zeros((h, w))
    alpha = np.zeros((h, w))
    v = np.linspace(0, 1, h)[:, None]
    for k in range(620):
        x0 = rng.random() * w
        wide = rng.uniform(1.0, 2.6)
        end = rng.uniform(.55, 1.0)
        shade = rng.uniform(.25, .75)
        xs = (x0 + 5 * np.sin(v * rng.uniform(2, 7) + rng.random() * 6.3)) % w
        for o in range(-3, 4):
            col = (np.floor(xs).astype(int) + o) % w
            dist = np.abs((np.floor(xs) + o + .5 - xs))
            cover = np.clip(wide - dist, 0, 1) * np.clip((end - v) * 9, 0, 1)
            rows = np.arange(h)[:, None]
            better = cover > alpha[rows, col] - .05
            light[rows, col] = np.where(better & (cover > 0), shade, light[rows, col])
            alpha[rows, col] = np.maximum(alpha[rows, col], cover)
    body = np.clip((.40 - v) * 5, 0, 1)                      # the upper half is closed
    light = np.where(alpha > .05, light, .35)
    return np.dstack([light] * 3), np.clip(np.maximum(alpha, body), 0, 1)


class Cards:
    """Gathers ribbons of hair: points, four-sided faces and one map position per corner."""

    def __init__(self):
        self.v, self.f, self.uv, self.n = [], [], [], 0

    def ribbon(self, path, widths, out, u0, du, v0=0.0, v1=1.0, steps=14):
        t = np.linspace(0, 1, steps)
        pts = spline(path, t)
        tangent = np.gradient(pts, axis=0)
        across = np.cross(tangent, out(pts))
        across /= np.maximum(np.linalg.norm(across, axis=1), 1e-9)[:, None]
        half = np.interp(t, np.linspace(0, 1, len(widths)), widths)[:, None] / 2
        bulge = out(pts)
        row = np.stack([pts - across * half + bulge * half * .2, pts + across * half - bulge * half * .2], 1)
        self.v.append(row.reshape(-1, 3))
        vs = v0 + (v1 - v0) * t
        for i in range(steps - 1):
            a = self.n + i * 2
            self.f.append((a, a + 1, a + 3, a + 2))
            self.uv += [(u0, vs[i]), (u0 + du, vs[i]), (u0 + du, vs[i + 1]), (u0, vs[i + 1])]
        self.n += steps * 2


def spline(pts, t):
    pts = np.asarray(pts, float)
    k = t * (len(pts) - 1)
    i = np.minimum(k.astype(int), len(pts) - 2)
    u = (k - i)[:, None]
    p0, p1, p2, p3 = (pts[np.clip(i + o, 0, len(pts) - 1)] for o in (-1, 0, 1, 2))
    return .5 * (2 * p1 + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u ** 2 + (3 * p1 - p0 - 3 * p2 + p3) * u ** 3)


def high_pony(skin_v, skin_faces, skin_n, centre, top, eye):
    """skin_*: the head's skin with outward normals; centre: middle of the skull; top: its highest point; eye: the height of the eyes.
    Returns (points, faces, corner map places) of the hair and of the red tie."""
    rng = np.random.default_rng(3)
    cf, cz = centre[1], centre[2]
    tie = A([0, cf - .083, top - .022])
    axis_ = (tie - centre) / np.linalg.norm(tie - centre)
    side = A([1.0, 0, 0])
    third = np.cross(axis_, side)

    def line(p):
        """Lowest height hair grows at."""
        base = np.interp(p[:, 1] - cf, [-.10, -.06, -.025, -.004, .030, .055, .072, .10],
                         [top - .195, top - .180, top - .140, top - .104, eye - .012, eye + .048, eye + .059, eye + .061])
        return base

    low = line(skin_v)
    picked = [f for f in skin_faces if max(skin_v[i, 2] - low[i] for i in f) > -.004]
    ids = np.unique([i for f in picked for i in f])
    at = {int(i): n for n, i in enumerate(ids)}
    faces = [tuple(at[i] for i in f) for f in picked]
    p, n = skin_v[ids], skin_n[ids]
    above = p[:, 2] - low[ids]
    lift = .0015 + .0065 * step(.004, .045, above) + .006 * step(top - .06, top, p[:, 2])
    cap_v = p + n * lift[:, None]
    d = p - centre
    d /= np.linalg.norm(d, axis=1)[:, None]
    ang = np.arccos(np.clip(d @ axis_, -1, 1))
    u = np.arctan2(d @ side, d @ third) / (2 * np.pi)
    vv = np.clip(.04 + .30 * ang / np.pi + .62 * step(.022, -.006, above), 0, .97)
    cap_uv = []
    for f in faces:
        us = u[list(f)]
        if us.max() - us.min() > .5:
            us = np.where(us < 0, us + 1, us)
        cap_uv += [(us[k] * 3, vv[i]) for k, i in enumerate(f)]

    cards = Cards()

    def away(pts):
        o = pts - centre * A([1, 1, 0]) - np.c_[0 * pts[:, :2], pts[:, 2]]
        o[:, 2] = 0
        return o / np.maximum(np.linalg.norm(o, axis=1), 1e-9)[:, None]

    def round_head(pts):
        o = pts - centre
        return o / np.maximum(np.linalg.norm(o, axis=1), 1e-9)[:, None]

    # the tail: up out of the tie, over, and down the back in loose layers
    spine = [tie, tie + A([-.010, -.042, .030]), tie + A([-.040, -.095, .004]), A([-.070, cf - .150, top - .17]),
             A([-.098, cf - .130, top - .29]), A([-.105, cf - .128, top - .41]), A([-.090, cf - .150, top - .50])]
    spread = [.008, .026, .055, .072, .075, .060, .030]
    for k in range(100):
        a, r = rng.random() * 2 * np.pi, np.sqrt(rng.random())
        length = rng.uniform(.70, 1.0)
        t = np.linspace(0, length, 7)
        path = spline(spine, t)
        wide = np.interp(t, np.linspace(0, 1, 7), spread) * r
        path = path + np.stack([np.cos(a) * wide * 1.15, np.sin(a) * wide * .55, np.sin(a) * wide * .6], 1)
        path[2:] += rng.normal(0, .007, (5, 3))
        cards.ribbon(path, [.010, .030, .038, .028, .004], away, rng.random(), .085, .02, 1.0, 13)
    # hair drawn back over the crown towards the tie
    for k in range(34):
        x = rng.uniform(-1, 1)
        start = A([x * .058, cf + .072 - .03 * x * x, top - .048 - .040 * x * x])
        mid = A([x * .062, cf + .005, top - .004 - .030 * x * x])
        end = tie + A([x * .008, .004, rng.uniform(-.006, .006)])
        path = [start, (start + mid) / 2 + A([0, .006, .012]), mid + A([0, 0, .007]), (mid + end) / 2 + A([0, 0, .012]), end]
        cards.ribbon(path, [.012, .022, .012], round_head, rng.random(), .07, .30, .02, 9)

    def ahead(x, z, lift):
        """A point lying lift in front of the face or forehead."""
        near = skin_v[(np.abs(skin_v[:, 0] - x) < .013) & (np.abs(skin_v[:, 2] - min(z, top - .012)) < .013)]
        f = near[:, 1].max() if len(near) else cf + .045
        return A([x, max(f, cf) + lift, z])

    # a curtain fringe: from the top of the head, parted a little off the middle, past the brows to the cheeks
    part_x = .009
    for s in (-1, 1):
        for k in range(64):
            out_ = (k + rng.random()) / 64
            lift = .008 + .010 * rng.random()
            root = A([part_x + s * .006 * out_, cf + .028 + .022 * rng.random(), top + .006])
            path = [root, ahead(part_x + s * (.008 + .018 * out_), top - .024, lift),
                    ahead(part_x + s * (.024 + .026 * out_), eye + .056 - .012 * out_, lift),
                    ahead(s * (.046 + .022 * out_), eye + .030 - .040 * out_, lift),
                    ahead(s * (.050 + .026 * out_ + .006 * rng.random()), eye + .020 - .095 * out_ ** 1.4 - .012 * rng.random(), lift * .8)]
            cards.ribbon(path, [.005, .010, .008, .0012], round_head, rng.random() * .95, .028, .40, .99, 14)
        # finer, shorter strands over the sides of the forehead, ending about the brows
        for k in range(22):
            out_ = rng.random()
            lift = .006 + .008 * rng.random()
            path = [A([part_x + s * .004, cf + .040 + .012 * out_, top + .004]), ahead(part_x + s * (.012 + .016 * out_), top - .030, lift),
                    ahead(part_x + s * (.028 + .022 * out_), eye + .040, lift), ahead(s * (.040 + .026 * out_), eye + .018 - .012 * rng.random(), lift)]
            cards.ribbon(path, [.004, .007, .001], round_head, rng.random() * .95, .022, .45, .99, 12)
    # loose strands across the forehead, off the parting down to the brows
    for k in range(26):
        s = -1 if k % 2 else 1
        out_ = rng.random()
        path = [A([part_x, cf + .046, top + .002]), ahead(part_x + s * .006 * (1 + out_), top - .030, .010),
                ahead(part_x + s * (.013 + .016 * out_), eye + .048, .010), ahead(part_x + s * (.022 + .030 * out_), eye + .022 - .010 * rng.random(), .009)]
        cards.ribbon(path, [.003, .005, .0008], round_head, rng.random() * .95, .016, .50, .99, 12)
    # long locks before the ears, turning in towards the jaw
    for s in (-1, 1):
        for k in range(14):
            j = rng.normal(0, .004, 3)
            path = [A([s * .040, cf + .040, top - .006]), A([s * .072, cf + .050, eye + .045]) + j,
                    A([s * .079, cf + .046, eye - .020]) + j, A([s * .072, cf + .052, eye - .070]) + j,
                    A([s * .062, cf + .058, eye - .105 - .045 * rng.random()]) + j]
            cards.ribbon(path, [.006, .010, .002], round_head, rng.random() * .95, .035, .32, .99, 14)

    cards_v = np.concatenate(cards.v)
    v = np.concatenate([cap_v, cards_v])
    faces += [tuple(i + len(cap_v) for i in f) for f in cards.f]
    uv = np.array(cap_uv + cards.uv)

    # the tie: a ring round the root of the tail
    way = spline(spine, A([0, .09]))
    way = (way[1] - way[0]) / np.linalg.norm(way[1] - way[0])
    other = np.cross(way, side)
    ring = []
    for i in range(20):
        a = i * 2 * np.pi / 20
        out = side * np.cos(a) + other * np.sin(a)
        for j in range(8):
            b = j * 2 * np.pi / 8
            ring.append(tie + way * .006 + out * (.019 + .0055 * np.cos(b)) + way * .009 * np.sin(b))
    tie_f = [(i * 8 + j, ((i + 1) % 20) * 8 + j, ((i + 1) % 20) * 8 + (j + 1) % 8, i * 8 + (j + 1) % 8) for i in range(20) for j in range(8)]
    return (v, faces, uv), (np.array(ring), tie_f)
