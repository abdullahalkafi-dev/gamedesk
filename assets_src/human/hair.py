"""Hair styles: a solid cap under layers of flat ribbons that carry a strand texture. Millimetres in the head's frame."""
import numpy as np
from spec import V
from head import neck_form, side
from sdf import A, axis, bump, ellipsoid, length, smax, smin, step, surface

CENTRE = A([0, -6.0, 34.0])


def unit(v):
    return v / np.maximum(length(v), 1e-9)[..., None]


def hairline(p):
    """Height of the lower hair edge at this place around the head."""
    az = np.degrees(np.arctan2(np.abs(p[..., 0]), p[..., 1] - 4))
    sides = [16, -2, -2, 13] if V["female"] else [15, -12, -15, 13]
    return np.interp(az, [0, 18, 34, 44, 52, 60, 68, 76, 84, 90, 100, 112, 122, 132, 150, 180],
                     [71, 70.5, 68, 60, 47, 35, *sides, 25, 21, -4, -34, -60, -64])


def scalp_shade(p):
    """Darkens the skin under and just below the hair, so the hair ends softly."""
    above = p[..., 2] - hairline(p) + 3.0 * np.sin(p[..., 0] / 2.3) * np.sin(p[..., 1] / 3.1)
    w = step(-9.0, 7.0, above) * step(-72, -55, p[..., 2]) * (1 - step(70, 75, np.abs(p[..., 0])) * step(34, 20, p[..., 2]))
    return 1 - w[..., None] * (1 - A([.34, .27, .24]))


def skull(p):
    q = side(p)
    d = ellipsoid(q, (0, -10, 38), (75.5, 97, 79))
    d = smin(d, ellipsoid(q, (0, 34, 42), (62, 52, 46)), 24)
    d = smin(d, ellipsoid(q, (0, 32, -34), (55, 50, 58)), 30)
    n = smax(np.sqrt(q[..., 0] ** 2 + (q[..., 1] + 30) ** 2) - 49, q[..., 2] + 20, 20)
    return smin(d, n, 16)


class Style:
    """thick: (base, extra on top, extra at the front) of the solid cap in mm."""
    def __init__(self, thick):
        self.thick = thick
        self.parts = []

    def body(self, p):
        base, top, front = self.thick
        z, above = p[..., 2], p[..., 2] - hairline(p)
        t = step(48, 104, z + .10 * p[..., 1])
        quiff = step(20, 80, p[..., 1]) * step(48, 72, z)
        return skull(p) - ((base + top * t + front * quiff) * step(-2, 22, above) + .5)

    def cap(self):
        def fn(p):
            return smax(self.body(p), -(p[..., 2] - hairline(p) - 2.0), 3)
        return surface(fn, axis(0, 118, lambda x: 5.0, True), axis(-142, 124, lambda x: 5.0), axis(-92, 158, lambda x: 5.0), 4)

    def around(self, p):
        """What long hair may not enter: the head, the neck and the shoulders with their clothes."""
        return np.minimum(self.body(p), neck_form(side(p)) - 15.0)

    def normal(self, p, fn):
        e = 1.0
        return unit(np.stack([fn(p + d) - fn(p - d) for d in np.eye(3) * e], -1))

    def strands(self, roots, flow, long_, steps, wide, lift, free=False, face_clear=False, shade=(.74, 1.0), seed=1, ends=1.0):
        """Ribbons that start at roots and walk along flow(p). Hugging ones stay on the cap, free ones may hang."""
        rng = np.random.default_rng(seed)
        n = len(roots)
        fn = self.around if free else self.body
        p = roots.copy()
        path, normals = [p.copy()], [self.normal(p, fn)]
        for s in range(steps):
            u = (s + 1) / steps
            nn = normals[-1]
            g = flow(p, u)
            g = g - nn * np.minimum((g * nn).sum(1), 0)[:, None] if free else g - nn * (g * nn).sum(1)[:, None]
            p = p + unit(g) * (long_ / steps)[:, None]
            off = .6 + lift * np.sin(np.pi * (.15 + .7 * u))
            for _ in range(2):
                nn = self.normal(p, fn)
                d = fn(p) - off
                p = p - nn * (np.minimum(d, 0) if free else d)[:, None]
            if face_clear:
                near = step(20, 45, p[:, 1]) * step(75, 40, p[:, 2]) * step(-200, -120, p[:, 2])
                want = 74 + 26 * step(-20, -120, p[:, 2])
                p[:, 0] += np.where(p[:, 0] >= 0, 1, -1) * np.maximum(want - np.abs(p[:, 0]), 0) * near
            path.append(p.copy())
            normals.append(self.normal(p, fn))
        path, normals = np.stack(path, 1), np.stack(normals, 1)                         # strand, ring, xyz
        along = unit(np.gradient(path, axis=1))
        across = unit(np.cross(along, normals))
        u = np.linspace(0, 1, steps + 1)
        w = (wide * rng.uniform(.75, 1.25, n))[:, None] * (1 - (1 - ends * .55) * u ** 2)[None]
        ring = np.stack([path - across * w[..., None], path + across * w[..., None]], 2)    # strand, ring, edge, xyz
        v = ring.reshape(-1, 3)
        m = 2 * (steps + 1)
        faces = [(k * m + 2 * i, k * m + 2 * i + 2, k * m + 2 * i + 3, k * m + 2 * i + 1) for k in range(n) for i in range(steps)]
        col = rng.uniform(*shade, n)[:, None] * (.82 + .18 * step(0, .5, u))[None]
        col = np.repeat(np.repeat(col[..., None], 2, 2).reshape(-1, 1), 3, 1)
        x0 = rng.uniform(0, .5, n)[:, None]
        uv = np.stack([np.stack([x0 + 0 * u[None], x0 + .5 + 0 * u[None]], 2), np.repeat((u[None] + 0 * x0)[..., None], 2, 2)], -1).reshape(-1, 2)
        nv = np.repeat(normals[:, :, None], 2, 2).reshape(-1, 3)
        self.parts.append((v, faces, col, uv, nv))

    def roots(self, count, seed, keep=None, above=1.0):
        rng = np.random.default_rng(seed)
        i = np.arange(count * 2)
        zc = 1 - 2 * (i + .5) / (count * 2)
        a = i * np.pi * (3 - np.sqrt(5))
        d = np.stack([np.sqrt(1 - zc * zc) * np.sin(a), np.sqrt(1 - zc * zc) * np.cos(a), zc], 1)
        d = unit(d + rng.normal(0, .025, d.shape))
        t = np.full(len(d), 220.0)
        for _ in range(70):
            t = t - self.body(CENTRE + d * t[:, None]) * .75
        p = CENTRE + d * t[:, None]
        ok = p[:, 2] - hairline(p) > above
        if keep is not None:
            ok &= keep(p)
        p = p[ok]
        return p[rng.permutation(len(p))[:count]] if len(p) > count else p

    def done(self):
        v, f, c, uv, nv, n = [], [], [], [], [], 0
        for pv, pf, pc, puv, pn in self.parts:
            v.append(pv)
            f += [tuple(i + n for i in q) for q in pf]
            c.append(pc)
            uv.append(puv)
            nv.append(pn)
            n += len(pv)
        return np.concatenate(v), f, np.concatenate(c), np.concatenate(uv), np.concatenate(nv)


