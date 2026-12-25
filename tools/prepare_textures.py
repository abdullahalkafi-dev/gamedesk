"""Prepares game textures: copies map textures, packs gun maps as AO/roughness/metallic, draws noise and decals."""
import json, pathlib, shutil
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
PH, GUNS = ROOT / "assets_src/polyhaven", ROOT / "assets_src/weapons"
TEX, WEAPONS = ROOT / "games/island/textures", ROOT / "games/island/weapons"


def load(path, mode):
    return Image.open(path).convert(mode).resize((2048, 2048), Image.LANCZOS)


def gun(name, color, normal, ao, rough, metal, flip_green):
    load(color, "RGB").save(WEAPONS / f"{name}_albedo.png")
    n = np.array(load(normal, "RGB"))
    if flip_green:
        n[..., 1] = 255 - n[..., 1]
    Image.fromarray(n).save(WEAPONS / f"{name}_normal.png")
    Image.merge("RGB", (ao, rough, metal)).save(WEAPONS / f"{name}_orm.png")


def write_import(path, **params):
    """Godot import settings: BC5 for normals, HDR compression without mipmaps for lightmaps."""
    target = path.with_name(path.name + ".import")
    if target.exists():  # rewriting it would force a slow re-import
        return
    rel = path.relative_to(ROOT / "games/island").as_posix()
    body = "".join(f"{k.replace('__', '/')}={v}\n" for k, v in params.items())
    target.write_text(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://{rel}"\n\n[params]\n\n{body}')


def tiling_noise(size, cells, rng):
    """Smooth noise that repeats without a seam."""
    total, amp = np.zeros((size, size)), 1.0
    t = np.arange(size) / size
    while cells <= size // 4:
        g = rng.random((cells, cells))
        x = t * cells
        i, f = x.astype(int), x % 1
        f = f * f * (3 - 2 * f)
        rows = g[:, i % cells] * (1 - f) + g[:, (i + 1) % cells] * f
        total += amp * (rows[i % cells] * (1 - f)[:, None] + rows[(i + 1) % cells] * f[:, None])
        amp, cells = amp * .5, cells * 2
    lo, hi = np.percentile(total, (1, 99))
    return np.clip((total - lo) / (hi - lo), 0, 1)


def worn(mask, wear, color):
    """White stencil shape -> paint decal with chips and fading."""
    n = np.array(Image.fromarray((wear * 255).astype("uint8")).resize(mask.size)) / 255
    a = np.array(mask) / 255 * np.clip((n - .1) * 6, 0, 1) * .85
    rgba = np.zeros((*a.shape, 4), "uint8")
    rgba[..., :3], rgba[..., 3] = color, (a * 255).astype("uint8")
    return Image.fromarray(rgba)


def draw_fx(out):
    out.mkdir(exist_ok=True)
    rng = np.random.default_rng(3)
    noise = [tiling_noise(512, c, rng) for c in (3, 5, 8)]
    Image.fromarray((np.dstack(noise) * 255).astype("uint8")).save(out / "noise.png")
    wear = tiling_noise(1024, 12, rng)
    font = lambda s: ImageFont.truetype("C:/Windows/Fonts/bahnschrift.ttf", s)

    im = Image.new("L", (1024, 512))
    d = ImageDraw.Draw(im)
    d.text((40, 20), "GDSK 402718", font=font(150), fill=255)
    d.rectangle((900, 40, 1000, 160), outline=255, width=8)
    d.text((926, 40), "5", font=font(110), fill=255)
    d.multiline_text((44, 220), "22G1\nMAX GROSS  30 480 KG\nTARE            2 230 KG", font=font(66), fill=255, spacing=14)
    worn(im, wear, (225, 225, 215)).save(out / "stencil_id.png")
    for name, text in (("a", "A"), ("b", "B"), ("7", "07")):
        im = Image.new("L", (512, 512))
        ImageDraw.Draw(im).text((256, 256), text, font=font(460), fill=255, anchor="mm")
        worn(im, wear, (232, 226, 208)).save(out / f"stencil_{name}.png")
    im = Image.new("L", (1024, 128))
    ImageDraw.Draw(im).rectangle((0, 24, 1024, 104), fill=255)
    worn(im, wear[:, ::-1], (214, 150, 22)).save(out / "line.png")

    y, x = np.mgrid[-1:1:256j, -1:1:256j]
    r, a = np.hypot(x, y), np.arctan2(y, x)
    spikes = .32 + .5 * np.abs(np.cos(a * 2.5 + .4)) ** 9 + .22 * np.abs(np.cos(a * 4 + 1.3)) ** 14
    f = np.clip(1 - r / spikes, 0, 1) ** 1.4
    flash = np.dstack([np.clip(f * 3, 0, 1), np.clip(f * 2.1, 0, 1) * .85, np.clip(f * 1.5 - .15, 0, 1) * .6, f])
    Image.fromarray((flash * 255).astype("uint8"), "RGBA").save(out / "muzzle_flash.png")
    jag = r * (1 + .25 * np.cos(a * 5) * np.sin(a * 3 + 1))
    hole = np.dstack([np.full_like(r, .03)] * 3 + [np.clip((.3 - jag) * 9, 0, 1) + .55 * np.clip(.75 - jag, 0, 1)])
    Image.fromarray((np.clip(hole, 0, 1) * 255).astype("uint8"), "RGBA").save(out / "bullet_hole.png")


if __name__ == "__main__":
    TEX.mkdir(parents=True, exist_ok=True)
    ground = set(json.loads((ROOT / "assets_src/lists/ground.json").read_text())["textures"]) - {"cobblestone_floor_08"}  # stacked by build_terrain.py
    for d in PH.iterdir():
        if d.is_dir() and d.name not in ground:
            for f in d.rglob("*.jpg"):
                if any(k in f.name for k in ("_glass_", "_spec_", "_opacity_", "_emissive_")):
                    continue
                shutil.copy2(f, TEX / (f.name if "textures" in f.parts else f"{d.name}_{f.name}"))
    shutil.copy2(PH / "industrial_sunset_02_puresky.hdr", TEX / "sky.hdr")

    m = GUNS / "m416"
    smooth = Image.open(m / "m416_m416_MetallicSmoothness.png").convert("RGBA").resize((2048, 2048), Image.LANCZOS)
    r, _, _, a = smooth.split()
    gun("m416", m / "m416_m416_AlbedoTransparency.png", m / "m416_m416_Normal.png", Image.new("L", (2048, 2048), 255), a.point(lambda v: 255 - v), r, False)
    s = GUNS / "shotgun"
    gun("shotgun", s / "DefaultMaterial_BC.png", s / "DefaultMaterial_N.png", *(load(s / f"DefaultMaterial_{k}.png", "L") for k in ("AO", "R", "M")), True)
    draw_fx(TEX / "fx")
    for f in [*TEX.glob("*nor_gl*.jpg"), *WEAPONS.glob("*_normal.png")]:
        write_import(f, compress__mode=2, compress__normal_map=1, mipmaps__generate="true")
    for k in ("ground", "struct", "props"):
        write_import(ROOT / f"games/island/maps/yard/lightmap_{k}.exr", compress__mode=2, mipmaps__generate="false")
    print(len(list(TEX.iterdir())), "map textures")
