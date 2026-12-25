"""Packs the rendered cards, the bark photos and the painted stems into the two texture arrays the plants use.
Run with the project's Python: python art/nature_atlas.py <folder with the rendered cards>"""
import pathlib
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter

ISLAND = pathlib.Path(__file__).resolve().parent.parent
PHOTOS = ISLAND.parent.parent / "assets_src" / "polyhaven"
TEXTURES = ISLAND / "textures"
SIZE = 512
COLUMNS = 4
# The order is shared with art/nature_lib.py.
CARDS = ["sakura_a", "sakura_b", "sakura_bud", "broad", "mango", "maple", "pine", "cedar", "frond", "banana", "bamboo", "fern",
         "hydrangea", "leaf_big", "leaf_small", "flower_yellow", "flower_white", "flower_violet", "lotus_pad", "petals", "petal"]
UNCROPPED = {"frond", "banana", "fern", "lotus_pad", "petals", "petal", "flower_yellow", "flower_white", "flower_violet"}
BLADES = {"blade_green": ((0.10, 0.22, 0.04), (0.50, 0.66, 0.18)),
          "blade_gold": ((0.35, 0.36, 0.08), (0.93, 0.74, 0.28)),
          "blade_dry": ((0.22, 0.20, 0.09), (0.72, 0.64, 0.36))}
BARKS = ["sakura_bark", "bark_brown_02", "pine_bark", "japanese_cedar_bark", "palm_tree_bark", "bamboo", "banana_stem"]


def filled(rgba):
    """Spreads the leaf colour into the empty pixels, so that small mip levels have no dark edges."""
    solid = rgba[..., 3] > 0.5
    _, near = distance_transform_edt(~solid, return_indices=True)
    out = rgba.copy()
    out[..., :3] = rgba[..., :3][near[0], near[1]]
    return out


def card(folder, name):
    image = Image.open(folder / f"{name}.png").convert("RGBA")
    if name not in UNCROPPED:
        x0, y0, x1, y1 = image.getbbox(alpha_only=True)
        half = max(x1 - x0, y1 - y0) / 2 + 4
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        image = image.crop((round(cx - half), round(cy - half), round(cx + half), round(cy + half)))
    a = np.asarray(image.convert("RGBa").resize((SIZE, SIZE), Image.LANCZOS).convert("RGBA")) / 255.0
    return filled(a)


def noise(shape, sigma, seed):
    n = gaussian_filter(np.random.default_rng(seed).random(shape) - 0.5, sigma, mode="wrap")
    return n / (np.abs(n).max() + 1e-6)


def blade(dark, light, seed):
    """A blade seen flat: image bottom is the root, the middle column is the rib."""
    v = np.linspace(1, 0, SIZE)[:, None]
    u = np.linspace(-1, 1, SIZE)[None, :]
    t = (v ** 0.8)[..., None]
    rgb = np.array(dark) * (1 - t) + np.array(light) * t
    streak = 1 + 0.12 * noise((SIZE, SIZE), (40, 1.5), seed) + 0.16 * np.exp(-(u * 8) ** 2) - 0.08 * np.abs(u)
    return np.dstack([np.clip(rgb * streak[..., None], 0, 1), np.ones((SIZE, SIZE))])


def bamboo_stem():
    """One internode per tile, with the joint at the bottom edge."""
    v = np.linspace(1, 0, SIZE)[:, None] * np.ones((1, SIZE))
    rgb = np.ones((SIZE, SIZE, 3)) * np.array((0.40, 0.52, 0.17))
    rgb += (noise((SIZE, SIZE), (60, 3), 3) * 0.10 + noise((SIZE, SIZE), (6, 6), 4) * 0.07)[..., None] * np.array((1.0, 0.9, 0.4))
    ring = np.exp(-((v - 0.035) / 0.014) ** 2)
    pale = np.exp(-((v - 0.085) / 0.028) ** 2)
    rgb = rgb * (1 - ring[..., None] * 0.6) + pale[..., None] * np.array((0.22, 0.22, 0.14))
    height = ring * 1.0 - np.exp(-((v - 0.005) / 0.012) ** 2) + pale * 0.3
    return np.clip(rgb, 0, 1), height * 6


def banana_stem():
    streak = noise((SIZE, SIZE), (80, 2), 5)
    patch = noise((SIZE, SIZE), (30, 14), 6)
    rgb = np.ones((SIZE, SIZE, 3)) * np.array((0.34, 0.43, 0.15)) * (1 + 0.35 * streak[..., None])
    brown = np.clip(patch * 2.2 - 0.3, 0, 1)[..., None]
    rgb = rgb * (1 - brown) + np.array((0.32, 0.20, 0.09)) * brown
    return np.clip(rgb, 0, 1), streak * 3


def normal_map(height):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5
    dy = (np.roll(height, 1, 0) - np.roll(height, -1, 0)) * 0.5
    n = np.dstack([-dx, -dy, np.ones_like(height)])
    return n / np.linalg.norm(n, axis=2, keepdims=True) * 0.5 + 0.5


def bark(name):
    painted = {"bamboo": bamboo_stem, "banana_stem": banana_stem}
    if name in painted:
        rgb, height = painted[name]()
        return rgb, normal_map(height)
    load = lambda kind: np.asarray(Image.open(PHOTOS / name / f"{kind}.jpg").convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)) / 255.0
    return load("diffuse"), load("nor_gl")


def sheet(layers, columns):
    rows = (len(layers) + columns - 1) // columns
    out = np.zeros((rows * SIZE, columns * SIZE, layers[0].shape[2]))
    for i, layer in enumerate(layers):
        y, x = divmod(i, columns)
        out[y * SIZE:(y + 1) * SIZE, x * SIZE:(x + 1) * SIZE] = layer
    return Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8))


def write_import(path, columns, rows, normal):
    target = path.with_name(path.name + ".import")
    if target.exists():
        return
    source = path.relative_to(ISLAND).as_posix()
    target.write_text(
        '[remap]\n\nimporter="2d_array_texture"\ntype="CompressedTexture2DArray"\n\n'
        f'[deps]\n\nsource_file="res://{source}"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality={"false" if normal else "true"}\n'
        f'compress/channel_pack={1 if normal else 0}\nmipmaps/generate=true\nslices/horizontal={columns}\nslices/vertical={rows}\n')


def main():
    folder = pathlib.Path(sys.argv[1])
    layers = [card(folder, name) for name in CARDS]
    layers += [blade(dark, light, i) for i, (dark, light) in enumerate(BLADES.values())]
    barks = [bark(name) for name in BARKS]
    layers += [np.dstack([rgb, np.ones((SIZE, SIZE))]) for rgb, _ in barks]
    layers.append(np.ones((SIZE, SIZE, 4)))
    atlas = TEXTURES / "nature_atlas.png"
    sheet(layers, COLUMNS).save(atlas)
    write_import(atlas, COLUMNS, (len(layers) + COLUMNS - 1) // COLUMNS, False)
    normals = TEXTURES / "nature_bark_nor.png"
    sheet([n for _, n in barks], 1).save(normals)
    write_import(normals, 1, len(barks), True)
    print(len(layers), "layers")


if __name__ == "__main__":
    main()
