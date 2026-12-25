"""Eyes, teeth, tongue, lashes, brows and hair. Millimetres in the head's own frame, see head.py."""
import numpy as np
import head
from head import EYE, R, LID, side, shape
from sdf import A, axis, bump, ellipsoid, fine, length, smax, smin, step, surface


class Part:
    """Points and faces with colors, texture positions and a skin point that each vertex follows."""
    def __init__(self):
        self.v, self.f, self.c, self.uv, self.anchor, self.n = [], [], [], [], [], 0

    def add(self, v, f, c=(1, 1, 1), uv=None, anchor=None):
        v = np.asarray(v, float)
        self.f += [tuple(int(i) + self.n for i in q) for q in f]
        self.v.append(v)
        c = np.asarray(c, float)
        self.c.append(np.broadcast_to(c, (len(v), 3)))
        self.uv.append(np.zeros((len(v), 2)) if uv is None else np.asarray(uv, float))
        self.anchor.append(v if anchor is None else np.broadcast_to(np.asarray(anchor, float), v.shape))
        self.n += len(v)

    def done(self):
        return {"v": np.concatenate(self.v), "f": self.f, "c": np.concatenate(self.c), "uv": np.concatenate(self.uv), "anchor": np.concatenate(self.anchor)}


def tube_faces(rings, n, close=True):
    f = [(i * n + j, (i + 1) * n + j, (i + 1) * n + (j + 1) % n, i * n + (j + 1) % n) for i in range(rings - 1) for j in range(n)]
    if close:
        f += [tuple(range(n)), tuple((rings - 1) * n + j for j in reversed(range(n)))]
    return f


def eyeball(sgn, seg=28, rings=16):
    ang = np.radians(np.concatenate([[0], np.linspace(5, 34, 7), np.linspace(44, 168, rings - 8), [180]]))
    v, uv = [], []
    for t in ang[1:-1]:
        r = R + 1.15 * np.clip(1 - (np.degrees(t) / 31) ** 2, 0, 1)
        for j in range(seg):
            a = j * 2 * np.pi / seg
            v.append((r * np.sin(t) * np.cos(a), r * np.cos(t), r * np.sin(t) * np.sin(a)))
            k = min(np.degrees(t) / 200, .5)
            uv.append((.5 + k * np.cos(a), .5 + k * np.sin(a)))
    n = len(ang) - 2
    f = [q[::-1] for q in tube_faces(n, seg, False)]
    v += [(0, R + 1.15, 0), (0, -R, 0)]
    uv += [(.5, .5), (.98, .98)]
    f += [(n * seg, j, (j + 1) % seg)[::-1] for j in range(seg)] + [(n * seg + 1, (n - 1) * seg + (j + 1) % seg, (n - 1) * seg + j)[::-1] for j in range(seg)]
    return np.array(v) + EYE * A([sgn, 1, 1]), f, np.array(uv)


def eye_picture(n=512):
    """White, iris and pupil as seen from the front; also the color of each ring."""
    yy, xx = np.mgrid[0:n, 0:n] / (n - 1) * 2 - 1
    r, a = np.hypot(xx, yy), np.arctan2(yy, xx)
    rng = np.random.default_rng(4)
    col = np.ones((n, n, 3)) * A([.80, .775, .76])
    col = col * (1 - .22 * step(.25, .75, r)[..., None] * A([.55, 1, 1]))
    for _ in range(26):                                             # faint veins
        t0, w = rng.uniform(-np.pi, np.pi), rng.uniform(.004, .010)
        path = t0 + .10 * np.sin(r * rng.uniform(9, 20) + rng.uniform(0, 6))
        off = np.abs(np.angle(np.exp(1j * (a - path)))) * r
        col -= (np.exp(-(off / w) ** 2) * step(.42, .85, r) * .16)[..., None] * A([.2, 1, 1])
    streak = sum(np.sin(a * k + rng.uniform(0, 6) + 3 * r) * g for k, g in ((23, .5), (41, .4), (67, .35), (97, .25))) / 1.5
    t = r / .285
    iris = A([.125, .055, .020]) * (1 + .38 * streak[..., None]) + A([.13, .070, .022]) * (bump(t, .52, .16) * (.7 + .3 * streak))[..., None]
    iris = iris * (1 - .72 * step(.80, 1.0, t))[..., None] * (1 - .35 * step(-.2, .9, yy / .285))[..., None]
    iris = np.where((t < .37)[..., None], .008, iris)
    edge = step(.36, .41, t)[..., None]
    iris = .008 * (1 - edge) + iris * edge
    k = step(1.05, .95, t)[..., None]
    lid_shade = 1 - .34 * step(.04, .25, yy)[..., None]                       # the upper lid shades the eye
    return np.clip((col * (1 - k) + iris * k) * lid_shade, 0, 1)


