"""Small parts that many relics share."""
import math

from mathutils import Vector

from relics_lib import TAU, V, curve, smooth_profile


def planar(x0, x1, y0, y1):
    """Lays a tile on flat from the front, over the rectangle x0..x1, y0..y1."""
    return lambda p, u, v: ((p.x - x0) / (x1 - x0), 1 - (p.y - y0) / (y1 - y0))


def topdown(x0, x1, z0, z1):
    return lambda p, u, v: ((p.x - x0) / (x1 - x0), (p.z - z0) / (z1 - z0))


def turned(m, profile, tile, seg=40, steps=3, **kw):
    m.lathe(smooth_profile(profile, steps), tile, seg, **kw)


def stand(m, width, depth, height=0.028, tile="wood_dark", y=0.0):
    """A low display stand: a board on two bar feet."""
    m.box((0, y + height * 0.72, 0), (width, height * 0.55, depth), tile, 0.004, cuts=4)
    for x in (-width * 0.36, width * 0.36):
        m.box((x, y + height * 0.22, 0), (width * 0.12, height * 0.46, depth * 1.06), tile, 0.003)


def puck(m, radius, height=0.02, tile="black_lacquer", y=0.0, centre=(0, 0, 0)):
    """A round stand."""
    r, h = radius, height
    m.lathe([(0, 0), (r * 0.96, 0), (r, h * 0.2), (r, h * 0.75), (r * 0.95, h), (0, h)], tile, 40, (centre[0], y, centre[2]))


def ring(m, centre, radius, thick, tile, seg=36, sides=8, plane="xz", squash=1.0):
    pts = []
    for i in range(seg):
        a = TAU * i / seg
        c, s = math.cos(a) * radius, math.sin(a) * radius * squash
        pts.append({"xz": (c, 0, s), "xy": (c, s, 0), "yz": (0, s, c)}[plane])
    m.tube([V(centre) + V(p) for p in pts], thick, tile, sides, closed=True)


def rope(m, points, radius, tile, sides=6, steps=6, **kw):
    m.tube(curve(points, steps), radius, tile, sides, **kw)


def tassel(m, top, length, tile, radius=0.012, strands=14):
    top = V(top)
    m.ball(top, (radius * 0.75, radius * 0.75, radius * 0.75), tile, 12, 8)
    ring(m, top - Vector((0, radius * 0.7, 0)), radius * 0.55, radius * 0.22, "gold", 16, 6)
    for i in range(strands):
        a = TAU * i / strands + 0.3 * (i % 3)
        spread = radius * (0.5 + 0.5 * ((i * 7) % 5) / 5)
        d = Vector((math.cos(a) * spread, 0, math.sin(a) * spread))
        m.tube([top - Vector((0, radius * 0.6, 0)), top + d * 0.8 - Vector((0, length * 0.5, 0)), top + d - Vector((0, length * (0.92 + 0.08 * (i % 2)), 0))],
               [radius * 0.19, radius * 0.17, radius * 0.1], tile, 4)


def stud(m, pos, r, tile="iron", flat=0.6, out=(0, 0, 1)):
    m.dome(pos, r, tile, out, 7, max(flat, 0.6))


def flame(m, pos, height, width=None, lean=(0.0, 0.0), sway=0.0):
    """A tongue of fire; `lean` moves its tip sideways, `sway` makes it lick to and fro."""
    w = width or height * 0.32
    x, y, z = pos
    profile = smooth_profile([(0, 0), (w * 0.8, height * 0.14), (w, height * 0.32), (w * 0.5, height * 0.62), (0, height)], 4)

    def tongue(u, v):
        r, h = profile[min(round(v * (len(profile) - 1)), len(profile) - 1)]
        t = h / height
        a = u * math.tau
        bend = math.sin(t * 7.5) * sway * t
        return (x + lean[0] * t * t + bend + r * math.sin(a), y + h, z + lean[1] * t * t + bend * 0.5 + r * math.cos(a))

    m.surf(tongue, 12, len(profile) - 1, "flame", uv=lambda p, u, v: (0.5, 1 - (p.y - y) / height * 0.9 - 0.05), closed=True)


def leaf(m, pos, length, width, ry=0.0, tilt=0.0, tile="leaf"):
    """A betel-shaped leaf lying nearly flat."""
    def fn(u, v):
        s = math.sin(math.pi * min(v * 0.94 + 0.06, 1.0)) ** 0.7 * (1 - v * 0.45)
        x = (u - 0.5) * width * s * 1.35
        return (x, 0.003 + abs(u - 0.5) * 0.012 + math.sin(v * 3.0) * 0.004, (0.5 - v) * length)
    with m.at(pos, tilt, ry):
        m.surf(fn, 8, 14, tile)
        m.surf(lambda u, v: Vector(fn(u, v)) - Vector((0, 0.0012, 0)), 8, 14, tile, flip=True)
