"""The fifteen Japanese relics."""
import math

from mathutils import Vector

from relics_lib import TAU, V, curve, mirror, smooth_profile
from relics_parts import flame, planar, puck, ring, rope, stand, stud, tassel, turned


def daruma(m):
    """A round weighted doll, the face in a hollow window."""
    profile = smooth_profile([(0, 0.0), (0.085, 0.006), (0.135, 0.04), (0.158, 0.1), (0.15, 0.17), (0.128, 0.23), (0.098, 0.278), (0.055, 0.305), (0, 0.314)], 4)

    def hollow(a, y, r):
        # the face window sits a little deeper than the red round it
        a = math.atan2(math.sin(a), math.cos(a))
        k = (a / 0.95) ** 2 + ((y - 0.212) / 0.072) ** 2
        return r - 0.012 * max(0.0, min(1.0, (1.12 - k) * 4))

    def uv(p, u, v):
        return ((p.x + 0.168) / 0.336, 1 - (p.y - 0.002) / 0.322)

    m.lathe(profile, "daruma_face", 56, rmod=hollow, uv=uv, back="red_lacquer")
    ring(m, (0, 0.006, 0), 0.09, 0.007, "black_lacquer", 40, 6)


def maneki_neko(m):
    """A sitting calico cat with the left paw raised, a red collar, a bell and a gold coin."""
    m.box((0, 0.016, 0), (0.22, 0.032, 0.18), "cloth_red", 0.014, cuts=4)
    for sx in (-1, 1):
        for sz in (-1, 1):
            tassel(m, (sx * 0.106, 0.026, sz * 0.086), 0.024, "cloth_mustard", 0.008, 8)
    y0 = 0.03
    turned(m, [(0, 0), (0.072, 0.004), (0.084, 0.035), (0.076, 0.085), (0.06, 0.13), (0.048, 0.155), (0, 0.162)], "neko_body", 40, centre=(0, y0, -0.008), squash=(1.0, 0.9))
    head = (0, y0 + 0.212, 0.004)

    def cheeks(p, d):
        if d.y < 0:
            p.x *= 1 + 0.1 * math.sin(-d.y * math.pi)
        return p

    face = lambda p, u, v: ((p.x + 0.082) / 0.164, 1 - (p.y - (head[1] - 0.072)) / 0.144)
    m.ball(head, (0.078, 0.068, 0.066), "neko_face", 36, 26, cheeks, face, "neko_body")
    for s in (-1, 1):                                                    # pointed ears with pink insides
        with m.at((s * 0.048, head[1] + 0.05, -0.002), rz=-s * 24):
            m.lathe([(0.03, 0), (0.022, 0.022), (0.011, 0.042), (0, 0.055)], "porcelain", 16, squash=(1.0, 0.55))
            m.plate([(-0.018, 0.004), (0.018, 0.004), (0, 0.042)], 0.004, "cloth_pink", bevel=0.001, z=0.0165)
    # raised paw beside the head
    m.tube(curve([(-0.052, y0 + 0.108, 0.02), (-0.096, y0 + 0.142, 0.038), (-0.104, y0 + 0.19, 0.048)], 6), [0.026] * 6 + [0.024] * 7, "porcelain", 14)
    m.ball((-0.104, y0 + 0.202, 0.052), (0.028, 0.03, 0.024), "porcelain", 18, 12)
    for k in (-1, 0, 1):
        m.ball((-0.104 + k * 0.012, y0 + 0.219, 0.069), (0.0075, 0.009, 0.006), "porcelain", 10, 7)
    m.ball((-0.104, y0 + 0.201, 0.074), (0.011, 0.012, 0.004), "cloth_pink", 12, 8)
    # legs, the other paw and the coin it holds
    for s in (-1, 1):
        m.ball((s * 0.052, y0 + 0.02, 0.064), (0.03, 0.022, 0.036), "porcelain", 18, 12)
        for k in (-1, 0, 1):
            m.ball((s * 0.052 + k * 0.013, y0 + 0.015, 0.096), (0.007, 0.007, 0.005), "porcelain", 8, 6)
    with m.at((0.024, y0 + 0.076, 0.079), rz=-8, rx=-6):
        m.ball((0, 0, 0), (0.04, 0.054, 0.009), "gold", 28, 16)
        ring(m, (0, 0, 0.0085), 0.03, 0.0022, "gold", 36, 6, "xy", 1.36)
        for k, y in enumerate((0.022, 0.004, -0.014)):
            m.box((0, y, 0.0092), (0.026 - k * 0.003, 0.0035, 0.003), "ink", 0.001)
        m.box((0, 0.004, 0.0094), (0.0035, 0.05, 0.003), "ink", 0.001)
    m.tube(curve([(0.064, y0 + 0.11, 0.012), (0.072, y0 + 0.092, 0.056), (0.052, y0 + 0.07, 0.08)], 5), 0.02, "porcelain", 12)
    m.ball((0.052, y0 + 0.068, 0.082), (0.022, 0.022, 0.019), "porcelain", 14, 10)
    # collar, bell and a curled tail
    ring(m, (0, y0 + 0.153, -0.004), 0.053, 0.0095, "red_lacquer", 40, 8, "xz", 0.9)
    m.ball((0, y0 + 0.14, 0.055), (0.019, 0.019, 0.017), "gold", 18, 12)
    ring(m, (0, y0 + 0.14, 0.055), 0.019, 0.0022, "gold", 24, 6)
    m.box((0, y0 + 0.128, 0.068), (0.022, 0.003, 0.006), "ink", 0.001)
    m.tube(curve([(0.05, y0 + 0.012, -0.072), (0.105, y0 + 0.03, -0.05), (0.104, y0 + 0.08, -0.04), (0.085, y0 + 0.105, -0.05)], 6), 0.016, "neko_body", 10)


