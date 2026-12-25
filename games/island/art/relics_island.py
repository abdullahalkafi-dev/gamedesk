"""The twelve relics found about the island."""
import math

from mathutils import Vector

from relics_lib import TAU, V, curve, mirror, smooth_profile
from relics_parts import flame, planar, puck, ring, rope, stand, stud, tassel, topdown, turned


def torch(m):
    """A wrapped torch, still burning, standing in a ring of stones."""
    for i in range(7):
        a = TAU * i / 7
        s = 0.8 + 0.4 * ((i * 3) % 4) / 4
        m.ball((math.sin(a) * 0.055, 0.02 * s, math.cos(a) * 0.055), (0.03 * s, 0.024 * s, 0.028 * s), "stone", 12, 8,
               lambda p, d: p * (1 + 0.16 * math.sin(d.x * 7 + d.y * 5 + d.z * 9)))
    rope(m, [(0, 0.008, 0), (0.004, 0.14, 0.002), (-0.003, 0.26, 0), (0, 0.345, 0)], 0.017, "wood", 14, 4)
    for y in (0.11, 0.125):
        ring(m, (0.003, y, 0.001), 0.0185, 0.0035, "jute", 24, 6)
    turned(m, [(0.018, 0.3), (0.032, 0.315), (0.036, 0.355), (0.03, 0.385), (0.02, 0.392), (0, 0.394)], "char", 24, 3)
    for k in range(5):
        y = 0.314 + k * 0.016
        pts = [(math.sin(a) * (0.034 + 0.003 * math.sin(a * 3 + k)), y + 0.007 * math.sin(a + k), math.cos(a) * (0.034 + 0.003 * math.sin(a * 3 + k))) for a in (TAU * i / 24 for i in range(24))]
        m.tube(pts, 0.0075, "jute" if k < 2 else "char", 6, closed=True)
    flame(m, (0, 0.38, 0), 0.11, 0.034)
    flame(m, (0.017, 0.372, 0.012), 0.062, 0.016)
    flame(m, (-0.019, 0.37, 0.006), 0.05, 0.013)


def oil_lamp(m):
    """A table lamp: brass foot, glass bowl of oil, wick wheel and a tall glass chimney."""
    turned(m, [(0, 0), (0.072, 0.0), (0.078, 0.01), (0.062, 0.018), (0.03, 0.032), (0.018, 0.052), (0.028, 0.064), (0.018, 0.075), (0.02, 0.085), (0, 0.086)], "brass", 40, 3)
    ring(m, (0, 0.012, 0), 0.0765, 0.003, "gold", 44, 6)
    m.lathe(smooth_profile([(0.022, 0.083), (0.054, 0.096), (0.066, 0.118), (0.054, 0.14), (0.028, 0.15)], 4), "jade", 40, rmod=lambda a, y, r: r * (1 + 0.035 * abs(math.sin(a * 8))))
    turned(m, [(0.03, 0.148), (0.034, 0.158), (0.026, 0.166), (0.036, 0.174), (0.038, 0.182), (0, 0.183)], "brass", 32, 2)
    m.tube([(0.02, 0.163, 0.022), (0.047, 0.163, 0.048)], 0.0028, "brass", 8)
    ring(m, (0.053, 0.163, 0.054), 0.01, 0.0028, "brass", 18, 6, "xy")
    for i in range(6):
        a = TAU * i / 6
        m.tube([(math.sin(a) * 0.035, 0.18, math.cos(a) * 0.035), (math.sin(a) * 0.04, 0.202, math.cos(a) * 0.04)], 0.0026, "brass", 6)
    m.box((0, 0.186, 0), (0.016, 0.014, 0.004), "char", 0.001)
    flame(m, (0, 0.19, 0), 0.052, 0.013)
    m.lathe(smooth_profile([(0.037, 0.183), (0.049, 0.208), (0.047, 0.232), (0.028, 0.262), (0.022, 0.3), (0.025, 0.34)], 4), "porcelain", 28, slot=1)
    ring(m, (0, 0.34, 0), 0.025, 0.0016, "chrome", 28, 6)
    ring(m, (0, 0.185, 0), 0.04, 0.004, "brass", 32, 6)


