"""Smooth solid shapes as distance functions, and the mesher that turns them into clean quad meshes."""
import numpy as np

A = np.array


def length(v):
    return np.sqrt((v * v).sum(-1))


def smin(a, b, k):
    """Union with a soft joint k wide."""
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * .25


def smax(a, b, k):
    return -smin(-a, -b, k)


def cut(a, b, k):
    """a without b."""
    return smax(a, -b, k)


def sphere(p, c, r):
    return length(p - A(c)) - r


def ellipsoid(p, c, r, rot=None):
    q = p - A(c, float)
    if rot is not None:
        q = q @ rot
    r = A(r, float)
    k0 = length(q / r)
    k1 = np.maximum(length(q / (r * r)), 1e-9)
    return k0 * (k0 - 1) / k1


def capsule(p, a, b, ra, rb=None):
    """Rod from a to b whose radius goes from ra to rb."""
    rb = ra if rb is None else rb
    a, b = A(a, float), A(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return length(p - a - t[..., None] * ab) - (ra + (rb - ra) * t)


def chain(p, pts, radii, k=None):
    d = capsule(p, pts[0], pts[1], radii[0], radii[1])
    for i in range(1, len(pts) - 1):
        e = capsule(p, pts[i], pts[i + 1], radii[i], radii[i + 1])
        d = np.minimum(d, e) if k is None else smin(d, e, k)
    return d


def box(p, c, half, r=0.0, rot=None):
    q = p - A(c, float)
    if rot is not None:
        q = q @ rot
    q = np.abs(q) - (A(half, float) - r)
    return length(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - r


def rot(x=0, y=0, z=0):
    """Rotation matrix from degrees; the columns are the shape's own axes."""
    x, y, z = np.radians([x, y, z])
    cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
    return (A([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]) @ A([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
            @ A([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]))


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bump(x, c, w):
    return np.exp(-((x - c) / w) ** 2)


# ------------------------------------------------------------------ meshing
def axis(lo, hi, size, mirror=False):
    """Grid lines from lo to hi. size(x) gives the wanted spacing at x."""
    if mirror:
        half = [size(0) / 2]
        while half[-1] < hi:
            half.append(half[-1] + size(half[-1]))
        return A([-v for v in reversed(half)] + half)
    out = [lo]
    while out[-1] < hi:
        out.append(out[-1] + size(out[-1]))
    return A(out)


def fine(ranges, coarse, grow=.18):
    """Spacing function: ranges [(a, b, h)] are fine, growing softly to coarse outside."""
    def f(x):
        h = coarse
        for a, b, s in ranges:
            h = min(h, s + grow * max(a - x, x - b, 0))
        return h
    return f


def evaluate(fn, pts, chunk=400000):
    return np.concatenate([fn(pts[i:i + chunk]) for i in range(0, len(pts), chunk)])


def surface(fn, xs, ys, zs, project=4, warp=None):
    """Surface nets: one vertex per crossed cell, one quad per crossed grid edge."""
    X, Y, Z = np.meshgrid(xs, ys, zs, indexing="ij")
    P = np.stack([X, Y, Z], -1)
    if warp is not None:                       # bend the grid so its lines follow a feature
        P = warp(P)
    F = evaluate(fn, P.reshape(-1, 3)).reshape(X.shape)
    F = np.where(np.abs(F) < 1e-7, 1e-7, F)
    neg = F < 0
    ends = [n for n, m in zip(("x-", "x+", "f-", "f+", "z-", "z+"), (neg[0], neg[-1], neg[:, 0], neg[:, -1], neg[:, :, 0], neg[:, :, -1])) if m.any()]
    assert not ends, f"shape touches the grid edge {ends}"
    nx, ny, nz = F.shape
    acc = np.zeros((nx - 1, ny - 1, nz - 1, 3))
    cnt = np.zeros((nx - 1, ny - 1, nz - 1))
    crossings = []
    for ax in range(3):
        s0, s1 = [slice(None)] * 3, [slice(None)] * 3
        s0[ax], s1[ax] = slice(0, -1), slice(1, None)
        a, b = F[tuple(s0)], F[tuple(s1)]
        hit = np.argwhere((a < 0) != (b < 0))
        i, j, k = hit.T
        fa, fb = a[i, j, k], b[i, j, k]
        t = (fa / (fa - fb))[:, None]
        nxt = hit.copy()
        nxt[:, ax] += 1
        pt = P[i, j, k] * (1 - t) + P[nxt[:, 0], nxt[:, 1], nxt[:, 2]] * t
        u, v = (ax + 1) % 3, (ax + 2) % 3
        for du in (0, 1):
            for dv in (0, 1):
                c = hit.copy()
                c[:, u] -= du
                c[:, v] -= dv
                np.add.at(acc, tuple(c.T), pt)
                np.add.at(cnt, tuple(c.T), 1)
        crossings.append((hit, fa < 0, u, v))
    used = cnt > 0
    index = -np.ones(cnt.shape, int)
    index[used] = np.arange(used.sum())
    verts = acc[used] / cnt[used][:, None]
    faces = []
    for hit, inside, u, v in crossings:
        q = []
        for du, dv in ((1, 1), (0, 1), (0, 0), (1, 0)):
            c = hit.copy()
            c[:, u] -= du
            c[:, v] -= dv
            q.append(index[tuple(c.T)])
        q = np.stack(q, 1)
        q[~inside] = q[~inside][:, ::-1]
        faces.append(q)
    faces = np.concatenate(faces)
    cell = np.stack(np.meshgrid(np.diff(xs), np.diff(ys), np.diff(zs), indexing="ij"), -1)[used]
    home = verts.copy()
    for _ in range(project):
        g, f = gradient(fn, verts, cell.min() * .15)
        verts = verts - g * (f / np.maximum((g * g).sum(1), .2))[:, None]
        verts = home + np.clip(verts - home, -cell * .75, cell * .75)
    return verts, faces


def gradient(fn, p, e):
    f = evaluate(fn, p)
    g = np.stack([evaluate(fn, p + d) - evaluate(fn, p - d) for d in np.eye(3) * e], 1) / (2 * e)
    return g, f


def relax(verts, faces, fn, rounds, amount=.5, keep=None):
    """Even out the quads while staying on the surface."""
    n = len(verts)
    e = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 3]], faces[:, [3, 0]]])
    e = np.unique(np.sort(e, 1), axis=0)
    deg = np.bincount(e.ravel(), minlength=n)
    for _ in range(rounds):
        s = np.zeros_like(verts)
        np.add.at(s, e[:, 0], verts[e[:, 1]])
        np.add.at(s, e[:, 1], verts[e[:, 0]])
        move = (s / deg[:, None] - verts) * amount
        if keep is not None:
            move *= (1 - keep)[:, None]
        verts = verts + move
        g, f = gradient(fn, verts, .05 if verts.max() > 5 else 5e-5)
        verts = verts - g * (f / np.maximum((g * g).sum(1), .2))[:, None]
    return verts


def edge_report(faces):
    """Edges that do not have exactly two faces."""
    e = np.concatenate([np.stack([faces[:, i], faces[:, (i + 1) % faces.shape[1]]], 1) for i in range(faces.shape[1])])
    e = e[e[:, 0] != e[:, 1]]
    _, c = np.unique(np.sort(e, 1), axis=0, return_counts=True)
    return int((c == 1).sum()), int((c > 2).sum())
