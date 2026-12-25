"""The fifteen Bangladeshi relics."""
import math

from mathutils import Vector

from relics_lib import TAU, V, curve, mirror, smooth_profile
from relics_parts import leaf, planar, puck, ring, rope, stand, stud, tassel, topdown, turned


def kolshi(m):
    """A round-bellied brass water pot with a narrow neck and wide lip."""
    puck(m, 0.075, 0.018, "jute")
    ring(m, (0, 0.02, 0), 0.068, 0.012, "jute", 36, 8)
    profile = [(0, 0.022), (0.05, 0.016), (0.062, 0.024), (0.064, 0.038), (0.108, 0.062), (0.138, 0.11), (0.14, 0.145), (0.122, 0.19), (0.084, 0.222),
               (0.05, 0.236), (0.042, 0.256), (0.046, 0.278), (0.066, 0.296), (0.082, 0.302), (0.081, 0.309), (0.062, 0.308), (0.042, 0.29), (0.034, 0.262), (0, 0.25)]
    turned(m, profile, "brass", 56, 4)
    m.lathe(smooth_profile([(0.1402, 0.108), (0.1418, 0.127), (0.1405, 0.147)], 3), "brass_etched", 56, uv=lambda p, u, v: (mirror(u * 4), 1 - (p.y - 0.104) / 0.047))
    m.lathe([(0.112, 0.204), (0.0955, 0.216), (0.079, 0.2275)], "brass_etched", 56, uv=lambda p, u, v: (mirror(u * 3), 0.55 - v * 0.45), rmod=lambda a, y, r: r + 0.001)
    for y, r in ((0.103, 0.1365), (0.152, 0.1395), (0.234, 0.0525), (0.064, 0.1085)):
        ring(m, (0, y, 0), r, 0.0028, "gold", 56, 6)


def hurricane(m):
    """A kerosene storm lantern: tank, glass globe in a wire guard, two side tubes, cap and handle."""
    glass_red = "red_lacquer"
    turned(m, [(0, 0), (0.078, 0.0), (0.086, 0.01), (0.074, 0.018), (0.09, 0.03), (0.092, 0.052), (0.07, 0.07), (0.036, 0.075), (0, 0.076)], glass_red, 40, 3)
    for y, r in ((0.012, 0.085), (0.055, 0.0915)):
        ring(m, (0, y, 0), r, 0.003, "chrome", 44, 6)
    turned(m, [(0.012, 0.0), (0.012, 0.012), (0.008, 0.017), (0, 0.018)], "brass", 16, 2, centre=(0.05, 0.066, 0.035))      # filler cap
    turned(m, [(0.038, 0.072), (0.04, 0.084), (0.03, 0.094), (0.036, 0.102), (0, 0.102)], "brass", 32, 2)                    # burner
    m.tube([(0.03, 0.09, 0.02), (0.058, 0.092, 0.042)], 0.0028, "brass", 8)
    ring(m, (0.064, 0.093, 0.047), 0.009, 0.0025, "brass", 16, 6, "xy")
    flame_y = 0.112
    m.box((0, 0.106, 0), (0.014, 0.012, 0.004), "char", 0.001)
    m.lathe(smooth_profile([(0, 0), (0.011, 0.008), (0.012, 0.018), (0.006, 0.033), (0, 0.048)], 3), "flame", 14, (0, flame_y, 0), squash=(1.0, 0.45),
            uv=lambda p, u, v: (0.5, 1 - (p.y - flame_y) / 0.05))
    globe = smooth_profile([(0.036, 0.102), (0.052, 0.125), (0.058, 0.152), (0.048, 0.188), (0.034, 0.212), (0.033, 0.228)], 4)
    m.lathe(globe, "porcelain", 32, slot=1)
    for y, r in ((0.104, 0.043), (0.226, 0.036)):
        ring(m, (0, y, 0), r, 0.005, "chrome", 32, 8)
    # wire guard round the glass
    for i in range(4):
        a = TAU * i / 4 + TAU / 8
        d = Vector((math.sin(a), 0, math.cos(a)))
        rope(m, [d * 0.047 + Vector((0, 0.104, 0)), d * 0.068 + Vector((0, 0.132, 0)), d * 0.07 + Vector((0, 0.166, 0)), d * 0.05 + Vector((0, 0.208, 0)), d * 0.038 + Vector((0, 0.228, 0))], 0.0022, "chrome")
    for y, r in ((0.148, 0.072), (0.19, 0.0615)):
        ring(m, (0, y, 0), r, 0.0022, "chrome", 40, 6)
    # the air tubes that make the shape of this lamp
    for s in (-1, 1):
        rope(m, [(s * 0.072, 0.062, 0), (s * 0.103, 0.082, 0), (s * 0.106, 0.14, 0), (s * 0.102, 0.205, 0), (s * 0.085, 0.248, 0), (s * 0.04, 0.262, 0)], 0.0105, glass_red, 10)
        m.box((s * 0.085, 0.229, 0), (0.038, 0.007, 0.012), "chrome", 0.002)
    turned(m, [(0.034, 0.228), (0.05, 0.236), (0.05, 0.25), (0.036, 0.256), (0.03, 0.274), (0.048, 0.28), (0.058, 0.286), (0.044, 0.298), (0.018, 0.308), (0, 0.309)], glass_red, 36, 2)
    for i in range(10):
        a = TAU * i / 10
        m.dome((math.sin(a) * 0.0498, 0.243, math.cos(a) * 0.0498), 0.0048, "ink", (math.sin(a), 0, math.cos(a)))
    ring(m, (0, 0.314, 0), 0.01, 0.0028, "chrome", 16, 6, "xy")
    rope(m, [(-0.108, 0.212, 0), (-0.13, 0.27, -0.008), (-0.085, 0.345, -0.018), (0, 0.37, -0.022), (0.085, 0.345, -0.018), (0.13, 0.27, -0.008), (0.108, 0.212, 0)], 0.0032, "iron")
    m.tube(curve([(-0.04, 0.363, -0.021), (0, 0.371, -0.022), (0.04, 0.363, -0.021)], 6), 0.008, "wood", 10)