def photo(m):
    """A carved wooden frame holding a faded family picture."""
    with m.at((0, 0.006, 0.0), rx=-9):
        w, h, b = 0.29, 0.33, 0.038
        m.box((0, h / 2, -0.007), (w - 0.02, h - 0.02, 0.008), "wood_dark", 0.001)
        pw, ph = w - 2 * b, h - 2 * b
        face = lambda u, v: Vector(((u - 0.5) * pw, b + v * ph, -0.001))
        m.surf(face, 2, 2, "photo", smooth=False)
        for y in (b / 2, h - b / 2):
            m.box((0, y, 0.002), (w, b, 0.02), "wood", 0.007, cuts=4)
        for x in (-w / 2 + b / 2, w / 2 - b / 2):
            m.box((x, h / 2, 0.002), (b, h - 2 * b + 0.002, 0.02), "wood", 0.007, cuts=3)
        for off, r, tile in ((b - 0.006, 0.0045, "gold"), (0.008, 0.0035, "wood_dark")):
            x0, x1, y0, y1 = -w / 2 + off, w / 2 - off, off, h - off
            m.tube([(x0, y0, 0.0125), (x1, y0, 0.0125)], r, tile, 8)
            m.tube([(x1, y0, 0.0125), (x1, y1, 0.0125)], r, tile, 8)
            m.tube([(x1, y1, 0.0125), (x0, y1, 0.0125)], r, tile, 8)
            m.tube([(x0, y1, 0.0125), (x0, y0, 0.0125)], r, tile, 8)
        for sx in (-1, 1):
            for y in (b / 2, h - b / 2):
                c = Vector((sx * (w / 2 - b / 2), y, 0.0135))
                for i in range(6):
                    a = i * TAU / 6
                    m.ball(c + Vector((math.cos(a) * 0.009, math.sin(a) * 0.009, 0)), (0.0065, 0.0065, 0.0035), "wood_pale", 8, 6)
                stud(m, c + Vector((0, 0, 0.002)), 0.005, "gold", 1.0)
    m.box((0, 0.085, -0.082), (0.06, 0.18, 0.008), "wood_dark", 0.003, rx=22)


def diary(m):
    """A leather book standing a little open to the side, strapped shut, with a ribbon and a pencil."""
    stand(m, 0.27, 0.15, 0.022, "wood_pale")
    y = 0.024
    w, h, t = 0.165, 0.23, 0.05
    with m.at((-0.012, y, 0.0), rx=-11, ry=14):
        for s in (-1, 1):
            m.box((0.004, h / 2, s * (t / 2 - 0.004)), (w, h, 0.008), "diary" if s > 0 else "leather", 0.0035, cuts=4, back="leather")
        m.box((0.004, h / 2, 0), (w - 0.012, h - 0.012, t - 0.016), "pages", 0.002, uv=lambda p, axis, sign: (mirror((p.x + p.y) * 4), (p.z / t + 0.5)))
        m.box((-w / 2 + 0.004, h / 2, 0), (0.014, h, t), "leather", 0.007, cuts=5)
        for yy in (0.03, 0.075, h - 0.075, h - 0.03):
            m.box((-w / 2 + 0.003, yy, 0), (0.019, 0.008, t + 0.004), "leather", 0.0028)
        m.box((w / 2 - 0.012, h * 0.45, 0), (0.046, 0.028, t + 0.007), "leather", 0.004)
        m.ball((w / 2 - 0.022, h * 0.45, t / 2 + 0.005), (0.0105, 0.0105, 0.005), "brass", 14, 10)
        for sx, sy in ((1, 0), (1, 1)):
            m.plate([(w / 2 + 0.005, sy * h), (w / 2 - 0.027, sy * h), (w / 2 + 0.005, sy * h + (0.032 if sy == 0 else -0.032))], 0.003, "brass", bevel=0.001, z=t / 2 + 0.001)
        rope(m, [(0.02, h - 0.01, 0), (0.03, h + 0.012, 0.012), (0.04, h - 0.006, 0.034), (0.046, h - 0.062, 0.033)], 0.0038, "cloth_red", 6)
    a, b = Vector((-0.04, y + 0.0065, 0.06)), Vector((0.11, y + 0.0065, 0.048))
    m.tube([a, b], 0.0065, "cloth_mustard", 6, smooth=False)
    d = (b - a).normalized()
    m.tube([b, b + d * 0.02], [0.0065, 0.0014], "wood_pale", 6, smooth=False)
    m.tube([b + d * 0.02, b + d * 0.026], [0.0014, 0.0003], "ink", 6)
    m.tube([a - d * 0.014, a], 0.0068, "cloth_pink", 8)