def teeth(upper):
    """One arch swept along the jaw, with a notch between neighbours."""
    n, m = 85, 8
    s = np.linspace(-1, 1, n)
    x = 24.5 * np.sin(s * np.pi / 2) ** 1 * (1 - .06 * np.abs(s) ** 3)
    f = 79.0 - 40 * (1 - np.cos(s * np.pi / 2)) ** 1.05
    if not upper:
        x, f = x * .90, f - 3.0
    tx, tf = np.gradient(x), np.gradient(f)
    ln = np.hypot(tx, tf)
    nx, nf = -tf / ln * -1, tx / ln * -1                              # points out of the mouth
    nx, nf = -nx, -nf
    tooth = np.abs(np.sin(s * np.pi * 7))
    notch = (1 - tooth) ** 5
    v, c = [], []
    tip = -69.8 if upper else -69.6
    tall = 16.5
    sg = 1 if upper else -1
    for i in range(n):
        h = tip - (0 if upper else 15.0 * max(abs(s[i]) - .22, 0)) + sg * (.9 * notch[i] + (.5 if abs(s[i]) > .24 and abs(s[i]) < .30 else 0))
        for j in range(m):
            a = j * 2 * np.pi / m
            t = .5 - .5 * np.cos(a)                                    # 0 at the biting edge, 1 at the root
            z = h + sg * t * tall
            wide = (2.6 + 1.6 * t) * np.sin(a)
            wide -= 1.0 * notch[i] * np.sign(np.sin(a)) * (abs(np.sin(a)) > .1) * (1 - .5 * t)
            v.append((x[i] + nx[i] * wide, f[i] + nf[i] * wide - 1.2 * (1 - t), z))
            gum = step(.52, .66, t + .10 * notch[i])
            c.append(A([.86, .83, .76]) * (1 - gum) * (1 - .30 * notch[i]) + A([.62, .24, .23]) * gum)
    faces = tube_faces(n, m)
    return np.array(v), faces if upper else [q[::-1] for q in faces], np.array(c)


def tongue(seg=16, rings=14):
    v = []
    for i in range(rings):
        t = (i + .5) / rings
        r = np.sin(np.pi * t) ** .6
        f = 74 - 46 * t
        for j in range(seg):
            a = j * 2 * np.pi / seg
            up = np.sin(a)
            v.append((15.5 * r * np.cos(a), f, -78.5 + 5.0 * r * up - (2.0 * np.exp(-(np.cos(a) / .25) ** 2) * (up > 0) * r) - 3 * t + 2.5 * np.sin(np.pi * t)))
    return np.array(v), tube_faces(rings, seg)


def front_of(x, z, fn=shape, start=122.0):
    """Where a line coming from the front meets the skin."""
    x, z = np.asarray(x, float), np.asarray(z, float)
    f = np.full(x.shape, start)
    for _ in range(60):
        f = f - np.maximum(fn(np.stack([x, f, z], -1)), 0) * .8
    return f