def wavy(p, k=.12):
    x, f, z = p[:, 0], p[:, 1], p[:, 2]
    return k * np.stack([np.sin(x / 17 + f / 23), np.sin(f / 19 + z / 29), np.sin(z / 15 + x / 27)], 1)


def topness(p):
    return step(40, 100, p[:, 2] + .10 * p[:, 1])[:, None]


def vec(n, x, f, z):
    return np.tile(A([x, f, z], float), (n, 1))


def swept(part_x, up):
    """Short hair brushed away from a side parting, down at the sides and the back."""
    def flow(p, u):
        n = len(p)
        sgn = np.where(p[:, 0] > part_x, 1.0, -1.0)[:, None]
        top = np.concatenate([sgn * .9, .75 + 0 * sgn, up + 0 * sgn], 1)
        low = np.stack([.1 * np.sign(p[:, 0]), np.full(n, -.45), np.full(n, -1.0)], 1)
        t = topness(p)
        return low * (1 - t) + top * t + wavy(p, .10)
    return flow


def short():
    s = Style((2.4, 5.0, 3.5))
    r = s.roots(470, 3)
    t = topness(r)[:, 0]
    s.strands(r, swept(22, .25), 20 + 34 * t, 5, 4.6 + 1.2 * t, 1.0 + 4.0 * t, seed=3)
    r = s.roots(150, 4, lambda p: (p[:, 1] > 30) & (p[:, 2] > 55), 0)
    s.strands(r, swept(22, .5), np.full(len(r), 36.0), 5, 3.6, 5.0, seed=4)
    return s


def crop():
    s = Style((1.2, 1.6, .8))
    r = s.roots(620, 5, None, -1)
    s.strands(r, swept(0, 0), np.full(len(r), 15.0), 3, 3.6, .9, seed=5, shade=(.7, .92))
    return s


def medium():
    """Loose wavy hair to the jaw, parted a little to one side."""
    s = Style((4.0, 7.0, 4.0))

    def flow(p, u):
        sgn = np.where(p[:, 0] > 16, 1.0, -1.0)
        t = topness(p)[:, 0] * (1 - u)
        g = np.stack([sgn * (.20 + .9 * t), -.55 + .2 * t, -.75 + .7 * t], 1)
        return g + wavy(p, .28)
    r = s.roots(420, 6)
    s.strands(r, flow, np.full(len(r), 105.0), 7, 5.6, 3.6, seed=6, face_clear=True)
    return s


