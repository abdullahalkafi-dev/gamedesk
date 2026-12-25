"""Paints the textures the Japanese places need: tatami weave and the sheet with signs, scrolls and curtains.

python games/island/art/japan_textures.py
"""
import pathlib

import numpy as np
from PIL import Image, ImageDraw, ImageFont

TEX = pathlib.Path(__file__).resolve().parent.parent / "textures"
FONT = "C:/Windows/Fonts/YuGothB.ttc"
INK, PAPER, INDIGO, WHITE, WOOD, RED = (22, 18, 16), (226, 214, 186), (22, 34, 68), (232, 228, 214), (74, 48, 30), (150, 36, 24)


def tatami():
    size = 1024
    rng = np.random.default_rng(5)
    y, x = np.mgrid[0:size, 0:size] / size
    straw = 0.5 + 0.5 * np.cos(x * np.pi * 2 * 160)              # rush stems
    knots = 0.5 + 0.5 * np.cos(y * np.pi * 2 * 14 + np.round(x * 160) * np.pi)   # the cords that tie them
    fibre = np.repeat(rng.random((size // 8, size)), 8, axis=0)
    tone = np.repeat(rng.random((size, 256)), 4, axis=1)
    height = straw * 0.7 + 0.2 * knots ** 6
    shade = 0.78 + 0.2 * straw + 0.12 * (fibre - 0.5) + 0.14 * (tone - 0.5) - 0.12 * knots ** 12
    colour = np.dstack([shade * 176, shade * 160, shade * 104]).clip(0, 255)
    Image.fromarray(colour.astype("uint8")).save(TEX / "japan_tatami_diffuse.jpg", quality=92)
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 1.6
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 1.6
    normal = np.dstack([-dx, dy, np.ones_like(dx)])
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    Image.fromarray(((normal * 0.5 + 0.5) * 255).astype("uint8")).save(TEX / "japan_tatami_nor_gl.jpg", quality=92)


def font(size):
    return ImageFont.truetype(FONT, size)


def panel(sheet, box, back, ink, text, size, vertical=False, border=None):
    x, y, w, h = box
    draw = ImageDraw.Draw(sheet)
    draw.rectangle((x, y, x + w - 1, y + h - 1), fill=back)
    if border:
        draw.rectangle((x + 10, y + 10, x + w - 11, y + h - 11), outline=border, width=6)
    if vertical:
        step = size * 1.08
        top = y + h / 2 - step * (len(text) - 1) / 2
        for i, sign in enumerate(text):
            draw.text((x + w / 2, top + step * i), sign, font=font(size), fill=ink, anchor="mm")
    else:
        draw.text((x + w / 2, y + h / 2), text, font=font(size), fill=ink, anchor="mm")


def sheet():
    img = Image.new("RGB", (1024, 1024), PAPER)
    draw = ImageDraw.Draw(img)
    for x0, text in ((0, "一期一会"), (192, "花鳥風月")):
        draw.rectangle((x0, 0, x0 + 191, 511), fill=(96, 84, 62))
        panel(img, (x0 + 22, 46, 148, 420), PAPER, INK, text, 88, True)
        draw.rectangle((x0 + 120, 420, x0 + 148, 448), fill=RED)
    panel(img, (384, 0, 256, 256), WOOD, WHITE, "茶", 190, border=(196, 160, 96))
    panel(img, (640, 0, 384, 256), RED, WHITE, "らーめん", 84, border=WHITE)
    panel(img, (384, 256, 384, 256), (222, 208, 176), INK, "団子", 150, border=RED)
    panel(img, (0, 512, 512, 192), WOOD, (232, 196, 110), "修心道場", 108, border=(232, 196, 110))
    panel(img, (512, 512, 256, 256), INDIGO, WHITE, "ゆ", 200)
    panel(img, (768, 256, 256, 512), (44, 28, 20), (222, 180, 90), "桜山神社", 104, True, (222, 180, 90))
    panel(img, (0, 704, 512, 320), INDIGO, WHITE, "茶　処", 140)
    panel(img, (512, 768, 512, 256), (120, 30, 24), WHITE, "味　処", 130)
    for x0, y0, w, h in ((0, 704, 512, 320), (512, 768, 512, 256)):
        for i in range(1, 4):
            draw.rectangle((x0 + w * i // 4 - 3, y0 + h // 6, x0 + w * i // 4 + 3, y0 + h), fill=(8, 8, 10))
        draw.rectangle((x0, y0 + 16, x0 + w, y0 + 26), fill=WHITE)
    grain = np.random.default_rng(9).normal(0, 5, (1024, 1024, 1))
    Image.fromarray((np.array(img) + grain).clip(0, 255).astype("uint8")).save(TEX / "japan_sign.png")


if __name__ == "__main__":
    tatami()
    sheet()
    (TEX / "japan_tatami_nor_gl.jpg.import").exists() or (TEX / "japan_tatami_nor_gl.jpg.import").write_text(
        '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://textures/japan_tatami_nor_gl.jpg"\n\n'
        "[params]\n\ncompress/mode=2\ncompress/normal_map=1\nmipmaps/generate=true\n")