def skin_from(origin, d, fn, start=220.0):
    """Where a line coming from outside towards origin meets the skin."""
    t = np.full(len(d), start)
    for _ in range(70):
        t = t - fn(origin + d * t[:, None]) * .75
    return origin + d * t[:, None]


def hair_strip(path, widths, normal, flat=.45, sides=3):
    """A closed tapered strand along path."""
    path = np.asarray(path, float)
    n = len(path)
    t = np.gradient(path, axis=0)
    t /= length(t)[:, None]
    normal = np.broadcast_to(normal, path.shape)
    b = np.cross(t, normal)
    b /= np.maximum(length(b), 1e-6)[:, None]
    u = np.cross(b, t)
    v, uv = [], []
    for i in range(n):
        for j in range(sides):
            a = j * 2 * np.pi / sides + np.pi / 2
            v.append(path[i] + (b[i] * np.cos(a) + u[i] * np.sin(a) * flat) * widths[i])
            uv.append((j / sides, i / (n - 1)))
    return np.array(v), tube_faces(n, sides), np.array(uv)


def brows(part, count=210):
    rng = np.random.default_rng(8)
    for sgn in (1, -1):
        s = np.sort(rng.random(count)) ** .95
        x = 11.5 + 38 * s
        line = head.brow_line(s)
        z = line + rng.normal(0, .42, count) * (2.7 * (1 - s) ** .5 + .7)
        lean = np.radians(np.interp(s, [0, .2, .6, 1], [56, 28, 8, -18]) + rng.uniform(-6, 6, count))
        n = rng.uniform(5.0, 8.0, count) * (1 - .25 * s)
        x1, z1 = x + np.cos(lean) * n * .5, z + np.sin(lean) * n * .5
        x2, z2 = x + np.cos(lean - .25) * n, z + np.sin(lean - .25) * n * .93
        f0, f1, f2 = front_of(x, z), front_of(x1, z1), front_of(x2, z2)
        for i in range(count):
            path = A([(x[i], f0[i] - .35, z[i]), (x1[i], f1[i] + .45, z1[i]), (x2[i], f2[i] + .3, z2[i])]) * A([sgn, 1, 1])
            v, f, uv = hair_strip(path, [.62, .58, .10], A([.35 * sgn, 1, .2]), .45)
            part.add(v, f if sgn > 0 else [q[::-1] for q in f], (.62 + .3 * rng.random(),) * 3, uv * .3, path[0])


def lashes(part):
    """Returns the blink turn of every lash vertex so whole lashes swing with the lid."""
    rng = np.random.default_rng(2)
    for sgn in (1, -1):
        for upper, count, size, thick in ((True, 40, 4.6, .34), (False, 12, 1.5, .17)):
            for dx in np.linspace(-11.0, 12.8, count):
                z = (head.lid_upper(dx) if upper else head.lid_lower(dx)) + (.25 if upper else -.35)
                rr = R + LID * .80
                f = np.sqrt(max(rr ** 2 - dx ** 2 - z ** 2, 4))
                root = A([dx, f, z])
                fan = (dx + 1) / 14 + rng.uniform(-.07, .07)
                n = size * (.62 + .38 * step(-12, 6, dx)) * rng.uniform(.85, 1.1)
                up = 1 if upper else -1
                p1 = root + A([fan * .38, .92, (.08 if upper else -.35)]) * n * .5
                p2 = root + A([fan * .75, 1.10, up * (.50 if upper else .55)]) * n * .8
                path = (A([root - A([0, .5, 0]), p1, p2]) + EYE) * A([sgn, 1, 1])
                v, f_, uv = hair_strip(path, [thick, thick * .75, .04], A([0, 0, 1.0]), .7)
                part.add(v, f_ if sgn > 0 else [q[::-1] for q in f_], (.16, .14, .13), uv * .3, (root + EYE) * A([sgn, 1, 1]))


