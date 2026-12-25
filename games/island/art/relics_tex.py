"""Paints the relics' shared atlas: colour, normal and emission/roughness/metal.

.venv/Scripts/python games/island/art/relics_tex.py
Writes activities/relics/textures/atlas_colour.jpg, atlas_normal.png, atlas_orm.png (R = glow, G = rough, B = metal).
"""
import math
import pathlib
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy.ndimage import gaussian_filter

from relics_atlas import SIDE, TILES

OUT = pathlib.Path(__file__).resolve().parent.parent / "activities/relics/textures"
S = 2                                   # painted this much larger, then shrunk
RNG = np.random.default_rng(12)
FONTS = pathlib.Path("C:/Windows/Fonts")


def font(size, bold=True):
    for name in ("YuGothB.ttc" if bold else "YuGothM.ttc", "msgothic.ttc", "arial.ttf"):
        if (FONTS / name).exists():
            return ImageFont.truetype(str(FONTS / name), size)
    return ImageFont.load_default(size)


def noise(w, h, scale, octaves=4, seed=None):
    """Soft value noise from 0 to 1, features about `scale` pixels wide."""
    rng = np.random.default_rng(seed) if seed is not None else RNG
    total, amp, norm = np.zeros((h, w)), 1.0, 0.0
    for i in range(octaves):
        s = max(scale / 2 ** i, 1.0)
        small = rng.random((int(h / s) + 3, int(w / s) + 3))
        big = np.asarray(Image.fromarray((small * 255).astype("uint8")).resize(
            (int(small.shape[1] * s), int(small.shape[0] * s)), Image.BICUBIC), float) / 255
        total += big[:h, :w] * amp
        norm += amp
        amp *= 0.55
    return total / norm


class Tile:
    """One tile with its own colour, roughness, metal, glow and height; drawn with PIL at twice the size."""

    def __init__(self, name, colour, rough=0.6, metal=0.0, glow=0.0, vary=0.05, grain=40):
        self.name = name
        self.w, self.h = TILES[name][2] * S, TILES[name][3] * S
        self.colour = Image.new("RGB", (self.w, self.h), colour)
        self.rough = Image.new("L", (self.w, self.h), int(rough * 255))
        self.metal = Image.new("L", (self.w, self.h), int(metal * 255))
        self.glow = Image.new("L", (self.w, self.h), int(glow * 255))
        self.height = Image.new("F", (self.w, self.h), 0.0)
        if vary:
            self.mottle(vary, grain)

    def mottle(self, amount, scale, rough=0.0):
        n = noise(self.w, self.h, scale * S) - 0.5
        c = np.asarray(self.colour, float) * (1 + n[..., None] * amount * 2)
        self.colour = Image.fromarray(np.clip(c, 0, 255).astype("uint8"))
        if rough:
            r = np.asarray(self.rough, float) + n * rough * 255
            self.rough = Image.fromarray(np.clip(r, 0, 255).astype("uint8"))

    def blend(self, mask, colour=None, rough=None, metal=None, height=None, glow=None):
        """Lays a material over the tile where `mask` (0..1 array) says so."""
        m = Image.fromarray(np.clip(mask * 255, 0, 255).astype("uint8"))
        if colour is not None:
            self.colour.paste(Image.new("RGB", m.size, colour), (0, 0), m)
        for layer, value in ((self.rough, rough), (self.metal, metal), (self.glow, glow)):
            if value is not None:
                layer.paste(int(value * 255), (0, 0), m)
        if height is not None:
            h = np.asarray(self.height, float) + mask * height
            self.height = Image.fromarray(h.astype("float32"))

    def mask(self, draw_fn, soft=0.0):
        m = Image.new("L", (self.w, self.h), 0)
        draw_fn(ImageDraw.Draw(m), m)
        if soft:
            m = m.filter(ImageFilter.GaussianBlur(soft * S))
        return np.asarray(m, float) / 255

    def paint(self, draw_fn, colour, soft=0.0, **kw):
        self.blend(self.mask(draw_fn, soft), colour, **kw)

    # shapes in tile pixels (before doubling)
    def oval(self, cx, cy, rx, ry, colour, angle=0.0, soft=0.0, **kw):
        def draw(d, m):
            pts = []
            a = math.radians(angle)
            for i in range(72):
                t = math.tau * i / 72
                x, y = rx * math.cos(t), ry * math.sin(t)
                pts.append(((cx + x * math.cos(a) - y * math.sin(a)) * S, (cy + x * math.sin(a) + y * math.cos(a)) * S))
            d.polygon(pts, fill=255)
        self.paint(draw, colour, soft, **kw)

    def poly(self, pts, colour, soft=0.0, **kw):
        self.paint(lambda d, m: d.polygon([(x * S, y * S) for x, y in pts], fill=255), colour, soft, **kw)

    def line(self, pts, width, colour, soft=0.0, round_ends=True, **kw):
        def draw(d, m):
            p = [(x * S, y * S) for x, y in pts]
            d.line(p, fill=255, width=max(1, int(width * S)), joint="curve")
            if round_ends:
                r = width * S / 2
                for x, y in (p[0], p[-1]):
                    d.ellipse([x - r, y - r, x + r, y + r], fill=255)
        self.paint(draw, colour, soft, **kw)

    def brush(self, pts, widths, colour, soft=0.0, **kw):
        """A tapering stroke through the points."""
        def draw(d, m):
            steps = 14
            for k in range(len(pts) - 1):
                for i in range(steps + 1):
                    t = i / steps
                    x = pts[k][0] * (1 - t) + pts[k + 1][0] * t
                    y = pts[k][1] * (1 - t) + pts[k + 1][1] * t
                    r = (widths[k] * (1 - t) + widths[k + 1] * t) / 2
                    d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=255)
        self.paint(draw, colour, soft, **kw)

    def ring(self, cx, cy, r, width, colour, **kw):
        self.line([(cx + r * math.cos(math.tau * i / 90), cy + r * math.sin(math.tau * i / 90)) for i in range(91)], width, colour, **kw)

    def text(self, xy, words, size, colour, anchor="mm", bold=True, **kw):
        self.paint(lambda d, m: d.text((xy[0] * S, xy[1] * S), words, font=font(size * S, bold), fill=255, anchor=anchor), colour, **kw)


def bez(p0, p1, p2, p3, n=24):
    out = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        out.append(tuple(u * u * u * p0[k] + 3 * u * u * t * p1[k] + 3 * u * t * t * p2[k] + t * t * t * p3[k] for k in range(2)))
    return out


def wrinkle(t, strength, scale):
    n = noise(t.w, t.h, scale * S)
    t.height = Image.fromarray((np.asarray(t.height, float) + (n - 0.5) * strength).astype("float32"))