def tea_bowl(m):
    """A wide hand-made bowl, its cracks joined with gold."""
    def wobble(a, y, r):
        return r * (1 + 0.02 * math.sin(a * 2 + 1.0) + 0.012 * math.sin(a * 5 + y * 40))

    outer = smooth_profile([(0, 0.014), (0.047, 0.014), (0.048, 0.0), (0.062, 0.0), (0.064, 0.02), (0.11, 0.045), (0.128, 0.09), (0.13, 0.13), (0.127, 0.142)], 3)
    inner = smooth_profile([(0.127, 0.142), (0.119, 0.142), (0.118, 0.125), (0.113, 0.085), (0.092, 0.052), (0.05, 0.036), (0, 0.033)], 3)
    with m.at((0, 0.036, 0)):
        m.lathe(outer + inner[1:], "kintsugi", 56, rmod=wobble)
    stand(m, 0.24, 0.2, 0.036, "wood_dark")


def katana(m):
    """The sword above its black scabbard on a two-step sword rack."""
    stand(m, 0.6, 0.15, 0.035, "black_lacquer")
    for x in (-0.19, 0.19):
        post = [(-0.022, 0.03), (0.022, 0.03), (0.018, 0.13), (0.03, 0.195), (0.014, 0.205), (0, 0.178), (-0.014, 0.205), (-0.03, 0.195), (-0.018, 0.13)]
        with m.at((x, 0.0, -0.012), ry=90):
            m.plate(post, 0.022, "black_lacquer", bevel=0.004)
        with m.at((x, 0.0, 0.0), ry=90):
            m.plate([(-0.05, 0.072), (0.0, 0.084), (0.012, 0.106), (-0.008, 0.108), (-0.02, 0.098), (-0.045, 0.102)], 0.022, "black_lacquer", bevel=0.003)
        for y in (0.03, 0.15):
            m.ball((x, y + 0.008, -0.012), (0.014, 0.008, 0.016), "gold", 10, 7)

    def blade_line(t):
        return Vector((-0.11 + 0.44 * t, 0.188 + 0.052 * t * t, -0.012))

    def blade(u, v):
        p = blade_line(v)
        h = 0.031 * (1 - 0.22 * v) * (min(1.0, (1 - v) / 0.09) ** 0.55)
        thick = 0.0075 * (1 - 0.35 * v) * min(1.0, (1 - v) / 0.07 + 0.05)
        # a closed diamond: spine, ridge line, edge, ridge line
        ring_ = [(h * 0.45, 0.0), (h * 0.14, thick / 2), (-h * 0.55, 0.0), (h * 0.14, -thick / 2), (h * 0.45, 0.0)]
        k = min(int(u * 4), 3)
        f = u * 4 - k
        y = ring_[k][0] * (1 - f) + ring_[k + 1][0] * f
        z = ring_[k][1] * (1 - f) + ring_[k + 1][1] * f
        return p + Vector((0, y, z))

    def blade_uv(p, u, v):
        side = [0.02, 0.45, 0.98, 0.45, 0.02][int(round(u * 4))]
        return (v, side)

    m.surf(blade, 4, 40, "blade", blade_uv, smooth=False)
    start = blade_line(0)
    m.box((start.x - 0.012, start.y - 0.002, start.z), (0.024, 0.036, 0.014), "gold", 0.003)          # habaki
    with m.at((start.x - 0.028, start.y - 0.002, start.z), rz=90, rx=0):                                # tsuba
        m.lathe([(0, -0.004), (0.043, -0.004), (0.047, 0), (0.043, 0.004), (0, 0.004)], "iron", 32)
        ring(m, (0, 0, 0), 0.046, 0.0035, "bronze", 32, 6)
        for a in range(4):
            m.ball((0.024 * math.cos(a * TAU / 4 + 0.78), 0.0045, 0.024 * math.sin(a * TAU / 4 + 0.78)), (0.0075, 0.002, 0.0075), "gold", 10, 6)
    grip = [Vector((start.x - 0.033 - 0.158 * t, start.y - 0.003 - 0.012 * t * t, start.z)) for t in (i / 10 for i in range(11))]
    m.tube(grip, 0.0165, "ito", 12, repeat=1, flat=0.72)
    end = grip[-1]
    m.ball((end.x - 0.008, end.y, end.z), (0.017, 0.018, 0.014), "iron", 14, 10)
    ring(m, grip[0], 0.017, 0.0035, "gold", 20, 6, "yz", 1.0)
    m.ball((grip[4].x, grip[4].y, grip[4].z + 0.0125), (0.018, 0.005, 0.004), "gold", 10, 6)

    # scabbard on the lower hooks, with a knotted cord
    saya = [Vector((-0.235 + 0.54 * t, 0.103 + 0.042 * t * t - 0.012 * t, 0.024)) for t in (i / 20 for i in range(21))]
    m.tube(saya, [0.0185 - 0.004 * i / 20 for i in range(21)], "black_lacquer", 14, flat=0.68)
    for i in (0, 20):
        m.ball((saya[i].x, saya[i].y, saya[i].z), (0.012, 0.0195 if i == 0 else 0.015, 0.0135 if i == 0 else 0.011), "gold", 12, 8)
    knob = saya[4] + Vector((0, 0.012, 0.012))
    m.ball(knob, (0.012, 0.01, 0.007), "black_lacquer", 10, 7)
    rope(m, [knob, knob + Vector((0.035, -0.01, 0.012)), knob + Vector((0.02, -0.052, 0.014)), knob + Vector((-0.02, -0.038, 0.014)), knob + Vector((0.008, -0.012, 0.014)),
             knob + Vector((0.052, -0.04, 0.012)), knob + Vector((0.06, -0.075, 0.012))], 0.0042, "cloth_red")
    tassel(m, knob + Vector((0.06, -0.075, 0.012)), 0.03, "cloth_red", 0.009, 10)