# ------------------------------------------------------------------ hair
def hairline(p):
    """Height of the lower hair edge at this place around the head."""
    az = np.degrees(np.arctan2(np.abs(p[..., 0]), p[..., 1] - 4))
    return np.interp(az, [0, 18, 34, 44, 52, 60, 68, 76, 84, 90, 100, 112, 122, 132, 150, 180],
                     [71, 70.5, 68, 60, 47, 35, 15, -12, -15, 13, 25, 21, -4, -34, -60, -64])


def scalp_shade(p):
    """Darkens the skin under and just below the hair, so the hair ends softly."""
    above = p[..., 2] - hairline(p)
    w = step(-7.0, 4.0, above) * step(-72, -55, p[..., 2]) * (1 - step(70, 75, np.abs(p[..., 0])) * step(34, 20, p[..., 2]))
    return 1 - w[..., None] * (1 - A([.30, .22, .19]))


def skull(p):
    q = side(p)
    d = ellipsoid(q, (0, -10, 38), (75.5, 97, 79))
    d = smin(d, ellipsoid(q, (0, 34, 42), (62, 52, 46)), 24)
    d = smin(d, ellipsoid(q, (0, 32, -34), (55, 50, 58)), 30)
    n = smax(np.sqrt(q[..., 0] ** 2 + (q[..., 1] + 30) ** 2) - 50.5, q[..., 2] + 20, 20)
    return smin(d, n, 16)


def hair_thick(p):
    z, above = p[..., 2], p[..., 2] - hairline(p)
    top = step(58, 104, z + .10 * p[..., 1])
    quiff = step(20, 80, p[..., 1]) * step(48, 72, z)
    return (2.0 + 9.0 * top + 4.5 * quiff) * step(-2, 18, above) + .45


def hair_body(p):
    return skull(p) - hair_thick(p)


def hair_cap():
    def fn(p):
        return smax(hair_body(p), -(p[..., 2] - hairline(p)), 3)
    xs = axis(0, 114, lambda x: 4.6, True)
    fs = axis(-140, 122, lambda x: 4.6)
    zs = axis(-92, 156, lambda x: 4.6)
    v, f = surface(fn, xs, fs, zs, 4)
    return v, f


WHORL = A([8.0, -62.0, 60.0])
CENTRE = A([0, -6.0, 34.0])


def hair_uv(v):
    q = v - A([8, -20, 30])
    return np.stack([np.arctan2(q[:, 0], q[:, 1]) / (2 * np.pi) * 7, length(v - A([10, -50, 118])) / 90], 1)


def unit(v):
    return v / np.maximum(length(v), 1e-9)[..., None]