def horse(m):
    """The terracotta horse of Bengal: long upright neck, tall leaf ears, jewellery pressed into the clay."""
    m.box((0, 0.014, 0), (0.25, 0.028, 0.12), "clay_band", 0.006, cuts=4, uv=lambda p, axis, sign: (mirror((p.x + p.z) * 8), 0.3 + p.y * 14))
    for x in (-0.062, 0.062):
        for z in (-0.03, 0.03):
            m.lathe([(0, 0), (0.023, 0), (0.02, 0.012), (0.015, 0.028), (0.0165, 0.08), (0.022, 0.125), (0.025, 0.15)], "clay", 20, (x, 0.028, z))
            ring(m, (x, 0.062, z), 0.017, 0.004, "clay_band", 20, 6)
    # barrel of the body
    m.tube(curve([(-0.098, 0.182, 0), (-0.04, 0.174, 0), (0.035, 0.176, 0), (0.09, 0.19, 0)], 5), [0.034, 0.046, 0.051, 0.052, 0.052, 0.051, 0.05, 0.05, 0.05, 0.049, 0.05, 0.053, 0.055, 0.053, 0.046, 0.036], "clay", 24)
    neck = curve([(0.052, 0.19, 0), (0.078, 0.25, 0), (0.086, 0.33, 0), (0.086, 0.4, 0)], 6)
    m.tube(neck, [0.052 - 0.028 * (i / (len(neck) - 1)) ** 0.7 for i in range(len(neck))], "clay", 24)
    with m.at((0.09, 0.402, 0), rz=-28):
        m.tube([(-0.012, 0.012, 0), (0.014, 0.004, 0), (0.042, -0.018, 0), (0.064, -0.038, 0), (0.074, -0.046, 0)], [0.02, 0.029, 0.021, 0.016, 0.015], "clay", 18)
        for z in (-0.026, 0.026):
            m.ball((0.012, 0.01, z), (0.0085, 0.0085, 0.005), "clay_band", 10, 7)
            m.ball((0.012, 0.01, z * 1.17), (0.0035, 0.0035, 0.003), "black_lacquer", 8, 6)
        m.tube([(0.07, -0.043, -0.013), (0.079, -0.049, 0), (0.07, -0.043, 0.013)], 0.0025, "black_lacquer", 6)
    ear = [(-0.011, 0.0), (0.012, 0.0), (0.022, 0.035), (0.016, 0.075), (0.0, 0.112), (-0.014, 0.072), (-0.02, 0.032)]
    inner = [(x * 0.52, y * 0.74 + 0.012) for x, y in ear]
    for z in (-1, 1):
        with m.at((0.078, 0.412, z * 0.017), ry=0, rx=z * 11, rz=9):
            m.plate(ear, 0.009, "clay", bevel=0.003)
            m.plate(inner, 0.003, "clay_band", bevel=0.001, z=0.0055)
            m.plate(inner, 0.003, "clay_band", bevel=0.001, z=-0.0055)
    # crest, mane and pressed ornaments
    for i in range(3, len(neck) - 1, 2):
        p = neck[i]
        r = 0.052 - 0.028 * (i / (len(neck) - 1)) ** 0.7
        m.ball((p.x - r * 0.96, p.y, 0), (0.008, 0.012, 0.006), "clay_band", 8, 6)
    for i, rr in ((3, 1.02), (6, 1.02), (13, 1.03)):
        p = neck[i]
        r = (0.052 - 0.028 * (i / (len(neck) - 1)) ** 0.7) * rr
        d = (neck[i + 1] - neck[i - 1]).normalized()
        side = d.cross(Vector((0, 0, 1))).normalized()
        pts = [p + (side * math.cos(a) + Vector((0, 0, 1)) * math.sin(a)) * r for a in (TAU * k / 28 for k in range(28))]
        m.tube(pts, 0.0048, "clay_band", 6, closed=True)
        for k in range(0, 28, 2):
            m.dome(pts[k] - d * 0.009, 0.0036, "clay", pts[k] - p, 5)
    for z in (-1, 1):
        m.ball((0.045, 0.183, z * 0.05), (0.021, 0.021, 0.006), "clay_band", 16, 8)
        m.ball((-0.055, 0.185, z * 0.045), (0.018, 0.018, 0.006), "clay_band", 16, 8)
    ring(m, (-0.012, 0.178, 0), 0.0525, 0.0048, "clay_band", 32, 6, "yz")
    m.box((-0.012, 0.234, 0), (0.05, 0.012, 0.05), "clay_band", 0.005, uv=lambda p, axis, sign: (mirror(p.x * 14 + 0.5), 0.45 + p.z * 5))
    m.tube(curve([(-0.098, 0.195, 0), (-0.128, 0.21, 0), (-0.142, 0.17, 0), (-0.138, 0.11, 0)], 6), [0.011] * 13 + [0.01, 0.009, 0.0085, 0.008, 0.007, 0.006], "clay", 10)


def kantha(m):
    """A stitched quilt hung over a low wooden rail, its pattern to the front."""
    for x in (-0.19, 0.19):
        m.box((x, 0.012, 0), (0.034, 0.024, 0.16), "wood_dark", 0.006)
        m.box((x, 0.155, -0.01), (0.022, 0.27, 0.022), "wood_dark", 0.005, cuts=3)
        m.ball((x, 0.305, -0.01), (0.017, 0.017, 0.017), "wood_dark", 14, 10)
    m.tube([(-0.2, 0.278, -0.01), (0.2, 0.278, -0.01)], 0.014, "wood_dark", 16)
    m.tube([(-0.19, 0.07, -0.01), (0.19, 0.07, -0.01)], 0.009, "wood_dark", 10)

    def quilt(u, v, lift=0.0):
        x = (u - 0.5) * 0.315
        front, top = 0.262, 0.0165
        if v < 0.74:                                                  # hanging in front
            t = v / 0.74
            y = 0.278 - front * (1 - t)
            sway = (1 - t) ** 0.6
            z = -0.01 + top + lift + sway * (0.014 + 0.011 * math.sin(u * 17.0) + 0.006 * math.sin(u * 7.0 + 2.0))
            x *= 1.0 - 0.02 * sway
        elif v < 0.86:                                                # over the rail
            a = (v - 0.74) / 0.12 * math.pi
            y = 0.278 + math.sin(a) * (top + lift)
            z = -0.01 + math.cos(a) * (top + lift)
        else:                                                         # a short end behind
            t = (v - 0.86) / 0.14
            y = 0.278 - 0.075 * t
            z = -0.01 - top - lift - t * (0.012 + 0.008 * math.sin(u * 14.0))
        return Vector((x, y, z))

    m.surf(lambda u, v: quilt(u, v), 46, 50, "kantha", lambda p, u, v: (u, 1.0 - min(1.0, v / 0.76)) if v <= 0.76 else (u, 0.02 + (v - 0.76) * 0.5))
    m.surf(lambda u, v: quilt(u, v, -0.0055), 20, 30, "cloth_white", flip=True)
    for u in (0.0, 1.0):
        m.tube([quilt(u, i / 40, -0.0027) for i in range(41)], 0.0042, "cloth_red", 6)
    for v in (0.0, 1.0):
        m.tube([quilt(i / 40, v, -0.0027) for i in range(41)], 0.0042, "cloth_red", 6)