def music_box(m):
    """An open wooden music box: brass drum with pins, steel comb, winding key and a small dancer."""
    w, d, h = 0.24, 0.15, 0.075
    for x in (-w / 2 + 0.014, w / 2 - 0.014):
        for z in (-d / 2 + 0.014, d / 2 - 0.014):
            m.ball((x, 0.009, z), (0.014, 0.01, 0.014), "brass", 12, 8)
    m.box((0, 0.022, 0), (w, 0.012, d), "wood_dark", 0.003, cuts=3)
    for z in (-d / 2 + 0.006, d / 2 - 0.006):
        m.box((0, 0.028 + h / 2, z), (w, h, 0.012), "inlay" if z > 0 else "wood_dark", 0.003, cuts=3, back="wood_dark")
    for x in (-w / 2 + 0.006, w / 2 - 0.006):
        m.box((x, 0.028 + h / 2, 0), (0.012, h, d - 0.022), "wood", 0.003, cuts=3)
    m.box((0, 0.044, 0), (w - 0.022, 0.006, d - 0.022), "cloth_red", 0.001, cuts=3)
    # drum and comb
    x0, x1 = -0.082, 0.028
    drum_y = 0.074
    m.tube([(x0, drum_y, -0.018), (x1, drum_y, -0.018)], 0.023, "brass", 24)
    for i in range(44):
        a = i * 2.4
        x = x0 + 0.008 + (x1 - x0 - 0.016) * ((i * 7) % 22) / 21
        m.dome((x, drum_y + math.sin(a) * 0.023, -0.018 + math.cos(a) * 0.023), 0.0029, "chrome", (0, math.sin(a), math.cos(a)), 5)
    for x in (x0 - 0.006, x1 + 0.006):
        m.box((x, 0.062, -0.018), (0.008, 0.038, 0.016), "iron", 0.002)
        stud(m, (x, drum_y, -0.018), 0.006, "gold", 1.0)
    m.box(((x0 + x1) / 2, 0.072, 0.03), (x1 - x0, 0.01, 0.014), "iron", 0.002)
    for i in range(18):
        x = x0 + 0.003 + (x1 - x0 - 0.006) * i / 17
        m.box((x, 0.076, 0.012 + i * 0.00025), (0.0042, 0.0022, 0.034 - i * 0.0004), "chrome", 0.0006)
    # the dancer on her mirror
    m.lathe([(0, 0), (0.03, 0), (0.033, 0.004), (0, 0.005)], "chrome", 28, (0.075, 0.048, 0.008))
    with m.at((0.075, 0.053, 0.008)):
        m.tube([(0, 0, 0), (0, 0.042, 0)], 0.0036, "porcelain", 8)
        m.tube([(0.002, 0.04, 0), (0.022, 0.024, 0.004), (0.004, 0.015, 0.002)], 0.0032, "porcelain", 8)
        m.lathe([(0.0305, 0.037), (0.009, 0.05), (0, 0.052)], "cloth_pink", 24, rmod=lambda a, y, r: r * (1 + 0.14 * math.sin(a * 10)))
        m.lathe([(0.0305, 0.037), (0.008, 0.045), (0, 0.045)], "cloth_white", 24, rmod=lambda a, y, r: r * (1 + 0.14 * math.sin(a * 10)))
        m.lathe(smooth_profile([(0.006, 0.048), (0.0085, 0.064), (0.0045, 0.072), (0.003, 0.076)], 3), "cloth_pink", 14)
        m.ball((0, 0.084, 0), (0.0095, 0.0105, 0.0095), "doll_face", 14, 10, uv=planar(-0.0095, 0.0095, 0.072, 0.096), back="black_hair")
        m.ball((0, 0.092, -0.004), (0.0085, 0.007, 0.008), "black_hair", 10, 8)
        for s in (-1, 1):
            rope(m, [(s * 0.008, 0.067, 0), (s * 0.026, 0.084, 0.004), (s * 0.012, 0.106, 0.004), (s * 0.002, 0.11, 0.002)], 0.0022, "porcelain", 6)
    # lid standing open behind
    with m.at((0, 0.028 + h, -d / 2 + 0.006), rx=-14):
        m.box((0, d / 2, 0), (w, d, 0.014), "inlay", 0.004, cuts=4, back="wood")
        m.box((0, d / 2, 0.0078), (w - 0.035, d - 0.035, 0.002), "cloth_red", 0.001, cuts=3)
    for x in (-0.075, 0.075):
        m.tube([(x - 0.016, 0.028 + h, -d / 2 + 0.001), (x + 0.016, 0.028 + h, -d / 2 + 0.001)], 0.0045, "brass", 8)
    m.box((0, 0.028 + h - 0.014, d / 2 + 0.002), (0.028, 0.02, 0.004), "brass", 0.0012)
    m.tube([(w / 2, 0.06, 0), (w / 2 + 0.028, 0.06, 0)], 0.0045, "brass", 10)
    for s in (-1, 1):
        ring(m, (w / 2 + 0.033, 0.06 + s * 0.012, 0), 0.0115, 0.003, "brass", 18, 6, "xy")