def locks(part, count=1900):
    """Fine strands that all follow one combed direction: swept forward and across on top, down at the sides."""
    rng = np.random.default_rng(12)
    i = np.arange(count)
    zc = 1 - 2 * (i + .5) / count
    a = i * np.pi * (3 - np.sqrt(5))
    d = np.stack([np.sqrt(1 - zc * zc) * np.sin(a), np.sqrt(1 - zc * zc) * np.cos(a), zc], 1)
    d = unit(d + rng.normal(0, .012, d.shape))
    root = skin_from(CENTRE, d, skull)
    keep = root[:, 2] - hairline(root) > .8
    root, d = root[keep], d[keep]
    n = len(root)
    x, f, z = root[:, 0], root[:, 1], root[:, 2]
    above = z - hairline(root)
    top = step(46, 98, z + .10 * f)
    front = step(35, 75, f) * step(34, 8, above)
    back = step(-48, -86, f)

    def mix(a, b, w):
        return a * (1 - w[:, None]) + b * w[:, None]
    flow = mix(np.tile(A([0, -.55, -1.0]), (n, 1)), np.tile(A([-.62, 1.0, .0]), (n, 1)), top)
    flow = mix(flow, np.stack([.22 * np.sign(x - 8), np.full(n, -.25), np.full(n, -1.0)], 1), back)
    flow = mix(flow, np.tile(A([-.66, .82, .30]), (n, 1)), front)                     # the fringe is brushed up and across
    wave_ = np.stack([np.sin(x / 17 + f / 23), np.sin(f / 19 + z / 29), np.sin(z / 15 + x / 27)], 1)
    flow = flow + wave_ * .10 + rng.normal(0, .035, (n, 3))                             # neighbours bend together
    long_ = (9.0 + 27.0 * top + 8.0 * front) * rng.uniform(.78, 1.22, n) * (.55 + .45 * step(0, 11, above))
    lift = (.5 + 2.9 * top + 3.6 * front) * rng.uniform(.45, 1.35, n) * step(-1, 9, above)
    path, out = [root - d * 1.6], [d]
    p = root.copy()
    steps = 3
    for s in range(steps):
        u = (s + 1) / steps
        nn = unit(p - CENTRE)
        g = flow - nn * (flow * nn).sum(1)[:, None]
        p = p + unit(g) * (long_ / steps)[:, None]
        nn = unit(p - CENTRE)
        base = skin_from(CENTRE, nn, hair_body)
        p = base + nn * (.35 + lift * u ** .8 * (1 - .35 * u))[:, None]
        path.append(p.copy())
        out.append(nn)
    path, out = np.stack(path, 1), np.stack(out, 1)                                    # strand, ring, xyz
    along = np.gradient(path, axis=1)
    side_ = unit(np.cross(unit(along), out))
    up = np.cross(side_, unit(along))
    wide = (1.2 + 1.28 * top) * rng.uniform(.75, 1.25, n)
    taper = A([.75, 1.0, .72])
    ang = np.arange(3) * 2 * np.pi / 3 + np.pi / 2
    ring = path[:, :steps, None, :] + (side_[:, :steps, None, :] * np.cos(ang)[None, None, :, None] + up[:, :steps, None, :] * np.sin(ang)[None, None, :, None] * .34) * (wide[:, None] * taper)[:, :, None, None]
    tip, m_ = path[:, steps], steps * 3 + 1                                            # points a strand
    v = np.concatenate([ring.reshape(n, steps * 3, 3), tip[:, None]], 1)
    faces = [(j * 3 + k, (j + 1) * 3 + k, (j + 1) * 3 + (k + 1) % 3, j * 3 + (k + 1) % 3) for j in range(steps - 1) for k in range(3)]
    faces += [(steps * 3 - 3 + k, steps * 3, steps * 3 - 3 + (k + 1) % 3) for k in range(3)] + [(0, 1, 2)]
    shade = rng.uniform(.72, .88, n)[:, None] * A([.90, .97, 1.02, 1.08])[None]        # darker at the root
    shade = np.clip(np.concatenate([np.repeat(shade[:, :steps], 3, 1), shade[:, steps:]], 1), 0, 1)
    u_ = np.tile(A([0, .33, .66]), steps)
    uv = np.stack([np.concatenate([u_, [.5]]), np.concatenate([np.repeat(np.arange(steps) / steps, 3), [1.0]])], 1)
    shift = rng.random((n, 1, 2))
    uvs = uv[None] * A([.12, .5]) + shift
    all_faces = [tuple(int(q) + m_ * m for q in fc) for m in range(n) for fc in faces]
    part.add(v.reshape(-1, 3), all_faces, np.repeat(shade.reshape(-1, 1), 3, 1), uvs.reshape(-1, 2))
    return n


def hair_picture(n=256):
    """Fine strands running along v: brightness and height."""
    rng = np.random.default_rng(9)
    x = np.zeros((n, n))
    u = np.arange(n) / n * 2 * np.pi
    v = np.arange(n) / n * 2 * np.pi
    for k in range(70):
        f = rng.integers(8, 90)
        x += np.sin(u[None] * f + rng.uniform(0, 6.3) + .9 * np.sin(v[:, None] * rng.integers(1, 3) + rng.uniform(0, 6.3)))
    x = (x - x.min()) / (x.max() - x.min())
    return x