def plain():
    """The simple materials."""
    out = []

    def tile(name, colour, rough, metal=0.0, vary=0.06, grain=30, bumps=0.0, glow=0.0):
        t = Tile(name, colour, rough, metal, glow, vary, grain)
        if bumps:
            wrinkle(t, bumps, grain / 2)
        out.append(t)
        return t

    t = tile("red_lacquer", (168, 30, 22), 0.22, vary=0.07)
    t.mottle(0.03, 4, 0.06)
    tile("black_lacquer", (24, 18, 17), 0.18, vary=0.12).mottle(0.1, 3, 0.05)
    tile("gold", (232, 178, 72), 0.28, 1.0, vary=0.09, grain=14, bumps=0.5)
    tile("brass", (196, 148, 70), 0.34, 1.0, vary=0.12, grain=22, bumps=0.8).mottle(0.06, 5, 0.18)
    t = tile("bronze", (112, 84, 52), 0.45, 0.9, vary=0.2, grain=26, bumps=0.8)
    t.blend(np.clip((noise(t.w, t.h, 60) - 0.55) * 4, 0, 1) * 0.8, (58, 98, 80), rough=0.8, metal=0.1)
    tile("silver", (206, 207, 202), 0.3, 1.0, vary=0.08, grain=18, bumps=0.5)
    tile("chrome", (214, 220, 224), 0.12, 1.0, vary=0.03)
    for name, base, line in (("wood", (150, 92, 48), (92, 52, 26)), ("wood_dark", (80, 46, 27), (44, 24, 14)), ("wood_pale", (214, 172, 118), (166, 122, 78))):
        t = tile(name, base, 0.55, vary=0.08, grain=50)
        x = np.linspace(0, 1, t.w)[None, :]
        y = np.arange(t.h)[:, None] / (t.h / 9.0)
        wave = y + noise(t.w, t.h, 90 * S) * 3.2 + x * 0.6
        rings = np.clip(1 - np.abs(np.sin(wave * math.pi)) * 2.4, 0, 1)
        t.blend(rings * 0.75, line, height=-1.2)
        pores = np.clip((noise(t.w, t.h // 8 + 2, 3, 2)) - 0.62, 0, 1) * 4
        pores = np.asarray(Image.fromarray((np.clip(pores, 0, 1) * 255).astype("uint8")).resize((t.w, t.h), Image.BILINEAR), float) / 255
        t.blend(pores * 0.45, line, rough=0.75)
    t = tile("clay", (176, 94, 57), 0.86, vary=0.16, grain=26, bumps=2.0)
    speck = np.clip((noise(t.w, t.h, 3 * S, 2) - 0.68) * 7, 0, 1)
    t.blend(speck * 0.6, (110, 60, 40), height=-0.8)
    tile("porcelain", (240, 236, 224), 0.16, vary=0.025)
    for name, c in (("cloth_red", (164, 34, 34)), ("cloth_indigo", (34, 52, 104)), ("cloth_white", (226, 218, 198)), ("cloth_green", (44, 102, 74)),
                    ("cloth_pink", (222, 128, 140)), ("cloth_mustard", (204, 146, 38))):
        t = tile(name, c, 0.92, vary=0.1, grain=20)
        yy, xx = np.mgrid[0:t.h, 0:t.w]
        weave = np.sin(xx * math.pi / 3) * np.sin(yy * math.pi / 3)
        t.height = Image.fromarray((weave * 0.7).astype("float32"))
        t.colour = Image.fromarray(np.clip(np.asarray(t.colour, float) * (1 + weave[..., None] * 0.09), 0, 255).astype("uint8"))
    tile("paper", (232, 220, 190), 0.9, vary=0.07, grain=8, bumps=0.6)
    t = tile("pages", (228, 214, 178), 0.9, vary=0.05)
    for i in range(0, t.h // S, 4):
        t.line([(0, i), (t.w // S, i)], 0.8, (168, 148, 112), height=-1)
    t = tile("jute", (178, 140, 86), 0.95, vary=0.2, grain=8)
    for i in range(-t.h // S, t.w // S, 7):
        t.line([(i, 0), (i + t.h // S, t.h // S)], 2.4, (126, 94, 52), soft=0.5, height=-1.6)
    tile("leather", (112, 58, 32), 0.55, vary=0.16, grain=18, bumps=2.2)
    t = tile("leaf", (66, 122, 44), 0.55, vary=0.12)
    t.line([(64, 0), (64, 128)], 2.5, (148, 186, 92), height=1)
    for y in range(10, 120, 18):
        t.line([(64, y + 14), (10, y)], 1.2, (130, 170, 80), height=0.5)
        t.line([(64, y + 14), (118, y)], 1.2, (130, 170, 80), height=0.5)
    tile("ink", (26, 22, 22), 0.4, vary=0.05)
    tile("white", (244, 240, 230), 0.45, vary=0.03)
    t = tile("black_hair", (24, 20, 19), 0.35, vary=0.1)
    for x in range(0, 128, 3):
        t.line([(x, 0), (x + RNG.uniform(-3, 3), 128)], 0.8, (56, 46, 40), height=0.6)
    t = tile("flame", (255, 128, 24), 0.6, glow=0.75, vary=0.0)
    ramp = np.clip(np.linspace(0, 1, t.h), 0, 1)[:, None] * np.ones((1, t.w))
    t.blend(np.clip((ramp - 0.55) * 2.2, 0, 1), (255, 214, 104))
    t.blend(np.clip((0.4 - ramp) * 2.6, 0, 1), (208, 48, 10))
    t = tile("seed", (146, 92, 58), 0.6, vary=0.22, grain=10, bumps=2)
    t = tile("blade", (188, 194, 198), 0.18, 1.0, vary=0.03)
    w, h = t.w // S, t.h // S
    edge = [(x, h * 0.66 + math.sin(x * 0.085) * 6 + math.sin(x * 0.031) * 4) for x in range(0, w + 8, 4)]
    t.poly(edge + [(w, h), (0, h)], (232, 234, 232), rough=0.34, soft=1.0)
    t.line(edge, 1.6, (250, 250, 246), soft=1.2)
    t.line([(0, h * 0.3), (w, h * 0.3)], 2.0, (132, 140, 148), height=-1.5)
    t = tile("ito", (222, 208, 176), 0.75, vary=0.08)        # white ray skin under a crossed black cord
    ray = np.clip((noise(t.w, t.h, 4 * S, 2) - 0.55) * 6, 0, 1)
    t.blend(ray * 0.7, (168, 152, 122), height=1.0)
    for i in range(-1, 9):
        x = i * 32
        for a, b in (((x, 0), (x + 40, 128)), ((x + 40, 0), (x, 128))):
            t.line([a, b], 13, (26, 26, 34), rough=0.65, height=4)
            t.line([a, b], 1.5, (60, 60, 76), height=-1)
    t = tile("wax", (150, 22, 24), 0.28, vary=0.18, grain=24, bumps=2)
    t = tile("stone", (132, 128, 118), 0.9, vary=0.3, grain=26, bumps=4)
    t = tile("conch_lip", (232, 164, 140), 0.14, vary=0.08)
    t = tile("char", (30, 24, 20), 0.95, vary=0.3, grain=8, bumps=4)
    t.blend(np.clip((noise(t.w, t.h, 14 * S) - 0.66) * 6, 0, 1), (255, 112, 26), glow=0.9)
    t = tile("jade", (48, 124, 96), 0.2, vary=0.22, grain=20)
    return out


def daruma():
    t = Tile("daruma_face", (170, 28, 20), 0.24, vary=0.05)
    # the white face window, ringed in gold
    face = bez((64, 140), (66, 30), (318, 30), (320, 140)) + bez((320, 140), (330, 236), (250, 250), (192, 226)) + bez((192, 226), (134, 250), (54, 236), (64, 140))
    t.poly(face, (238, 224, 196), rough=0.55)
    t.line(face + [face[0]], 5, (214, 160, 56), rough=0.3, metal=1.0, height=1.5)
    for s in (-1, 1):
        cx = 192 + s * 58
        t.oval(cx, 134, 34, 34, (250, 248, 240))
        t.ring(cx, 134, 34, 4.5, (26, 20, 18))
        # crane-shaped brows and tortoise moustache
        for i in range(7):
            x0 = 192 + s * (16 + i * 4)
            t.brush([(x0, 100 - i * 1.5), (x0 + s * 30, 66 + i * 3), (x0 + s * 68, 96 + i * 9)], [1, 6 - i * 0.6, 0.6], (32, 24, 20))
        for i in range(6):
            t.brush(bez((192 + s * 6, 178 + i * 2), (192 + s * 50, 168 + i * 5), (192 + s * 80, 178 + i * 9), (192 + s * (116 - i * 5), 158 + i * 15), 8), [1, 5, 6, 4, 4, 3, 2, 1, 0.5], (32, 24, 20))
    t.oval(134, 136, 15, 17, (24, 18, 16), rough=0.15)        # the left eye is painted, the right one waits
    t.oval(128, 129, 4, 4, (245, 245, 240))
    t.brush([(178, 166), (192, 172), (206, 166)], [3, 6, 3], (188, 78, 52))
    t.brush([(166, 202), (192, 196), (218, 202)], [2, 7, 2], (164, 34, 30))
    t.brush([(176, 208), (192, 212), (208, 208)], [1, 4, 1], (164, 34, 30))
    for x in (30, 60, 324, 354):
        t.brush([(x, 190), (x + (8 if x > 192 else -8), 300), (x + (2 if x > 192 else -2), 372)], [2, 10, 3], (222, 170, 58), rough=0.3, metal=1.0, height=1)
    t.text((192, 298), "福", 88, (232, 184, 74), rough=0.3, metal=1.0, height=2)
    return t


def noh():
    t = Tile("noh_face", (236, 228, 212), 0.34, vary=0.035, grain=60)
    t.oval(110, 228, 42, 34, (226, 196, 180), soft=16)
    t.oval(274, 228, 42, 34, (226, 196, 180), soft=16)
    for s in (-1, 1):
        cx = 192 + s * 60
        t.oval(cx, 104, 30, 9, (92, 76, 70), angle=s * 10, soft=7)       # the high soft brows of a young woman
        eye = bez((cx - 36, 162), (cx - 12, 148), (cx + 12, 148), (cx + 36, 162))
        low = bez((cx + 36, 162), (cx + 12, 170), (cx - 12, 170), (cx - 36, 162))
        t.poly(eye + low, (250, 246, 236))
        t.oval(cx - s * 3, 160, 9, 7.5, (28, 20, 18))
        t.line(eye, 3.6, (40, 28, 26))
        t.line(low, 1.2, (110, 84, 76))
        t.line(bez((cx - 34, 144), (cx - 10, 132), (cx + 10, 132), (cx + 34, 144)), 1.3, (172, 142, 130))
        # hair parted in the middle, falling in three fine strands
        for i in range(4):
            off = i * 8
            t.line(bez((192 + s * 3, 26 + off), (192 + s * (90 - off), 30 + off), (192 + s * (170 - off * 1.6), 90), (192 + s * (168 - off * 2.4), 384)), 3.4 - i * 0.5, (22, 18, 18))
        t.oval(192 + s * 13, 236, 6, 3.5, (138, 98, 88), soft=1.5)
    hair = bez((0, 150), (20, 34), (130, 18), (192, 30)) + bez((192, 30), (254, 18), (364, 34), (384, 150)) + [(384, 0), (0, 0)]
    t.poly(hair, (20, 17, 17), rough=0.3)
    lip = bez((160, 286), (176, 270), (186, 278), (192, 282)) + bez((192, 282), (198, 278), (208, 270), (224, 286)) + bez((224, 286), (206, 308), (178, 308), (160, 286))
    t.poly(lip, (170, 44, 44), rough=0.22, height=1)
    t.line([(160, 286), (176, 288), (208, 288), (224, 286)], 2.4, (88, 22, 24))
    t.line([(172, 290), (212, 290)], 2.0, (36, 22, 22))
    return t


def kitsune():
    t = Tile("kitsune_face", (242, 238, 228), 0.3, vary=0.03)
    red, gold = (188, 34, 24), (216, 164, 56)
    for s in (-1, 1):
        x = lambda v: 192 + s * v
        t.poly(bez((x(30), 150), (x(60), 112), (x(100), 118), (x(132), 96)) + bez((x(132), 96), (x(112), 148), (x(76), 168), (x(30), 150)), red)
        t.poly(bez((x(40), 148), (x(62), 130), (x(92), 132), (x(116), 112)) + bez((x(116), 112), (x(96), 148), (x(70), 156), (x(40), 148)), gold, rough=0.3, metal=1.0)
        t.oval(x(70), 141, 8, 5, (20, 14, 12), angle=-s * 22)
        t.brush([(x(32), 112), (x(66), 90), (x(112), 74)], [8, 6, 1], red)
        for i in range(3):
            t.brush([(x(40), 232 + i * 16), (x(96), 218 + i * 26), (x(160), 214 + i * 34)], [1, 6, 0.8], red if i == 1 else (30, 22, 20))
        t.brush([(x(150), 130), (x(128), 190), (x(92), 214)], [16, 9, 1], red)
        t.brush([(x(176), 30), (x(140), 80), (x(128), 110)], [3, 12, 1], red)
    t.brush([(192, 36), (192, 92), (192, 118)], [2, 22, 2], red)
    for a in (-1, 0, 1):
        t.oval(192 + a * 17, 66 + abs(a) * 9, 7, 13, red, angle=a * 30)
    t.oval(192, 72, 5, 5, gold, rough=0.3, metal=1.0)
    t.oval(192, 300, 20, 15, (26, 20, 20), rough=0.15)
    t.line([(192, 312), (192, 332)], 3, (30, 22, 20))
    t.line(bez((136, 338), (164, 356), (186, 340), (192, 332)) + bez((192, 332), (198, 340), (220, 356), (248, 338)), 3.2, (140, 30, 26))
    return t


def motif_flower(t, cx, cy, r, petals, colour, heart, turn=0.0, **kw):
    for i in range(petals):
        a = turn + math.tau * i / petals
        t.oval(cx + math.cos(a) * r * 0.55, cy + math.sin(a) * r * 0.55, r * 0.5, r * 0.26, colour, angle=math.degrees(a), **kw)
    t.oval(cx, cy, r * 0.24, r * 0.24, heart, **kw)


def paisley(t, cx, cy, size, angle, colour, inner):
    a = math.radians(angle)
    def p(x, y):
        return (cx + (x * math.cos(a) - y * math.sin(a)) * size, cy + (x * math.sin(a) + y * math.cos(a)) * size)
    shape = bez(p(0, 1), p(-0.9, 0.9), p(-0.9, -0.3), p(0.1, -0.6)) + bez(p(0.1, -0.6), p(0.7, -0.8), p(0.9, -1.2), p(0.5, -1.4)) + bez(p(0.5, -1.4), p(1.3, -1.1), p(0.9, 1), p(0, 1))
    t.poly(shape, colour)
    for k in (0.65, 0.34):
        t.poly([(cx + (x - cx) * k, cy + (y - cy) * k) for x, y in shape], inner if k > 0.5 else colour)


def stitches(t):
    """Breaks everything painted into rows of running stitch and dents the quilting lines."""
    yy, xx = np.mgrid[0:t.h, 0:t.w]
    wob = noise(t.w, t.h, 16 * S) * 14
    row = np.abs(((yy + wob) % (7 * S)) / (7 * S) - 0.5)
    dash = (((xx + ((yy + wob) // (7 * S)) * 9 * S) % (11 * S)) > 2.5 * S).astype(float)
    groove = np.clip(row * 6 - 1.6, 0, 1)
    height = np.asarray(t.height, float) - groove * 2.4 + (1 - groove) * dash * 1.0
    t.height = Image.fromarray(height.astype("float32"))
    c = np.asarray(t.colour, float)
    ground = np.array((226, 216, 190))
    coloured = (np.abs(c - ground).sum(2) > 60)[..., None]
    c = c * (1 - 0.35 * (1 - dash[..., None]) * coloured * (1 - groove[..., None])) + (ground - c) * 0.3 * ((1 - dash[..., None]) * coloured)
    c = c - groove[..., None] * 16 * (1 - coloured)
    t.colour = Image.fromarray(np.clip(c, 0, 255).astype("uint8"))


def kantha():
    t = Tile("kantha", (228, 218, 192), 0.94, vary=0.05, grain=40)
    red, blue, green, gold, black = (168, 32, 36), (30, 58, 122), (36, 108, 70), (214, 146, 30), (40, 30, 34)
    for inset, colour, wide in ((8, red, 9), (22, black, 3), (58, blue, 3), (64, red, 5)):
        t.line([(inset, inset), (512 - inset, inset), (512 - inset, 512 - inset), (inset, 512 - inset), (inset, inset)], wide, colour)
    for i in range(14):
        for x, y, turn in ((40 + i * 33, 40, 0), (40 + i * 33, 472, 1), (40, 40 + i * 33, 2), (472, 40 + i * 33, 3)):
            t.poly([(x - 13, y), (x, y - 12), (x + 13, y), (x, y + 12)], (red, green, gold, blue)[(i + turn) % 4])
            t.oval(x, y, 4, 4, (228, 218, 192))
    for r, n, colour in ((150, 16, blue), (116, 12, red), (80, 10, green), (50, 8, gold), (24, 8, red)):
        motif_flower(t, 256, 256, r, n, colour, (228, 218, 192), turn=r * 0.1)
        t.ring(256, 256, r * 0.94, 3, black if r > 100 else red)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        paisley(t, 256 + math.cos(a) * 200, 256 + math.sin(a) * 200, 34, math.degrees(a) + 90, (red, green)[i % 2], gold)
        # fish swimming between the corners
        b = i * math.pi / 2
        fx, fy = 256 + math.cos(b) * 178, 256 + math.sin(b) * 178
        dx, dy = -math.sin(b), math.cos(b)
        t.oval(fx, fy, 27, 11, (blue, red)[i % 2], angle=math.degrees(math.atan2(dy, dx)))
        t.poly([(fx - dx * 24, fy - dy * 24), (fx - dx * 40 - dy * 12, fy - dy * 40 + dx * 12), (fx - dx * 40 + dy * 12, fy - dy * 40 - dx * 12)], gold)
        t.oval(fx + dx * 15, fy + dy * 15, 3.5, 3.5, (240, 232, 210))
    for x, y in ((112, 112), (400, 112), (112, 400), (400, 400)):
        for k in range(8):
            a = k * math.pi / 4
            t.line(bez((x, y), (x + 20 * math.cos(a), y + 20 * math.sin(a)), (x + 36 * math.cos(a + .4), y + 36 * math.sin(a + .4)), (x + 40 * math.cos(a), y + 40 * math.sin(a))), 3, green)
            t.oval(x + 40 * math.cos(a), y + 40 * math.sin(a), 5, 5, red)
    stitches(t)
    return t


def alpona():
    t = Tile("alpona", (168, 86, 52), 0.85, vary=0.14, grain=30)
    w = (246, 240, 226)
    c = 192
    kw = dict(rough=0.7, height=1.6)
    for r, wide in ((184, 6), (170, 2.5), (128, 4), (60, 4)):
        t.ring(c, c, r, wide, w, **kw)
    for i in range(36):
        a = math.tau * i / 36
        t.oval(c + math.cos(a) * 160, c + math.sin(a) * 160, 5, 5, w, **kw)
    for i in range(12):
        a = math.tau * i / 12
        p = lambda r, da: (c + math.cos(a + da) * r, c + math.sin(a + da) * r)
        t.line(bez(p(130, -0.24), p(168, -0.2), p(150, -0.02), p(158, 0)) + bez(p(158, 0), p(150, 0.02), p(168, 0.2), p(130, 0.24)), 4, w, **kw)
        t.oval(*p(141, 0), 9, 5, w, angle=math.degrees(a), **kw)
        swirl = [p(96 + 22 * k / 30 * math.cos(k / 4.2), 0.26 + 0.2 * k / 30 * math.sin(k / 4.2)) for k in range(31)]
        t.line(swirl, 3, w, **kw)
        t.line(bez(p(66, 0), p(90, -0.2), p(116, -0.14), p(122, 0)) + bez(p(122, 0), p(116, 0.14), p(90, 0.2), p(66, 0)), 3.2, w, **kw)
    motif_flower(t, c, c, 54, 8, w, (168, 86, 52), **kw)
    motif_flower(t, c, c, 24, 8, (190, 40, 34), w, turn=0.4, **kw)
    wear = np.clip((noise(t.w, t.h, 6 * S, 3) - 0.66) * 5, 0, 1)
    t.blend(wear * 0.5, (168, 92, 60))
    return t


def kintsugi():
    t = Tile("kintsugi", (104, 134, 124), 0.14, vary=0.16, grain=70)
    t.mottle(0.08, 8, 0.05)
    crack = np.clip((noise(t.w, t.h, 3 * S, 2) - 0.72) * 6, 0, 1)
    t.blend(crack * 0.6, (66, 74, 66))
    rng = np.random.default_rng(8)

    def seam(x, y, dx, dy, steps, wide):
        pts = [(x, y)]
        for i in range(steps):
            x += dx + rng.uniform(-9, 9)
            y += dy + rng.uniform(-9, 9)
            pts.append((x, y))
        t.brush(pts, [wide * rng.uniform(0.6, 1.3) for _ in pts], (240, 190, 84), rough=0.24, metal=1.0, height=2.5)
        return pts

    for x in (40, 190, 330, 450):
        main = seam(x, 0, rng.uniform(-4, 14), 20, 13, 6.5)
        seam(*main[5], 17, 4, 5, 4.2)
        seam(*main[9], -15, 8, 4, 3.6)
    t.poly([(196, 0), (236, 0), (214, 44)], (240, 190, 84), rough=0.24, metal=1.0, height=2)
    t.line([(0, 8), (512, 8)], 12, (240, 190, 84), rough=0.25, metal=1.0)
    return t


def photo():
    t = Tile("photo", (196, 166, 122), 0.55, vary=0.1, grain=60)
    ink, mid, light = (78, 56, 40), (128, 98, 70), (222, 198, 156)
    t.poly([(0, 0), (256, 0), (256, 150), (0, 150)], (206, 180, 136))
    t.poly([(0, 118), (50, 70), (92, 102), (146, 54), (200, 104), (256, 82), (256, 160), (0, 160)], (166, 134, 98), soft=2)
    t.poly([(150, 150), (150, 100), (194, 66), (240, 100), (240, 150)], mid)
    t.poly([(140, 104), (194, 60), (250, 104), (232, 108), (194, 78), (158, 108)], ink)
    t.poly([(180, 150), (180, 118), (202, 118), (202, 150)], (58, 40, 30))
    t.brush([(26, 190), (34, 110), (30, 62)], [12, 7, 5], ink)
    for a in range(7):
        t.brush([(30, 62), (30 + 34 * math.cos(a), 56 + 20 * math.sin(a)), (30 + 52 * math.cos(a), 72 + 30 * math.sin(a))], [7, 5, 1], ink)
    t.poly([(0, 190), (256, 180), (256, 256), (0, 256)], (150, 120, 86))
    for x, tall, dress in ((72, 98, ink), (114, 112, (96, 70, 50)), (156, 70, light), (186, 62, mid)):
        foot = 222
        head = foot - tall
        t.poly([(x - 14, head + 14), (x + 14, head + 14), (x + 20, foot), (x - 20, foot)], dress)
        t.oval(x, head + 2, 11, 13, (204, 170, 130))
        t.oval(x, head - 5, 12, 8, ink)
        t.oval(x - 4, head + 3, 1.6, 1.6, ink)
        t.oval(x + 4, head + 3, 1.6, 1.6, ink)
        t.line([(x - 3, head + 9), (x + 3, head + 9)], 1.2, mid)
    t.ring(128, 128, 190, 74, (110, 80, 52), soft=18)
    t.blend(np.clip((noise(t.w, t.h, 3 * S, 2) - 0.7) * 5, 0, 1) * 0.5, (232, 214, 176))
    t.line([(8, 30), (70, 8)], 1.2, (240, 226, 196))
    return t


def hagoita():
    t = Tile("hagoita", (210, 170, 98), 0.5, vary=0.08)
    for i in range(0, 256, 9):
        t.line([(i, 0), (i + RNG.uniform(-6, 6), 384)], 1.0, (176, 134, 70))
    # an oshie figure: kimono in padded layers, face, hair and a hair ornament
    kimono = [(50, 384), (62, 250), (92, 196), (164, 196), (196, 250), (210, 384)]
    t.poly(kimono, (172, 30, 34), height=3)
    for x, y in ((80, 270), (176, 290), (110, 352), (160, 360), (86, 330), (186, 344)):
        motif_flower(t, x, y, 18, 5, (240, 226, 214), (226, 170, 50), turn=x * 0.1, height=1)
    for s in (-1, 1):
        t.poly([(128 + s * 2, 206), (128 + s * 44, 196), (128 + s * 2, 300)], (246, 240, 228), height=2)
        t.poly([(128 + s * 2, 212), (128 + s * 32, 200), (128 + s * 2, 282)], (44, 104, 92), height=1)
    t.poly([(58, 306), (200, 286), (204, 328), (56, 350)], (214, 158, 48), rough=0.3, metal=0.8, height=3)
    for x in range(70, 200, 22):
        t.ring(x, 318 - (x - 128) * 0.14, 8, 2.5, (140, 30, 30))
    t.oval(128, 116, 74, 82, (24, 18, 20), height=3)
    t.oval(128, 140, 46, 56, (246, 232, 214), height=5)
    t.poly(bez((74, 130), (86, 70), (110, 66), (128, 90)) + bez((128, 90), (146, 66), (170, 70), (182, 130)) + bez((182, 130), (176, 40), (80, 40), (74, 130)), (26, 20, 22), height=2)
    for s in (-1, 1):
        t.brush([(128 + s * 10, 134), (128 + s * 20, 130), (128 + s * 32, 134)], [1, 4.5, 1], (30, 20, 20))
        t.line([(128 + s * 10, 118), (128 + s * 30, 116)], 1.4, (120, 90, 82))
        t.oval(128 + s * 26, 156, 11, 8, (236, 170, 160), soft=5)
    t.brush([(120, 170), (128, 173), (136, 170)], [2, 7, 2], (180, 30, 34))
    for i, (x, y) in enumerate(((72, 56), (96, 40), (186, 66))):
        motif_flower(t, x, y, 22 - i * 3, 5, (232, 112, 136), (240, 200, 70), turn=i, height=4)
    t.line([(188, 70), (196, 128)], 2, (226, 170, 50), rough=0.3, metal=1.0)
    for y in (96, 110, 124):
        t.oval(194, y, 4, 6, (226, 170, 50), rough=0.3, metal=1.0)
    return t


def fan():
    t = Tile("fan", (236, 224, 196), 0.75, vary=0.06, grain=10)
    w, h = 512, 256
    t.oval(372, 82, 52, 52, (188, 40, 30))
    for i in range(70):
        x, y = RNG.uniform(0, w), RNG.uniform(0, h * 0.6)
        t.poly([(x, y), (x + RNG.uniform(2, 7), y + 1), (x + 3, y + RNG.uniform(3, 7))], (226, 178, 70), rough=0.3, metal=1.0)
    for row in range(4):
        for k in range(14):
            cx, cy = k * 44 + (row % 2) * 22, 182 + row * 24
            for r, c in ((28, (30, 62, 118)), (22, (236, 224, 196)), (17, (50, 100, 150)), (11, (236, 224, 196)), (6, (30, 62, 118))):
                t.paint(lambda d, m: d.pieslice([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], 180, 360, fill=255), c)
    t.brush([(0, 30), (80, 62), (150, 56), (206, 92)], [12, 9, 6, 1], (58, 40, 32))
    t.brush([(80, 62), (104, 30), (138, 22)], [6, 4, 1], (58, 40, 32))
    for x, y in ((66, 50), (110, 28), (140, 58), (176, 76), (46, 56), (128, 20), (200, 94)):
        motif_flower(t, x, y, 16, 5, (240, 178, 188), (186, 60, 90), turn=x)
    t.line([(0, 5), (512, 5)], 10, (206, 156, 56), rough=0.3, metal=1.0)
    return t


def pati():
    t = Tile("pati", (206, 164, 98), 0.45, vary=0.08, grain=14)
    step = 16
    for gy in range(0, 256, step):
        for gx in range(0, 512, step):
            flat = ((gx // step) + (gy // step)) % 2
            if flat:
                t.poly([(gx + 1, gy + 3), (gx + step - 1, gy + 3), (gx + step - 1, gy + step - 3), (gx + 1, gy + step - 3)], (222, 184, 116), height=2)
                t.line([(gx + 1, gy + 8), (gx + step - 1, gy + 8)], 1, (170, 128, 70), height=-1)
            else:
                t.poly([(gx + 3, gy + 1), (gx + step - 3, gy + 1), (gx + step - 3, gy + step - 1), (gx + 3, gy + step - 1)], (190, 146, 82), height=2)
                t.line([(gx + 8, gy + 1), (gx + 8, gy + step - 1)], 1, (150, 110, 58), height=-1)
    red, dark = (150, 46, 30), (84, 48, 26)
    for y0 in (20, 196):
        for x in range(0, 512, 32):
            t.poly([(x, y0 + 20), (x + 16, y0), (x + 32, y0 + 20), (x + 16, y0 + 40)], red)
            t.poly([(x + 8, y0 + 20), (x + 16, y0 + 10), (x + 24, y0 + 20), (x + 16, y0 + 30)], (218, 176, 108))
        t.line([(0, y0 - 5), (512, y0 - 5)], 6, dark)
        t.line([(0, y0 + 46), (512, y0 + 46)], 6, dark)
    for x in range(40, 512, 144):
        for k in range(5):
            t.poly([(x + k * 9, 128), (x + 40, 88 + k * 9), (x + 80 - k * 9, 128), (x + 40, 168 - k * 9)], red if k % 2 == 0 else (218, 176, 108))
    weave_again = noise(t.w, t.h, 5 * S, 2) - 0.5
    t.colour = Image.fromarray(np.clip(np.asarray(t.colour, float) * (1 + weave_again[..., None] * 0.2), 0, 255).astype("uint8"))
    return t


def lantern():
    t = Tile("lantern", (226, 92, 44), 0.8, glow=0.62, vary=0.07, grain=14)
    for y in range(12, 256, 19):
        t.line([(0, y), (512, y)], 2.6, (176, 58, 30), soft=0.6, glow=0.3, height=-3)
        t.line([(0, y + 8), (512, y + 8)], 7, (242, 122, 62), soft=3, height=2)
    for x in (128, 384):
        t.oval(x, 128, 58, 96, (244, 226, 190), glow=0.8)
        t.text((x, 92), "祭", 66, (30, 18, 16), glow=0.05)
        t.text((x, 168), "り", 62, (30, 18, 16), glow=0.05)
    return t


def omamori():
    t = Tile("omamori", (240, 232, 212), 0.7, vary=0.04)
    t.line([(6, 6), (122, 6), (122, 378), (6, 378), (6, 6)], 4, (196, 152, 62), rough=0.35, metal=0.9)
    for i, letter_ in enumerate("開運御守"):
        t.text((64, 58 + i * 89), letter_, 74, (34, 24, 26), height=1.0)
    return t


def brocade():
    t = Tile("brocade", (146, 24, 38), 0.6, vary=0.08)
    gold = (228, 180, 74)
    for y in range(-32, 288, 46):
        for x in range(-32, 288, 46):
            ox = x + (23 if (y // 46) % 2 else 0)
            t.ring(ox, y, 20, 2.2, gold, rough=0.32, metal=0.9, height=1.5)
            motif_flower(t, ox, y, 13, 6, gold, (146, 24, 38), rough=0.32, metal=0.9, height=1.5)
            t.oval(ox + 23, y + 23, 4, 4, (240, 224, 196), height=1)
    yy, xx = np.mgrid[0:t.h, 0:t.w]
    weave = np.sin((xx + yy) * math.pi / 4)
    t.height = Image.fromarray((np.asarray(t.height, float) * 1.6 + weave * 0.6).astype("float32"))
    return t


def neko():
    face = Tile("neko_face", (242, 236, 222), 0.2, vary=0.025)
    face.poly(bez((0, 0), (60, 10), (80, 50), (64, 96)) + bez((64, 96), (40, 80), (20, 90), (0, 100)), (222, 138, 44))
    face.poly(bez((256, 0), (196, 14), (176, 46), (190, 82)) + bez((190, 82), (218, 70), (240, 84), (256, 90)), (34, 28, 28))
    for s in (-1, 1):
        cx = 128 + s * 48
        face.oval(cx, 108, 24, 27, (238, 188, 52))
        face.ring(cx, 108, 25, 4, (30, 22, 20))
        face.oval(cx, 108, 10, 21, (22, 16, 14), rough=0.1)
        face.oval(cx - 5, 99, 5, 5, (252, 252, 248))
        face.brush([(cx - 22, 70), (cx, 62), (cx + 22, 70)], [2, 5, 2], (150, 104, 60))
        for i in range(3):
            face.brush([(128 + s * 34, 158 + i * 11), (128 + s * 76, 152 + i * 16), (128 + s * 124, 150 + i * 22)], [2.6, 2, 0.6], (60, 46, 40))
        face.oval(128 + s * 74, 144, 20, 14, (240, 160, 150), soft=7)
    face.poly([(116, 140), (140, 140), (128, 154)], (222, 106, 110))
    face.line([(128, 154), (128, 170)], 3, (120, 44, 46))
    mouth = bez((96, 172), (108, 200), (126, 190), (128, 170)) + bez((128, 170), (130, 190), (148, 200), (160, 172))
    face.line(mouth, 3.6, (140, 40, 40))
    face.poly(bez((112, 188), (118, 214), (138, 214), (144, 188)) + [(128, 180)], (206, 62, 66))
    body = Tile("neko_body", (242, 236, 222), 0.2, vary=0.025)
    body.oval(30, 70, 52, 44, (222, 138, 44), soft=1)
    body.oval(228, 170, 48, 56, (34, 28, 28), soft=1)
    body.oval(208, 52, 26, 20, (222, 138, 44), soft=1)
    body.oval(52, 204, 22, 26, (34, 28, 28), soft=1)
    return [face, body]


def kokeshi():
    face = Tile("kokeshi_face", (226, 188, 136), 0.35, vary=0.05)
    for s in (-1, 1):
        face.line(bez((128 + s * 20, 138), (128 + s * 30, 128), (128 + s * 46, 128), (128 + s * 56, 140)), 4.5, (36, 24, 20))
        face.line(bez((128 + s * 18, 112), (128 + s * 30, 104), (128 + s * 44, 104), (128 + s * 58, 112)), 2.0, (90, 62, 44))
        face.oval(128 + s * 54, 168, 16, 10, (222, 112, 96), soft=6)
    face.brush([(128, 146), (126, 160), (130, 166)], [1, 2.5, 1], (150, 100, 70))
    face.oval(128, 188, 8, 7, (182, 34, 30))
    hair = bez((0, 130), (60, 84), (76, 70), (84, 82)) + bez((84, 82), (100, 62), (116, 84), (128, 72)) + bez((128, 72), (140, 84), (156, 62), (172, 82)) + bez((172, 82), (180, 70), (196, 84), (256, 130)) + [(256, 0), (0, 0)]
    face.poly(hair, (28, 20, 18), rough=0.28)
    for x in (20, 236):
        face.poly([(x - 14, 110), (x + 14, 110), (x + 8, 208), (x - 8, 208)], (28, 20, 18))
    body = Tile("kokeshi_body", (222, 184, 130), 0.35, vary=0.05)
    for i in range(0, 256, 11):
        body.line([(i, 0), (i + RNG.uniform(-3, 3), 256)], 0.9, (192, 150, 98))
    red, green, dark = (176, 36, 28), (52, 110, 64), (50, 30, 22)
    for y, wide, c in ((12, 14, red), (28, 4, dark), (38, 3, green), (222, 3, green), (232, 5, dark), (246, 16, red)):
        body.line([(0, y), (256, y)], wide, c)
    for i in range(4):
        x = 32 + i * 64
        motif_flower(body, x, 112, 40, 8, red, (228, 176, 52))
        motif_flower(body, x + 32, 178, 26, 6, (214, 90, 100), (228, 176, 52), turn=0.5)
        body.brush([(x, 150), (x + 14, 186), (x + 4, 214)], [5, 4, 1], green)
        body.oval(x + 18, 160, 14, 6, green, angle=40)
        body.oval(x - 16, 190, 14, 6, green, angle=-40)
    return [face, body]


def koi():
    out = []
    for name, main, edge in (("koi_black", (36, 38, 52), (206, 170, 84)), ("koi_red", (196, 44, 32), (240, 190, 96)), ("koi_blue", (38, 96, 168), (178, 218, 230))):
        t = Tile(name, (238, 230, 212), 0.85, vary=0.05, grain=12)
        t.poly([(0, 0), (60, 0), (60, 256), (0, 256)], main)
        t.line([(62, 0), (62, 256)], 8, edge)
        for row in range(9):
            for k in range(9):
                cx, cy = 70 + row * 22, k * 32 + (row % 2) * 16
                t.paint(lambda d, m: d.pieslice([(cx - 16) * S, (cy - 16) * S, (cx + 26) * S, (cy + 16) * S], -90, 90, fill=255), main if row < 7 else edge)
                t.paint(lambda d, m: d.arc([(cx - 12) * S, (cy - 11) * S, (cx + 20) * S, (cy + 11) * S], -90, 90, fill=255, width=3 * S), edge)
        for y in (64, 192):                  # one eye on each side
            t.oval(30, y, 24, 24, (246, 242, 232))
            t.ring(30, y, 24, 4, edge)
            t.oval(33, y, 12, 12, (18, 14, 14), rough=0.2)
            t.oval(29, y - 4, 3.5, 3.5, (250, 250, 248))
        out.append(t)
    return out


def sail():
    t = Tile("sail", (206, 134, 60), 0.92, vary=0.14, grain=50)
    for x in range(0, 256, 42):
        t.line([(x, 0), (x, 256)], 3, (148, 92, 44), height=1.5)
    for x, y, w, h, c in ((30, 40, 50, 40, (220, 190, 130)), (160, 150, 44, 56, (160, 80, 50)), (100, 196, 40, 30, (226, 160, 84))):
        t.poly([(x, y), (x + w, y + 4), (x + w - 3, y + h), (x + 2, y + h - 4)], c, height=1.5)
        t.line([(x, y), (x + w, y + 4), (x + w - 3, y + h), (x + 2, y + h - 4), (x, y)], 1.5, (100, 66, 36))
    wrinkle(t, 4.0, 40)
    return t


def dial():
    t = Tile("dial", (236, 226, 198), 0.5, vary=0.05)
    dark, red = (44, 34, 28), (166, 40, 30)
    for r, w in ((124, 4), (108, 1.5), (60, 1.5)):
        t.ring(128, 128, r, w, dark)
    for i in range(72):
        a = math.tau * i / 72
        inner = 108 if i % 6 else 100
        t.line([(128 + inner * math.cos(a), 128 + inner * math.sin(a)), (128 + 122 * math.cos(a), 128 + 122 * math.sin(a))], 1.4, dark)
    for k, (reach, wide, colour) in enumerate(((44, 8, (150, 120, 80)), (88, 13, dark))):
        for i in range(4):
            a = i * math.pi / 2 + (math.pi / 4 if k == 0 else 0)
            tip = (128 + reach * math.cos(a), 128 + reach * math.sin(a))
            for s, c in ((1, colour), (-1, (214, 192, 148))):
                t.poly([tip, (128 + wide * math.cos(a + s * math.pi / 2), 128 + wide * math.sin(a + s * math.pi / 2)), (128, 128)], c)
    for letter, x, y in (("N", 128, 30), ("E", 226, 128), ("S", 128, 226), ("W", 30, 128)):
        t.text((x, y + 12 if letter == "N" else y), letter, 26, red if letter == "N" else dark)
    return t


def letter():
    t = Tile("letter", (226, 208, 168), 0.9, vary=0.09, grain=50)
    ink = (60, 48, 44)
    for y, a, b in ((104, 60, 196), (128, 72, 210), (152, 72, 172)):
        pts = [(x, y + math.sin(x * 0.55) * 3 + math.sin(x * 0.19) * 2) for x in range(a, b, 3)]
        for k in range(0, len(pts) - 7, 9):
            t.line(pts[k:k + 8], 2.0, ink)
    t.poly([(184, 24), (232, 26), (230, 84), (182, 82)], (240, 232, 214))
    t.poly([(190, 31), (225, 33), (224, 76), (189, 74)], (96, 136, 150))
    t.oval(207, 45, 7, 7, (232, 176, 80))
    t.poly([(190, 74), (204, 54), (214, 64), (220, 56), (224, 76)], (54, 92, 68))
    for r in (24, 30):
        t.ring(170, 64, r, 1.6, (130, 60, 60))
    for y in (54, 64, 74):
        t.line([(116, y), (160, y + 1)], 1.6, (130, 60, 60))
    t.blend(np.clip((noise(t.w, t.h, 30 * S) - 0.62) * 3, 0, 1) * 0.35, (176, 140, 96))
    return t


def doll_face():
    t = Tile("doll_face", (240, 214, 196), 0.2, vary=0.02)
    for s in (-1, 1):
        cx = 128 + s * 36
        t.oval(cx, 126, 18, 13, (248, 246, 240))
        t.oval(cx, 126, 11, 11, (72, 112, 140))
        t.oval(cx, 126, 5, 5, (18, 14, 16))
        t.oval(cx - 4, 122, 3, 3, (250, 250, 250))
        t.line(bez((cx - 20, 122), (cx - 8, 108), (cx + 8, 108), (cx + 20, 122)), 4, (60, 36, 28))
        for i in range(4):
            x = cx - 14 + i * 9
            t.line([(x, 113), (x + s * 3, 104)], 1.4, (60, 36, 28))
        t.line(bez((cx - 20, 100), (cx - 6, 90), (cx + 6, 90), (cx + 20, 98)), 2.4, (130, 86, 60))
        t.oval(128 + s * 56, 160, 22, 16, (232, 140, 134), soft=9)
    t.brush([(122, 156), (128, 162), (134, 156)], [1, 3, 1], (188, 140, 122))
    t.poly(bez((110, 184), (120, 174), (124, 180), (128, 182)) + bez((128, 182), (132, 180), (136, 174), (146, 184)) + bez((146, 184), (136, 198), (120, 198), (110, 184)), (182, 58, 62))
    crack = [(188, 18), (174, 46), (184, 66), (162, 90), (168, 108), (150, 120), (156, 140), (146, 152)]
    t.line(crack, 2.6, (92, 70, 60), height=-4)
    t.line([(184, 66), (208, 84), (212, 104)], 1.6, (92, 70, 60), height=-3)
    t.line([(162, 90), (146, 86)], 1.2, (92, 70, 60), height=-2)
    t.blend(np.clip((noise(t.w, t.h, 40 * S) - 0.6) * 3, 0, 1) * 0.25, (176, 150, 120))
    return t


def diary():
    t = Tile("diary", (116, 52, 34), 0.5, vary=0.16, grain=24)
    wrinkle(t, 2.4, 6)
    gold = (206, 158, 66)
    kw = dict(rough=0.32, metal=0.9, height=-1.5)
    for inset, w in ((16, 5), (28, 1.8)):
        t.line([(inset, inset), (256 - inset, inset), (256 - inset, 256 - inset), (inset, 256 - inset), (inset, inset)], w, gold, **kw)
    for x, y, sx, sy in ((34, 34, 1, 1), (222, 34, -1, 1), (34, 222, 1, -1), (222, 222, -1, -1)):
        t.line(bez((x, y + sy * 34), (x + sx * 2, y + sy * 8), (x + sx * 8, y + sy * 2), (x + sx * 34, y)), 2.4, gold, **kw)
        t.oval(x + sx * 11, y + sy * 11, 4, 4, gold, **kw)
    t.text((128, 100), "DIARY", 34, gold, **kw)
    motif_flower(t, 128, 160, 30, 8, gold, (116, 52, 34), **kw)
    t.blend(np.clip((noise(t.w, t.h, 40 * S) - 0.58) * 3, 0, 1) * 0.3, (166, 100, 66), rough=0.75)
    return t


def brass_etched():
    t = Tile("brass_etched", (198, 150, 72), 0.3, 1.0, vary=0.1, grain=30)
    dark = (116, 82, 40)
    kw = dict(rough=0.55, height=-2.5)
    for y in (10, 26, 112, 144, 230, 246):
        t.line([(0, y), (256, y)], 3, dark, **kw)
    for x in range(0, 257, 32):
        motif_flower(t, x, 70, 30, 8, dark, (210, 162, 80), **kw)
        motif_flower(t, x, 70, 18, 8, (206, 158, 76), dark, turn=0.4, rough=0.3, height=2)
        t.line(bez((x, 224), (x + 10, 180), (x + 22, 180), (x + 16, 156)) + bez((x + 16, 156), (x + 10, 180), (x + 22, 200), (x + 32, 224)), 2.6, dark, **kw)
        t.oval(x + 16, 128, 6, 6, dark, **kw)
        t.oval(x, 18, 3, 3, dark, **kw)
        t.oval(x, 238, 3, 3, dark, **kw)
    t.mottle(0.07, 6, 0.12)
    return t


def rough_metals():
    iron = Tile("iron", (58, 56, 55), 0.55, 0.75, vary=0.2, grain=14)
    wrinkle(iron, 3.0, 5)
    iron.blend(np.clip((noise(iron.w, iron.h, 26 * S) - 0.6) * 4, 0, 1) * 0.5, (108, 70, 46), rough=0.75, metal=0.3)
    rust = Tile("rust", (100, 62, 42), 0.72, 0.55, vary=0.32, grain=20)
    wrinkle(rust, 4.0, 6)
    rust.blend(np.clip((noise(rust.w, rust.h, 30 * S) - 0.5) * 4, 0, 1), (162, 82, 40), rough=0.88, metal=0.2)
    rust.blend(np.clip((noise(rust.w, rust.h, 18 * S) - 0.62) * 5, 0, 1), (70, 58, 52), rough=0.45, metal=0.85)
    return [iron, rust]


def hide_drum():
    hide = Tile("hide", (216, 192, 148), 0.7, vary=0.12, grain=40)
    wrinkle(hide, 1.4, 4)
    hide.oval(128, 128, 62, 62, (174, 144, 104), soft=20)
    hide.oval(128, 128, 40, 40, (80, 62, 48), soft=5)
    for r, c in ((112, (150, 112, 76)), (122, (112, 78, 50))):
        hide.ring(128, 128, r, 4, c)
    paint = Tile("drum_paint", (170, 40, 30), 0.3, vary=0.1)
    yellow, green, cream = (232, 172, 36), (30, 108, 72), (238, 226, 198)
    for y, w, c in ((18, 34, green), (40, 8, cream), (238, 34, green), (216, 8, cream), (128, 6, yellow)):
        paint.line([(0, y), (256, y)], w, c, round_ends=False)
    for i in range(9):
        x = i * 32
        paint.poly([(x, 50), (x + 16, 90), (x + 32, 50)], yellow)
        paint.poly([(x, 206), (x + 16, 166), (x + 32, 206)], yellow)
        motif_flower(paint, x + 16, 128, 22, 6, cream, yellow)
        paint.oval(x, 18, 8, 8, yellow)
        paint.oval(x, 238, 8, 8, yellow)
    return [hide, paint]


def weaves():
    w = Tile("weave", (176, 136, 76), 0.65, vary=0.14, grain=20)
    step = 21
    for gy in range(0, 256, step):
        for gx in range(0, 256, step):
            across = ((gx // step) + (gy // step)) % 2
            for k in range(3):
                if across:
                    y = gy + 3 + k * 7
                    w.line([(gx - 1, y), (gx + step + 1, y)], 5.4, (196, 156, 90), height=2.5 - k * 0.2)
                else:
                    x = gx + 3 + k * 7
                    w.line([(x, gy - 1), (x, gy + step + 1)], 5.4, (160, 120, 62), height=2.5)
    band = Tile("clay_band", (170, 88, 52), 0.82, vary=0.16, grain=26)
    wrinkle(band, 2.0, 6)
    dark, pale = (108, 52, 32), (206, 128, 82)
    kw = dict(height=-3)
    for y in (14, 34, 116, 140, 222, 242):
        band.line([(0, y), (256, y)], 4, dark, **kw)
    for x in range(0, 257, 32):
        band.poly([(x, 38), (x + 16, 112), (x + 32, 38)], pale, height=2)
        band.line([(x, 38), (x + 16, 112), (x + 32, 38)], 3, dark, **kw)
        band.oval(x + 16, 58, 5, 5, dark, **kw)
        band.ring(x, 180, 13, 3, dark, **kw)
        band.oval(x, 180, 4, 4, dark, **kw)
        for y in (128, 232, 24):
            band.oval(x + 8, y, 3.4, 3.4, dark, **kw)
            band.oval(x + 24, y, 3.4, 3.4, dark, **kw)
    return [w, band]


def inlay_shell():
    t = Tile("inlay", (86, 44, 28), 0.3, vary=0.14, grain=26)
    for i in range(0, 256, 12):
        t.line([(0, i), (256, i + RNG.uniform(-8, 8))], 1.0, (56, 28, 18))
    pale, mid = (228, 196, 138), (176, 116, 62)
    for inset, w, c in ((14, 6, pale), (26, 3, mid)):
        t.line([(inset, inset), (256 - inset, inset), (256 - inset, 256 - inset), (inset, 256 - inset), (inset, inset)], w, c)
    motif_flower(t, 128, 128, 66, 8, pale, mid)
    motif_flower(t, 128, 128, 32, 8, mid, pale, turn=0.4)
    for x, y in ((56, 56), (200, 56), (56, 200), (200, 200)):
        motif_flower(t, x, y, 22, 4, pale, mid, turn=0.78)
    shell = Tile("shell", (240, 232, 214), 0.16, vary=0.05, grain=40)
    n = noise(shell.w, shell.h, 26 * S)
    for k in range(46):
        x = k * 6 + RNG.uniform(-2, 2)
        shell.line([(x, 0), (x + 10, 128), (x + 4, 256)], RNG.uniform(0.8, 2.4), (222, 198, 168), soft=0.8, height=0.8)
    shell.blend(np.clip((n - 0.55) * 3, 0, 1) * 0.4, (214, 168, 130))
    return [t, shell]


def normal_from(height):
    h = gaussian_filter(height, 0.8)
    gy, gx = np.gradient(h)
    n = np.dstack([-gx * 0.55, gy * 0.55, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2)[..., None]
    return ((n * 0.5 + 0.5) * 255 + 0.5).astype("uint8")


def main():
    tiles = plain() + [daruma(), noh(), kitsune(), kantha(), alpona(), kintsugi(), photo(), hagoita(), fan(), pati(), lantern(), brocade(),
                       sail(), dial(), omamori(), letter(), doll_face(), diary(), brass_etched()] + neko() + kokeshi() + koi() + rough_metals() + hide_drum() + weaves() + inlay_shell()
    missing = set(TILES) - {t.name for t in tiles}
    assert not missing, missing
    colour = Image.new("RGB", (SIDE, SIDE), (128, 128, 128))
    normal = Image.new("RGB", (SIDE, SIDE), (128, 128, 255))
    orm = Image.new("RGB", (SIDE, SIDE), (0, 160, 0))
    for t in tiles:
        x, y, w, h = TILES[t.name]
        colour.paste(t.colour.resize((w, h), Image.LANCZOS), (x, y))
        small = np.asarray(t.height.resize((w, h), Image.BILINEAR), float)
        normal.paste(Image.fromarray(normal_from(small)), (x, y))
        orm.paste(Image.merge("RGB", [c.resize((w, h), Image.BILINEAR) for c in (t.glow, t.rough, t.metal)]), (x, y))
    OUT.mkdir(parents=True, exist_ok=True)
    colour.save(OUT / "atlas_colour.jpg", quality=93, subsampling=0)
    normal.save(OUT / "atlas_normal.png")
    orm.save(OUT / "atlas_orm.png")
    print("painted", len(tiles), "tiles")


main()
