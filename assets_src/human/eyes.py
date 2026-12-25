"""The eyeballs and their picture. Millimetres about the middle of the eye."""
import numpy as np
from sdf import A, bump, step

R = 12.6


def eyeball(seg=16, rings=13):
    """A ball with a slight dome over the iris, looking along f: points, faces, map points."""
    ang = np.radians(np.concatenate([[0], np.linspace(5, 34, 6), np.linspace(46, 168, rings - 7), [180]]))
    v, uv = [], []
    for t in ang[1:-1]:
        r = R + 1.15 * np.clip(1 - (np.degrees(t) / 31) ** 2, 0, 1)
        for j in range(seg):
            a = j * 2 * np.pi / seg
            v.append((r * np.sin(t) * np.cos(a), r * np.cos(t), r * np.sin(t) * np.sin(a)))
            k = min(np.degrees(t) / 200, .5)
            uv.append((.5 + k * np.cos(a), .5 + k * np.sin(a)))
    n = len(ang) - 2
    f = [(i * seg + j, (i + 1) * seg + j, (i + 1) * seg + (j + 1) % seg, i * seg + (j + 1) % seg)[::-1] for i in range(n - 1) for j in range(seg)]
    v += [(0, R + 1.15, 0), (0, -R, 0)]
    uv += [(.5, .5), (.98, .98)]
    f += [(n * seg, j, (j + 1) % seg)[::-1] for j in range(seg)] + [(n * seg + 1, (n - 1) * seg + (j + 1) % seg, (n - 1) * seg + j)[::-1] for j in range(seg)]
    return np.array(v), f, np.array(uv)


def eye_picture(n=512):
    """White, iris and pupil as seen from the front; also the color of each ring."""
    yy, xx = np.mgrid[0:n, 0:n] / (n - 1) * 2 - 1
    r, a = np.hypot(xx, yy), np.arctan2(yy, xx)
    rng = np.random.default_rng(4)
    col = np.ones((n, n, 3)) * A([.66, .635, .615])
    col = col * (1 - .22 * step(.25, .75, r)[..., None] * A([.55, 1, 1]))
    for _ in range(26):                                             # faint veins
        t0, w = rng.uniform(-np.pi, np.pi), rng.uniform(.004, .010)
        path = t0 + .10 * np.sin(r * rng.uniform(9, 20) + rng.uniform(0, 6))
        off = np.abs(np.angle(np.exp(1j * (a - path)))) * r
        col -= (np.exp(-(off / w) ** 2) * step(.42, .85, r) * .07)[..., None] * A([.2, 1, 1])
    streak = sum(np.sin(a * k + rng.uniform(0, 6) + 3 * r) * g for k, g in ((23, .5), (41, .4), (67, .35), (97, .25))) / 1.5
    t = r / .34
    iris = A([.085, .034, .012]) * (1 + .38 * streak[..., None]) + A([.085, .044, .014]) * (bump(t, .52, .16) * (.7 + .3 * streak))[..., None]
    iris = iris + (step(.1, -.8, yy / .31) * bump(t, .65, .25))[..., None] * A([.09, .045, .012])   # light gathered low
    iris = iris * A([.42, .36, .38])                                    # a dark brown
    iris = iris * (1 - .80 * step(.76, 1.0, t))[..., None] * (1 - .35 * step(-.2, .9, yy / .285))[..., None]
    iris = np.where((t < .37)[..., None], .008, iris)
    edge = step(.36, .41, t)[..., None]
    iris = .008 * (1 - edge) + iris * edge
    k = step(1.05, .95, t)[..., None]
    lid_shade = 1 - .34 * step(.04, .25, yy)[..., None]                       # the upper lid shades the eye
    eye = (col * (1 - k) + iris * k) * lid_shade
    for x, y, size, strength in ((-.085, .11, .048, 1.0), (.09, -.10, .022, .5)):    # catchlights
        dot = step(size, size * .6, np.hypot(xx - x, yy - y))[..., None] * strength
        eye = eye * (1 - dot) + dot
    return np.clip(eye, 0, 1)