def long_hair():
    s = Style((3.0, 4.0, 1.5))

    def flow(p, u):
        sgn = np.where(p[:, 0] > 10, 1.0, -1.0)
        t = topness(p)[:, 0] * max(0.0, 1 - 2.2 * u)
        g = np.stack([sgn * (.10 + 1.1 * t), -.30 - .25 * t, -.9 + .7 * t], 1)
        hang = step(-40, -100, p[:, 2])[:, None]
        down = vec(len(p), 0, 0, -1) + wavy(p, .10)
        down[:, 1] += np.where(p[:, 1] > -20, .12, -.02)
        return g * (1 - hang) + down * hang + wavy(p, .07)
    r = s.roots(260, 7)
    s.strands(r, flow, 260 + 130 * step(20, -80, r[:, 1]), 12, 8.5, 2.6, free=True, face_clear=True, seed=7)
    r = s.roots(130, 8, lambda p: p[:, 1] < 10)
    s.strands(r, flow, np.full(len(r), 330.0), 11, 11.0, 1.0, free=True, seed=8, shade=(.66, .86))
    return s


def pulled(tie):
    def flow(p, u):
        """Away from the face first, then towards the tie."""
        sgn = np.where(p[:, 0] >= 0, 1.0, -1.0)
        away = np.stack([.55 * sgn, -np.ones(len(p)), .15 * np.ones(len(p))], 1)
        front = step(-10, 55, p[:, 1])[:, None]
        return unit(tie - p) * (1 - front) + unit(away) * front + wavy(p, .05)
    return flow


def tail_roots(tie, count, radius, seed):
    rng = np.random.default_rng(seed)
    return tie + rng.normal(0, radius * .5, (count, 3))


def wisps(style, seed):
    """Two loose locks that fall from the temples and soften the face."""
    rng = np.random.default_rng(seed)
    side_ = np.repeat(A([1.0, -1.0]), 9)
    roots = np.stack([side_ * rng.uniform(40, 62, 18), rng.uniform(48, 66, 18), rng.uniform(62, 74, 18)], 1)

    def flow(p, u):
        g = np.stack([np.sign(p[:, 0]) * (.55 - .7 * u), np.full(len(p), -.12), np.full(len(p), -.5 - u)], 1)
        return g + wavy(p, .10)
    style.strands(roots, flow, rng.uniform(95, 165, 18), 9, 2.6, 2.0, free=True, seed=seed, ends=.3)


def pony():
    s = Style((2.6, 3.0, 1.0))
    tie = A([0, -112.0, 52])
    r = s.roots(420, 9)
    s.strands(r, pulled(tie), np.minimum(length(tie - r) * 1.15, 220), 8, 6.0, 1.0, seed=9)
    wisps(s, 13)
    r = tail_roots(tie + A([0, -4, 0]), 110, 14, 10)
    s.knot = (tie + A([0, -3, 0]), A([19, 16, 19]))

    def fall(p, u):
        g = vec(len(p), 0, -.45 * (1 - u) ** 2 - .02, -.35 - 1.2 * u) + wavy(p, .12)
        g[:, 0] -= (p[:, 0] - tie[0]) * .006
        return g
    s.strands(r, fall, np.random.default_rng(10).uniform(190, 290, len(r)), 10, 7.5, 2.0, free=True, seed=10, ends=.3)
    return s


def bun():
    s = Style((2.6, 3.0, 1.0))
    tie = A([0, -106.0, 4])
    r = s.roots(440, 11)
    s.strands(r, pulled(tie), np.minimum(length(tie - r) * 1.15, 230), 8, 6.0, .8, seed=11)
    wisps(s, 14)
    rng = np.random.default_rng(12)
    centre, radius = tie + A([0, -16, -2]), A([37, 25, 33])
    n, steps = 90, 7
    axis_ = unit(rng.normal(0, 1, (n, 3)) * A([.5, 1.0, .5]))
    a = unit(np.cross(axis_, rng.normal(0, 1, (n, 3))))
    b = np.cross(axis_, a)
    u = np.linspace(0, 1, steps + 1)
    turn = u[None, :] * rng.uniform(2.4, 4.0, n)[:, None]
    lat = rng.uniform(-.6, .6, n)[:, None]
    d = unit((a[:, None] * np.cos(turn)[..., None] + b[:, None] * np.sin(turn)[..., None]) + axis_[:, None] * lat[..., None])
    path = centre + d * radius * rng.uniform(.9, 1.07, n)[:, None, None]
    normals = unit((path - centre) / radius)
    across = unit(np.cross(np.gradient(path, axis=1), normals))
    w = (8.0 * (1 - .6 * np.abs(u - .5) * 2))[None, :, None]
    v = np.stack([path - across * w, path + across * w], 2).reshape(-1, 3)
    m = 2 * (steps + 1)
    f = [(k * m + 2 * i, k * m + 2 * i + 2, k * m + 2 * i + 3, k * m + 2 * i + 1) for k in range(n) for i in range(steps)]
    col = np.repeat(rng.uniform(.7, .98, n), m)[:, None] * np.ones(3)
    uv = np.stack([np.tile(A([0, .5]), n * (steps + 1)), np.tile(np.repeat(u, 2), n)], 1)
    s.parts.append((v, f, col, uv, np.repeat(normals[:, :, None], 2, 2).reshape(-1, 3)))
    s.knot = (centre, radius * .82)
    return s


STYLES = {"m": {"short": short, "crop": crop, "medium": medium}, "f": {"long": long_hair, "pony": pony, "bun": bun}}