def _strings(m, pairs, r=0.0009):
    for a, b in pairs:
        m.tube([a, b], r, "chrome", 5)


def _skin_face(m, centre, rx, ry, z, tile="hide"):
    cx, cy = centre

    def fn(u, v):
        a = u * TAU
        return (cx + math.sin(a) * rx * v, cy - math.cos(a) * ry * v, z + 0.004 * (1 - v * v))

    m.surf(fn, 36, 6, tile, lambda p, u, v: (0.5 + (p.x - cx) / rx * 0.47, 0.5 - (p.y - cy) / ry * 0.47))


def dotara(m):
    """The plucked lute of Bengal: a pear-shaped body with a hide belly, four strings and a bird's head."""
    stand(m, 0.22, 0.13, 0.03, "wood_dark")
    with m.at((0, 0.034, 0.02), rx=-9):
        outline = smooth_profile([(0, 0.0), (0.062, 0.016), (0.09, 0.066), (0.082, 0.115), (0.052, 0.14), (0.06, 0.17), (0.048, 0.2), (0.022, 0.23), (0.018, 0.25)], 4)

        def body(u, v, out=1.0):
            k = v * (len(outline) - 1)
            i = min(int(k), len(outline) - 2)
            f = k - i
            r = outline[i][0] * (1 - f) + outline[i + 1][0] * f
            y = outline[i][1] * (1 - f) + outline[i + 1][1] * f
            a = math.pi * 0.5 + u * math.pi                        # the rounded back
            return Vector((math.sin(a) * r, y, math.cos(a) * r * 0.72 * out))

        m.surf(body, 28, len(outline) - 1, "wood")
        rim = [body(0, i / 40) for i in range(41)] + [body(1, 1 - i / 40) for i in range(41)]
        front = lambda u, v: Vector(((1 - 2 * u) * abs(body(0, v).x), body(0, v).y, 0.004 * math.sin(math.pi * u)))
        m.surf(front, 10, len(outline) - 1, "wood_pale", flip=True)
        _skin_face(m, (0, 0.078), 0.066, 0.058, 0.0052)
        m.tube(rim, 0.0042, "gold", 6)
        ring(m, (0, 0.078, 0.007), 0.064, 0.0032, "red_lacquer", 40, 6, "xy", 0.9)
        m.box((0, 0.072, 0.017), (0.052, 0.009, 0.018), "wood_dark", 0.002)          # bridge
        m.box((0, 0.012, 0.012), (0.03, 0.03, 0.014), "wood_dark", 0.004)           # tail piece
        # neck, fingerboard and head
        m.box((0, 0.352, -0.005), (0.032, 0.23, 0.026), "wood", 0.009, cuts=6)
        m.box((0, 0.335, 0.0095), (0.027, 0.2, 0.004), "black_lacquer", 0.0012, cuts=6)
        for y in (0.245, 0.27, 0.43):
            m.box((0, y, 0.012), (0.03, 0.004, 0.003), "brass", 0.001)
        m.box((0, 0.49, -0.006), (0.034, 0.062, 0.024), "wood_dark", 0.006)
        rope(m, [(0, 0.512, -0.006), (0.002, 0.55, -0.004), (0.014, 0.57, 0.004), (0.036, 0.568, 0.01)], 0.012, "wood", 10)
        m.ball((0.04, 0.566, 0.01), (0.02, 0.016, 0.014), "wood", 16, 12)
        m.tube([(0.052, 0.564, 0.01), (0.078, 0.55, 0.01), (0.088, 0.542, 0.01)], [0.008, 0.004, 0.001], "gold", 8)
        for z in (-1, 1):
            m.ball((0.043, 0.571, 0.01 + z * 0.0125), (0.0035, 0.0035, 0.002), "black_lacquer", 8, 6)
        for k, a in enumerate((-0.25, 0.3, 0.9)):
            m.tube([(0.03, 0.578, 0.008), (0.03 - a * 0.022, 0.61 - k * 0.006, 0.006)], [0.0055, 0.0012], "gold", 8)
        for i, y in enumerate((0.475, 0.505)):
            for s in (-1, 1):
                m.tube([(s * 0.012, y + s * 0.006, -0.006), (s * 0.045, y + s * 0.006, -0.006)], [0.0055, 0.0045], "wood_dark", 10)
                m.ball((s * 0.05, y + s * 0.006, -0.006), (0.006, 0.014, 0.011), "black_lacquer", 12, 8)
        _strings(m, [((x, 0.016, 0.022), (x * 0.45, 0.47, 0.014)) for x in (-0.018, -0.006, 0.006, 0.018)])