def doll(m):
    """An old porcelain doll sitting down, her face cracked, in a lace-edged dress."""
    hem = lambda a, y, r: r * (1 + 0.07 * math.sin(a * 9) * max(0.0, 1 - y / 0.1))
    m.lathe(smooth_profile([(0, 0.006), (0.11, 0.004), (0.118, 0.012), (0.09, 0.05), (0.05, 0.1), (0.038, 0.13), (0, 0.132)], 4), "cloth_pink", 56, rmod=hem, squash=(1.0, 0.85))
    pts = [(math.sin(a) * hem(a, 0.012, 0.116), 0.012, math.cos(a) * hem(a, 0.012, 0.116) * 0.85) for a in (TAU * i / 72 for i in range(72))]
    m.tube(pts, 0.007, "cloth_white", 6, closed=True)
    for i in range(36):
        a = TAU * i / 36
        r = hem(a, 0.012, 0.12)
        m.ball((math.sin(a) * r, 0.008, math.cos(a) * r * 0.85), (0.0075, 0.005, 0.0075), "cloth_white", 8, 5)
    turned(m, [(0.036, 0.12), (0.045, 0.15), (0.044, 0.18), (0.03, 0.202), (0.015, 0.21), (0.013, 0.224)], "cloth_pink", 28, 3, squash=(1.0, 0.8))
    ring(m, (0, 0.135, 0), 0.042, 0.006, "cloth_red", 32, 6, "xz", 0.82)
    for s in (-1, 1):
        rope(m, [(0, 0.135, 0.036), (s * 0.022, 0.146, 0.042), (s * 0.014, 0.13, 0.042), (0, 0.134, 0.038), (s * 0.016, 0.1, 0.066)], 0.004, "cloth_red", 6)
    ring(m, (0, 0.205, 0), 0.02, 0.007, "cloth_white", 24, 8)
    head = (0, 0.276, 0.0)
    face = lambda p, u, v: ((p.x + 0.066) / 0.132, 1 - (p.y - (head[1] - 0.064)) / 0.128)

    def chin(p, d):
        if d.y < -0.2:
            p.x *= 1 - 0.18 * (-d.y - 0.2)
        return p

    m.ball(head, (0.06, 0.063, 0.056), "doll_face", 36, 28, chin, face, "porcelain")
    m.ball((0, head[1] - 0.006, 0.056), (0.0055, 0.0065, 0.006), "porcelain", 10, 8)
    m.ball((0, head[1] + 0.02, -0.008), (0.066, 0.056, 0.062), "black_hair", 30, 20, lambda p, d: Vector((p.x, p.y, min(p.z, 0.028 if p.y < 0.022 else 0.062))))
    for k, s in enumerate((-1, 1)):
        for j in range(3):
            m.ball((s * (0.062 + 0.006 * j), head[1] - 0.006 - j * 0.026, -0.004), (0.022 - j * 0.002, 0.022, 0.022 - j * 0.002), "black_hair", 14, 10,
                   lambda p, d: p * (1 + 0.14 * math.sin(d.x * 9) * math.sin(d.y * 8 + d.z * 5)))
        c = (s * 0.056, head[1] + 0.034, 0.02)
        for i in range(5):
            a = i * TAU / 5
            m.ball((c[0] + math.cos(a) * 0.012, c[1] + math.sin(a) * 0.012, c[2]), (0.01, 0.008, 0.005), "cloth_red", 10, 6)
        stud(m, (c[0], c[1], c[2] + 0.004), 0.0055, "cloth_white", 1.0)
        # arms in puffed sleeves and little hands
        m.ball((s * 0.048, 0.184, 0), (0.023, 0.022, 0.022), "cloth_pink", 16, 12)
        rope(m, [(s * 0.058, 0.176, 0.002), (s * 0.074, 0.132, 0.022), (s * 0.06, 0.1, 0.062)], 0.0095, "porcelain", 10)
        m.ball((s * 0.058, 0.096, 0.068), (0.012, 0.009, 0.013), "porcelain", 12, 8)
        ring(m, (s * 0.062, 0.171, 0.004), 0.011, 0.004, "cloth_white", 16, 6)
        # legs stretched out in front
        rope(m, [(s * 0.03, 0.026, 0.06), (s * 0.044, 0.022, 0.125), (s * 0.05, 0.022, 0.162)], 0.0135, "porcelain", 12)
        m.ball((s * 0.051, 0.03, 0.174), (0.0165, 0.025, 0.018), "black_lacquer", 14, 10)
        ring(m, (s * 0.049, 0.022, 0.154), 0.0145, 0.004, "cloth_white", 18, 6, "xy")
    for i in range(3):
        stud(m, (0, 0.19 - i * 0.018, 0.034 + i * 0.002), 0.0045, "gold", 1.0)