def _mask_stand(m, height):
    puck(m, 0.08, 0.022)
    m.tube([(0, 0.02, -0.03), (0, height, -0.045)], 0.009, "wood_dark", 10)
    m.box((0, height, -0.037), (0.09, 0.016, 0.016), "wood_dark", 0.004)


def _mask_shell(m, fn, tile, uv, thick=0.008):
    m.surf(fn, 44, 48, tile, uv)
    inner = lambda u, v: Vector(fn(u, v)) * 1.0 - Vector((0, 0, thick))
    m.surf(inner, 22, 24, "wood_dark", flip=True)
    edge = [Vector(fn(i / 40, 0)) for i in range(41)] + [Vector(fn(1, i / 40)) for i in range(1, 41)] \
        + [Vector(fn(1 - i / 40, 1)) for i in range(1, 41)] + [Vector(fn(0, 1 - i / 40)) for i in range(1, 40)]
    m.tube([p - Vector((0, 0, thick / 2)) for p in edge], thick * 0.62, "wood_dark", 6, closed=True)


def noh_mask(m):
    """The smooth face of a young woman, on a small stand."""
    _mask_stand(m, 0.2)
    cy, w, h = 0.21, 0.098, 0.13

    def shape(u, v):
        t = v * 2 - 1
        y = h * t
        half = w * math.sqrt(max(0.0, 1 - abs(t) ** 2.6))
        if t < 0:
            half *= 1 + 0.22 * t ** 3 + 0.04 * t
        s = u * 2 - 1
        x = s * half
        z = 0.05 * math.sqrt(max(0.0, 1 - (abs(s) ** 2.4) * 0.92)) * (1 - 0.35 * t * t)
        z += 0.024 * math.exp(-(x / 0.011) ** 2) * max(0.0, min(1.0, (0.03 - y) / 0.05)) * (1.0 if y > -0.022 else math.exp(-((y + 0.022) / 0.007) ** 2))
        z += 0.007 * math.exp(-((x / 0.022) ** 2 + ((y + 0.058) / 0.011) ** 2))          # lips
        z += 0.007 * math.exp(-((x / 0.03) ** 2 + ((y + 0.103) / 0.018) ** 2))           # chin
        z -= 0.006 * (math.exp(-(((abs(x) - 0.032) / 0.018) ** 2 + ((y - 0.02) / 0.012) ** 2)))
        z += 0.004 * math.exp(-(((abs(x) - 0.033) / 0.024) ** 2 + ((y - 0.046) / 0.012) ** 2))
        return Vector((x, cy + y, z))

    _mask_shell(m, shape, "noh_face", planar(-w, w, cy - h, cy + h))
    for s in (-1, 1):
        rope(m, [(s * 0.092, cy + 0.01, 0.006), (s * 0.108, cy - 0.04, 0.012), (s * 0.085, cy - 0.11, 0.014), (s * 0.1, cy - 0.17, 0.02)], 0.0035, "cloth_red")
        tassel(m, (s * 0.1, cy - 0.17, 0.02), 0.03, "cloth_red", 0.008, 10)