def ektara(m):
    """The one-string instrument: a small drum body and two springy bamboo arms joined at the top."""
    stand(m, 0.18, 0.13, 0.028, "wood_dark")
    y = 0.032
    m.lathe(smooth_profile([(0, 0), (0.056, 0.002), (0.068, 0.02), (0.076, 0.065), (0.07, 0.11), (0.063, 0.124)], 3), "drum_paint", 40, (0, y, 0),
            uv=lambda p, u, v: (mirror(u * 3), 1 - (p.y - y) / 0.124))

    def skin(u, v):
        a = u * TAU
        return (math.sin(a) * 0.063 * v, y + 0.124 + 0.004 * (1 - v * v), math.cos(a) * 0.063 * v)

    m.surf(skin, 40, 5, "hide", lambda p, u, v: (0.5 + p.x / 0.063 * 0.47, 0.5 + p.z / 0.063 * 0.47))
    m.surf(lambda u, v: Vector(skin(u, v)) - Vector((0, 0.002, 0)), 40, 5, "hide", flip=True)
    ring(m, (0, y + 0.122, 0), 0.065, 0.0055, "cloth_red", 44, 8)
    ring(m, (0, y + 0.012, 0), 0.066, 0.004, "brass", 44, 6)
    for i in range(10):                                          # the cord that laces the skin
        a, b = TAU * i / 10, TAU * (i + 0.5) / 10
        rope(m, [(math.sin(a) * 0.068, y + 0.118, math.cos(a) * 0.068), (math.sin(b) * 0.072, y + 0.016, math.cos(b) * 0.072),
                 (math.sin(a + TAU / 10) * 0.068, y + 0.118, math.cos(a + TAU / 10) * 0.068)], 0.0017, "jute", 5, 3)
    for s in (-1, 1):
        arm = [(s * 0.068, y + 0.05, 0), (s * 0.074, y + 0.13, 0), (s * 0.052, y + 0.29, 0), (s * 0.022, y + 0.43, 0), (s * 0.012, y + 0.47, 0)]
        m.tube(curve(arm, 6), 0.0085, "wood_pale", 10, flat=1.5)
        for k in (7, 13, 19):
            p = curve(arm, 6)[k]
            ring(m, p, 0.0095, 0.0022, "wood", 14, 5, "xz", 1.4)
        stud(m, (s * 0.071, y + 0.07, 0.012), 0.0055, "brass", 1.0)
    m.box((0, y + 0.465, 0), (0.05, 0.075, 0.026), "wood", 0.009, cuts=2)
    ring(m, (0, y + 0.44, 0), 0.028, 0.0035, "cloth_red", 24, 6, "xz", 0.6)
    m.tube([(0, y + 0.485, -0.04), (0, y + 0.485, 0.036)], [0.005, 0.0065], "wood_dark", 10)
    m.ball((0, y + 0.485, 0.04), (0.012, 0.012, 0.007), "wood_dark", 14, 10)
    m.box((0, y + 0.133, 0.0), (0.02, 0.012, 0.01), "wood_dark", 0.002)
    _strings(m, [((0, y + 0.138, 0.0), (0, y + 0.485, 0.012))], 0.0012)
    tassel(m, (0.024, y + 0.43, 0.02), 0.05, "cloth_mustard", 0.01, 12)


def pati(m):
    """A cool woven mat, partly unrolled, tied with a cord."""
    wide = 0.34
    r0, pitch, turns = 0.018, 0.0105, 4.4
    end = TAU * turns
    r1 = r0 + pitch * turns
    centre = Vector((0, r1 + 0.001, -0.06))
    flat_len = 0.19

    def path(t, off):
        """t: 0..1 along the mat from the heart of the roll to the loose end; off: thickness."""
        roll = 0.78
        if t < roll:
            a = end * (t / roll)
            r = r0 + pitch * a / TAU - off
            b = a - end - math.pi / 2                     # the roll leaves the ground at its lowest point
            return math.cos(b) * r, math.sin(b) * r + centre.y, centre.z
        k = (t - roll) / (1 - roll)
        return 0.0, 0.001 + off + 0.0015 * math.sin(k * 3.0), centre.z + k * flat_len

    def sheet(off):
        def fn(u, v):
            z, y, shift = path(v, off)
            return Vector(((u - 0.5) * wide, y, shift + (z if v < 0.78 else 0.0)))
        return fn

    uv = lambda p, u, v: (mirror(v * 2.2), u)
    m.surf(sheet(0.0), 4, 130, "pati", uv)
    m.surf(sheet(0.0045), 4, 130, "pati", lambda p, u, v: (mirror(v * 2.2 + 0.4), u), flip=True)
    for u in (0.0, 1.0):
        edge = [sheet(0.0022)(u, i / 130) for i in range(131)]
        m.tube(edge, 0.0034, "wood_dark", 5)
    m.tube([sheet(0.0022)(i / 16, 1.0) for i in range(17)], 0.0038, "cloth_red", 6)
    for x in (-0.1, 0.1):
        ring(m, (x, centre.y, centre.z), r1 + 0.0035, 0.0052, "cloth_red", 36, 6, "yz")
        m.ball((x, centre.y + r1 + 0.006, centre.z), (0.009, 0.007, 0.009), "cloth_red", 10, 8)
        for s in (-1, 1):
            rope(m, [(x, centre.y + r1 + 0.006, centre.z), (x + s * 0.016, centre.y + r1 + 0.012, centre.z + 0.012), (x + s * 0.022, centre.y + r1 - 0.004, centre.z + 0.03)], 0.0028, "cloth_red")


def shika(m):
    """A knotted jute net holding two painted clay pots, hung from a wooden bracket."""
    stand(m, 0.26, 0.19, 0.03, "wood_dark")
    m.box((0, 0.24, -0.075), (0.028, 0.43, 0.028), "wood_dark", 0.005, cuts=4)
    m.box((0, 0.462, -0.03), (0.026, 0.026, 0.12), "wood_dark", 0.005)
    m.tube([(0, 0.36, -0.07), (0, 0.448, 0.006)], 0.009, "wood_dark", 10)
    top = Vector((0, 0.425, 0.025))
    ring(m, top + Vector((0, 0.014, 0)), 0.017, 0.0045, "jute", 20, 6, "xy")

    def pot(y, size, lid):
        with m.at((0, y, 0.025), scale=size):
            turned(m, [(0, 0), (0.035, 0.002), (0.07, 0.025), (0.078, 0.055), (0.062, 0.088), (0.04, 0.1), (0.042, 0.112), (0.052, 0.118), (0.044, 0.122), (0.033, 0.11), (0, 0.108)], "clay", 36, 3)
            m.lathe([(0.0765, 0.04), (0.079, 0.055), (0.0755, 0.07)], "clay_band", 36, uv=lambda p, u, v: (mirror(u * 4), 0.55 - v * 0.4))
            if lid:
                turned(m, [(0.05, 0.12), (0.042, 0.13), (0.012, 0.136), (0.012, 0.148), (0, 0.15)], "clay", 28, 2)

    pot(0.232, 0.85, True)
    pot(0.092, 1.0, False)
    bottom = Vector((0, 0.072, 0.025))
    count = 6

    def node(i, y, r):
        a = TAU * i / count + 0.26
        return Vector((math.sin(a) * r, y, 0.025 + math.cos(a) * r))

    levels = [(0.385, 0.03, 0.0), (0.338, 0.06, 0.0), (0.296, 0.07, 0.5), (0.252, 0.063, 0.0), (0.212, 0.052, 0.5), (0.176, 0.081, 0.0), (0.134, 0.086, 0.5), (0.095, 0.058, 0.0)]
    for i in range(count):
        for start in (-1, 1):
            pts = [top, node(i, levels[0][0], levels[0][1])]
            for k, (y, r, shift) in enumerate(levels[1:], 1):
                pts.append(node(i + (shift * start), y, r + 0.004))
            pts.append(bottom)
            m.tube(curve(pts, 3), 0.0032, "jute", 5)
        for y, r, shift in levels[1:]:
            m.ball(node(i + shift, y, r + 0.005), (0.0068, 0.0068, 0.0068), "jute", 8, 6)
    for y in (0.385, 0.074):
        ring(m, (0, y, 0.025), 0.03 if y > 0.2 else 0.012, 0.0055, "cloth_red", 24, 6)
    tassel(m, bottom - Vector((0, 0.002, 0)), 0.04, "jute", 0.012, 16)
    for i in range(3):
        m.ball(node(i * 2, 0.385, 0.033), (0.007, 0.007, 0.007), "cloth_red", 8, 6)