def _bell(m, pos, r, tile="brass"):
    """One dancer's bell: a round body with its slit and the loop that holds it."""
    with m.at(pos):
        m.ball((0, 0, 0), (r, r * 0.92, r), tile, 8, 5)
        m.box((0, -r * 0.84, 0), (r * 1.3, r * 0.2, r * 0.2), "ink", 0)
        ring(m, (0, r * 0.98, 0), r * 0.3, r * 0.14, tile, 5, 3, "xy")


def ghungroo(m):
    """A dancer's pair of ankle bands: rows of small brass bells sewn to red cloth."""
    stand(m, 0.3, 0.16, 0.024, "wood_dark")
    y = 0.026
    for side, (cx, cz, turn) in enumerate(((-0.063, -0.008, 0.0), (0.074, 0.02, 0.4))):
        radius = 0.056

        def band(u, v, out=0.0):
            a = u * TAU
            r = radius + out
            return Vector((cx + math.sin(a) * r, y + 0.002 + v * 0.052, cz + math.cos(a) * r))

        m.surf(lambda u, v: band(u, v), 40, 3, "cloth_red", repeat=(4, 1))
        m.surf(lambda u, v: band(u, v, -0.006), 40, 3, "leather", flip=True, repeat=(4, 1))
        for v in (0.0, 1.0):
            m.tube([band(i / 48, v, -0.003) for i in range(48)], 0.004, "cloth_mustard", 6, closed=True)
        for row, v in enumerate((0.17, 0.5, 0.83)):
            count = 10
            for i in range(count):
                u = (i + 0.5 * (row % 2)) / count + turn
                _bell(m, band(u, v, 0.009), 0.0105)
        knot = band(turn + 0.04, 1.0, 0.0)
        for k in (-1, 1):
            rope(m, [knot, knot + Vector((k * 0.026, 0.022, 0.01)), knot + Vector((k * 0.052, -0.012, 0.024)), knot + Vector((k * 0.06, -0.05, 0.035))], 0.0028, "cloth_mustard", 6)
            m.ball(knot + Vector((k * 0.06, -0.052, 0.035)), (0.006, 0.008, 0.006), "cloth_mustard", 8, 6)


def key(m):
    """A big rusty iron door key with a trefoil bow, lying across two blocks."""
    for x in (-0.1, 0.09):
        m.box((x, 0.022, 0), (0.04, 0.044, 0.09), "wood_dark", 0.007)
    y = 0.062
    z = 0.0
    with m.at((0, y, z), rx=-52):
        bow = Vector((-0.125, 0, 0))
        for a in (math.pi, math.pi / 2.7, -math.pi / 2.7):
            c = bow + Vector((math.cos(a) * 0.028, math.sin(a) * 0.028, 0))
            ring(m, c, 0.022, 0.0078, "rust", 28, 10, "xy")
        ring(m, bow, 0.011, 0.007, "rust", 16, 8, "xy")
        m.tube([(-0.098, 0, 0), (0.15, 0, 0)], 0.011, "rust", 18)
        for x, r, w in ((-0.092, 0.018, 0.008), (-0.072, 0.015, 0.004), (-0.06, 0.015, 0.004), (0.072, 0.0145, 0.004), (0.15, 0.0135, 0.006)):
            m.tube([(x - w / 2, 0, 0), (x + w / 2, 0, 0)], r, "rust", 20)
        m.ball((0.158, 0, 0), (0.011, 0.0095, 0.0095), "rust", 14, 10)
        bit = [(0.085, 0.0), (0.142, 0.0), (0.142, -0.064), (0.126, -0.064), (0.126, -0.04), (0.116, -0.04), (0.116, -0.056), (0.102, -0.056), (0.102, -0.03), (0.095, -0.03),
               (0.095, -0.064), (0.085, -0.064)]
        m.plate(bit, 0.0125, "rust", bevel=0.0035)
    rope(m, [(-0.165, y + 0.01, 0.006), (-0.19, 0.04, 0.03), (-0.165, 0.008, 0.062), (-0.12, 0.007, 0.07), (-0.1, 0.007, 0.055)], 0.0035, "cloth_red", 6)


