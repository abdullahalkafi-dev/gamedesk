"""Packs the views from nature_bake.gd into the far trees' colour and normal pictures.
Run with the project's Python: python art/nature_bake.py <folder with the views>"""
import pathlib
import sys

from PIL import Image

from nature_atlas import TEXTURES, filled
import numpy as np

CELL = 256
VIEWS = 8


def main():
    folder = pathlib.Path(sys.argv[1])
    count, columns, rows = map(int, (folder / "layout.txt").read_text().split())
    for name in ("albedo", "normal"):
        sheet = Image.new("RGBA", (columns * CELL, rows * CELL))
        for tree in range(count):
            for view in range(VIEWS):
                shot = Image.open(folder / f"{name}_{tree:02d}_{view}.png").convert("RGBa").resize((CELL, CELL), Image.LANCZOS).convert("RGBA")
                pixels = np.asarray(shot) / 255.0
                if pixels[..., 3].max() > 0.5:
                    shot = Image.fromarray((filled(pixels) * 255 + 0.5).astype(np.uint8))
                sheet.paste(shot, ((tree % (columns // VIEWS) * VIEWS + view) * CELL, tree // (columns // VIEWS) * CELL))
        sheet.save(TEXTURES / f"nature_far_{name}.png")
    print(sheet.size)


if __name__ == "__main__":
    main()
