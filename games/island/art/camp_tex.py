"""Paints the signs, maps, screens and the island flag of the military camp.

.venv/Scripts/python games/island/art/camp_tex.py  ->  zones/camp/tex/
"""
import json
import pathlib
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from bangla_signs import text_mask

OUT = pathlib.Path(__file__).resolve().parent.parent / "zones/camp/tex"
SIZE = (2048, 2048)
RNG = random.Random(4)

sheet = Image.new("RGB", SIZE, (40, 40, 40))
rects = {}
cursor = [0, 0, 0]


def place(name, picture):
    """Puts a picture on the sheet, row by row, and notes where."""
    x, y, tall = cursor
    if x + picture.width > SIZE[0]:
        x, y, tall = 0, y + tall + 4, 0
    sheet.paste(picture, (x, y))
    rects[name] = [(x + 1) / SIZE[0], (y + 1) / SIZE[1], (x + picture.width - 1) / SIZE[0], (y + picture.height - 1) / SIZE[1]]
    cursor[:] = [x + picture.width + 4, y, max(tall, picture.height)]


def write(picture, text, centre, height, colour, width=None):
    mask = text_mask(text, height)
    limit = width or picture.width - 30
    if mask.width > limit:
        mask = mask.resize((limit, max(1, mask.height * limit // mask.width)))
    picture.paste(Image.new("RGB", mask.size, colour), (centre[0] - mask.width // 2, centre[1] - mask.height // 2), mask)


def worn(picture, amount=0.16):
    """Sun bleaching, rain streaks and chips."""
    a = np.array(picture, float)
    h, w = a.shape[:2]
    noise = np.random.default_rng(RNG.randrange(1 << 30))
    soft = np.array(Image.fromarray((noise.random((h // 24 + 2, w // 24 + 2)) * 255).astype("uint8")).resize((w, h), Image.BICUBIC), float) / 255
    streak = np.array(Image.fromarray((noise.random((3, w // 5 + 2)) * 255).astype("uint8")).resize((w, h), Image.BICUBIC), float) / 255
    a *= 1 - amount * soft[..., None] - amount * 0.7 * streak[..., None] * np.linspace(0, 1, h)[:, None, None]
    chips = noise.random((h, w)) > 0.9985
    a[np.array(Image.fromarray((chips * 255).astype("uint8")).filter(ImageFilter.MaxFilter(3))) > 0] = (105, 66, 44)
    return Image.fromarray(np.clip(a, 0, 255).astype("uint8"))


def board(size, lines, back, edge=None):
    picture = Image.new("RGB", size, back)
    draw = ImageDraw.Draw(picture)
    if edge:
        draw.rectangle((8, 8, size[0] - 9, size[1] - 9), outline=edge, width=8)
    for text, y, height, colour in lines:
        write(picture, text, (size[0] // 2, int(size[1] * y)), height, colour)
    return worn(picture)


RED, WHITE, DARK, GREEN, YELLOW = (168, 32, 26), (232, 228, 214), (28, 30, 28), (44, 72, 48), (222, 170, 34)

place("restricted", board((512, 320), [("RESTRICTED AREA", 0.22, 62, WHITE), ("সংরক্ষিত এলাকা", 0.5, 70, WHITE),
                                        ("NO ENTRY  •  প্রবেশ নিষেধ", 0.79, 40, WHITE)], RED, WHITE))
place("stop", board((512, 320), [("STOP", 0.3, 120, RED), ("থামুন", 0.68, 90, RED)], WHITE, RED))
place("danger", board((512, 320), [("DANGER", 0.25, 90, DARK), ("বিপদ", 0.55, 80, DARK), ("HIGH VOLTAGE", 0.83, 46, DARK)], YELLOW, DARK))
place("nosmoking", board((512, 320), [("NO SMOKING", 0.3, 70, WHITE), ("ধূমপান নিষেধ", 0.68, 70, WHITE)], RED, WHITE))
for name, en, bn in (("hq", "HEADQUARTERS", "সদর দপ্তর"), ("barracks_a", "BARRACKS  A", "ব্যারাক  ক"),
                     ("barracks_b", "BARRACKS  B", "ব্যারাক  খ"), ("armoury", "ARMOURY", "অস্ত্রাগার"),
                     ("radar", "RADAR STATION", "রাডার কেন্দ্র"), ("comms", "SIGNALS", "যোগাযোগ"),
                     ("power", "POWER HOUSE", "বিদ্যুৎ ঘর"), ("mess", "MESS HALL", "ভোজনশালা"),
                     ("fuel", "FUEL STORE", "জ্বালানি ভাণ্ডার"), ("guard", "GUARD POST", "প্রহরা চৌকি"),
                     ("bunker", "BUNKER  7", "বাঙ্কার  ৭"), ("hangar", "WORKSHOP", "কর্মশালা")):
    place(name, board((496, 150), [(en, 0.32, 54, WHITE), (bn, 0.72, 50, WHITE)], GREEN, WHITE))


def chart(kind):
    """A wall map of a made-up coast with contour lines and pins."""
    w, h = 640, 408
    rng = np.random.default_rng(12 if kind == "map" else 31)
    field = sum(np.array(Image.fromarray((rng.random((n * 2, n * 3)) * 255).astype("uint8")).resize((w, h), Image.BICUBIC), float) / n ** 0.7
                for n in (2, 4, 9))
    field = (field - field.min()) / np.ptp(field) - np.linspace(-0.25, 0.3, w)[None, :] * 0.8
    a = np.zeros((h, w, 3)) + (214, 205, 170)
    a[field < 0.32] = (146, 170, 182)
    a[field > 0.62] = (196, 182, 138)
    lines = np.floor(field * 14)
    a[(lines != np.roll(lines, 1, 0)) | (lines != np.roll(lines, 1, 1))] *= 0.72
    a[:, ::64] *= 0.8
    a[::64] *= 0.8
    picture = Image.fromarray(a.astype("uint8"))
    draw = ImageDraw.Draw(picture)
    for _ in range(14):
        x, y = RNG.randrange(40, w - 40), RNG.randrange(40, h - 40)
        draw.ellipse((x - 6, y - 6, x + 6, y + 6), fill=RNG.choice([RED, DARK, (30, 70, 140)]))
        if RNG.random() < 0.5:
            draw.line((x, y, x + RNG.randrange(-110, 110), y + RNG.randrange(-70, 70)), fill=RED, width=3)
    write(picture, "SECTOR NORTH  •  উত্তর অঞ্চল" if kind == "map" else "PATROL PLAN  •  টহল", (w // 2, 24), 28, DARK)
    return worn(picture, 0.08)


place("map", chart("map"))
place("plan", chart("plan"))
paper = Image.new("RGB", (210, 300), (226, 221, 204))
ink = ImageDraw.Draw(paper)
write(paper, "REPORT  •  প্রতিবেদন", (105, 28), 20, DARK)
for y in range(56, 280, 13):
    ink.line((18, y, RNG.randrange(110, 194), y), fill=(96, 94, 88), width=3)
ink.ellipse((130, 232, 184, 286), outline=(150, 50, 50), width=3)
place("paper", worn(paper, 0.06))
place("poster", board((300, 420), [("STAY ALERT", 0.14, 44, DARK), ("সতর্ক থাকুন", 0.3, 44, DARK), ("Loose talk", 0.62, 30, RED),
                                    ("helps the enemy", 0.73, 30, RED)], (210, 196, 150), DARK))
place("hazard", worn(Image.fromarray(np.where(((np.add.outer(np.arange(64), np.arange(512)) // 40) % 2 == 0)[..., None], YELLOW, DARK).astype("uint8"))))
place("number", board((200, 110), [("GD-214", 0.5, 52, DARK)], (214, 210, 196), DARK))
OUT.mkdir(parents=True, exist_ok=True)
sheet.save(OUT / "signs.png")
(OUT / "signs.json").write_text(json.dumps(rects))

# computer and radio screens: green text and a sweep
screen = Image.new("RGB", (256, 192), (4, 22, 10))
ink = ImageDraw.Draw(screen)
for y in range(16, 120, 12):
    x = 12
    while x < RNG.randrange(80, 235):
        n = RNG.randrange(8, 36)
        ink.line((x, y, x + n, y), fill=(70, 220, 110), width=4)
        x += n + 7
for r in (20, 36, 52):
    ink.ellipse((190 - r, 140 - r, 190 + r, 140 + r), outline=(40, 160, 80), width=2)
ink.line((190, 140, 228, 104), fill=(120, 255, 160), width=3)
screen.save(OUT / "screen.png")

# the island flag: a white crane, wings up, on green
flag = Image.new("RGB", (1200, 800), (22, 110, 72))
ink = ImageDraw.Draw(flag)
S = 800 / 100


def shape(points):
    ink.polygon([((x + 25) * S, y * S) for x, y in points], fill=(242, 240, 230))


shape([(48, 52), (40, 40), (28, 27), (10, 16), (26, 18), (20, 24), (34, 28), (30, 33), (43, 36), (41, 41), (53, 47), (57, 53)])
shape([(55, 51), (60, 38), (71, 24), (90, 12), (80, 22), (86, 24), (74, 31), (79, 35), (68, 39), (71, 43), (62, 53)])
shape([(34, 54), (46, 49), (60, 50), (70, 57), (60, 63), (46, 61), (38, 57)])
shape([(64, 53), (71, 46), (73, 37), (78, 34), (82, 36), (92, 40), (82, 40), (77, 41), (77, 49), (68, 59)])
shape([(36, 55), (22, 62), (10, 64), (23, 58), (36, 52)])
for x in (44, 50):
    ink.line(((x + 25) * S, 60 * S, (x + 4) * S, 78 * S), fill=(242, 240, 230), width=9)
flag.resize((600, 400), Image.LANCZOS).save(OUT / "flag.png")

# camouflage for the nets: alpha holes and three greens
rng = np.random.default_rng(3)


def blobs(n):
    small = Image.fromarray((rng.random((n, n)) * 255).astype("uint8"))
    tiled = Image.new("L", (n * 3, n * 3))
    for i in range(3):
        for j in range(3):
            tiled.paste(small, (i * n, j * n))
    return np.array(tiled.resize((1536, 1536), Image.BICUBIC).crop((512, 512, 1024, 1024)), float) / 255


tone, holes = blobs(7), blobs(26) * 0.75 + blobs(64) * 0.25
camo = np.zeros((512, 512, 4), np.uint8)
camo[..., :3] = (70, 82, 48)
camo[tone > 0.56, :3] = (104, 98, 62)
camo[tone < 0.42, :3] = (44, 50, 34)
camo[..., :3] = np.clip(camo[..., :3] * (0.75 + 0.5 * blobs(96))[..., None], 0, 255)
camo[..., 3] = np.where(holes > 0.43, 255, 0)
Image.fromarray(camo).save(OUT / "camo.png")
print("atlas rows end at", cursor[1] + cursor[2], "of", SIZE[1])