def kitsune_mask(m):
    """A white fox face with a pointed muzzle and tall ears."""
    _mask_stand(m, 0.19)
    cy, w, h = 0.2, 0.105, 0.11

    def shape(u, v):
        t = v * 2 - 1
        y = h * t
        half = w * math.sqrt(max(0.0, 1 - abs(t) ** 2.4))
        half *= 1 + 0.42 * min(0.0, t) + 0.1 * max(0.0, t) * (1 - t)
        s = u * 2 - 1
        x = s * half
        z = 0.045 * math.sqrt(max(0.0, 1 - abs(s) ** 2.2 * 0.95)) * (1 - 0.3 * t * t)
        muzzle = math.exp(-((x / 0.03) ** 2 + ((y + 0.05) / 0.038) ** 2))
        bridge = math.exp(-(x / 0.018) ** 2) * math.exp(-((y + 0.02) / 0.055) ** 2)
        z += 0.06 * muzzle + 0.02 * bridge
        z -= 0.008 * math.exp(-(((abs(x) - 0.042) / 0.02) ** 2 + ((y - 0.012) / 0.014) ** 2))
        z += 0.008 * math.exp(-(((abs(x) - 0.045) / 0.03) ** 2 + ((y - 0.042) / 0.012) ** 2))
        return Vector((x, cy + y, z))

    _mask_shell(m, shape, "kitsune_face", planar(-w, w, cy - h, cy + h))
    for s in (-1, 1):
        with m.at((s * 0.062, cy + 0.074, 0.004), rz=-s * 20):
            m.plate([(-0.036, 0.0), (0.036, 0.0), (0.018, 0.058), (0.004 * s, 0.105), (-0.018, 0.058)], 0.016, "porcelain", bevel=0.005)
            m.plate([(-0.022, 0.012), (0.022, 0.012), (0.01, 0.055), (0.003 * s, 0.082), (-0.011, 0.055)], 0.004, "red_lacquer", bevel=0.001, z=0.009)
    m.ball((0, cy - 0.054, 0.142 - 0.026), (0.012, 0.009, 0.007), "black_lacquer", 12, 8)
    for s in (-1, 1):
        rope(m, [(s * 0.09, cy + 0.0, 0.01), (s * 0.108, cy - 0.05, 0.018), (s * 0.09, cy - 0.12, 0.02)], 0.004, "cloth_red")
        m.ball((s * 0.09, cy - 0.12, 0.02), (0.011, 0.011, 0.011), "gold", 12, 8)
        tassel(m, (s * 0.09, cy - 0.128, 0.02), 0.04, "cloth_red", 0.009, 10)


def fan(m):
    """An open folding fan with painted pleats and lacquered sticks, on a fan rest."""
    stand(m, 0.16, 0.075, 0.03, "black_lacquer")
    m.box((0, 0.043, 0.006), (0.075, 0.028, 0.03), "black_lacquer", 0.008)
    pivot = Vector((0, 0.072, 0.012))
    spread = math.radians(150)
    pleats = 18
    r0, r1 = 0.095, 0.235

    def sheet(back):
        def fn(u, v):
            a = -spread / 2 + spread * u
            k = u * pleats
            fold = abs((k % 2.0) - 1.0) * 2 - 1
            r = r0 + (r1 - r0) * v
            z = fold * 0.0075 * (r / r1) - (0.0012 if back else 0.0)
            return pivot + Vector((math.sin(a) * r, math.cos(a) * r, z))
        return fn

    m.surf(sheet(False), pleats * 2, 6, "fan", smooth=False)
    m.surf(sheet(True), pleats * 2, 6, "paper", flip=True, smooth=False)
    for i in range(pleats + 1):
        u = i / pleats
        a = -spread / 2 + spread * u
        fold = abs((i % 2.0) - 1.0) * 2 - 1
        tip = pivot + Vector((math.sin(a) * r1, math.cos(a) * r1, fold * 0.0075 - 0.003))
        foot = pivot + Vector((math.sin(a) * 0.004, math.cos(a) * 0.004, -0.004 + i * 0.0004))
        mid = pivot + Vector((math.sin(a) * r0, math.cos(a) * r0, fold * 0.003 - 0.001 + 0.0035))
        m.tube([foot, mid, tip - Vector((0, 0, 0.0))], [0.0036, 0.0028, 0.0012], "wood_pale", 5)
    for s in (-1, 1):                                                                          # the two thick outer guards
        a = s * (spread / 2 + 0.012)
        d = Vector((math.sin(a), math.cos(a), 0))
        m.tube([pivot - d * 0.016 + Vector((0, 0, 0.008)), pivot + d * 0.09 + Vector((0, 0, 0.009)), pivot + d * r1 + Vector((0, 0, 0.004))], [0.0075, 0.006, 0.0045], "black_lacquer", 8, flat=0.6)
    stud(m, pivot + Vector((0, 0, 0.015)), 0.008, "gold", 1.0)
    rope(m, [pivot + Vector((0, 0, 0.018)), (0.016, 0.052, 0.038), (0.04, 0.034, 0.046)], 0.0022, "cloth_red")
    tassel(m, (0.04, 0.034, 0.046), 0.028, "cloth_red", 0.007, 8)


