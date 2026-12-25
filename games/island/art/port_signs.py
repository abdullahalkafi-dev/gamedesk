"""Paints the sign atlas of the river port: owner names, numbers, painted boards and posters.
Bangla needs real text shaping, so the text goes through the same Windows text engine as the village signs.
python art/port_signs.py
"""
import json
import pathlib
import random
import sys

from PIL import Image, ImageDraw

sys.dont_write_bytecode = True
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from bangla_signs import put

ISLAND = pathlib.Path(__file__).resolve().parent.parent
SIZE = (2048, 1024)
OWNERS = ("মেঘনা লাইন্স", "PADMA CARGO", "যমুনা ফ্রেইট", "SURMA SHIPPING", "কর্ণফুলী কোং", "HALDA RIVER")
# name: (background, letters, top line, bottom line)
BOARDS = {
    "port": ((20, 108, 112), (244, 236, 214), "চাঁদপুর নদী বন্দর", "CHANDPUR RIVER PORT"),
    "smoke": ((232, 228, 214), (176, 30, 24), "ধূমপান নিষেধ", "NO SMOKING"),
    "danger": ((232, 180, 30), (24, 22, 20), "সাবধান!", "ভারী যান চলাচল"),
    "tea": ((150, 32, 28), (250, 222, 130), "রহিম ভাইয়ের চা স্টল", "চা  ·  বিস্কুট  ·  পান"),
    "godown": ((32, 70, 140), (240, 240, 232), "গুদাম নং ২", "GENERAL CARGO"),
    "fuel": ((170, 30, 26), (248, 238, 210), "বিপদ!", "দাহ্য পদার্থ"),
    "jetty": ((40, 104, 62), (244, 240, 220), "৩ নং জেটি", "মেঘনা ঘাট"),
    "rest": ((226, 208, 164), (90, 40, 26), "শ্রমিক বিশ্রামাগার", "পানি পান করুন"),
    "entry": ((232, 228, 214), (24, 40, 90), "অনুমতি ছাড়া", "প্রবেশ নিষেধ"),
    "lorry": ((214, 70, 40), (250, 232, 140), "আল্লাহর দান", "পরিবহন  ঢাকা-চাঁদপুর"),
    "horn": ((30, 92, 60), (250, 232, 140), "হর্ন দিন", "১০০ হাত দূরে থাকুন"),
    "scale": ((24, 36, 72), (236, 236, 226), "ওজন সেতু", "MAX 40 TON"),
}
STENCILS = {"rice": "মিনিকেট চাল ৫০ কেজি", "cement": "শাপলা সিমেন্ট", "crate": "সিলেট চা"}


def build():
    rng = random.Random(5)
    atlas = Image.new("RGBA", SIZE, (0, 0, 0, 0))
    cells = {}

    def cell(name, x, y, image):
        atlas.paste(image, (x, y))
        cells[name] = [x, y, image.width, image.height]

    def letters(text, w, h, color):
        mask = Image.new("RGB", (w, h))
        put(mask, text, (8, 6, w - 8, h - 6), (255, 255, 255))
        image = Image.new("RGBA", (w, h), (*color, 0))
        image.putalpha(mask.getchannel("R"))
        return image

    for i, name in enumerate(OWNERS):
        cell(f"owner_{i}", 0, i * 72, letters(name, 512, 68, (236, 232, 218)))
    for i, code in enumerate(("MGLU", "PDCU", "JMFU", "SRSU", "KNPU", "HLDU", "MGLU", "PDCU")):
        cell(f"number_{i}", 512, i * 56, letters(f"{code} {rng.randrange(100000, 999999)} {rng.randrange(10)}", 256, 52, (236, 232, 218)))
    for i, (name, text) in enumerate(STENCILS.items()):
        cell(name, i * 256, 448, letters(text, 252, 64, (60, 34, 24)))
    for i, (name, (back, front, top, bottom)) in enumerate(BOARDS.items()):
        image = Image.new("RGB", (620, 168), back)
        d = ImageDraw.Draw(image)
        d.rectangle((6, 6, 613, 161), outline=front, width=5)
        put(image, top, (24, 16, 596, 104), front)
        put(image, bottom, (60, 108, 560, 150), front)
        for _ in range(90):  # flaked paint
            x, y, r = rng.randrange(620), rng.randrange(168), rng.choice((1, 1, 2, 3, 5))
            d.ellipse((x - r, y - r, x + r, y + r), fill=tuple(int(c * .6 + 40) for c in back))
        cell(name, 800 + (i % 2) * 624, (i // 2) * 170, image.convert("RGBA"))
    for i in range(4):
        poster = Image.open(ISLAND / f"textures/art/poster_{i + 1}.jpg").convert("RGBA").resize((196, 280))
        cell(f"poster_{i}", i * 198, 560, poster)
    atlas.save(ISLAND / "textures/port_signs.png")
    (ISLAND / "art/port_signs.json").write_text(json.dumps({"size": SIZE, "cells": cells}), encoding="utf-8")


if __name__ == "__main__":
    build()