def conch(m):
    """A white temple conch lying on a small cushion, with a silver mouthpiece and band."""
    m.box((0, 0.017, 0), (0.25, 0.034, 0.16), "cloth_red", 0.016, cuts=6, deform=lambda p: Vector((p.x, p.y * (1 - 0.35 * math.exp(-((p.x / 0.08) ** 2 + (p.z / 0.06) ** 2))), p.z)))
    for sx in (-1, 1):
        for sz in (-1, 1):
            tassel(m, (sx * 0.123, 0.022, sz * 0.078), 0.02, "cloth_mustard", 0.007, 8)

    length = 0.27
    pitch = 0.088
    table = [(0.0, 0.006), (0.08, 0.017), (0.2, 0.042), (0.34, 0.068), (0.48, 0.079), (0.58, 0.072), (0.66, 0.056), (0.76, 0.041), (0.86, 0.027), (0.94, 0.015), (1.0, 0.003)]

    def radius(t):
        for (a, ra), (b, rb) in zip(table, table[1:]):
            if a <= t <= b:
                return ra + (rb - ra) * (t - a) / (b - a)
        return table[-1][1]

    def point(t, a, lift=0.0):
        """t: from the end of the canal (0) to the tip of the spire (1); a: round the axis, 0 faces the front."""
        r = radius(t)
        if t > 0.54:                          # the spire: round whorls with a deep seam between them
            f = ((t - a / TAU * pitch) / pitch) % 1.0
            r *= 0.8 + 0.3 * math.sin(math.pi * f) ** 0.55
        else:
            r *= 1 + 0.018 * math.sin(a * 11 + t * 34)
        r *= 1 + 0.09 * max(0.0, math.cos(a * 8 - t * 40)) ** 8 * math.exp(-((t - 0.57) / 0.035) ** 2)
        r += lift
        return Vector(((t - 0.5) * length, math.sin(a) * r, math.cos(a) * r))

    def mouth(t, k, lift):
        """The almond opening; k runs across it."""
        open_ = max(0.0, math.sin(math.pi * (t - 0.12) / 0.46)) ** 0.6
        return point(t, -0.25 + (k - 0.5) * 1.35 * open_, lift)

    with m.at((0.0, 0.108, 0.0), rz=14, rx=-8):
        m.surf(lambda u, v: point(v, (u - 0.5) * TAU), 56, 96, "shell", lambda p, u, v: (mirror(u * 2), mirror(v * 1.7)), flip=True)
        m.surf(lambda u, v: mouth(0.121 + 0.456 * v, u, 0.0016), 10, 30, "conch_lip", flip=True)
        rim = [mouth(0.121 + 0.456 * i / 24, 1.0, 0.003) for i in range(25)] + [mouth(0.121 + 0.456 * (1 - i / 24), 0.0, 0.002) for i in range(1, 24)]
        m.tube(rim, 0.0048, "shell", 8, closed=True)
        for k in (0.58, 0.67, 0.757, 0.845):                 # the raised seam that winds up the spire
            seam = [point(min(0.99, k + i / 28 * pitch), i / 28 * TAU - math.pi, 0.0006) for i in range(29)]
            m.tube(seam, 0.0026 * (1.3 - k), "shell", 5)
        # silver work: a cap on the tip and a chased collar below the spire
        m.tube([(0.118, 0, 0), (0.138, 0, 0), (0.15, 0, 0), (0.158, 0, 0)], [0.0135, 0.009, 0.0045, 0.006], "silver", 16)
        for t, wide in ((0.6, 0.0065), (0.63, 0.003)):
            m.tube([point(t, TAU * i / 40, 0.001) for i in range(40)], wide, "silver", 8, closed=True)
        for i in range(18):
            a = TAU * i / 18
            m.dome(point(0.6, a, 0.0062), 0.0046, "silver", (0, math.sin(a), math.cos(a)))


