"""Paints the sign and picture atlas of the village and bazaar: shop boards, rickshaw art, board games, calendar.

Bangla needs real text shaping (joined letters, vowel signs), so the text goes through the Windows text engine.
python bangla_signs.py
"""
import ctypes, json, math, pathlib, random
from ctypes import wintypes
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from bangla_common import ATLAS

ISLAND = pathlib.Path(__file__).resolve().parent.parent
gdi, user = ctypes.WinDLL("gdi32"), ctypes.WinDLL("user32")
H = ctypes.c_void_p
gdi.CreateCompatibleDC.restype, gdi.CreateCompatibleDC.argtypes = H, [H]
gdi.CreateDIBSection.restype, gdi.CreateDIBSection.argtypes = H, [H, H, wintypes.UINT, ctypes.POINTER(H), H, wintypes.DWORD]
gdi.CreateFontW.restype, gdi.CreateFontW.argtypes = H, [ctypes.c_int] * 5 + [wintypes.DWORD] * 8 + [wintypes.LPCWSTR]
gdi.SelectObject.restype, gdi.SelectObject.argtypes = H, [H, H]
gdi.SetTextColor.argtypes = [H, wintypes.DWORD]
gdi.SetBkMode.argtypes = [H, ctypes.c_int]
gdi.GetTextExtentPoint32W.argtypes = [H, wintypes.LPCWSTR, ctypes.c_int, ctypes.POINTER(wintypes.SIZE)]
gdi.DeleteObject.argtypes = [H]
gdi.DeleteDC.argtypes = [H]
user.DrawTextW.argtypes = [H, wintypes.LPCWSTR, ctypes.c_int, ctypes.POINTER(wintypes.RECT), wintypes.UINT]


class BitmapHeader(ctypes.Structure):
    _fields_ = [("size", wintypes.DWORD), ("width", ctypes.c_long), ("height", ctypes.c_long), ("planes", wintypes.WORD), ("bits", wintypes.WORD),
                ("compression", wintypes.DWORD), ("image_size", wintypes.DWORD), ("x", ctypes.c_long), ("y", ctypes.c_long),
                ("used", wintypes.DWORD), ("important", wintypes.DWORD)]


def text_mask(text, size, face=None, bold=True):
    """The text as a tight white-on-black mask, `size` pixels high in font terms."""
    bangla = any("ঀ" <= c <= "৿" for c in text)
    face = face or ("Nirmala UI" if bangla else "Yu Gothic")
    dc = gdi.CreateCompatibleDC(None)
    font = gdi.CreateFontW(-size, 0, 0, 0, 700 if bold else 400, 0, 0, 0, 1, 0, 0, 4, 0, face)
    gdi.SelectObject(dc, font)
    extent = wintypes.SIZE()
    gdi.GetTextExtentPoint32W(dc, text, len(text), ctypes.byref(extent))
    w, h = extent.cx + size, int(size * 1.8)
    header = BitmapHeader(ctypes.sizeof(BitmapHeader), w, -h, 1, 32, 0, 0, 0, 0, 0, 0)
    bits = H()
    bitmap = gdi.CreateDIBSection(dc, ctypes.byref(header), 0, ctypes.byref(bits), None, 0)
    gdi.SelectObject(dc, bitmap)
    gdi.SetTextColor(dc, 0xFFFFFF)
    gdi.SetBkMode(dc, 1)
    rect = wintypes.RECT(0, 0, w, h)
    user.DrawTextW(dc, text, -1, ctypes.byref(rect), 0x1 | 0x4 | 0x20 | 0x800)
    gdi.GdiFlush()
    data = ctypes.string_at(bits, w * h * 4)
    image = Image.fromarray(np.frombuffer(data, np.uint8).reshape(h, w, 4)[..., 1].copy())
    for thing in (font, bitmap):
        gdi.DeleteObject(thing)
    gdi.DeleteDC(dc)
    return image.crop(image.getbbox())