def bell(m):
    """A bronze temple bell hanging in a small wooden frame, with its log striker."""
    stand(m, 0.3, 0.17, 0.03, "wood_dark")
    for x in (-0.12, 0.12):
        m.box((x, 0.19, -0.012), (0.026, 0.33, 0.026), "wood_dark", 0.004, cuts=3)
        m.box((x, 0.045, 0.02), (0.02, 0.05, 0.05), "wood_dark", 0.004)
    m.box((0, 0.362, -0.012), (0.33, 0.032, 0.04), "wood_dark", 0.006)
    m.box((0, 0.385, -0.012), (0.36, 0.016, 0.062), "black_lacquer", 0.005)
    for x in (-0.17, 0.17):
        m.box((x, 0.385, -0.012), (0.024, 0.02, 0.066), "gold", 0.003)
    y = 0.092
    turned(m, [(0.068, 0.012), (0.088, 0.0), (0.091, 0.016), (0.083, 0.03), (0.08, 0.09), (0.076, 0.15), (0.066, 0.188), (0.04, 0.208), (0, 0.213)], "bronze", 44, centre=(0, y, -0.012))
    for h, r in ((0.026, 0.0855), (0.062, 0.0826), (0.118, 0.079), (0.172, 0.0718)):
        ring(m, (0, y + h, -0.012), r, 0.0032, "bronze", 48, 6)
    for a in range(4):
        ang = a * TAU / 4 + TAU / 8
        for k in range(9):
            a2 = a * TAU / 4 + (k % 3 - 1) * 0.22
            h = 0.128 + (k // 3) * 0.016
            r = 0.079 - (k // 3) * 0.0022
            m.dome((math.sin(a2) * r, y + h, -0.012 + math.cos(a2) * r), 0.0064, "bronze", (math.sin(a2), 0, math.cos(a2)))
        m.tube([(math.sin(ang) * 0.0825, y + 0.03, -0.012 + math.cos(ang) * 0.0825), (math.sin(ang) * 0.0715, y + 0.174, -0.012 + math.cos(ang) * 0.0715)], 0.0026, "bronze", 6)
    for a in (0.0, math.pi):                                              # the lotus seat where the log strikes
        c = Vector((math.sin(a) * 0.0815, y + 0.066, -0.012 + math.cos(a) * 0.0815))
        m.ball(c, (0.019, 0.019, 0.006), "gold", 20, 10)
        for i in range(8):
            t = i * TAU / 8
            m.ball(c + Vector((math.cos(t) * 0.02, math.sin(t) * 0.02, 0)), (0.0075, 0.0075, 0.004), "bronze", 8, 6)
    ring(m, (0, y + 0.232, -0.012), 0.022, 0.0075, "bronze", 24, 8, "xy")
    for s in (-1, 1):
        m.ball((s * 0.02, y + 0.215, -0.012), (0.012, 0.012, 0.012), "bronze", 10, 8)
    rope(m, [(0, y + 0.255, -0.012), (0.004, 0.33, -0.012), (0, 0.35, -0.012)], 0.0055, "jute")
    for x in (0.135, 0.2):                                                # striker log on two cords
        rope(m, [(x, 0.352, -0.012), (x, 0.26, 0.0), (x, 0.17, -0.004)], 0.0026, "jute")
    m.tube([(0.098, 0.163, -0.008), (0.228, 0.163, -0.008)], 0.019, "wood", 14)
    ring(m, (0.108, 0.163, -0.008), 0.019, 0.003, "jute", 20, 6, "yz")
    ring(m, (0.214, 0.163, -0.008), 0.019, 0.003, "jute", 20, 6, "yz")


def omamori(m):
    """A brocade charm pouch with its white knotted cord, resting on a small stand."""
    stand(m, 0.16, 0.085, 0.026, "wood_pale")
    y = 0.03

    def puff(p):
        k = max(0.0, 1 - (p.x / 0.066) ** 2) * max(0.0, 1 - ((p.y) / 0.095) ** 2)
        p.z *= 0.55 + 0.75 * k
        if p.y > 0.062:
            p.x *= 1 - 0.34 * (p.y - 0.062) / 0.033
        return p

    with m.at((0, y + 0.092, 0), rx=-6):
        m.box((0, 0, 0), (0.118, 0.184, 0.036), "brocade", 0.012, cuts=7, deform=puff)
        m.box((0, -0.004, 0.0235), (0.042, 0.122, 0.003), "cloth_white", 0.001, cuts=2)
        m.surf(lambda u, v: ((u - 0.5) * 0.038, -0.062 + v * 0.116, 0.0253), 1, 1, "omamori", smooth=False)
        # the cord: a loop through the neck and the two-winged knot
        rope(m, [(0, 0.09, 0.006), (-0.02, 0.135, 0.004), (0, 0.158, 0.002), (0.02, 0.135, 0.004), (0, 0.09, 0.006)], 0.0045, "white")
        for s in (-1, 1):
            rope(m, [(0, 0.084, 0.02), (s * 0.028, 0.102, 0.022), (s * 0.048, 0.084, 0.022), (s * 0.028, 0.066, 0.022), (0, 0.082, 0.024)], 0.0042, "white")
            rope(m, [(0, 0.08, 0.022), (s * 0.014, 0.052, 0.028), (s * 0.026, 0.028, 0.03)], 0.0036, "white")
        m.ball((0, 0.083, 0.023), (0.012, 0.011, 0.009), "white", 12, 8)


def kokeshi(m):
    """A lathe-turned wooden doll: a painted column and a round head."""
    body = smooth_profile([(0, 0), (0.058, 0.002), (0.064, 0.012), (0.058, 0.03), (0.05, 0.09), (0.053, 0.15), (0.058, 0.178), (0.048, 0.2), (0.022, 0.21), (0, 0.212)], 4)
    m.lathe(body, "kokeshi_body", 40, uv=lambda p, u, v: (mirror(u * 2), 1 - p.y / 0.212))
    m.lathe([(0.022, 0.205), (0.019, 0.222)], "wood_pale", 24)
    head = (0, 0.287, 0)
    face = lambda p, u, v: ((p.x + 0.08) / 0.16, 1 - (p.y - (head[1] - 0.074)) / 0.148)

    def flat_top(p, d):
        if d.y > 0.7:
            p.y *= 0.93
        return p

    m.ball(head, (0.074, 0.072, 0.072), "kokeshi_face", 36, 28, flat_top, face, "black_hair")
    m.ball((0, head[1] + 0.012, -0.006), (0.0775, 0.066, 0.072), "black_hair", 30, 18, lambda p, d: Vector((p.x, max(p.y, -0.004), min(p.z, 0.03 if p.y < 0.03 else 0.06))))
    ring(m, (0, head[1] + 0.052, -0.004), 0.056, 0.0048, "cloth_red", 36, 6)
    for s in (-1, 1):
        c = (s * 0.06, head[1] + 0.046, 0.022)
        for i in range(6):
            a = i * TAU / 6
            m.ball((c[0] + math.cos(a) * 0.011, c[1] + math.sin(a) * 0.011, c[2]), (0.0085, 0.0085, 0.005), "cloth_red", 10, 7)
        m.ball((c[0], c[1], c[2] + 0.005), (0.006, 0.006, 0.004), "gold", 10, 7)


def tetsubin(m):
    """A squat iron kettle covered in small round hobnails, with a tall arched handle."""
    puck(m, 0.11, 0.014, "wood_dark")
    profile = smooth_profile([(0, 0.0), (0.074, 0.002), (0.09, 0.012), (0.118, 0.05), (0.122, 0.085), (0.108, 0.12), (0.082, 0.14), (0.062, 0.146), (0.058, 0.156), (0.05, 0.156)], 4)
    y = 0.016
    with m.at((0, y, 0)):
        m.lathe(profile, "iron", 48)

        def radius_at(h):
            for (r0, h0), (r1, h1) in zip(profile, profile[1:]):
                if h0 <= h <= h1 and h1 > h0:
                    return r0 + (r1 - r0) * (h - h0) / (h1 - h0)
            return profile[-1][0]

        for row, h in enumerate((0.032, 0.047, 0.062, 0.077, 0.092, 0.107, 0.12)):
            r = radius_at(h)
            count = int(TAU * r / 0.0155)
            for i in range(count):
                a = TAU * (i + 0.5 * (row % 2)) / count
                if abs(math.atan2(math.sin(a - math.pi / 2), math.cos(a - math.pi / 2))) < 0.2 and h > 0.05:
                    continue
                m.dome((math.sin(a) * r, h, math.cos(a) * r), 0.0054, "iron", (math.sin(a), 0, math.cos(a)))
        ring(m, (0, 0.024, 0), radius_at(0.023), 0.003, "iron", 48, 6)
        ring(m, (0, 0.132, 0), radius_at(0.132) , 0.003, "iron", 48, 6)
        turned(m, [(0.056, 0.154), (0.058, 0.162), (0.045, 0.172), (0.022, 0.18), (0, 0.182)], "iron", 36)
        turned(m, [(0.006, 0.18), (0.008, 0.19), (0.017, 0.197), (0.017, 0.205), (0.008, 0.212), (0, 0.213)], "bronze", 20)
        # spout to the right, curving up
        m.tube(curve([(0.098, 0.066, 0), (0.14, 0.085, 0), (0.158, 0.125, 0), (0.183, 0.148, 0)], 6), [0.026 - 0.015 * i / 18 for i in range(19)], "iron", 14)
        ring(m, (0.183, 0.148, 0), 0.0105, 0.003, "iron", 16, 6, "xy")
        for s in (-1, 1):
            m.ball((s * 0.09, 0.132, 0), (0.015, 0.018, 0.012), "iron", 12, 8)
            ring(m, (s * 0.092, 0.15, 0), 0.012, 0.004, "iron", 16, 6, "xy")
        m.tube(curve([(-0.092, 0.152, 0), (-0.104, 0.205, 0), (-0.066, 0.262, 0), (0, 0.278, 0), (0.066, 0.262, 0), (0.104, 0.205, 0), (0.092, 0.152, 0)], 6), 0.0085, "iron", 10, flat=1.5)
        m.tube(curve([(-0.052, 0.269, 0), (0, 0.279, 0), (0.052, 0.269, 0)], 6), 0.0108, "jute", 10)


def incense_burner(m):
    """A three-legged bronze burner with a pierced lid, a lion knob and sticks that smoulder."""
    puck(m, 0.13, 0.018, "black_lacquer")
    y = 0.018
    for i in range(3):
        a = TAU * i / 3
        d = Vector((math.sin(a), 0, math.cos(a)))
        m.tube(curve([d * 0.062 + Vector((0, y + 0.07, 0)), d * 0.092 + Vector((0, y + 0.042, 0)), d * 0.084 + Vector((0, y + 0.012, 0)), d * 0.092 + Vector((0, y + 0.006, 0))], 5),
               [0.021, 0.02, 0.018, 0.016, 0.014, 0.012, 0.012, 0.012, 0.011, 0.011, 0.01, 0.01, 0.012, 0.013, 0.013, 0.012], "bronze", 10)
    turned(m, [(0, 0.04), (0.06, 0.043), (0.096, 0.065), (0.102, 0.092), (0.09, 0.12), (0.082, 0.128), (0.096, 0.14), (0.096, 0.148), (0.078, 0.148)], "bronze", 44, centre=(0, y, 0))
    ring(m, (0, y + 0.092, 0), 0.1025, 0.004, "gold", 48, 6)
    ring(m, (0, y + 0.146, 0), 0.094, 0.0035, "gold", 48, 6)
    for i in range(12):
        a = TAU * i / 12
        stud(m, (math.sin(a) * 0.099, y + 0.108, math.cos(a) * 0.099), 0.0055, "gold", 1.0)
    for s in (-1, 1):
        m.tube(curve([(s * 0.09, y + 0.142, 0), (s * 0.128, y + 0.165, 0), (s * 0.13, y + 0.196, 0), (s * 0.104, y + 0.2, 0), (s * 0.094, y + 0.15, 0)], 5), 0.0085, "bronze", 8, flat=1.4)
    turned(m, [(0.08, 0.146), (0.082, 0.156), (0.066, 0.176), (0.036, 0.192), (0, 0.196)], "bronze", 40, centre=(0, y, 0))
    for row, (h, r, n) in enumerate(((0.168, 0.0735, 12), (0.183, 0.056, 9))):
        for i in range(n):
            a = TAU * (i + row * 0.5) / n
            m.dome((math.sin(a) * r, y + h - 0.001, math.cos(a) * r), 0.0078, "ink", (math.sin(a) * 0.6, 0.8, math.cos(a) * 0.6), 6, 0.4)
    # the guardian lion on the lid
    top = y + 0.196
    m.ball((0, top + 0.014, -0.004), (0.019, 0.017, 0.024), "gold", 14, 10)
    m.ball((0, top + 0.036, 0.012), (0.016, 0.016, 0.015), "gold", 14, 10)
    for i in range(9):
        a = -2.0 + i * 0.5
        m.ball((math.sin(a) * 0.015, top + 0.036 + math.cos(a) * 0.015, 0.005), (0.007, 0.007, 0.007), "bronze", 8, 6)
    for s in (-1, 1):
        m.ball((s * 0.012, top + 0.006, 0.014), (0.0065, 0.008, 0.01), "gold", 8, 6)
    m.tube(curve([(0, top + 0.02, -0.026), (0, top + 0.042, -0.032), (0.006, top + 0.048, -0.022)], 4), 0.005, "gold", 6)
    # two sticks in a little tray at the front, their tips alight
    m.box((0, y + 0.008, 0.108), (0.05, 0.014, 0.026), "wood", 0.004)
    for k, x in enumerate((-0.012, 0.012)):
        tip = (x * 1.8, y + 0.13 - k * 0.018, 0.12)
        m.tube([(x, y + 0.012, 0.108), tip], 0.0022, "clay", 6)
        m.ball(tip, (0.0032, 0.0045, 0.0032), "flame", 8, 6)


def koinobori(m):
    """A pole with the wind wheel and three carp flying from it."""
    px = -0.14
    turned(m, [(0, 0), (0.075, 0), (0.08, 0.012), (0.045, 0.028), (0.016, 0.04), (0, 0.041)], "wood_dark", 32, centre=(px, 0, 0))
    m.tube([(px, 0.01, 0), (px, 0.52, 0)], 0.0075, "wood_pale", 12)
    m.ball((px, 0.542, 0), (0.016, 0.016, 0.016), "gold", 16, 12)
    for i in range(8):                                            # the arrow wheel under the ball
        a = TAU * i / 8
        end = Vector((px + math.cos(a) * 0.036, 0.52 + math.sin(a) * 0.036, 0.012))
        m.tube([(px, 0.52, 0.012), end], 0.0022, "gold", 6)
        m.ball(end, (0.0065, 0.0065, 0.003), ("cloth_red", "cloth_white")[i % 2], 10, 6)
    stud(m, (px, 0.52, 0.015), 0.008, "gold", 1.0)

    def carp(y, length, fat, tile, wave):
        def fn(u, v):
            a = u * TAU
            r = fat * (1.0 - 0.62 * v ** 1.6) * (0.86 + 0.14 * math.sin(math.pi * min(1.0, v * 3)))
            x = px + 0.024 + length * v
            yy = y + math.sin(v * 5.2 + wave) * 0.014 * v - 0.035 * v * v
            zz = math.sin(v * 4.0 + wave * 2) * 0.016 * v
            return Vector((x, yy + math.cos(a) * r, zz + math.sin(a) * r * 0.72))

        def uv(p, u, v):
            return (v, u)

        m.surf(fn, 24, 20, tile, uv)
        m.surf(lambda u, v: fn(u, v) * 1.0, 12, 10, "ink", flip=True)
        mouth = [fn(i / 24, 0) for i in range(24)]
        m.tube(mouth, 0.0042, "gold", 6, closed=True)
        tail = fn(0.25, 1.0).lerp(fn(0.75, 1.0), 0.5)
        h = fat * (1 - 0.62)
        with m.at(tail):
            m.plate([(-0.006, h), (0.05, h * 2.2), (0.034, h * 0.2), (0.052, -h * 1.9), (-0.006, -h)], 0.003, tile, bevel=0.0008)
        for s in (-1, 1):
            top = fn(0.0 if s > 0 else 0.5, 0.36)
            with m.at(top):
                m.plate([(-0.022, 0), (0.014, s * 0.028), (0.028, s * 0.008), (0.012, -s * 0.004)], 0.0025, tile, bevel=0.0008)
        rope(m, [(px, y + fat, 0), (px + 0.012, y + fat * 0.6, 0), fn(0, 0)], 0.0016, "white")
        rope(m, [(px, y - fat, 0), (px + 0.012, y - fat * 0.6, 0), fn(0.5, 0)], 0.0016, "white")

    carp(0.45, 0.33, 0.038, "koi_black", 0.4)
    carp(0.335, 0.285, 0.033, "koi_red", 2.3)
    carp(0.235, 0.235, 0.028, "koi_blue", 4.1)


def lantern(m):
    """A ribbed paper lantern with black rims, hung on a small post."""
    stand(m, 0.18, 0.12, 0.028, "black_lacquer")
    y, h = 0.072, 0.21

    def ribs(a, yy, r):
        k = (yy - 0.0) / h * 11
        return r * (1.0 + 0.03 * math.sin(math.pi * (k % 1.0)) - 0.012)

    profile = []
    for i in range(67):
        t = i / 66
        profile.append((0.062 + 0.04 * math.sin(math.pi * t) ** 0.6, t * h))
    with m.at((0, y, 0)):
        m.lathe(profile, "lantern", 44, rmod=ribs, uv=lambda p, u, v: (mirror(u * 2), 1 - p.y / h))
    for yy, up in ((y - 0.024, 1), (y + h, -1)):
        turned(m, [(0, 0), (0.06, 0.0), (0.066, 0.006), (0.066, 0.02), (0.06, 0.025), (0, 0.025)], "black_lacquer", 36, 1, centre=(0, yy, 0))
        ring(m, (0, yy + 0.012, 0), 0.0665, 0.002, "gold", 40, 6)
    m.tube(curve([(-0.055, y + h + 0.022, 0), (-0.03, y + h + 0.062, 0), (0, y + h + 0.075, 0), (0.03, y + h + 0.062, 0), (0.055, y + h + 0.022, 0)], 6), 0.0035, "iron", 8)
    ring(m, (0, y + h + 0.087, 0), 0.012, 0.003, "iron", 16, 6, "xy")
    m.tube([(0, 0.026, 0), (0, y - 0.02, 0)], 0.008, "black_lacquer", 8)
    tassel(m, (0, y - 0.022, 0.06), 0.044, "cloth_red", 0.01, 12)


def paddle(m):
    """A battledore with a padded figure on its face, and the feathered shuttlecock beside it."""
    stand(m, 0.24, 0.09, 0.028, "wood_dark")
    outline = [(-0.015, 0.0), (0.015, 0.0), (0.017, 0.012), (0.012, 0.018), (0.014, 0.09), (0.03, 0.112), (0.066, 0.14), (0.08, 0.21), (0.09, 0.335), (0.084, 0.35),
               (-0.084, 0.35), (-0.09, 0.335), (-0.08, 0.21), (-0.066, 0.14), (-0.03, 0.112), (-0.014, 0.09), (-0.012, 0.018), (-0.017, 0.012)]
    with m.at((-0.02, 0.03, -0.012), rx=-5):
        m.plate(outline, 0.022, "hagoita", "wood_pale", 0.005, frame=(-0.092, 0.092, 0.015, 0.355), back="wood_pale")
        for y in (0.02, 0.034, 0.048, 0.062, 0.076):
            ring(m, (0, y, 0), 0.0135, 0.0032, "cloth_red", 20, 6, "xz", 0.95)
        # the raised parts of the collage
        planar_ = lambda p, u, v: ((p.x + 0.092) / 0.184, 1 - (p.y - 0.015) / 0.34)
        m.ball((0, 0.228, 0.01), (0.032, 0.039, 0.012), "hagoita", 20, 14, uv=planar_)
        for s in (-1, 1):
            for k, (x, y, r) in enumerate(((0.043, 0.292, 0.012), (0.053, 0.268, 0.009))):
                if s < 0 or k == 0:
                    for i in range(5):
                        a = i * TAU / 5
                        m.ball((s * x + math.cos(a) * r * 0.6, y + math.sin(a) * r * 0.6, 0.013), (r * 0.5, r * 0.5, 0.004), "cloth_pink", 8, 6)
                    stud(m, (s * x, y, 0.017), r * 0.3, "gold", 1.0)
    # shuttlecock: a black seed with five coloured feathers
    base = Vector((0.092, 0.048, 0.03))
    m.ball(base, (0.02, 0.02, 0.02), "black_lacquer", 16, 12)
    for i, tile in enumerate(("cloth_red", "cloth_white", "cloth_green", "cloth_mustard", "cloth_pink")):
        a = TAU * i / 5
        d = Vector((math.sin(a) * 0.036, 0.085, math.cos(a) * 0.036))
        m.tube([base + Vector((0, 0.012, 0)), base + d * 0.6], 0.0018, "wood_pale", 5)

        def feather(u, v, a=a, d=d):
            c = base + d * (0.55 + 0.55 * v)
            side = Vector((math.cos(a), 0, -math.sin(a)))
            out = Vector((math.sin(a), 0, math.cos(a)))
            return c + side * (u - 0.5) * 0.034 * math.sin(math.pi * (0.1 + v * 0.85)) + out * (v * v * 0.022)

        m.surf(feather, 4, 8, tile)
        m.surf(lambda u, v, f=feather, a=a: f(u, v) - Vector((math.sin(a), 0, math.cos(a))) * 0.001, 4, 8, tile, flip=True)


BUILD = {f.__name__: f for f in (daruma, maneki_neko, tea_bowl, katana, kitsune_mask, fan, bell, omamori, kokeshi, tetsubin, incense_burner, koinobori, lantern, noh_mask, paddle)}