def betel_box(m):
    """A round brass box for betel leaf, with a domed lid, on little feet, with leaves and nuts."""
    m.lathe([(0, 0), (0.158, 0), (0.168, 0.008), (0.17, 0.016), (0.16, 0.012), (0, 0.01)], "brass", 48)
    y = 0.012
    cx = -0.03
    for i in range(3):
        a = TAU * i / 3 + 0.5
        m.ball((cx + math.sin(a) * 0.07, y + 0.01, math.cos(a) * 0.07), (0.016, 0.012, 0.016), "brass", 12, 8)
    facet = lambda a, yy, r: r * (1 - 0.045 + 0.045 * abs(math.cos(a * 4)) ** 0.5)
    m.lathe(smooth_profile([(0, 0.018), (0.07, 0.018), (0.09, 0.03), (0.096, 0.058), (0.092, 0.08), (0.097, 0.086)], 3), "brass", 56, (cx, y, 0), rmod=facet)
    m.lathe([(0.094, 0.042), (0.0975, 0.058), (0.0938, 0.074)], "brass_etched", 56, (cx, y, 0), rmod=facet, uv=lambda p, u, v: (mirror(u * 4), 0.62 - v * 0.5))
    m.lathe(smooth_profile([(0.098, 0.086), (0.099, 0.094), (0.088, 0.112), (0.062, 0.128), (0.026, 0.136), (0, 0.137)], 3), "brass", 56, (cx, y, 0), rmod=facet)
    m.lathe([(0.0895, 0.111), (0.0635, 0.1285), (0.045, 0.1335)], "brass_etched", 56, (cx, y, 0), rmod=lambda a, yy, r: facet(a, yy, r) + 0.001, uv=lambda p, u, v: (mirror(u * 3), 0.1 + v * 0.45))
    for yy, r in ((0.087, 0.0975), (0.02, 0.072)):
        ring(m, (cx, y + yy, 0), r, 0.0035, "gold", 56, 6)
    turned(m, [(0.014, 0.134), (0.008, 0.144), (0.017, 0.156), (0.011, 0.166), (0.003, 0.176), (0, 0.178)], "gold", 24, 3, centre=(cx, y, 0))
    m.box((cx, y + 0.084, 0.096), (0.022, 0.024, 0.008), "gold", 0.002)
    ring(m, (cx, y + 0.072, 0.101), 0.008, 0.002, "gold", 14, 6, "xy")
    leaf(m, (0.098, 0.018, 0.03), 0.125, 0.078, ry=25, tilt=-4)
    leaf(m, (0.105, 0.024, -0.035), 0.11, 0.07, ry=-48, tilt=-8)
    for x, z in ((0.078, 0.102), (0.108, 0.082), (0.05, 0.122)):
        m.ball((x, 0.029, z), (0.018, 0.016, 0.018), "seed", 16, 12)
        m.ball((x, 0.044, z), (0.009, 0.004, 0.009), "wood_pale", 10, 6)


def boat(m):
    """A model river boat: long pointed hull, woven hood, patched sail, steering oar, on two cradles."""
    length = 0.56
    for x in (-0.12, 0.12):
        m.box((x, 0.012, 0), (0.028, 0.024, 0.15), "black_lacquer", 0.005)
        for s in (-1, 1):
            m.box((x, 0.042, s * 0.05), (0.024, 0.05, 0.016), "black_lacquer", 0.004, rx=s * 22)

    def form(u):
        """u from stern (0) to bow (1): x, half beam, keel height, gunwale height."""
        t = u * 2 - 1
        x = t * length / 2
        half = 0.073 * max(0.0, 1 - abs(t) ** 2.3) ** 0.85 + 0.003
        keel = 0.04 + 0.075 * abs(t) ** 3.2
        rail = 0.098 + 0.082 * abs(t) ** 2.8 + (0.012 * t ** 4 if t < 0 else 0.0)
        return x, half, keel, rail

    def hull(u, v, shrink=0.0):
        x, half, keel, rail = form(u)
        s = v * 2 - 1                                   # across: one rail, under the keel, the other rail
        a = s * math.pi / 2
        half = max(0.001, half - shrink)
        z = math.copysign(abs(math.sin(a)) ** 0.75, a) * half
        y = keel + shrink + (rail - keel - shrink) * abs(s) ** 2.2
        return Vector((x, y, z))

    m.surf(lambda u, v: hull(u, 1 - v), 48, 16, "wood", lambda p, u, v: (mirror(u * 2), mirror(v * 2.5)))
    m.surf(lambda u, v: hull(u, v, 0.006), 48, 16, "wood_pale", lambda p, u, v: (mirror(u * 3), v))
    for v in (0.0, 1.0):
        m.tube([hull(i / 48, v) for i in range(49)], 0.0056, "wood_dark", 8)
        m.tube([hull(i / 48, v + (0.06 if v == 0 else -0.06)) * 1.0 for i in range(49)], 0.0028, "red_lacquer", 6)
    for s in (0.2, 0.8):
        m.tube([hull(i / 48, s) for i in range(3, 46)], 0.0018, "wood_dark", 5)
    for u, s in ((0.0, -1), (1.0, 1)):
        x, _, _, rail = form(u)
        m.tube([(x - s * 0.012, rail - 0.02, 0), (x + s * 0.006, rail + 0.014, 0), (x + s * 0.014, rail + 0.034, 0)], [0.009, 0.007, 0.003], "wood_dark", 10)
    for u in (0.2, 0.34, 0.74, 0.84):
        x, half, _, rail = form(u)
        m.box((x, rail - 0.018, 0), (0.016, 0.007, half * 1.9), "wood_dark", 0.002)
    for u in (0.5, 0.57, 0.64):
        x, half, keel, _ = form(u)
        m.box((x, keel + 0.022, 0), (0.038, 0.005, half * 1.3), "wood", 0.001)

    def hood(u, v, lift=0.0):
        x = -0.085 + 0.165 * u
        a = (v - 0.5) * math.pi * 1.04
        _, half, _, rail = form(x / length + 0.5)
        r = half + 0.004 + lift
        return Vector((x, rail - 0.014 + math.cos(a) * (0.082 + lift), math.sin(a) * r))

    m.surf(lambda u, v: hood(u, v), 14, 26, "weave", lambda p, u, v: (u, mirror(v * 1.6)), flip=True)
    m.surf(lambda u, v: hood(u, v, -0.006), 14, 26, "weave", lambda p, u, v: (mirror(u + 0.3), mirror(v * 1.6)))
    for u in (0.0, 0.5, 1.0):
        m.tube([hood(u, i / 26, 0.002) for i in range(27)], 0.0042, "wood_pale", 8)
    mast_x = 0.115
    m.tube([(mast_x, 0.06, 0), (mast_x, 0.43, 0)], [0.0065, 0.0042], "wood_pale", 10)
    m.ball((mast_x, 0.434, 0), (0.0065, 0.0065, 0.0065), "wood_dark", 10, 8)

    def sail_fn(u, v):
        wide = 0.155 - 0.05 * v
        x = mast_x + 0.006 - wide * (1 - u) * 1.0 + 0.012 * u
        y = 0.188 + 0.215 * v - 0.012 * (1 - u) * (1 - v)
        z = 0.008 + 0.032 * math.sin(math.pi * u) * math.sin(math.pi * (0.12 + v * 0.8))
        return Vector((x, y, z))

    m.surf(sail_fn, 18, 22, "sail")
    m.surf(lambda u, v: sail_fn(u, v) - Vector((0, 0, 0.0016)), 18, 22, "sail", flip=True)
    for v in (0.0, 1.0):
        m.tube([sail_fn(i / 18, v) for i in range(19)], 0.0034, "wood_pale", 8)
    m.tube([sail_fn(0, i / 22) for i in range(23)], 0.0016, "jute", 5)
    rope(m, [sail_fn(0, 0), (-0.02, 0.15, 0.04), (-0.12, 0.12, 0.05)], 0.0012, "jute")
    rope(m, [(mast_x, 0.428, 0), (0.2, 0.28, 0), (0.272, 0.19, 0)], 0.0012, "jute")
    pennant = [(mast_x, 0.43), (mast_x + 0.05, 0.418), (mast_x, 0.403)]
    m.plate(pennant, 0.0016, "cloth_red", bevel=0.0004)
    m.tube([(-0.2, 0.175, 0.028), (-0.29, 0.085, 0.058), (-0.305, 0.07, 0.063)], 0.0042, "wood_pale", 8)
    with m.at((-0.305, 0.07, 0.063), rz=44, ry=-16):
        m.plate([(-0.008, 0.012), (0.008, 0.012), (0.018, -0.042), (-0.018, -0.042)], 0.006, "wood", bevel=0.002)