def put(im, text, box, color, outline=None, face=None, size=None):
    """Text centred in box (x0, y0, x1, y1), as large as fits."""
    x0, y0, x1, y1 = box
    mask = text_mask(text, size or int((y1 - y0) * 1.1), face)
    scale = min(1.0, (x1 - x0) / mask.width, (y1 - y0) / mask.height)
    mask = mask.resize((max(1, int(mask.width * scale)), max(1, int(mask.height * scale))), Image.LANCZOS)
    pos = (int((x0 + x1 - mask.width) / 2), int((y0 + y1 - mask.height) / 2))
    if outline:
        pad = Image.new("L", (mask.width + 12, mask.height + 12))
        pad.paste(mask, (6, 6))
        im.paste(Image.new("RGB", pad.size, outline), (pos[0] - 3, pos[1] - 3), pad.filter(ImageFilter.MaxFilter(7)))
    im.paste(Image.new("RGB", mask.size, color), pos, mask)


def flower(d, x, y, r, petals, centre):
    for i in range(8):
        a = i / 8 * math.tau
        d.ellipse((x + math.cos(a) * r - r * .6, y + math.sin(a) * r - r * .6, x + math.cos(a) * r + r * .6, y + math.sin(a) * r + r * .6), fill=petals)
    d.ellipse((x - r * .7, y - r * .7, x + r * .7, y + r * .7), fill=centre)