def beads(m):
    """A string of prayer beads looped over a small wooden peg stand, with a tassel."""
    puck(m, 0.1, 0.022, "wood_dark")
    turned(m, [(0.02, 0.02), (0.012, 0.05), (0.01, 0.2), (0.016, 0.232), (0.01, 0.25), (0, 0.252)], "wood_dark", 24, 2)
    path = curve([(0, 0.258, 0.004), (0.04, 0.238, 0.012), (0.066, 0.16, 0.026), (0.072, 0.075, 0.042), (0.048, 0.034, 0.064), (0, 0.028, 0.076),
                  (-0.048, 0.034, 0.064), (-0.072, 0.075, 0.042), (-0.066, 0.16, 0.026), (-0.04, 0.238, 0.012), (0, 0.258, 0.004)], 14)
    lengths = [0.0]
    for a, b in zip(path, path[1:]):
        lengths.append(lengths[-1] + (b - a).length)
    total = lengths[-1]
    count = 48
    for i in range(count):
        s = total * i / count
        k = next(j for j in range(len(lengths) - 1) if lengths[j + 1] >= s)
        f = (s - lengths[k]) / max(1e-6, lengths[k + 1] - lengths[k])
        p = path[k].lerp(path[k + 1], f)
        r = 0.0072
        m.ball(p, (r, r, r), "seed" if i % 12 else "jade", 10, 7)
    m.tube(path, 0.0015, "jute", 4)
    guru = Vector((0, 0.028, 0.08))
    m.ball(guru, (0.012, 0.012, 0.012), "jade", 16, 12)
    m.tube([guru, guru + Vector((0.02, -0.012, 0.018))], 0.0022, "cloth_red", 6)
    end = guru + Vector((0.028, -0.014, 0.024))
    m.ball(end, (0.0085, 0.0085, 0.0085), "cloth_red", 10, 8)
    for i in range(12):
        a = (i - 5.5) * 0.13
        rope(m, [end, end + Vector((math.cos(a) * 0.024, -0.008, math.sin(a) * 0.022)), end + Vector((math.cos(a) * 0.056, -0.012 + 0.002 * (i % 3), math.sin(a) * 0.05))], 0.0019, "cloth_red", 4)


def letter(m):
    """A folded letter under a red wax seal, tied with string, leaning on an inkwell."""
    stand(m, 0.27, 0.13, 0.022, "wood_pale")
    y = 0.024
    w, h = 0.21, 0.14
    with m.at((-0.016, y, 0.012), rx=-14):
        m.box((0, h / 2, 0), (w, h, 0.008), "paper", 0.0025, cuts=4, uv=lambda p, axis, sign: ((p.x / w + 0.5), 0.5 - p.y / h))
        front = lambda u, v: Vector(((u - 0.5) * w * 0.97, h * 0.015 + v * h * 0.97, 0.0046))
        m.surf(front, 2, 2, "letter", smooth=False)
        # the seal sits on the lower right so that the address stays readable
        c = Vector((0.062, 0.034, 0.008))
        m.ball(c, (0.022, 0.021, 0.0055), "wax", 24, 12, lambda p, d: Vector((p.x * (1 + 0.14 * math.sin(math.atan2(d.y, d.x) * 5)), p.y * (1 + 0.1 * math.sin(math.atan2(d.y, d.x) * 7)), p.z)))
        ring(m, c + Vector((0, 0, 0.005)), 0.012, 0.0022, "wax", 20, 6, "xy")
        for i in range(5):
            a = i * TAU / 5
            m.ball(c + Vector((math.cos(a) * 0.006, math.sin(a) * 0.006, 0.0055)), (0.0042, 0.0042, 0.0022), "wax", 8, 5)
        for off in (-0.0035, 0.0035):
            m.tube([(-w / 2, 0.035 + off, 0.0055), (w / 2, 0.033 + off, 0.0055)], 0.0014, "jute", 5)
        m.tube([(c.x, -0.0005, 0.0055), (c.x, h, 0.0055)], 0.0014, "jute", 5)
    turned(m, [(0, 0), (0.028, 0.0), (0.03, 0.008), (0.028, 0.032), (0.014, 0.04), (0.012, 0.048), (0.016, 0.052), (0.008, 0.052), (0, 0.048)], "black_lacquer", 28, 2, centre=(0.104, y, -0.026))
    quill = [Vector((0.104, y + 0.04, -0.026)), Vector((0.12, y + 0.11, -0.03)), Vector((0.124, y + 0.17, -0.04))]
    m.tube(quill, [0.0022, 0.0018, 0.0008], "white", 6)

    def vane(u, v):
        p = quill[0].lerp(quill[2], 0.3 + 0.72 * v) + Vector((0.006 * math.sin(v * 2.4), 0, 0))
        wide = 0.03 * math.sin(math.pi * (0.05 + v * 0.92)) ** 0.7
        return p + Vector(((u - 0.5) * wide, (u - 0.5) * -0.006, 0.0))

    m.surf(vane, 6, 14, "white")
    m.surf(lambda u, v: vane(u, v) - Vector((0, 0, 0.0008)), 6, 14, "white", flip=True)