def rickshaw_bell(m):
    """A chromed bell with its thumb lever, clamped to a short piece of handlebar."""
    stand(m, 0.3, 0.13, 0.03, "wood_dark")
    for x in (-0.085, 0.085):
        m.tube([(x, 0.026, -0.02), (x, 0.094, -0.02)], 0.0095, "black_lacquer", 12)
        ring(m, (x, 0.098, -0.02), 0.012, 0.005, "black_lacquer", 18, 8, "xy")
    m.tube([(-0.15, 0.1, -0.02), (0.15, 0.1, -0.02)], 0.0105, "chrome", 20)
    for s in (-1, 1):                                                  # rubber grips and streamers
        m.tube([(s * 0.105, 0.1, -0.02), (s * 0.168, 0.1, -0.02)], 0.0155, "red_lacquer", 18)
        for k in range(6):
            x = s * (0.114 + k * 0.009)
            ring(m, (x, 0.1, -0.02), 0.0158, 0.002, "red_lacquer", 18, 5, "yz")
        for k, tile in enumerate(("cloth_red", "cloth_mustard", "cloth_green", "cloth_indigo", "cloth_white")):
            a = (k - 2) * 0.35
            rope(m, [(s * 0.17, 0.1, -0.02), (s * 0.186, 0.09 + math.sin(a) * 0.012, -0.02 + a * 0.02), (s * 0.186, 0.048 + abs(a) * 0.012, -0.02 + a * 0.045)], 0.0026, tile, 5)
    m.box((0, 0.11, -0.012), (0.026, 0.03, 0.03), "iron", 0.006)
    m.tube([(0, 0.118, -0.008), (0, 0.138, 0.012)], 0.008, "iron", 10)
    with m.at((0, 0.145, 0.018), rx=18):
        turned(m, [(0, 0), (0.052, 0.0), (0.064, 0.008), (0.062, 0.016)], "iron", 40, 3)
        turned(m, [(0.064, 0.012), (0.067, 0.018), (0.061, 0.034), (0.044, 0.05), (0.022, 0.059), (0, 0.061)], "chrome", 48, 5)
        m.lathe([(0.0535, 0.0425), (0.042, 0.0515), (0.028, 0.0575)], "brass_etched", 48, rmod=lambda a, y, r: r + 0.0008, uv=lambda p, u, v: (mirror(u * 3), 0.12 + v * 0.3))
        for r, y in ((0.0625, 0.0325), (0.0445, 0.0505), (0.067, 0.018)):
            ring(m, (0, y, 0), r, 0.0016, "chrome", 56, 6)
        turned(m, [(0.012, 0.059), (0.012, 0.064), (0.006, 0.07), (0, 0.071)], "brass", 20, 2)
    rope(m, [(0.015, 0.132, 0.01), (0.062, 0.135, 0.035), (0.078, 0.14, 0.058)], 0.0048, "chrome", 8)
    with m.at((0.081, 0.141, 0.063), ry=40, rx=20):
        m.box((0, 0, 0), (0.028, 0.008, 0.018), "chrome", 0.0035)


def dhol(m):
    """A two-headed barrel drum on a cradle, with rope lacing, brass pulls and two sticks."""
    half, ry = 0.16, 0.1
    centre = 0.13
    for x in (-0.09, 0.09):
        m.box((x, 0.012, 0), (0.03, 0.024, 0.19), "wood_dark", 0.005)
        for s in (-1, 1):
            m.box((x, 0.042, s * 0.066), (0.026, 0.055, 0.022), "wood_dark", 0.004, rx=s * 34)

    def radius(x):
        return ry * (1 - 0.22 * (x / half) ** 2)

    def shell(u, v):
        x = -half + 2 * half * v
        a = u * TAU
        r = radius(x)
        return Vector((x, centre + math.sin(a) * r, math.cos(a) * r))

    m.surf(shell, 44, 16, "drum_paint", lambda p, u, v: (mirror(u * 3), v))
    for s in (-1, 1):
        r = radius(half)

        def head(u, v, s=s, r=r):
            a = u * TAU
            return Vector((s * (half + 0.006 + 0.004 * (1 - v * v)), centre + math.sin(a) * r * v, -s * math.cos(a) * r * v))

        m.surf(head, 44, 6, "hide", lambda p, u, v, s=s, r=r: (0.5 - s * p.z / r * 0.47, 0.5 - (p.y - centre) / r * 0.47))
        ring(m, (s * (half + 0.004), centre, 0), r + 0.001, 0.0085, "hide", 48, 8, "yz")
        ring(m, (s * (half - 0.008), centre, 0), r + 0.003, 0.0055, "cloth_red", 48, 6, "yz")
    n = 9
    pts = []
    for i in range(n * 2 + 1):
        x = -half + 0.004 if i % 2 == 0 else half - 0.004
        a = TAU * i / (n * 2)
        pts.append(Vector((x, centre + math.sin(a) * (radius(x) + 0.012), math.cos(a) * (radius(x) + 0.012))))
    for a, b in zip(pts, pts[1:]):
        mid = a.lerp(b, 0.5)
        d = Vector((0, mid.y - centre, mid.z)).normalized()
        q = Vector((mid.x, centre, 0)) + d * (radius(mid.x) + 0.006)
        m.tube([a, a.lerp(q, 0.5) + d * 0.002, q, q.lerp(b, 0.5) + d * 0.002, b], 0.0032, "jute", 6)
    for i in range(1, n * 2, 2):
        a = TAU * i / (n * 2)
        x = 0.045
        r = radius(x) + 0.009
        ring(m, (x, centre + math.sin(a) * r, math.cos(a) * r), 0.007, 0.0028, "brass", 14, 6, "xy")
    rope(m, [(-half + 0.01, centre + ry * 0.8, 0.03), (-0.1, centre + 0.155, 0.055), (0.02, centre + 0.13, 0.095), (0.1, centre + 0.155, 0.055), (half - 0.01, centre + ry * 0.8, 0.03)], 0.0058, "cloth_mustard", 8)
    for k, (x0, x1) in enumerate(((-0.11, 0.13), (-0.08, 0.16))):
        z = 0.112 + k * 0.022
        pts = [(x0, 0.007 + k * 0.002, z), ((x0 + x1) / 2, 0.0075, z + 0.012 - k * 0.02), (x1, 0.008, z)]
        if k == 0:
            pts.append((x1 + 0.018, 0.016, z - 0.008))
        rope(m, pts, 0.0065, "wood_pale", 8)
        m.ball(pts[0], (0.0095, 0.0075, 0.0095), "cloth_red", 10, 8)


