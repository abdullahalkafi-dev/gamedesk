"""The bazaar's shops and stalls: Bangladeshi tin fronts on one side, Japanese wooden fronts on the other."""
import math
from mathutils import Vector

from bangla_common import sign_uv as SIGN
from bangla_lib import Asset, TAU
from bangla_common import ART_BOARDS
import bangla_parts as P
from bangla_houses import kolshi, bench
from bangla_village import sides, jar, chula

#          style, width, walls / accent,  awning colours,          goods,      sign,           enterable
SHOPS = {
    "tea_bn": ("bd", 5.0, "tin_green", ("p:red", "p:white"), "tea", "tea_bn", False),
    "fuchka": ("stall", 3.2, "tin_red", ("p:yellow", "p:red"), "fuchka", "fuchka", False),
    "jilapi": ("stall", 3.2, "tin_blue", ("p:orange", "p:white"), "jilapi", "jilapi", False),
    "fabric": ("bd", 5.4, "tin_blue", ("p:magenta", "p:yellow"), "fabric", "fabric", False),
    "toys": ("bd", 4.6, "tin_red", ("p:sky", "p:white"), "toys", "toys", False),
    "fruit": ("bd", 5.0, "tin_silver", ("p:green", "p:white"), "fruit", "fruit", False),
    "fish": ("bd", 5.0, "tin_blue", ("p:teal", "p:white"), "fish", "fish", False),
    "phone": ("bd", 4.4, "tin_red", ("p:pink", "p:navy"), "phone", "phone", False),
    "tailor": ("bd", 5.2, "tin_green", ("p:indigo", "p:cream"), "tailor", "tailor", True),
    "studio": ("bd", 6.0, "tin_silver", ("p:yellow", "p:dark_green"), "studio", "studio", True),
    "wardrobe": ("bd", 6.0, "tin_blue", ("p:purple", "p:pink"), "wardrobe", "wardrobe", True),
    "grocery": ("bd", 5.0, "tin_rust", ("p:maroon", "p:cream"), "grocery", "grocery", False),
    "sweets": ("bd", 5.0, "tin_silver", ("p:red", "p:yellow"), "sweets", "sweets", False),
    "ramen": ("jp", 6.2, "p:red", "noren_ramen", "ramen", "ramen", True),
    "tea_jp": ("jp", 5.0, "p:dark_green", "noren_tea", "tea_jp", "tea_jp", False),
    "kimono": ("jp", 5.4, "p:purple", "noren_tea", "kimono", "kimono", False),
    "dango": ("jp", 4.6, "p:tan", "noren_tea", "dango", "dango", False),
    "taiyaki": ("jp", 4.6, "p:brown", "noren_tea", "taiyaki", "taiyaki", False),
    "lantern_shop": ("jp", 4.8, "p:black", "noren_ramen", "lanterns", "lantern_shop", False),
    "fans": ("jp", 4.8, "p:navy", "noren_sushi", "fans", "fans", False),
    "sushi": ("jp", 5.0, "p:navy", "noren_sushi", "sushi", "sushi", False),
    "candy": ("jp", 4.8, "p:maroon", "noren_ramen", "candy", "candy", False),
    "manju": ("jp", 5.0, "p:dark_wood", "noren_tea", "manju", "manju", False),
}
CANDY = ["p:red", "p:yellow", "p:pink", "p:sky", "p:green", "p:orange", "p:white", "p:purple"]


def lantern(a, pos, mat="glow_red", s=1.0, sign=None):
    """A ribbed paper lantern hanging from its top."""
    with a.push(pos, 0, scale=s):
        prof = [(0.07, -0.42), (0.13, -0.38), (0.165, -0.28), (0.175, -0.2), (0.165, -0.12), (0.13, -0.04), (0.07, 0.0)]
        a.lathe(prof, mat, 14)
        for r, z in prof[2:-2] if s >= 1.0 else ():  # ribs only show on the large ones
            a.tube([(math.cos(i / 14 * TAU) * r * 1.02, math.sin(i / 14 * TAU) * r * 1.02, z) for i in range(15)], 0.004, "p:black", 3, False)
        a.lathe([(0.075, -0.005), (0.075, 0.035), (0, 0.04)], "p:black", 14)
        a.lathe([(0, -0.465), (0.075, -0.46), (0.075, -0.42)], "p:black", 14)
        a.tube([(0, 0, 0.04), (0, 0, 0.16)], 0.004, "p:black", 3)
        if sign:
            a.quad((-0.07, -0.186, -0.32), (0.07, -0.186, -0.32), (0.07, -0.186, -0.09), (-0.07, -0.186, -0.09), "signs", 0, SIGN(sign))


def sign_board(a, name, x, y, z, width, frame="wood_dark"):
    if name in ART_BOARDS:  # painted picture boards are taller, so they stand a little higher
        width = min(width, 2.5)
        h = width / 2
        z += (h - width * 120 / 448) / 2
        a.box((x, y + 0.04, z), (width + 0.14, 0.06, h + 0.14), frame, 0.015)
        a.quad((x - width / 2, y, z - h / 2), (x + width / 2, y, z - h / 2), (x + width / 2, y, z + h / 2), (x - width / 2, y, z + h / 2), f"board_{name}", 0,
               [(0, 0), (1, 0), (1, 1), (0, 1)])
        return
    h = width * 120 / 448
    a.box((x, y + 0.04, z), (width + 0.14, 0.06, h + 0.14), frame, 0.015)
    a.quad((x - width / 2, y, z - h / 2), (x + width / 2, y, z - h / 2), (x + width / 2, y, z + h / 2), (x - width / 2, y, z + h / 2), "signs", 0, SIGN(name))