def chest(m):
    """A small wooden sea chest with a rounded lid, iron straps, rivets and a lock."""
    w, h, d = 0.27, 0.12, 0.16
    y = 0.016
    for x in (-w / 2 + 0.018, w / 2 - 0.018):
        for z in (-d / 2 + 0.018, d / 2 - 0.018):
            m.box((x, 0.01, z), (0.034, 0.02, 0.034), "wood_dark", 0.006)
    m.box((0, y + h / 2, 0), (w, h, d), "wood", 0.006, cuts=4, uv=lambda p, axis, sign: (mirror((p.x if axis != 0 else p.z) / w + 0.5), mirror(p.y / h * 0.9 + 0.5)))
    for yy in (y + h * 0.34, y + h * 0.67):
        for z in (-1, 1):
            m.box((0, yy, z * (d / 2 + 0.0002)), (w - 0.012, 0.0028, 0.0018), "wood_dark", 0.0006)
    lid_y = y + h + 0.002
    rise = 0.066

    def lid(u, v, lift=0.0):
        a = (v - 0.5) * math.pi
        return Vector(((u - 0.5) * (w + lift * 2), lid_y + math.cos(a) * (rise + lift), math.sin(a) * (d / 2 + lift)))

    m.surf(lambda u, v: lid(u, v), 12, 24, "wood", lambda p, u, v: (u, mirror(v * 2.2)), flip=True)
    for s in (-1, 1):
        outline = [(math.sin((i / 20 - 0.5) * math.pi) * d / 2, math.cos((i / 20 - 0.5) * math.pi) * rise) for i in range(21)]
        with m.at((s * (w / 2 - 0.004), lid_y, 0), ry=90):
            m.plate(outline, 0.008, "wood_dark", bevel=0.002)
    for x in (-w / 2 + 0.006, -0.064, 0.064, w / 2 - 0.006):
        m.box((x, y + h / 2, d / 2 + 0.001), (0.02, h, 0.0055), "iron", 0.0018, cuts=3)
        m.box((x, y + h / 2, -d / 2 - 0.001), (0.02, h, 0.0055), "iron", 0.0018, cuts=2)
        m.surf(lambda u, v, x=x: lid(u * 0.02 / w + (x / w + 0.5) - 0.01 / w, v, 0.0032), 2, 24, "iron", flip=True)
        for yy in (y + 0.014, y + h / 2, y + h - 0.012):
            stud(m, (x, yy, d / 2 + 0.0045), 0.0048, "brass", 1.0)
        for v in (0.16, 0.33, 0.5, 0.67, 0.84):
            p = lid((x / w) + 0.5, v, 0.005)
            stud(m, (x, p.y, p.z), 0.0048, "brass", 1.0, (0, p.y - lid_y, p.z))
    for z in (-1, 1):
        m.box((0, y + h + 0.001, z * (d / 2 + 0.0025)), (w + 0.006, 0.014, 0.008), "iron", 0.002, cuts=4)
    m.box((0, y + h - 0.022, d / 2 + 0.006), (0.052, 0.058, 0.008), "brass", 0.003)
    m.ball((0, y + h - 0.026, d / 2 + 0.01), (0.0065, 0.0065, 0.002), "ink", 12, 8)
    m.box((0, y + h - 0.039, d / 2 + 0.0103), (0.0045, 0.016, 0.0014), "ink", 0.0004)
    m.box((0, y + h + 0.006, d / 2 + 0.007), (0.024, 0.026, 0.008), "brass", 0.003)
    for sx, sy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        stud(m, (sx * 0.018, y + h - 0.022 + sy * 0.021, d / 2 + 0.011), 0.0035, "iron", 1.0)
    for s in (-1, 1):
        for z in (-0.026, 0.026):
            m.box((s * (w / 2 + 0.003), y + h * 0.66, z), (0.008, 0.022, 0.012), "iron", 0.002)
        rope(m, [(s * (w / 2 + 0.008), y + h * 0.66, -0.026), (s * (w / 2 + 0.018), y + h * 0.4, -0.02), (s * (w / 2 + 0.018), y + h * 0.4, 0.02), (s * (w / 2 + 0.008), y + h * 0.66, 0.026)], 0.0045, "iron", 8)


