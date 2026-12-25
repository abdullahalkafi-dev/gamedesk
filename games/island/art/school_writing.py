"""Paints the wall writing and the damp stains of the two haunted houses, one atlas for each.

.venv/Scripts/python games/island/art/school_writing.py

Each atlas is 1024 x 1024: four rows of writing (1024 x 192) and one row of four stains (256 x 256).
"""
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from bangla_signs import ISLAND, text_mask

# Writing: (text, colour)
TEXTS = {
    "mansion": [("ফিরে যাও", (170, 30, 14)), ("সে নাম ধরে ডাকে", (30, 16, 10)), ("সাড়া দিও না", (112, 6, 2)), ("মা, আমার ভয় করছে", (136, 44, 24))],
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


def word(image, text, size, centre, colour):
    mask = text_mask(text, size)
    image.paste(Image.new("RGB", mask.size, colour), (centre[0] - mask.width // 2, centre[1] - mask.height // 2), mask)


def crayon(rng, draw, points, colour, width=7):
    """A child's line: it wobbles between the given points."""
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        path = [(x0 + (x1 - x0) * i / 8 + rng.uniform(-4, 4), y0 + (y1 - y0) * i / 8 + rng.uniform(-4, 4)) for i in range(9)]
        draw.line(path, fill=colour, width=width, joint="curve")


def board(rng):
    """Four papers for the walls: a hand washing poster, the timetable and two children's drawings."""
    image = Image.new("RGB", (1024, 1024), (188, 176, 140))
    draw = ImageDraw.Draw(image)
    ink, red, blue, green = (36, 28, 22), (140, 32, 20), (30, 58, 120), (40, 100, 46)
    word(image, "手を洗いましょう", 52, (256, 70), red)
    draw.ellipse((150, 170, 362, 382), outline=blue, width=10)
    for i in range(5):
        draw.rounded_rectangle((188 + i * 30, 220 - (i in (1, 2)) * 26, 212 + i * 30, 330), 12, outline=ink, width=6)
    word(image, "保健室より", 30, (370, 452), ink)
    word(image, "時間割", 56, (768, 52), ink)
    days, lessons = "月火水木金", ["こくご", "さんすう", "りか", "おんがく", "たいいく", "しゃかい", "ずこう"]
    for col, day in enumerate(days):
        word(image, day, 34, (567 + col * 100, 120), red)
        for row in range(5):
            word(image, rng.choice(lessons), 24, (567 + col * 100, 184 + row * 62), ink)
    for x in range(6):
        draw.line((517 + x * 100, 96, 517 + x * 100, 462), fill=ink, width=3)
    for y in (96, 150, 212, 274, 336, 398, 462):
        draw.line((517, y, 1017, y), fill=ink, width=3)
    for cell in (0, 512):                    # a house, the sun, two children; in the second one somebody else
        crayon(rng, draw, [(cell + 40, 930), (cell + 480, 930)], green, 14)
        crayon(rng, draw, [(cell + 70, 920), (cell + 70, 760), (cell + 160, 680), (cell + 250, 760), (cell + 250, 920)], blue)
        crayon(rng, draw, [(cell + 70, 760), (cell + 250, 760)], blue)
        draw.ellipse((cell + 390, 560, cell + 470, 640), outline=(176, 110, 20), width=9)
        for x, colour in ((cell + 300, red), (cell + 370, ink)):
            draw.ellipse((x - 24, 760, x + 24, 808), outline=colour, width=7)
            crayon(rng, draw, [(x, 808), (x, 870), (x - 25, 920)], colour)
            crayon(rng, draw, [(x, 870), (x + 25, 920)], colour)
            crayon(rng, draw, [(x - 30, 840), (x + 30, 840)], colour)
    for dx in range(-30, 31, 6):             # long hair over the whole face, at the window
        crayon(rng, draw, [(672 + dx, 790), (672 + dx * 1.4, 880)], (12, 10, 12), 6)
    word(image, "まどのおともだち", 34, (768, 985), red)
    word(image, "わたしのいえ", 34, (256, 985), ink)
    for y in (0, 512):
        draw.line((0, y, 1024, y), fill=(96, 82, 56), width=8)
    draw.line((512, 0, 512, 1024), fill=(96, 82, 56), width=8)
    age = Image.effect_noise((128, 128), 60).resize((1024, 1024), Image.BICUBIC).point(lambda v: max(0, v - 128))
    image.paste(Image.new("RGB", image.size, (110, 86, 50)), (0, 0), age)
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
    board(random.Random("board")).save(ISLAND / "zones" / "school" / "board.png", optimize=True)


main()