def awning(a, w, y, z, depth, colors, drop=0.45):
    n = max(6, int(w / 0.32))
    for i in range(n):
        x0, x1 = -w / 2 + w * i / n, -w / 2 + w * (i + 1) / n
        mat = colors[i % 2]
        mid = (y - depth * 0.5, z - drop * 0.42)
        a.card((x0, mid[0], mid[1]), (x1, mid[0], mid[1]), (x1, y, z), (x0, y, z), mat)
        a.card((x0, y - depth, z - drop), (x1, y - depth, z - drop), (x1, mid[0], mid[1]), (x0, mid[0], mid[1]), mat)
        xm = (x0 + x1) / 2
        a.face([(x0, y - depth, z - drop - 0.12), (xm, y - depth, z - drop - 0.21), (x1, y - depth, z - drop - 0.12), (x1, y - depth, z - drop), (x0, y - depth, z - drop)], mat)
        a.face([(x0, y - depth, z - drop), (x1, y - depth, z - drop), (x1, y - depth, z - drop - 0.12), (xm, y - depth, z - drop - 0.21), (x0, y - depth, z - drop - 0.12)], mat)
    a.tube([(-w / 2, y - depth, z - drop), (w / 2, y - depth, z - drop)], 0.02, "p:iron", 6)
    for x in (-w / 2 + 0.05, w / 2 - 0.05):
        a.tube([(x, y - depth, z - drop), (x, y, z - 0.75)], 0.018, "p:iron", 6)


def shelves(a, x0, x1, y, z0, items, levels=3, gap=0.46):
    for k in range(levels):
        z = z0 + k * gap
        a.box(((x0 + x1) / 2, y, z), (x1 - x0, 0.3, 0.035), "wood")
        n = max(1, int((x1 - x0 - 0.1) / 0.24))
        for i in range(n):
            items(a, x0 + 0.17 + i * (x1 - x0 - 0.34) / max(1, n - 1), y - 0.02, z + 0.018, i + k * 7)


def tins(a, x, y, z, i):
    mat = CANDY[i % len(CANDY)]
    if i % 3 == 0:
        a.lathe([(0, 0), (0.085, 0), (0.085, 0.2), (0.05, 0.22), (0, 0.22)], mat, 10, (x, y, z))
        a.lathe([(0.087, 0.06), (0.087, 0.14)], "p:white", 10, (x, y, z))
    else:
        h = 0.18 + (i % 4) * 0.035
        a.box((x, y, z + h / 2), (0.19, 0.17, h), mat, 0.012)
        a.box((x, y - 0.088, z + h / 2), (0.13, 0.004, h * 0.45), "p:cream", 0)


def rolls(a, x, y, z, i):
    mat = ["p:magenta", "p:teal", "p:orange", "p:indigo", "p:green", "p:maroon", "p:yellow", "p:sky"][i % 8]
    for k in range(2):
        a.pole((x - 0.1, y - 0.05 + k * 0.11, z + 0.07), (x + 0.1, y - 0.05 + k * 0.11, z + 0.07), 0.065, mat, 10)
    a.pole((x, y, z + 0.17), (x, y + 0.001, z + 0.3), 0.055, mat, 10)


def toys(a, x, y, z, i):
    mat, other = CANDY[i % 8], CANDY[(i + 3) % 8]
    if i % 3 == 0:  # spinning top
        a.lathe([(0, 0), (0.02, 0.03), (0.085, 0.11), (0.07, 0.15), (0.015, 0.165), (0.012, 0.21), (0, 0.212)], mat, 12, (x, y, z))
        a.lathe([(0.087, 0.11), (0.083, 0.13)], other, 12, (x, y, z))
    elif i % 3 == 1:  # doll
        a.lathe([(0, 0), (0.075, 0), (0.035, 0.13), (0, 0.14)], mat, 10, (x, y, z))
        a.ball((x, y, z + 0.17), 0.045, "p:tan", 8)
        a.ball((x, y + 0.012, z + 0.195), 0.042, "p:black", 8, 0.7)
    else:
        a.ball((x, y, z + 0.08), 0.08, mat, 12)
        a.lathe([(0.081, -0.012), (0.081, 0.012)], other, 12, (x, y, z + 0.08))


def pile(a, x, y, z, mat, radius, rows=4, long=False):
    for k in range(rows):
        n = rows - k
        for i in range(n):
            for j in range(n):
                p = (x + (i - (n - 1) / 2) * radius * 1.9, y + (j - (n - 1) / 2) * radius * 1.8, z + radius * 0.8 + k * radius * 1.45)
                a.ball(p, radius, mat, 8, 0.75 if long else 0.95)


def crate(a, x, y, z, w=0.62, d=0.5):
    a.box((x, y, z + 0.03), (w, d, 0.04), "wood")
    for dz in (0.09, 0.19):
        for dy in (-d / 2, d / 2):
            a.box((x, y + dy, z + dz), (w, 0.025, 0.06), "wood_light", 0.004)
        for dx in (-w / 2, w / 2):
            a.box((x + dx, y, z + dz), (0.025, d, 0.06), "wood_light", 0.004)


def counter(a, w, y, front="wood", top="wood_light", height=0.92):
    a.box((0, y, height / 2), (w - 0.3, 0.5, height - 0.06), front, col=True)
    a.box((0, y - 0.03, height), (w - 0.16, 0.64, 0.06), top, 0.012)
    for i in range(int((w - 0.3) / 0.5) + 1):
        x = -(w - 0.3) / 2 + i * (w - 0.3) / int((w - 0.3) / 0.5)
        a.box((x, y - 0.26, height / 2), (0.05, 0.02, height - 0.1), "wood_dark", 0.005)


def mannequin(a, x, y, z, robe, sash):
    with a.push((x, y, z)):
        a.pole((0, 0, 0), (0, 0, 0.35), 0.025, "p:iron", 6)
        a.lathe([(0.16, 0), (0.17, 0.02), (0.03, 0.04)], "wood_dark", 12)
        a.lathe([(0, 0.25), (0.23, 0.25), (0.17, 0.62), (0.15, 0.95), (0.19, 1.22), (0.17, 1.38), (0.05, 1.46), (0, 1.46)], robe, 16, scale=(1, 0.65))
        a.lathe([(0.158, 0.9), (0.163, 1.08)], sash, 16, scale=(1.04, 0.7))
        a.box((0, 0, 1.3), (0.78, 0.08, 0.2), robe, 0.03)
        for s in (-1, 1):
            a.cloth((s * 0.22, -0.05, 1.36), (s * 0.42, -0.05, 1.36), 0.55, robe, 0.5, 0.02, 4, 3)
        a.tube([(0.02, -0.1, 1.44), (-0.09, -0.13, 1.12)], 0.02, sash, 6)
        a.ball((0, 0, 1.62), 0.11, "p:cream", 12)