def compass(m):
    """An open brass pocket compass on a folded cloth, with its chain."""
    stand(m, 0.24, 0.2, 0.022, "wood_dark")
    with m.at((0, 0.026, 0.016), rx=16):
        turned(m, [(0, 0), (0.07, 0.0), (0.082, 0.01), (0.084, 0.026), (0.079, 0.032), (0.071, 0.03), (0.069, 0.016), (0, 0.016)], "brass", 56, 3)
        for r, y in ((0.0835, 0.012), (0.075, 0.0315)):
            ring(m, (0, y, 0), r, 0.0022, "gold", 56, 6)

        def dial(u, v):
            a = u * TAU
            return (math.sin(a) * 0.069 * v, 0.0175, math.cos(a) * 0.069 * v)

        m.surf(dial, 48, 3, "dial", lambda p, u, v: (0.5 + p.x / 0.069 * 0.49, 0.5 + p.z / 0.069 * 0.49), flip=True)
        with m.at((0, 0.023, 0), ry=28):
            for s, tile in ((-1, "red_lacquer"), (1, "chrome")):
                with m.at((0, 0, 0), rx=-90 if s < 0 else 90):
                    m.plate([(-0.0075, 0.0), (0.0075, 0.0), (0, 0.055)], 0.0025, tile, bevel=0.0008)
        stud(m, (0, 0.026, 0), 0.006, "gold", 0.8)
        # hinge and lid standing open
        m.tube([(-0.017, 0.028, -0.084), (0.017, 0.028, -0.084)], 0.0055, "brass", 10)
        with m.at((0, 0.03, -0.085), rx=-14):
            r = 0.082

            def lid(u, v, back=False):
                a = u * TAU
                z = -0.012 * (1 - v * v) if back else -0.003 * (1 - v * v)
                return Vector((math.sin(a) * r * v, r - math.cos(a) * r * v, z))

            m.surf(lid, 48, 4, "brass")
            m.surf(lambda u, v: lid(u, v, True), 48, 6, "brass_etched", lambda p, u, v: (0.5 - p.x / r * 0.45, 0.5 - (p.y - r) / r * 0.45), flip=True)
            ring(m, (0, r, -0.002), r, 0.0042, "brass", 56, 8, "xy")
            for rr in (0.064, 0.03):
                ring(m, (0, r, -0.0005), rr, 0.0016, "gold", 40, 5, "xy")
            for i in range(8):
                a = i * TAU / 8
                m.tube([(0, r, -0.0005), (math.sin(a) * (0.052 if i % 2 == 0 else 0.03), r + math.cos(a) * (0.052 if i % 2 == 0 else 0.03), -0.0005)], [0.0028, 0.0005], "gold", 5)
        turned(m, [(0.009, 0), (0.012, 0.008), (0.006, 0.016), (0, 0.017)], "brass", 16, 2, centre=(0, 0.012, 0.086))
    for i in range(12):
        x = 0.082 + i * 0.0035 + 0.012 * math.sin(i * 0.6)
        z = 0.072 - i * 0.012
        ring(m, (x, 0.0255 + 0.002 * (i % 2), z), 0.0085, 0.0021, "brass", 14, 5, "xz" if i % 2 == 0 else "yz", 1.0)


BUILD = {f.__name__: f for f in (torch, oil_lamp, photo, diary, music_box, doll, ghungroo, key, beads, letter, chest, compass)}