def bangla_board(title, line, bg, fg, accent):
    def draw(im):
        d = ImageDraw.Draw(im)
        w, h = im.size
        d.rectangle((0, 0, w, h), fill=bg)
        d.rectangle((7, 7, w - 8, h - 8), outline=accent, width=6)
        d.rectangle((17, 17, w - 18, h - 18), outline=fg, width=2)
        for x in (44, w - 44):
            flower(d, x, h // 2, 13, accent, fg)
        light = sum(ImageDraw.ImageColor.getrgb(bg)) > 560
        put(im, title, (64, 25, w - 64, int(h * .66)), fg, None if light else "#1a1210")
        put(im, line, (64, int(h * .68), w - 64, h - 18), accent)
    return draw


def japanese_board(title, bg, fg):
    def draw(im):
        d = ImageDraw.Draw(im)
        w, h = im.size
        rng = random.Random(title)
        d.rectangle((0, 0, w, h), fill=bg)
        for y in range(0, h, 3):
            shade = rng.randint(-10, 10)
            d.line((0, y, w, y + rng.randint(-2, 2)), fill=tuple(max(0, c + shade) for c in ImageDraw.ImageColor.getrgb(bg)), width=2)
        d.rectangle((6, 6, w - 7, h - 7), outline=fg, width=3)
        put(im, title, (34, 22, w - 80, h - 22), fg)
        d.rectangle((w - 68, h - 70, w - 26, h - 28), fill="#b0261e")
        put(im, "印", (w - 62, h - 64, w - 32, h - 34), "#f4e8d0")
    return draw


def paper(text, bg, fg, vertical=True):
    def draw(im):
        d = ImageDraw.Draw(im)
        w, h = im.size
        d.rectangle((0, 0, w, h), fill=bg)
        if vertical:
            parts = text.split("|") if "|" in text else list(text)  # Bangla is stacked by syllable
            step = (h - 30) / len(parts)
            for i, c in enumerate(parts):
                put(im, c, (14, int(15 + i * step), w - 14, int(15 + (i + 1) * step - 4)), fg)
        else:
            put(im, text, (18, 18, w - 18, h - 18), fg)
    return draw


def rickshaw_art(kind):
    """Bright hand-painted panel: river and village, or a peacock, inside a flower border."""
    def draw(im):
        d = ImageDraw.Draw(im)
        w, h = im.size
        rng = random.Random(kind)
        for y in range(h):
            t = y / h
            d.line((0, y, w, y), fill=(int(250 - 60 * t), int(150 + 70 * t), int(70 + 150 * t)) if kind != "peacock" else (int(20 + 40 * t), int(90 + 60 * t), int(150 - 30 * t)))
        if kind == "river":
            d.ellipse((w * .68, h * .12, w * .84, h * .44), fill="#ffd21a", outline="#e0401c", width=5)
            d.polygon([(0, h * .55), (w * .2, h * .34), (w * .4, h * .55), (w * .62, h * .4), (w, h * .58), (w, h), (0, h)], fill="#178a3c")
            d.polygon([(0, h * .66), (w, h * .62), (w, h), (0, h)], fill="#1468c4")
            for _ in range(70):
                x, y = rng.uniform(0, w), rng.uniform(h * .68, h * .95)
                d.line((x, y, x + rng.uniform(10, 34), y), fill="#bfe4ff", width=3)
            d.pieslice((w * .28, h * .62, w * .66, h * .88), 0, 180, fill="#7a2c10", outline="#ffce3a", width=4)
            d.polygon([(w * .45, h * .42), (w * .45, h * .73), (w * .63, h * .7)], fill="#e8262c", outline="#fff3d0")
            for x, y in ((w * .12, h * .5), (w * .86, h * .5), (w * .93, h * .57)):
                d.line((x, y + h * .14, x + 8, y - h * .12), fill="#5a3416", width=9)
                for i in range(9):
                    a = math.pi + i / 8 * math.pi
                    d.line((x + 8, y - h * .12, x + 8 + math.cos(a) * 52, y - h * .12 + math.sin(a) * 36 + 14), fill="#0f6b2a", width=9)
        else:
            cx, cy = w * .5, h * .78
            for ring, n, length, c in ((0, 17, h * .7, "#0b7a52"), (1, 13, h * .54, "#14a06a"), (2, 9, h * .38, "#e0a818")):
                for i in range(n):
                    a = math.pi + (i + .5) / n * math.pi
                    x, y = cx + math.cos(a) * length * 1.5, cy + math.sin(a) * length
                    d.line((cx, cy, x, y), fill=c, width=14)
                    d.ellipse((x - 18, y - 18, x + 18, y + 18), fill=c, outline="#ffe25a", width=3)
                    d.ellipse((x - 8, y - 8, x + 8, y + 8), fill="#1c3fb0", outline="#19c8d8", width=3)
            d.ellipse((cx - 30, cy - 62, cx + 30, cy + 34), fill="#1747c8", outline="#ffd23a", width=3)
            d.line((cx, cy - 56, cx + 4, cy - 112), fill="#1747c8", width=20)
            d.ellipse((cx - 12, cy - 132, cx + 22, cy - 102), fill="#1747c8")
            d.polygon([(cx + 20, cy - 122), (cx + 42, cy - 114), (cx + 20, cy - 108)], fill="#f09018")
            d.ellipse((cx + 5, cy - 122, cx + 11, cy - 116), fill="white")
            for i in range(3):
                d.line((cx + 2, cy - 128, cx - 14 + i * 14, cy - 152), fill="#ffd23a", width=3)
                d.ellipse((cx - 19 + i * 14, cy - 158, cx - 9 + i * 14, cy - 148), fill="#19c8d8")
        d.rectangle((0, 0, w - 1, h - 1), outline="#c8181c", width=16)
        d.rectangle((16, 16, w - 17, h - 17), outline="#ffd21a", width=6)
        for x in range(30, w, 52):
            for y in (9, h - 10):
                flower(d, x, y, 6, "#ffd21a", "#0b7a52")
        if kind == "river":
            put(im, "মায়ের দোয়া", (w * .08, h * .09, w * .6, h * .3), "#fff6d8", "#a00c14")
    return draw


def carrom(im):
    d = ImageDraw.Draw(im)
    s = im.width
    d.rectangle((0, 0, s, s), fill="#d9b06a")
    for y in range(0, s, 4):
        d.line((0, y, s, y), fill="#d2a75f")
    for x, y in ((24, 24), (s - 24, 24), (24, s - 24), (s - 24, s - 24)):
        d.ellipse((x - 17, y - 17, x + 17, y + 17), fill="#161210")
    for k in (46, 62):
        for a, b in (((k + 14, k), (s - k - 14, k)), ((k + 14, s - k), (s - k - 14, s - k)), ((k, k + 14), (k, s - k - 14)), ((s - k, k + 14), (s - k, s - k - 14))):
            d.line((*a, *b), fill="#3a2414", width=3)
    for x in (54, s - 54):
        for y in (54, s - 54):
            d.ellipse((x - 9, y - 9, x + 9, y + 9), fill="#b02a1c")
    d.ellipse((s / 2 - 46, s / 2 - 46, s / 2 + 46, s / 2 + 46), outline="#b02a1c", width=4)
    for ring, n, r in ((1, 6, 17), (2, 12, 34)):
        for i in range(n):
            a = i / n * math.tau
            x, y = s / 2 + math.cos(a) * r, s / 2 + math.sin(a) * r
            d.ellipse((x - 8, y - 8, x + 8, y + 8), fill="#1c1a18" if i % 2 else "#f2ead6")
    d.ellipse((s / 2 - 8, s / 2 - 8, s / 2 + 8, s / 2 + 8), fill="#c81c24")


def ludo(im):
    d = ImageDraw.Draw(im)
    s = im.width
    c = s / 15
    d.rectangle((0, 0, s, s), fill="#f4efe2")
    colors = ("#c8201c", "#108a3c", "#e8b810", "#1456b8")
    for (x, y), col in zip(((0, 0), (9, 0), (9, 9), (0, 9)), colors):
        d.rectangle((x * c, y * c, (x + 6) * c, (y + 6) * c), fill=col)
        d.rectangle(((x + 1) * c, (y + 1) * c, (x + 5) * c, (y + 5) * c), fill="#f4efe2")
        for px, py in ((2, 2), (4, 2), (2, 4), (4, 4)):
            d.ellipse(((x + px - .6) * c, (y + py - .6) * c, (x + px + .6) * c, (y + py + .6) * c), fill=col)
    for k in range(1, 6):
        d.rectangle((k * c, 7 * c, (k + 1) * c, 8 * c), fill=colors[0])
        d.rectangle((7 * c, k * c, 8 * c, (k + 1) * c), fill=colors[1])
        d.rectangle(((14 - k) * c, 7 * c, (15 - k) * c, 8 * c), fill=colors[2])
        d.rectangle((7 * c, (14 - k) * c, 8 * c, (15 - k) * c), fill=colors[3])
    for i in range(16):
        d.line((i * c, 6 * c, i * c, 9 * c), fill="#4a4438", width=2)
        d.line((6 * c, i * c, 9 * c, i * c), fill="#4a4438", width=2)
    for k in (6, 7, 8, 9):
        d.line((0, k * c, s, k * c), fill="#4a4438", width=2)
        d.line((k * c, 0, k * c, s), fill="#4a4438", width=2)
    for tri, col in zip(([(6, 6), (6, 9)], [(6, 6), (9, 6)], [(9, 6), (9, 9)], [(6, 9), (9, 9)]), colors):
        d.polygon([(tri[0][0] * c, tri[0][1] * c), (tri[1][0] * c, tri[1][1] * c), (7.5 * c, 7.5 * c)], fill=col, outline="#4a4438")


def calendar(im):
    d = ImageDraw.Draw(im)
    w, h = im.size
    d.rectangle((0, 0, w, h), fill="#f6f0e0")
    d.rectangle((0, 0, w, h * .4), fill="#2a86c8")
    d.polygon([(0, h * .4), (0, h * .27), (w * .35, h * .2), (w * .7, h * .3), (w, h * .23), (w, h * .4)], fill="#1c7c38")
    d.ellipse((w * .68, h * .04, w * .86, h * .16), fill="#f8c81c")
    put(im, "পৌষ ১৪৩৩", (20, h * .42, w - 20, h * .52), "#b01c1c")
    digits = str.maketrans("0123456789", "০১২৩৪৫৬৭৮৯")
    for day in range(1, 31):
        k = day + 1
        x, y = 16 + k % 7 * (w - 32) / 7, h * .56 + k // 7 * h * .082
        put(im, str(day).translate(digits), (x + 3, y, x + (w - 32) / 7 - 3, y + h * .06), "#b01c1c" if k % 7 == 6 else "#201c18")


def clock(im):
    d = ImageDraw.Draw(im)
    s = im.width
    d.rectangle((0, 0, s, s), fill="#2c2420")
    d.ellipse((6, 6, s - 6, s - 6), fill="#c89c44")
    d.ellipse((18, 18, s - 18, s - 18), fill="#f4ecd8")
    for i, n in enumerate("১২,১,২,৩,৪,৫,৬,৭,৮,৯,১০,১১".split(",")):
        a = i / 12 * math.tau - math.pi / 2
        x, y = s / 2 + math.cos(a) * s * .34, s / 2 + math.sin(a) * s * .34
        put(im, n, (x - 19, y - 14, x + 19, y + 14), "#241c14")
    d.line((s / 2, s / 2, s / 2 - 46, s / 2 - 30), fill="#181410", width=10)
    d.line((s / 2, s / 2, s / 2 + 74, s / 2 - 44), fill="#181410", width=6)
    d.ellipse((s / 2 - 10, s / 2 - 10, s / 2 + 10, s / 2 + 10), fill="#b02018")


def notice(im):
    d = ImageDraw.Draw(im)
    w, h = im.size
    rng = random.Random(4)
    d.rectangle((0, 0, w, h), fill="#8a6438")
    for _ in range(2500):
        x, y = rng.randrange(w), rng.randrange(h)
        d.rectangle((x, y, x + 3, y + 3), fill=rng.choice(("#96703f", "#7c5830", "#a07c4a")))
    put(im, "নোটিশ বোর্ড ・ お知らせ", (24, 10, w - 24, 66), "#fff2d0", "#38220e")
    cards = (("#f4f0e4", "ক্রিকেট ম্যাচ", "শুক্রবার বিকেল ৪টা"), ("#f8e8a8", "নৌকা বাইচ", "নদীর ঘাটে"), ("#d8ecf4", "夏祭り", "土曜日の夜"),
             ("#f4d8d8", "ক্যারম প্রতিযোগিতা", "চায়ের দোকানে"), ("#e0f0d0", "হারানো ছাগল", "খবর দিন"), ("#f4f0e4", "花火大会", "川の近く"))
    for i, (col, head, body) in enumerate(cards):
        x, y = 30 + i % 3 * 162, 82 + i // 3 * 146 + rng.randint(-5, 5)
        d.rectangle((x + 4, y + 4, x + 150, y + 130), fill="#5c4020")
        d.rectangle((x, y, x + 146, y + 126), fill=col)
        put(im, head, (x + 8, y + 16, x + 138, y + 56), "#a01c18")
        put(im, body, (x + 10, y + 66, x + 136, y + 94), "#262220")
        for k in range(3):
            d.line((x + 18, y + 102 + k * 8, x + 128 - rng.randint(0, 40), y + 102 + k * 8), fill="#8a8478", width=2)
        d.ellipse((x + 67, y - 4, x + 79, y + 8), fill="#c82020")


def packet(name, bg, accent):
    def draw(im):
        d = ImageDraw.Draw(im)
        w, h = im.size
        d.rectangle((0, 0, w, h), fill=bg)
        d.ellipse((w * .12, h * .46, w * .88, h * .86), fill=accent)
        for i in range(9):
            x, y = w * .3 + i % 3 * w * .2, h * .55 + i // 3 * h * .08
            d.ellipse((x - 11, y - 7, x + 11, y + 7), fill="#f0b838", outline="#a86410")
        put(im, name, (8, h * .1, w - 8, h * .36), "#ffffff", "#201008")
        for y in (3, h - 8):
            d.line((0, y, w, y), fill="#d8dce0", width=6)
    return draw


def wheel_board(im):
    d = ImageDraw.Draw(im)
    w, h = im.size
    d.rectangle((0, 0, w, h), fill="#f0e8d0")
    put(im, "ঢাকা মেট্রো থ ১১-২০২৬", (10, 8, w - 10, h - 8), "#181818")


def alpana(im):
    d = ImageDraw.Draw(im)
    w, h = im.size
    d.rectangle((0, 0, w, h), fill="#9c1c24")
    cx, cy = w / 2, h * .62
    for k, r in enumerate((250, 190, 130, 70)):
        n = 28 - k * 5
        for i in range(n):
            a = i / n * math.tau
            x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
            flower(d, x, y, 13, "#f8f0dc" if k % 2 == 0 else "#f8c020", "#e85818")
        d.ellipse((cx - r + 26, cy - r + 26, cx + r - 26, cy + r - 26), outline="#f8f0dc", width=4)
    d.rectangle((0, 0, w, 150), fill="#123c2c")
    put(im, "বৈশাখী মেলা ・ 夏祭り", (40, 22, w - 40, 128), "#ffe9a8", "#3a1004")
    d.rectangle((0, 144, w, 156), fill="#f8c020")


BOARDS = [
    ("fuchka", bangla_board("ফুচকা হাউস", "ফুচকা ও চটপটি", "#b81c24", "#fff8e8", "#ffd21a")),
    ("jilapi", bangla_board("গরম জিলাপি", "মিষ্টান্ন ভাণ্ডার", "#e07818", "#fffaf0", "#5a1408")),
    ("toys", bangla_board("খেলনা ঘর", "লাটিম ・ ঘুড়ি ・ পুতুল", "#1462b4", "#fffbe8", "#ffd21a")),
    ("fruit", bangla_board("ফল ভাণ্ডার", "আম ・ কলা ・ তরমুজ", "#247a2c", "#fffbe8", "#ff9818")),
    ("phone", bangla_board("স্বপ্ন মোবাইল ঘর", "রিচার্জ ・ মেরামত", "#c81850", "#ffffff", "#40e0ff")),
    ("tailor", bangla_board("সুজন টেইলার্স", "পাঞ্জাবি ・ শার্ট ・ ব্লাউজ", "#27307c", "#fff6e0", "#f8a828")),
    ("studio", bangla_board("রিকশা আর্ট স্টুডিও", "সাইনবোর্ড ও ছবি আঁকা হয়", "#f0b810", "#8c0c14", "#0c5c34")),
    ("wardrobe", bangla_board("আয়না ও সাজঘর", "নতুন সাজে নিজেকে দেখুন", "#3a2670", "#fff4ff", "#ffc848")),
    ("grocery", bangla_board("ভাই ভাই স্টোর", "চাল ・ ডাল ・ তেল ・ লবণ", "#8c3410", "#fff4d8", "#f8d860")),
    ("school", bangla_board("নতুনপুর সরকারি প্রাথমিক বিদ্যালয়", "স্থাপিত ১৯৭২", "#f2ecdc", "#14482c", "#b02018")),
    ("mosque", bangla_board("নতুনপুর জামে মসজিদ", "পরিচ্ছন্নতা ঈমানের অঙ্গ", "#0f5c40", "#ffffff", "#e8c858")),
    ("ramen", japanese_board("らーめん 月夜", "#6a1a14", "#f8ecd0")),
    ("tea_jp", japanese_board("お茶処 さくら", "#33201a", "#f4d8c8")),
    ("kimono", japanese_board("着物 花衣", "#2c2650", "#f0e0f0")),
    ("dango", japanese_board("だんご屋", "#d8c08c", "#3a1c0c")),
    ("taiyaki", japanese_board("たい焼き", "#c89c58", "#2c1408")),
    ("lantern_shop", japanese_board("提灯工房", "#241c18", "#f8c860")),
    ("fans", japanese_board("扇子と和傘", "#1c3c48", "#f4f0e0")),
    ("sushi", japanese_board("寿司 波", "#18304c", "#f4ecd8")),
    ("candy", japanese_board("駄菓子屋", "#dcc89c", "#8c1c14")),
    ("manju", japanese_board("温泉まんじゅう", "#4c3220", "#f8ecd4")),
]
CELLS = [(name, 448, 120, draw) for name, draw in BOARDS] + [
    ("gate_bn", 448, 140, bangla_board("স্বাগতম", "আমাদের দ্বীপে", "#b0201c", "#fff4d0", "#f8c030")),
    ("gate_jp", 448, 140, japanese_board("ようこそ", "#241814", "#f8d060")),
    ("art_river", 480, 240, rickshaw_art("river")), ("art_peacock", 480, 240, rickshaw_art("peacock")),
    ("art_cng", 448, 112, bangla_board("আল্লাহর দান", "সাবধানে চালান", "#14703c", "#ffe860", "#e83828")),
    ("plate", 256, 64, wheel_board),
    ("carrom", 320, 320, carrom), ("ludo", 320, 320, ludo), ("clock", 256, 256, clock),
    ("notice", 512, 384, notice), ("calendar", 256, 352, calendar), ("stage", 768, 384, alpana),
    ("chips_a", 128, 192, packet("মচমচে", "#d8281c", "#f8c818")), ("chips_b", 128, 192, packet("টকঝাল", "#178a3c", "#f8e858")),
    ("chips_c", 128, 192, packet("ঝুরি", "#1a5cc0", "#f89818")), ("chips_d", 128, 192, packet("মুড়মুড়ে", "#8c1c8c", "#40d0c8")),
    ("noren_ramen", 384, 160, paper("らーめん", "#8c1c18", "#f8f0dc", False)), ("noren_tea", 384, 160, paper("お茶", "#1c2c5c", "#f4f0e8", False)),
    ("noren_sushi", 384, 160, paper("寿司", "#f0e8d4", "#1c2444", False)),
    ("lantern_fest", 96, 160, paper("祭", "#c8241c", "#181008")), ("lantern_noodle", 96, 160, paper("麺", "#f4e4c0", "#8c140c")),
    ("banner_tea", 112, 448, paper("抹茶と団子", "#1c5c48", "#f4f0e0")), ("banner_ramen", 112, 448, paper("味噌ラーメン", "#c84c14", "#fff4e0")),
    ("banner_bn", 112, 448, paper("মে|লা", "#7c1460", "#ffe8a0")),
]


# name: (picture, title, second line, title colour, second colour)
ART = {
    "tea_bn": ("sign_tea", "করিম চাচার চা", "দুধ চা ・ রং চা ・ আদা চা", "#fff4d8", "#ffd23a"),
    "village_tea": ("sign_tea", "রহিম ভাইয়ের চায়ের দোকান", "বাকি চাহিয়া লজ্জা দিবেন না", "#fffae0", "#ffd23a"),
    "fish": ("sign_fish", "তাজা মাছ", "নদীর ইলিশ ・ রুই ・ চিংড়ি", "#fff8ec", "#ffe060"),
    "sweets": ("sign_sweets", "মিষ্টিমুখ", "রসগোল্লা ・ দই ・ সন্দেশ", "#fff8ec", "#ffdc60"),
    "fabric": ("sign_cloth", "শাড়ি বিতান", "জামদানি ・ তাঁত ・ গামছা", "#fff0e8", "#f8c040"),
}


def art_boards():
    for name, (picture, title, line, fg, accent) in ART.items():
        im = Image.open(ISLAND / f"textures/art/{picture}.jpg").convert("RGB").resize((1024, 512), Image.LANCZOS)
        put(im, title, (330, 120, 958, 290), fg, "#1a1008")
        put(im, line, (350, 320, 940, 400), accent, "#1a1008")
        im.save(ISLAND / f"textures/bd_board_{name}.jpg", quality=92)


def build():
    atlas = Image.new("RGB", (ATLAS, ATLAS), (60, 50, 40))
    cells, skyline = {}, np.zeros(ATLAS, int)
    for name, w, h, draw in sorted(CELLS, key=lambda c: (-c[2], -c[1])):
        y, x = min((skyline[x:x + w].max(), x) for x in range(0, ATLAS - w + 1, 4))
        assert y + h <= ATLAS, f"atlas too small for {name}"
        im = Image.new("RGB", (w, h))
        draw(im)
        atlas.paste(im, (x, int(y)))
        cells[name] = [x, int(y), w, h]
        skyline[x:x + w + 4] = y + h + 4
    atlas.save(ISLAND / "textures/bd_signs_diffuse.jpg", quality=93)
    Image.new("RGB", (8, 8), (255, 165, 0)).save(ISLAND / "textures/bd_signs_arm.png")
    (ISLAND / "art/bangla_signs.json").write_text(json.dumps(cells))
    print(len(cells), "signs, used height", int(skyline.max()))


if __name__ == "__main__":
    build()
    art_boards()