def plate(m):
    """A terracotta plate painted with white alpona, leaning on a little easel."""
    stand(m, 0.2, 0.11, 0.028, "wood_dark")
    r = 0.152
    with m.at((0, 0.03, 0.02), rx=-13):
        centre_y = r

        def disc(u, v, back=False):
            a = u * TAU
            rr = r * v
            dip = -0.022 * max(0.0, 1 - (v / 0.78) ** 2) if v < 0.78 else 0.0
            z = dip + (0.006 if v > 0.9 else 0.0) * math.sin((v - 0.9) / 0.1 * math.pi) - (0.011 if back else 0.0)
            return Vector((math.sin(a) * rr, centre_y - math.cos(a) * rr, z))

        uv = lambda p, u, v: (0.5 + p.x / r * 0.485, 0.5 - (p.y - centre_y) / r * 0.485)
        m.surf(disc, 64, 14, "alpona", uv, flip=True)
        m.surf(lambda u, v: disc(u, v, True), 64, 8, "clay")
        ring(m, (0, centre_y, -0.0055), r, 0.0075, "clay", 64, 8, "xy")
    for s in (-1, 1):
        m.box((s * 0.052, 0.042, 0.045), (0.02, 0.03, 0.02), "wood_dark", 0.004)
    m.tube([(0, 0.028, -0.075), (0, 0.16, -0.04)], 0.008, "wood_dark", 10)


def keys(m):
    """Old brass keys on a ring, hung on a peg of a small board."""
    stand(m, 0.2, 0.1, 0.028, "wood_dark")
    m.box((0, 0.17, -0.025), (0.17, 0.29, 0.022), "wood", 0.008, cuts=4)
    for y in (0.04, 0.295):
        m.box((0, y, -0.012), (0.182, 0.02, 0.012), "wood_dark", 0.004)
    m.tube([(0, 0.262, -0.016), (0, 0.262, 0.026), (0, 0.272, 0.034)], 0.0055, "iron", 10)
    m.ball((0, 0.274, 0.035), (0.0085, 0.0085, 0.0085), "iron", 10, 8)
    ring(m, (0, 0.215, 0.012), 0.047, 0.0052, "brass", 44, 10, "xy")

    def key(angle, length, bit, tile, bow, z):
        px, py = math.sin(angle) * 0.047, 0.215 - math.cos(angle) * 0.047
        with m.at((px, py, 0.012 + z), rz=math.degrees(angle) * 0.62):
            if bow == 0:
                ring(m, (0, -0.014, 0), 0.02, 0.0055, tile, 24, 8, "xy")
            elif bow == 1:
                for a in range(3):
                    t = math.pi + (a - 1) * 1.6
                    ring(m, (math.sin(t) * 0.012, -0.018 + math.cos(t) * 0.012 + 0.0, 0), 0.01, 0.0042, tile, 16, 6, "xy")
                ring(m, (0, -0.008, 0), 0.01, 0.0042, tile, 16, 6, "xy")
            else:
                m.plate([(-0.022, -0.006), (-0.012, 0.006), (0.012, 0.006), (0.022, -0.006), (0.016, -0.03), (-0.016, -0.03)], 0.008, tile, bevel=0.0025)
                ring(m, (0, -0.014, 0.0045), 0.008, 0.002, "gold", 14, 5, "xy")
            top = -0.034
            m.tube([(0, top, 0), (0, top - length, 0)], 0.0052, tile, 10)
            for k in (0.004, 0.012):
                ring(m, (0, top - k, 0), 0.0062, 0.002, tile, 14, 5)
            end = top - length
            shape = [[(0, 0), (0.024, 0), (0.024, 0.012), (0.012, 0.012), (0.012, 0.018), (0.024, 0.018), (0.024, 0.03), (0, 0.03)],
                     [(0, 0), (0.022, 0.004), (0.022, 0.026), (0.015, 0.026), (0.015, 0.014), (0, 0.014)],
                     [(0, 0), (0.026, 0), (0.026, 0.01), (0.018, 0.01), (0.018, 0.02), (0.026, 0.02), (0.02, 0.028), (0, 0.022)]][bit]
            m.plate([(x + 0.003, y + end + 0.002) for x, y in shape], 0.0055, tile, bevel=0.0012)

    key(-1.0, 0.075, 1, "brass", 0, -0.001)
    key(-0.45, 0.105, 0, "bronze", 1, 0.006)
    key(0.1, 0.12, 2, "brass", 2, 0.0)
    key(0.62, 0.085, 0, "brass", 0, 0.008)
    key(1.1, 0.062, 1, "bronze", 1, 0.002)


BUILD = {f.__name__: f for f in (kolshi, hurricane, horse, kantha, dotara, ektara, pati, shika, conch, betel_box, boat, rickshaw_bell, dhol, plate, keys)}
