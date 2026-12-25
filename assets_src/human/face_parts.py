"""Eyes, teeth, tongue, lashes, brows and hair. Millimetres in the head's own frame, see head.py."""
import numpy as np
import head
from spec import V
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


def eyeball(sgn, seg=24, rings=15):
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
    iris = A([.085, .034, .012]) * (1 + .38 * streak[..., None]) + A([.085, .044, .014]) * (bump(t, .52, .16) * (.7 + .3 * streak))[..., None]
    iris = iris * (1 - .72 * step(.80, 1.0, t))[..., None] * (1 - .35 * step(-.2, .9, yy / .285))[..., None]
    iris = np.where((t < .37)[..., None], .008, iris)
    edge = step(.36, .41, t)[..., None]
    iris = .008 * (1 - edge) + iris * edge
    k = step(1.05, .95, t)[..., None]
    lid_shade = 1 - .34 * step(.04, .25, yy)[..., None]                       # the upper lid shades the eye
    return np.clip((col * (1 - k) + iris * k) * lid_shade, 0, 1)


def teeth(upper):
    """One arch swept along the jaw, with a notch between neighbours."""
    n, m = 43, 6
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


def tongue(seg=10, rings=8):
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


def ribbon(path, widths, normal):
    """A flat tapered strand along path, seen from both sides by the material."""
    path = np.asarray(path, float)
    t = np.gradient(path, axis=0)
    b = np.cross(t, np.broadcast_to(normal, path.shape))
    b /= np.maximum(length(b), 1e-6)[:, None]
    v = np.stack([path - b * np.asarray(widths)[:, None], path + b * np.asarray(widths)[:, None]], 1).reshape(-1, 3)
    f = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(len(path) - 1)]
    u = np.linspace(0, 1, len(path))
    uv = np.stack([np.tile(A([.3, .7]), len(path)), np.repeat(u, 2)], 1)
    return v, f, uv


def brows(part, count=130):
    rng = np.random.default_rng(8)
    thick, lift = V["brow_thick"], V["brow_up"]
    for sgn in (1, -1):
        s = np.sort(rng.random(count)) ** .95
        x = 11.5 + 38 * s
        line = head.brow_line(s) + lift * np.sin(np.pi * np.clip(s * .8 + .2, 0, 1))
        z = line + rng.normal(0, .42, count) * (2.7 * (1 - s) ** .5 + .7) * thick
        lean = np.radians(np.interp(s, [0, .2, .6, 1], [48, 24, 8, -18]) + rng.uniform(-6, 6, count))
        n = rng.uniform(5.0, 8.0, count) * (1 - .25 * s)
        x1, z1 = x + np.cos(lean) * n * .5, z + np.sin(lean) * n * .5
        x2, z2 = x + np.cos(lean - .25) * n, z + np.sin(lean - .25) * n * .93
        f0, f1, f2 = front_of(x, z), front_of(x1, z1), front_of(x2, z2)
        for i in range(count):
            path = A([(x[i], f0[i] - .2, z[i]), (x1[i], f1[i] + .45, z1[i]), (x2[i], f2[i] + .3, z2[i])]) * A([sgn, 1, 1])
            v, f, uv = ribbon(path, A([.50, .44, .08]) * (.3 + .7 * thick), A([.0, 1, .0]))
            part.add(v, f, (.62 + .3 * rng.random(),) * 3, uv, path[0])


def lashes(part):
    """Returns the blink turn of every lash vertex so whole lashes swing with the lid."""
    rng = np.random.default_rng(2)
    for sgn in (1, -1):
        for upper, count, size, thick in ((True, 26, 4.6, .42), (False, 9, 1.5, .2)):
            for dx in np.linspace(-11.0, 12.8, count):
                z = (head.lid_upper(dx) if upper else head.lid_lower(dx)) + (.25 if upper else -.35)
                rr = R + LID * .80
                f = np.sqrt(max(rr ** 2 - dx ** 2 - z ** 2, 4))
                root = A([dx, f, z])
                fan = (dx + 1) / 14 + rng.uniform(-.07, .07)
                n = size * V["lash"] * (.62 + .38 * step(-12, 6, dx)) * rng.uniform(.85, 1.1)
                up = 1 if upper else -1
                p1 = root + A([fan * .38, .92, (.08 if upper else -.35)]) * n * .5
                p2 = root + A([fan * .75, 1.10, up * (.50 if upper else .55)]) * n * .8
                path = (A([root - A([0, .5, 0]), p1, p2]) + EYE) * A([sgn, 1, 1])
                v, f_, uv = ribbon(path, A([thick, thick * .75, .04]) * V["lash"] ** .5, A([0, 0, 1.0]))
                part.add(v, f_, (.16, .14, .13), uv, (root + EYE) * A([sgn, 1, 1]))


def hair_picture(n=256):
    """Strands running along v for hair ribbons: brightness, and coverage that thins towards the tip."""
    rng = np.random.default_rng(9)
    v, u = np.mgrid[0:n, 0:n] / (n - 1)
    lum, cover = np.zeros((n, n)), np.zeros((n, n))
    for _ in range(190):
        at, w, end, start = rng.uniform(0, 1), rng.uniform(.004, .011), rng.uniform(.55, 1.08), rng.uniform(0, .16)
        path = at + .012 * np.sin(v * rng.uniform(2, 7) + rng.uniform(0, 6.3))
        line = np.exp(-((u - path) / w) ** 2) * step(end, end - .28, v) * step(start - .01, start + .10, v)
        lum = np.where(line > cover, rng.uniform(.55, 1.0), lum)
        cover = np.maximum(cover, line)
    cover = np.clip(cover * 1.6 + .6 * step(.04, .20, v) * step(.6, .2, v), 0, 1) * step(0, .16, u) * step(1, .84, u)
    return np.where(lum > 0, lum, .7), cover
