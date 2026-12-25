"""Paints the wall writing and the damp stains of the two haunted houses, one atlas for each.

.venv/Scripts/python games/island/art/school_writing.py

Each atlas is 1024 x 1024: four rows of writing (1024 x 192) and one row of four stains (256 x 256).
"""
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from bangla_signs import ISLAND, text_mask

# Writing: (text, colour)
TEXTS = {
    "mansion": [("ফিরে যাও", (132, 18, 8)), ("সে নাম ধরে ডাকে", (30, 16, 10)), ("সাড়া দিও না", (146, 24, 10)), ("মা, আমার ভয় করছে", (136, 44, 24))],
    "school": [("帰れ", (110, 16, 10)), ("見ないで", (44, 30, 24)), ("後ろにいる", (110, 16, 10)), ("放課後は早く帰ること", (214, 214, 204))],
}
ROW, STAIN = 192, 256
# The names over the school's doors: sick room, staff, science, music, toilets, caretaker.
SIGNS = ["保健室", "職員室", "理科室", "音楽室", "便所", "用務員室"]


def writing(rng, text, colour):
    """Uneven hand writing: worn in places, with a few drips."""
    mask = text_mask(text, 150, bold=True)
    scale = min(1.0, 940 / mask.width, 140 / mask.height)
    mask = mask.resize((int(mask.width * scale), int(mask.height * scale)), Image.LANCZOS)
    alpha = Image.new("L", (1024, ROW))
    alpha.paste(mask, ((1024 - mask.width) // 2, 12))
    drip = ImageDraw.Draw(alpha)
    for _ in range(22):
        x, y = rng.randrange(60, 960), rng.randrange(30, 150)
        if alpha.getpixel((x, y)) > 200:
            drip.line((x, y, x, y + rng.randrange(14, 44)), fill=200, width=rng.randrange(2, 5))
    wear = Image.effect_noise((128, 24), 90).resize((1024, ROW), Image.BICUBIC).point(lambda v: min(255, max(90, v * 2 - 40)))
    image = Image.new("RGBA", (1024, ROW), colour + (0,))
    image.putalpha(ImageChops.multiply(alpha, wear))
    return image


def stain(rng):
    """Damp that crept out of the wall, with a darker edge."""
    blot = Image.new("L", (STAIN, STAIN))
    draw = ImageDraw.Draw(blot)
    for _ in range(26):
        x, y, r = rng.gauss(128, 36), rng.gauss(110, 34), rng.uniform(12, 44)
        draw.ellipse((x - r, y - r, x + r, y + r), fill=255)
    for _ in range(7):
        x = rng.uniform(70, 190)
        draw.line((x, 120, x + rng.uniform(-8, 8), rng.uniform(180, 240)), fill=220, width=rng.randrange(4, 12))
    blot = blot.filter(ImageFilter.GaussianBlur(5))
    edge = blot.filter(ImageFilter.FIND_EDGES).filter(ImageFilter.GaussianBlur(3))
    grain = Image.effect_noise((64, 64), 70).resize((STAIN, STAIN), Image.BICUBIC)
    alpha = ImageChops.add(ImageChops.multiply(blot, grain).point(lambda v: int(v * 0.8)), edge.point(lambda v: min(150, v * 5)))
    border = Image.new("L", (STAIN, STAIN))
    ImageDraw.Draw(border).rectangle((14, 14, STAIN - 15, STAIN - 15), fill=255)
    image = Image.new("RGBA", (STAIN, STAIN), (38, 28, 14, 0))
    image.putalpha(ImageChops.multiply(alpha, border.filter(ImageFilter.GaussianBlur(8))))
    return image


def signs(rng):
    """Six old name plates, two across and three down."""
    image = Image.new("RGBA", (1024, 432), (150, 132, 98, 255))
    draw = ImageDraw.Draw(image)
    for i, text in enumerate(SIGNS):
        x, y = i % 2 * 512, i // 2 * 144
        draw.rectangle((x + 6, y + 6, x + 505, y + 137), outline=(48, 34, 22), width=12)
        mask = text_mask(text, 100)
        image.paste(Image.new("RGB", mask.size, (28, 20, 14)), (x + (512 - mask.width) // 2, y + (144 - mask.height) // 2), mask)
    for _ in range(900):
        x, y = rng.randrange(1024), rng.randrange(432)
        draw.ellipse((x, y, x + rng.randrange(2, 9), y + rng.randrange(2, 6)), fill=(112, 94, 66))
    return image


def main():
    for house, texts in TEXTS.items():
        rng = random.Random(house)
        atlas = Image.new("RGBA", (1024, 1024), (38, 28, 14, 0))
        for i, (text, colour) in enumerate(texts):
            atlas.paste(writing(rng, text, colour), (0, i * ROW))
        for i in range(4):
            atlas.paste(stain(rng), (i * STAIN, 4 * ROW))
        atlas.save(ISLAND / "zones" / house / "writing.png", optimize=True)
    signs(random.Random("signs")).save(ISLAND / "zones" / "school" / "signs.png", optimize=True)


main()