def goods(a, kind, w, front, back):
    """What a shop sells, laid out on its counter at y = front and the shelves at y = back."""
    top = 0.95
    wide = w - 0.6
    xs = lambda n: [-wide / 2 + wide * (i + 0.5) / n for i in range(n)]
    if kind == "tea":
        for i in range(6):
            jar(a, (-wide / 2 + 0.15 + i * 0.26, front, top), [("p:puri", "p:red"), ("p:fried", "p:steel"), ("p:cream", "p:green")][i % 3])
        chula(a, (wide / 2 - 0.7, back - 0.6, 0))
        with a.push((wide / 2 - 0.5, front, top)):
            a.lathe([(0, 0), (0.13, 0), (0.16, 0.06), (0.14, 0.19), (0.07, 0.23), (0.02, 0.27), (0, 0.272)], "p:steel", 16)
            a.tube([(0.12, 0, 0.07), (0.22, 0, 0.14), (0.26, 0, 0.24)], 0.018, "p:steel", 8, taper=0.6)
        for i in range(8):
            p = (0.05 + (i % 4) * 0.1, front - 0.12 + (i // 4) * 0.1, top)
            a.lathe([(0.026, 0), (0.035, 0.09)], "p:glass", 8, p)
            a.lathe([(0.032, 0.065), (0, 0.067)], "p:tea", 8, p)
        shelves(a, -wide / 2, 0.4, back, 1.05, tins, 2)
    elif kind == "fuchka":
        a.box((-0.45, front, top + 0.25), (1.1, 0.42, 0.5), "p:glass", 0.02)
        for i in range(70):
            a.ball((-0.95 + a.rng.random(), front + a.rng.uniform(-0.14, 0.14), top + 0.53 + a.rng.random() * 0.1 * (i % 3)), 0.042, "p:puri", 8, 0.8)
        for x, mat in ((0.45, "p:clay"), (0.8, "p:clay_dark")):
            kolshi(a, (x, front, top), 0.7, mat)
        for i in range(5):
            p = (0.3 + i * 0.18, front - 0.18, top)
            a.lathe([(0, 0), (0.05, 0), (0.075, 0.035), (0.065, 0.037), (0.04, 0.008), (0, 0.008)], "p:steel", 10, p)
    elif kind == "jilapi":
        a.lathe([(0, 0), (0.25, 0.03), (0.42, 0.13), (0.45, 0.14), (0.38, 0.14), (0.2, 0.06), (0, 0.04)], "p:soot", 18, (-0.5, front, top))
        a.lathe([(0.34, 0.1), (0, 0.11)], "p:fried", 18, (-0.5, front, top))
        def coil(x, y, z):
            a.tube([(x + math.cos(t * 0.9) * (0.012 + t * 0.005), y + math.sin(t * 0.9) * (0.012 + t * 0.005), z) for t in range(14)], 0.009, "p:fried", 5, False)
        for i in range(5):
            coil(-0.62 + (i % 3) * 0.14, front - 0.1 + (i // 3) * 0.18, top + 0.13)
        a.box((0.55, front, top + 0.02), (0.8, 0.45, 0.03), "p:steel")
        for i in range(20):
            coil(0.25 + (i % 5) * 0.15, front - 0.13 + (i // 5) * 0.09, top + 0.05 + (i // 10) * 0.025)
    elif kind == "fabric":
        shelves(a, -wide / 2, wide / 2, back, 0.55, rolls, 4, 0.4)
        for i, x in enumerate(xs(5)):
            a.box((x, front, top + 0.04), (0.5, 0.36, 0.08), ["p:red", "p:sky", "p:yellow", "p:green", "p:pink"][i], 0.025)
        for i, x in enumerate(xs(4)):
            a.cloth((x - 0.28, front - 0.42, 2.45), (x + 0.28, front - 0.42, 2.45), 0.95 - (i % 2) * 0.2, ["jamdani", "p:teal", "gamcha", "jamdani"][i], 2, 0.03, 8, 4)
    elif kind == "toys":
        shelves(a, -wide / 2, wide / 2, back, 0.7, toys, 3)
        for i, x in enumerate(xs(int(wide / 0.24))):
            toys(a, x, front, top, i + 1)
        for i, x in enumerate((-wide / 2 + 0.3, wide / 2 - 0.3)):  # kites
            a.card((x, front - 0.34, 1.75), (x + 0.28, front - 0.34, 2.05), (x, front - 0.34, 2.35), (x - 0.28, front - 0.34, 2.05), CANDY[i * 2], cell=0)
            a.tube([(x, front - 0.35, 1.75), (x + 0.06, front - 0.35, 1.5), (x - 0.04, front - 0.35, 1.3)], 0.006, CANDY[i * 2 + 1], 3)
    elif kind == "fruit":
        for i, x in enumerate(xs(5)):
            crate(a, x, front, top)
            mat, r = [("p:mango", 0.065), ("p:apple", 0.055), ("p:melon", 0.13), ("p:banana", 0.05), ("p:orange", 0.055)][i]
            pile(a, x, front, top + 0.05, mat, r, 2 if r > 0.1 else 4, i == 0)
        for x in (-wide / 2 + 0.4, 0, wide / 2 - 0.4):
            crate(a, x, front - 0.6, 0.0)
            pile(a, x, front - 0.6, 0.05, "p:melon" if x else "p:mango", 0.12 if x else 0.07, 2 if x else 4)
    elif kind == "fish":
        a.box((0, front - 0.05, top + 0.02), (wide, 0.6, 0.04), "p:steel")
        for i in range(int(wide / 0.17) * 2):
            x = -wide / 2 + 0.14 + (i % int(wide / 0.17)) * 0.17
            y = front - 0.19 + (i // int(wide / 0.17)) * 0.28
            a.box((x, y, top + 0.05), (0.14, 0.26, 0.015), "p:leaf", 0.004)
            a.tube([(x, y - 0.14, top + 0.09), (x, y - 0.04, top + 0.095), (x, y + 0.08, top + 0.085), (x, y + 0.11, top + 0.085)], 0.033, "p:fish", 8, taper=0.45)
            a.face([(x, y + 0.11, top + 0.085), (x + 0.05, y + 0.17, top + 0.09), (x - 0.05, y + 0.17, top + 0.09)], "p:grey")
        for x in (-wide / 2 + 0.4, wide / 2 - 0.4):
            a.lathe([(0, 0), (0.28, 0.01), (0.34, 0.24), (0.31, 0.24), (0.26, 0.05), (0, 0.04)], "p:steel", 18, (x, front - 0.65, 0))
            a.lathe([(0.29, 0.18), (0, 0.19)], "p:water", 18, (x, front - 0.65, 0))
    elif kind == "phone":
        shelves(a, -wide / 2, wide / 2, back, 0.9, tins, 3)
        a.box((0, front, top + 0.16), (wide, 0.4, 0.3), "p:glass", 0.02)
        for i in range(int(wide / 0.16)):
            x = -wide / 2 + 0.11 + i * 0.16
            a.box((x, front - 0.21, top + 0.12), (0.075, 0.012, 0.15), "p:black", 0.006)
            a.box((x, front - 0.218, top + 0.125), (0.062, 0.004, 0.12), ["p:sky", "p:purple", "p:teal"][i % 3], 0)
        a.box((-wide / 2 + 0.25, back - 0.17, 2.35), (0.35, 0.03, 0.45), "glow_window", 0.008)
    elif kind == "grocery":
        shelves(a, -wide / 2, wide / 2, back, 0.6, tins, 4, 0.42)
        for i, x in enumerate(xs(5)):
            a.lathe([(0, 0), (0.2, 0), (0.23, 0.18), (0.21, 0.34), (0.24, 0.37), (0.2, 0.36)], "p:jute", 14, (x, front - 0.65, 0))
            a.lathe([(0.2, 0.32), (0, 0.45)], ["p:rice", "p:paddy", "p:red", "p:mango", "p:brown"][i], 14, (x, front - 0.65, 0))
        for i in range(3):
            jar(a, (-wide / 2 + 0.2 + i * 0.28, front, top), [("p:red", "p:steel"), ("p:yellow", "p:red"), ("p:brown", "p:green")][i])
    elif kind == "sweets":
        a.box((0, front, top + 0.2), (wide, 0.44, 0.38), "p:glass", 0.02)
        for i, x in enumerate(xs(5)):
            a.box((x, front - 0.02, top + 0.41), (wide / 5 - 0.06, 0.36, 0.02), "p:steel")
            mat, r = [("p:white", 0.042), ("p:fried", 0.04), ("p:cream", 0.038), ("p:brown", 0.036), ("p:yellow", 0.04)][i]
            pile(a, x, front - 0.02, top + 0.42, mat, r, 3)
        shelves(a, -wide / 2, wide / 2, back, 1.2, tins, 2)
    elif kind in ("tea_jp", "dango", "taiyaki", "manju", "sushi"):
        for i, x in enumerate(xs(5 if kind != "tea_jp" else 4)):
            a.box((x, front - 0.04, top + 0.03), (0.42, 0.3, 0.035), "wood_dark")
            for k in range(3):
                p = (x - 0.12 + k * 0.12, front - 0.04, top + 0.09)
                if kind == "dango":
                    a.pole((p[0], p[1] - 0.14, p[2]), (p[0], p[1] + 0.16, p[2]), 0.006, "wood_light", 4)
                    for m, mat in enumerate(("p:pink", "p:white", "p:leaf")):
                        a.ball((p[0], p[1] - 0.09 + m * 0.07, p[2]), 0.034, mat, 8)
                elif kind == "taiyaki":
                    a.ball((p[0], p[1] - 0.02, p[2] - 0.01), 0.06, "p:fried", 10, 0.5)
                    a.face([(p[0], p[1] + 0.03, p[2] - 0.01), (p[0] + 0.05, p[1] + 0.11, p[2]), (p[0] - 0.05, p[1] + 0.11, p[2])], "p:fried")
                elif kind == "sushi":
                    a.box((p[0], p[1], p[2] - 0.02), (0.075, 0.13, 0.05), "p:rice", 0.02)
                    a.box((p[0], p[1], p[2] + 0.015), (0.082, 0.14, 0.025), ["p:orange", "p:red", "p:yellow"][(i + k) % 3], 0.01)
                elif kind == "manju":
                    a.ball((p[0], p[1], p[2] - 0.01), 0.052, ["p:cream", "p:brown", "p:white"][i % 3], 10, 0.65)
                else:
                    a.lathe([(0, 0), (0.03, 0), (0.045, 0.06), (0.038, 0.06), (0.025, 0.01), (0, 0.01)], "p:mint", 10, (p[0], p[1], top + 0.05))
        shelves(a, -wide / 2, wide / 2, back, 1.15, tins, 2)
    elif kind == "lanterns":
        for i, x in enumerate(xs(6)):
            lantern(a, (x, back - 0.15, 2.35), ["glow_red", "glow_paper"][i % 2], 0.95)
            lantern(a, (x, back - 0.15, 1.75), ["glow_paper", "glow_red"][i % 2], 0.8)
        for i, x in enumerate(xs(4)):
            lantern(a, (x, front, top + 0.43), ["glow_red", "glow_paper"][i % 2], 0.85, "lantern_fest" if i % 2 == 0 else None)
    elif kind == "fans":
        for k in range(3):
            for i, x in enumerate(xs(5)):
                z = 1.05 + k * 0.52
                for m in range(9):
                    t0, t1 = 0.35 + m * 0.27, 0.35 + (m + 1) * 0.27
                    pt = lambda t: (x + math.cos(t) * 0.24, back - 0.17, z + math.sin(t) * 0.24)
                    a.face([(x, back - 0.17, z), pt(t0), pt(t1)], CANDY[(i + k * 3) % 8] if m % 3 else "p:white")
        for i, x in enumerate((-wide / 2 + 0.35, wide / 2 - 0.35)):  # paper umbrellas
            with a.push((x, front - 0.55, 0), 0, 0.15):
                a.pole((0, 0, 0), (0, 0, 1.5), 0.016, "bamboo", 6)
                a.lathe([(0.6, 1.22), (0.34, 1.4), (0, 1.52)], "p:vermilion" if i else "p:purple", 20)
                a.lathe([(0, 1.5), (0.34, 1.385), (0.6, 1.205)], "p:cream", 20)
    elif kind == "kimono":
        for i, x in enumerate(xs(3)):
            mannequin(a, x, back - 0.35, 0.0, ["p:pink", "p:indigo", "p:mint"][i], ["p:yellow", "p:red", "p:purple"][i])
        for i, x in enumerate(xs(4)):
            a.box((x, front, top + 0.05), (0.56, 0.36, 0.08), ["p:red", "p:sky", "p:purple", "p:cream"][i], 0.02)
            a.box((x, front, top + 0.095), (0.08, 0.37, 0.012), "p:brass")
    elif kind == "candy":
        shelves(a, -wide / 2, wide / 2, back, 0.7, toys, 3)
        for i, x in enumerate(xs(int(wide / 0.24))):
            jar(a, (x, front, top), (CANDY[i % 8], CANDY[(i + 2) % 8]))


def bangla_shop(a, w, wall, colors, kind, sign, enterable):
    d = 5.0 if enterable else 3.4
    y0, y1, h = -d / 2, d / 2, 3.0
    a.box((0, -0.25, 0.04), (w + 0.2, d + 0.7, 0.08), "concrete", 0.02)
    holes = {"right": [((d / 2) - 0.5, (d / 2) + 0.5, 1.1, 2.0)] if enterable else [], "back": []}
    for (start, end, yaw), side in zip(sides(w, d)[1:], ("right", "back", "left")):
        P.wall(a, start, end, 0.08, h, wall, "bera" if enterable else wall, holes.get(side, []), 0.1, side != "front")
    for x in (-w / 2, w / 2):
        a.box((x, y0, h / 2), (0.14, 0.14, h), "wood_dark", col=True)
    a.box((0, y0, h - 0.06), (w, 0.14, 0.16), "wood_dark")
    P.shed_roof(a, -w / 2 - 0.2, w / 2 + 0.2, y0 - 0.15, y1 + 0.25, h + 0.3, h + 0.02, "tin_rust" if wall != "tin_rust" else "tin_silver", None)
    sign_board(a, sign, 0, y0 - 0.2, h + 0.5, min(3.6, w - 0.4))
    for x in (-w / 2 + 0.3, w / 2 - 0.3):
        a.pole((x, y0 - 0.12, h), (x, y0 - 0.12, h + 0.45), 0.02, "p:iron", 6)
    awning(a, w - 0.1, y0 - 0.02, h - 0.03, 1.15, colors, 0.42)
    a.box((0, y0 + 0.4, h - 0.22), (w * 0.55, 0.07, 0.045), "glow_bulb")
    a.light((0, y0 - 0.2, h - 0.35), energy=1.2, reach=6.0, outdoor=True)
    if not enterable:
        if kind in ("fish", "fruit", "grocery"):
            counter(a, w, y0 + 0.55, "wood_dark", "wood")
        else:
            counter(a, w, y0 + 0.55, "wood_blue" if wall != "tin_blue" else "wood_green")
        goods(a, kind, w, y0 + 0.52, y1 - 0.25)
        return
    for x0, x1 in ((-w / 2, -1.1), (1.1, w / 2)):  # half walls beside the entrance, with a shop window
        span = x1 - x0
        P.wall(a, (x0, y0), (x1, y0), 0.08, 2.75, wall, "bera", [(0.25, span - 0.25, 0.8, 2.0)], 0.1, True)
        P.window(a, ((x0 + x1) / 2, y0 - 0.05, 0), 0.88, span - 0.5, 1.2, swing=False, grill="p:iron")
    P.door_frame(a, (0, y0, 0), 0.08, 2.1, 2.25)
    a.ramp((0, y0 - 0.55, 0.0), (0, y0 - 0.25, 0.08), 2.0)
    a.collider((0, -0.25, 0.04), (w + 0.2, d + 0.1, 0.08))
    interior(a, kind, w, d)


def interior(a, kind, w, d):
    back, left, right, z = d / 2 - 0.25, -w / 2 + 0.45, w / 2 - 0.45, 0.08
    a.light((0, 0.6, 2.6), (1.0, 0.85, 0.65), 1.2, 5.5)
    a.ball((0, 0.6, 2.75), 0.07, "glow_bulb")
    a.tube([(0, 0.6, 2.8), (0, 0.6, 3.05)], 0.006, "p:black", 4)
    if kind == "tailor":
        poster_on_wall(a, "poster_2", right + 0.34, 0.9, 1.9, -math.pi / 2)
        with a.push((left + 0.2, 0.2, z), math.pi / 2):  # sewing machine on its treadle table
            a.box((0, 0, 0.74), (1.0, 0.5, 0.05), "wood")
            for x in (-0.42, 0.42):
                a.tube([(x, -0.2, 0), (x, 0, 0.35), (x, -0.2, 0.72)], 0.02, "p:iron", 6)
                a.tube([(x, 0.2, 0), (x, 0, 0.35), (x, 0.2, 0.72)], 0.02, "p:iron", 6)
            a.box((0, 0, 0.14), (0.45, 0.3, 0.02), "p:iron")
            a.box((0.05, 0, 0.8), (0.42, 0.15, 0.06), "p:black", 0.02)
            a.box((0.22, 0, 0.93), (0.08, 0.13, 0.24), "p:black", 0.03)
            a.box((0.03, 0, 1.03), (0.42, 0.1, 0.09), "p:black", 0.035)
            a.box((-0.17, 0, 0.94), (0.06, 0.08, 0.12), "p:black", 0.02)
            a.ball((0.29, 0, 0.95), 0.07, "p:steel", 10, 0.5)
            a.cloth((-0.45, -0.26, 0.77), (0.1, -0.26, 0.77), 0.35, "p:sky", 1.5, 0.02, 8, 3)
            a.collider((0, 0, 0.4), (1.0, 0.5, 0.8))
        shelves(a, -w / 2 + 0.2, 0.2, back, 0.7, rolls, 3)
        for i in range(2):
            mannequin(a, right - i * 0.75, back - 0.3, z, ["p:white", "p:maroon"][i], ["p:brass", "p:yellow"][i])
        a.box((right, -0.2, z + 0.8), (0.7, 1.4, 0.06), "wood", col=True)
        for y in (-0.75, 0.35):
            a.box((right, y, z + 0.39), (0.6, 0.08, 0.78), "wood_dark")
        for i in range(4):
            a.box((right, -0.6 + i * 0.3, z + 0.87), (0.45, 0.26, 0.08), CANDY[i], 0.02)
    elif kind == "studio":
        poster_on_wall(a, "poster_3", -w / 2 + 0.11, -1.2, 1.8, math.pi / 2)
        for i, (x, name) in enumerate(((-w / 2 + 1.35, "art_river"), (w / 2 - 1.35, "art_peacock"))):
            a.box((x, back - 0.04, 1.85), (2.1, 0.06, 1.1), "wood_dark")
            a.quad((x - 1.0, back - 0.08, 1.35), (x + 1.0, back - 0.08, 1.35), (x + 1.0, back - 0.08, 2.35), (x - 1.0, back - 0.08, 2.35), "signs", 0, SIGN(name))
        with a.push((left + 0.45, 0.2, z), math.pi / 2 + 0.3):  # easel with a half finished panel
            for x in (-0.4, 0.4):
                a.tube([(x, 0, 0), (x * 0.3, 0.05, 1.75)], 0.022, "wood_light", 6)
            a.tube([(0, 0.6, 0), (0, 0.05, 1.7)], 0.022, "wood_light", 6)
            a.box((0, -0.02, 0.85), (0.9, 0.06, 0.04), "wood_light")
            a.box((0, 0, 1.15), (0.92, 0.03, 0.52), "p:white")
            a.quad((-0.44, -0.02, 0.91), (0.44, -0.02, 0.91), (0.44, -0.02, 1.39), (-0.44, -0.02, 1.39), "signs", 0, SIGN("art_river"))
            a.collider((0, 0.2, 0.6), (0.8, 0.5, 1.2))
        a.box((right, 0.4, z + 0.72), (0.65, 1.3, 0.05), "wood", col=True)
        for y in (-0.15, 0.95):
            a.box((right, y, z + 0.36), (0.55, 0.06, 0.72), "wood")
        for i in range(8):
            p = (right - 0.15 + (i % 2) * 0.25, -0.05 + (i // 2) * 0.28, z + 0.745)
            a.lathe([(0, 0), (0.055, 0), (0.055, 0.1)], "p:steel", 10, p)
            a.lathe([(0.052, 0.09), (0, 0.092)], CANDY[i], 10, p)
        for k in range(3):
            a.box((w / 2 - 0.2 - k * 0.07, -1.3, z + 0.35), (0.05, 1.1, 0.7), ["p:red", "p:green", "p:yellow"][k], 0.008, roll=0.14)
    elif kind == "wardrobe":
        for i, x in enumerate((-w / 2 + 0.95, -w / 2 + 2.1)):  # tall mirrors in gilt frames
            a.box((x, back - 0.05, 1.3), (0.92, 0.07, 2.1), "p:brass", 0.025)
            a.box((x, back - 0.09, 1.3), (0.76, 0.02, 1.94), "p:mirror", 0.004)
            a.ball((x, back - 0.08, 2.43), 0.08, "p:brass", 10)
        a.collider((-w / 2 + 1.5, back - 0.08, 1.2), (2.2, 0.2, 2.2))
        with a.push((w / 2 - 1.25, back - 0.3, z)):  # open wardrobe
            a.box((0, 0.22, 1.05), (1.9, 0.05, 2.1), "wood_dark")
            for x in (-0.95, 0.95):
                a.box((x, 0, 1.05), (0.06, 0.5, 2.1), "wood_dark")
            for k in (0.05, 1.75, 2.1):
                a.box((0, 0, k), (1.9, 0.5, 0.05), "wood_dark")
            a.pole((-0.92, 0, 1.68), (0.92, 0, 1.68), 0.015, "p:steel", 6)
            for i in range(12):
                x = -0.8 + i * 0.145
                a.box((x, 0, 1.53), (0.06, 0.36, 0.14), CANDY[i % 8], 0.025)
                a.box((x, 0, 1.08), (0.07, 0.3 + (i % 3) * 0.05, 0.8), CANDY[i % 8], 0.025)
            for i in range(5):
                a.lathe([(0.13, 0), (0.1, 0.02), (0.09, 0.12), (0, 0.14)], CANDY[(i + 2) % 8], 12, (-0.72 + i * 0.36, 0, 1.78))
            a.collider((0, 0, 1.05), (1.96, 0.55, 2.1))
        a.box((right, -0.4, z + 0.24), (0.55, 1.1, 0.12), "p:maroon", 0.05, col=True)
        a.box((left, -0.4, z + 0.45), (0.55, 1.2, 0.05), "wood", col=True)
        for i in range(8):
            a.ball((left + (i % 2) * 0.2 - 0.1, -0.9 + i * 0.14, z + 0.53), 0.06, CANDY[i], 8)
    elif kind == "ramen":
        poster_on_wall(a, "poster_1", -w / 2 + 0.1, 0.4, 1.75, math.pi / 2)
        a.box((0.35, 0.55, z + 0.55), (w - 1.7, 0.42, 1.0), "wood_dark", col=True)
        a.box((0.35, 0.48, z + 1.08), (w - 1.55, 0.62, 0.07), "wood_light")
        for i in range(5):
            x = -w / 2 + 1.35 + i * 0.85
            a.lathe([(0.18, 0), (0.05, 0.04), (0.035, 0.5), (0.17, 0.55), (0.17, 0.62), (0, 0.63)], "p:red", 12, (x, -0.18, z))
            a.collider((x, -0.18, z + 0.32), (0.34, 0.34, 0.63))
            a.lathe([(0, 0), (0.055, 0), (0.06, 0.02), (0.125, 0.1), (0.135, 0.115), (0.115, 0.115), (0.05, 0.035), (0, 0.035)], "p:white" if i % 2 else "p:navy", 16, (x, 0.45, z + 1.115))
            a.lathe([(0.11, 0.095), (0, 0.11)], "p:noodle", 14, (x, 0.45, z + 1.115))
            a.box((x + 0.03, 0.46, z + 1.23), (0.05, 0.05, 0.012), "p:pink", 0.005, yaw=0.5)
            a.pole((x - 0.11, 0.36, z + 1.24), (x + 0.13, 0.47, z + 1.25), 0.005, "wood_dark", 4)
        for x in (-1.6, 1.4):  # stock pots
            a.box((x, back - 0.3, z + 0.45), (0.9, 0.55, 0.9), "p:steel", 0.02, col=True)
            a.lathe([(0, 0), (0.26, 0), (0.26, 0.4), (0.29, 0.42), (0.24, 0.42), (0, 0.4)], "p:steel", 18, (x, back - 0.3, z + 0.9))
            a.ball((x, back - 0.3, z + 0.88), 0.06, "glow_red", 6, 0.5)
        for i in range(5):
            x = -1.5 + i * 0.75
            a.quad((x, back - 0.06, 1.75), (x + 0.45, back - 0.06, 1.75), (x + 0.45, back - 0.06, 2.6), (x, back - 0.06, 2.6), "signs", 0, SIGN(["banner_ramen", "banner_tea"][i % 2]))


def japanese_roof(a, w, y0, y1, z, rise, eave=0.55):
    """A low tiled gable with rows of round tiles; the ridge runs along the front."""
    x, mid = w / 2 + 0.3, (y0 + y1) / 2
    for edge, sign in ((y0 - eave, 1), (y1 + eave, -1)):
        low, high = Vector((0, edge, z - 0.05)), Vector((0, mid, z + rise))
        ring = [(-x, edge, z - 0.05), (x, edge, z - 0.05), (x, mid, z + rise), (-x, mid, z + rise)]
        if sign < 0:
            ring = [ring[1], ring[0], ring[3], ring[2]]
        a.quad(*ring, "tiles")
        a.quad(*[(p[0], p[1], p[2] - 0.05) for p in ring[::-1]], "wood_dark")
        for i in range(int(2 * x / 0.27) + 1):
            px = -x + 0.02 + i * 0.27
            a.tube([(px, edge - sign * 0.02, z - 0.03), (px, edge * 0.5 + mid * 0.5, (z + z + rise) / 2 - 0.01), (px, mid, z + rise + 0.02)], 0.052, "tiles", 7)
            a.ball((px, edge - sign * 0.035, z - 0.03), 0.058, "p:black", 8, 1.0)
        a.box((0, edge + sign * 0.02, z - 0.1), (2 * x, 0.05, 0.1), "wood_dark")
    for k in range(3):
        a.tube([(-x - 0.05, mid, z + rise + 0.05 + k * 0.07), (x + 0.05, mid, z + rise + 0.05 + k * 0.07)], 0.08 - k * 0.012, "tiles" if k < 2 else "p:black", 8)
    for s in (-1, 1):
        a.box((s * (x + 0.06), mid, z + rise + 0.15), (0.12, 0.2, 0.3), "p:black", 0.04)
        for gy0, gy1 in ((y0, mid), (mid, y1)):
            top = lambda yy: z + rise * (1 - abs(yy - mid) / (mid - y0 + eave)) - 0.08
            ring = [(s * w / 2, gy0, z), (s * w / 2, gy1, z), (s * w / 2, gy1, top(gy1)), (s * w / 2, gy0, top(gy0))]
            a.face(ring if s > 0 else ring[::-1], "plaster_white")
        a.box((s * (w / 2 + 0.01), mid, z + rise * 0.3), (0.06, 0.1, rise * 0.6), "wood_dark")


def japanese_shop(a, w, accent, noren, kind, sign, enterable):
    d = 5.0 if enterable else 3.4
    y0, y1, h = -d / 2, d / 2, 2.9
    a.box((0, -0.25, 0.04), (w + 0.2, d + 0.7, 0.08), "cobble", 0.02)
    for (start, end, yaw) in sides(w, d)[1:]:
        P.wall(a, start, end, 0.08, h, "plaster_white", "wood_light", (), 0.14)
        length = math.hypot(end[0] - start[0], end[1] - start[1])
        along = Vector((end[0] - start[0], end[1] - start[1], 0)) / length
        out = along.cross(Vector((0, 0, 1)))
        mid = Vector(((start[0] + end[0]) / 2, (start[1] + end[1]) / 2, 0)) + out * 0.085
        a.box((mid.x, mid.y, 0.6), (length, 0.03, 1.04), "wood_dark", 0.008, yaw=yaw)
        for i in range(int(length / 0.16) + 1):
            p = Vector((*start, 0)) + along * (i * 0.16) + out * 0.11
            a.box((p.x, p.y, 0.6), (0.035, 0.03, 0.98), "wood_dark", 0.006, yaw=yaw)
        for k in (1.15, 2.3):
            a.box((mid.x, mid.y, k), (length + 0.06, 0.05, 0.1), "wood_dark", 0.01, yaw=yaw)
    for x in (-w / 2, w / 2):
        for y in (y0, y1):
            a.box((x, y, h / 2 + 0.05), (0.18, 0.18, h), "wood_dark", col=y == y0)
    a.box((0, y0, h - 0.1), (w + 0.1, 0.16, 0.2), "wood_dark")
    a.box((0, y0 + 0.01, h - 0.42), (w, 0.06, 0.45), "plaster_white")
    japanese_roof(a, w, y0, y1, h + 0.12, 0.95)
    # the narrow front roof with the shop sign standing on it
    a.quad((-w / 2 - 0.2, y0 - 0.75, 2.5), (w / 2 + 0.2, y0 - 0.75, 2.5), (w / 2 + 0.2, y0 - 0.02, 2.72), (-w / 2 - 0.2, y0 - 0.02, 2.72), "tiles")
    a.card((-w / 2 - 0.2, y0 - 0.74, 2.47), (w / 2 + 0.2, y0 - 0.74, 2.47), (w / 2 + 0.2, y0, 2.68), (-w / 2 - 0.2, y0, 2.68), "wood_dark", cell=0.6)
    for i in range(int(w / 0.27) + 2):
        x = -w / 2 - 0.18 + i * 0.27
        a.tube([(x, y0 - 0.76, 2.52), (x, y0 - 0.02, 2.745)], 0.035, "tiles", 6)
    a.box((0, y0 - 0.75, 2.47), (w + 0.45, 0.06, 0.09), "wood_dark")
    sign_board(a, sign, 0, y0 - 0.62, 3.03, min(3.0, w - 0.8))
    for x in (-w / 2 + 0.25, w / 2 - 0.25):
        lantern(a, (x, y0 - 0.66, 2.38), "glow_red" if accent != "p:red" else "glow_paper", 1.15, "lantern_noodle" if kind == "ramen" else "lantern_fest")
    a.light((0, y0 - 0.7, 2.2), (1.0, 0.6, 0.35), 1.2, 5.5, True)
    # noren: three cloths with slits between
    cells = SIGN(noren)
    nw = min(2.2, w - 1.6)
    a.pole((-nw / 2 - 0.1, y0 - 0.1, 2.46), (nw / 2 + 0.1, y0 - 0.1, 2.46), 0.018, "bamboo", 6)
    u0, v0, u1, v1 = cells[0][0], cells[0][1], cells[2][0], cells[2][1]
    drop = 0.52
    for i in range(3):
        x0, x1 = -nw / 2 + nw * i / 3 + 0.012, -nw / 2 + nw * (i + 1) / 3 - 0.012
        ua, ub = u0 + (u1 - u0) * i / 3, u0 + (u1 - u0) * (i + 1) / 3
        bow = 0.03 if i == 1 else -0.015
        a.card((x0, y0 - 0.1 - bow, 2.46 - drop), (x1, y0 - 0.1 - bow, 2.46 - drop), (x1, y0 - 0.1, 2.46), (x0, y0 - 0.1, 2.46), "signs", [(ua, v0), (ub, v0), (ub, v1), (ua, v1)])
    if not enterable:
        counter(a, w, y0 + 0.5, "wood_dark", "wood_light", 0.92)
        a.box((0, y0 + 0.2, 0.5), (w - 0.6, 0.02, 0.62), accent, 0.004)
        goods(a, kind, w, y0 + 0.47, y1 - 0.25)
        with a.push((w / 2 - 0.55, y0 - 0.5, 0)):  # a red bench for eating outside
            a.box((0, 0, 0.42), (0.9, 0.36, 0.07), "p:vermilion", 0.012)
            for x in (-0.36, 0.36):
                a.box((x, 0, 0.19), (0.07, 0.3, 0.38), "wood_dark")
            a.collider((0, 0, 0.23), (0.9, 0.36, 0.46))
        return
    for x0, x1 in ((-w / 2, -1.15), (1.15, w / 2)):  # lattice walls beside the doorway
        P.wall(a, (x0, y0), (x1, y0), 0.08, 2.4, "wood_dark", "wood_light", [(0.2, x1 - x0 - 0.2, 0.9, 1.9)], 0.12)
        for i in range(int((x1 - x0 - 0.4) / 0.12)):
            x = x0 + 0.26 + i * 0.12
            a.box((x, y0 - 0.02, 1.48), (0.028, 0.035, 1.02), "wood_dark", 0.005)
    a.ramp((0, y0 - 0.55, 0.0), (0, y0 - 0.25, 0.08), 2.0)
    a.collider((0, -0.25, 0.04), (w + 0.2, d + 0.1, 0.08))
    interior(a, kind, w, d)


def stall(a, w, wall, colors, kind, sign):
    """A small street cart under its own cloth roof."""
    a.box((0, 0, 0.62), (w - 0.6, 0.8, 0.56), wall, 0.02, col=True)
    a.box((0, -0.41, 0.62), (w - 0.8, 0.02, 0.44), "wood_light", 0.004)
    art = "art_peacock" if kind == "fuchka" else "art_river"
    a.quad((-0.5, -0.425, 0.4), (0.5, -0.425, 0.4), (0.5, -0.425, 0.84), (-0.5, -0.425, 0.84), "signs", 0, SIGN(art))
    a.box((0, -0.05, 0.93), (w - 0.45, 0.98, 0.06), "wood", 0.012)
    for x in (-w / 2 + 0.45, w / 2 - 0.45):
        a.tube([(x + math.cos(i / 20 * TAU) * 0.3, -0.45, 0.32 + math.sin(i / 20 * TAU) * 0.3) for i in range(21)], 0.028, "p:rubber", 8, False)
        for i in range(10):
            t = i / 10 * TAU
            a.tube([(x, -0.45, 0.32), (x + math.cos(t) * 0.29, -0.45, 0.32 + math.sin(t) * 0.29)], 0.006, "p:steel", 4, False)
    for x in (-w / 2 + 0.2, w / 2 - 0.2):
        for y in (-0.42, 0.45):
            a.pole((x, y, 0.95 if y < 0 else 0.1), (x, y, 2.35), 0.025, "p:iron", 6)
    awning(a, w, 0.55, 2.62, 1.35, colors, 0.3)
    a.card((-w / 2, 0.55, 2.62), (w / 2, 0.55, 2.62), (w / 2, 0.95, 2.38), (-w / 2, 0.95, 2.38), colors[0])
    sign_board(a, sign, 0, -0.84, 2.62, w - 0.5)
    a.box((0, -0.6, 2.2), (0.8, 0.06, 0.04), "glow_bulb")
    a.light((0, -0.5, 2.1), energy=1.0, reach=5.0, outdoor=True)
    goods(a, kind, w, -0.1, 0.4)


def poster_on_wall(a, name, x, y, z, yaw=0.0):
    with a.push((x, y, z), yaw):
        a.box((0, 0.012, 0), (0.56, 0.012, 0.82), "wood_dark", 0.004)
        a.quad((-0.26, 0, -0.39), (0.26, 0, -0.39), (0.26, 0, 0.39), (-0.26, 0, 0.39), name, 0, [(0, 0), (1, 0), (1, 1), (0, 1)])


def build():
    for name, (style, w, wall, awn, kind, sign, enterable) in SHOPS.items():
        a = Asset(f"shop_{name}", "bazaar", seed=len(name) * 13)
        P.fine[0] = False
        if style == "bd":
            bangla_shop(a, w, wall, awn, kind, sign, enterable)
        elif style == "jp":
            japanese_shop(a, w, wall, awn, kind, sign, enterable)
        else:
            stall(a, w, wall, awn, kind, sign)
        a.export()
    P.fine[0] = True
