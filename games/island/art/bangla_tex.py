"""Draws the textures of the two village and bazaar kits: painted tin, bamboo mat, bamboo poles, cloth, a colour palette
and painted pictures. Also writes the import settings of new normal maps and the Godot materials.

python bangla_tex.py
"""
import math, pathlib, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ISLAND = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ISLAND.parent.parent / "tools"))
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from prepare_textures import tiling_noise, write_import
from bangla_common import PALETTE, MATERIALS, PALETTE_COLUMNS

TEX = ISLAND / "textures"
RNG = np.random.default_rng(11)


def save(name, array, quality=92):
    Image.fromarray(np.clip(array, 0, 255).astype("uint8")).save(TEX / name, quality=quality)


def normal_from_height(height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(height)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return (n * 0.5 + 0.5) * 255


def arm(rough, metal, ao=1.0, size=1024):
    full = lambda v: np.broadcast_to(np.asarray(v, float) * 255, (size, size))
    return np.dstack([full(ao), full(rough), full(metal)])


def streaks(size, count, length, rng):
    """Rust running down the sheet: thin vertical drips that wrap around."""
    out = np.zeros((size, size))
    for _ in range(count):
        x, y, w = rng.integers(size), rng.integers(size), rng.integers(2, 11)
        n = int(rng.uniform(0.3, 1.0) * length)
        fade = np.linspace(1, 0, n) ** 1.6 * rng.uniform(0.4, 1.0)
        rows = (y + np.arange(n)) % size
        for dx in range(w):
            edge = 1 - abs(dx - w / 2) / (w / 2 + 0.5)
            col = (x + dx) % size
            out[rows, col] = np.maximum(out[rows, col], fade * edge)
    return out


def tin():
    """One tile is 1.52 m: two sheets side by side and one end lap, with nail heads and rust."""
    s = 1024
    big, mid, fine = tiling_noise(s, 3, RNG), tiling_noise(s, 9, RNG), tiling_noise(s, 48, RNG)
    y, x = np.mgrid[0:s, 0:s]
    seam = np.zeros((s, s))
    for sx in (0, s // 2):
        d = (x - sx) % s
        seam = np.maximum(seam, np.clip(1 - d / 9.0, 0, 1))
    lap = np.clip(1 - ((y - 40) % s) / 12.0, 0, 1)
    nails = np.zeros((s, s))
    for ny in (64, 560):
        for nx in range(34, s, s // 10):
            r = np.hypot(x - nx, y - ny)
            nails = np.maximum(nails, np.clip((9 - r) / 3, 0, 1))
    drip = streaks(s, 260, 420, RNG)
    save("bd_tin_nor_gl.jpg", normal_from_height(seam * 1.0 + lap * 0.8 + nails * 2.0 + fine * 0.15, 1.6))
    paints = {  # name: paint, paint roughness, rust amount
        "green": ((70, 118, 90), 0.5, 0.25), "blue": ((66, 110, 148), 0.5, 0.22),
        "silver": ((164, 170, 172), 0.38, 0.2), "rust": ((132, 128, 122), 0.55, 0.85), "red": ((148, 66, 50), 0.55, 0.22),
    }
    for name, (paint, rough, amount) in paints.items():
        base = np.array(paint, float) * (0.86 + 0.28 * big[..., None]) * (0.95 + 0.1 * fine[..., None])
        base += ((mid - 0.5) * 22)[..., None]
        edge = np.maximum(seam, lap)
        rust = np.clip((mid * 0.7 + big * 0.6 - (1.02 - amount * 0.62)) * 4, 0, 1)
        rust = np.clip(rust + drip * amount * 1.1 + edge * 0.45 * amount + nails * 0.9, 0, 1)
        orange = np.array((112, 68, 44), float) * (0.65 + 0.7 * fine[..., None]) + ((big - 0.5) * 40)[..., None]
        color = base * (1 - rust[..., None]) + orange * rust[..., None]
        color *= (1 - seam * 0.28 - lap * 0.2)[..., None]
        save(f"bd_tin_{name}_diffuse.jpg", color)
        save(f"bd_tin_{name}_arm.jpg", arm(rough + rust * 0.35, 0.45 * (1 - rust), 1 - edge * 0.3))


def earth():
    """Lepa: the smooth clay plaster of plinths, floors and yards, with hand sweeps and fine cracks."""
    s = 1024
    big, mid, fine, grit = (tiling_noise(s, c, RNG) for c in (3, 8, 40, 180))
    y, x = np.mgrid[0:s, 0:s]
    sweep = np.sin((x + 90 * mid + 60 * np.sin(y / s * math.tau * 2)) / s * math.tau * 14) * 0.5 + 0.5
    crack = np.clip(1 - np.abs(tiling_noise(s, 7, RNG) - 0.5) * 70, 0, 1) * np.clip((big - 0.55) * 4, 0, 1)
    speck = np.clip((grit - 0.82) * 6, 0, 1)
    color = np.array((166, 122, 84), float) * (0.84 + 0.22 * big + 0.1 * mid + 0.05 * sweep + 0.06 * fine)[..., None]
    color = color * (1 - 0.35 * crack[..., None]) + (speck * 26)[..., None]
    save("bd_earth_diffuse.jpg", color)
    save("bd_earth_nor_gl.jpg", normal_from_height(fine * 1.2 + grit * 0.4 + sweep * 0.5 - crack * 2, 1.6))
    save("bd_earth_arm.jpg", arm(0.9 - 0.08 * sweep, 0.0))


def bamboo_mat():
    """Bera: flat split bamboo woven over and under. One tile is 1 m."""
    s, n = 1024, 20
    cell = s / n
    y, x = np.mgrid[0:s, 0:s]
    i, j = (x // cell).astype(int), (y // cell).astype(int)
    over = ((i + j // 2) % 2 == 0)
    fx, fy = (x % cell) / cell, (y % (cell * 2)) / (cell * 2)
    height = np.where(over, np.sin(np.pi * np.clip(fx, 0.04, 0.96)) * 0.6 + np.sin(np.pi * ((fy * 2) % 1)) * 0.4,
                      np.sin(np.pi * (y % cell) / cell) * 0.45)
    tone_v = RNG.random(n)[i % n]
    tone_h = RNG.random(n)[j % n]
    tone = np.where(over, tone_v, tone_h)
    grain = np.where(over, np.repeat(tiling_noise(s, 64, RNG)[:1], s, 0), np.repeat(tiling_noise(s, 64, RNG)[:, :1], s, 1))
    dirt = tiling_noise(s, 4, RNG)
    color = np.array((176, 138, 84), float) * (0.62 + 0.3 * tone + 0.16 * grain + 0.28 * height)[..., None]
    color = color * (1 - 0.3 * np.clip(dirt - 0.45, 0, 1))[..., None]
    save("bd_bera_diffuse.jpg", color)
    save("bd_bera_nor_gl.jpg", normal_from_height(height, 3.5))
    save("bd_bera_arm.jpg", arm(0.75, 0.0, 0.55 + 0.45 * height))


def bamboo_pole():
    """Around the pole in x, along it in y (0.6 m), with one node ring."""
    s = 512
    y, x = np.mgrid[0:s, 0:s]
    fibre = np.repeat(tiling_noise(s, 96, RNG)[:1], s, 0)
    blotch = tiling_noise(s, 6, RNG)
    node = np.exp(-((y - 250) / 7.0) ** 2)
    scar = np.exp(-((y - 272) / 16.0) ** 2)
    color = np.array((170, 140, 82), float) * (0.78 + 0.22 * fibre + 0.2 * blotch)[..., None]
    color = color * (1 - 0.55 * node[..., None]) + np.array((214, 190, 130), float) * (scar * 0.35)[..., None]
    save("bd_bamboo_diffuse.jpg", color)
    save("bd_bamboo_nor_gl.jpg", normal_from_height(node * 3 + fibre * 0.3, 2.0))
    save("bd_bamboo_arm.jpg", arm(0.5 + 0.2 * blotch, 0.0, size=s))


def palette():
    """Flat colours share one material: every colour is one square."""
    n, cell = PALETTE_COLUMNS, 32
    color, orm = Image.new("RGB", (n * cell, n * cell)), Image.new("RGB", (n * cell, n * cell))
    for k, (rgb, rough, metal) in enumerate(PALETTE.values()):
        box = (k % n * cell, k // n * cell, k % n * cell + cell - 1, k // n * cell + cell - 1)
        ImageDraw.Draw(color).rectangle(box, fill=rgb)
        ImageDraw.Draw(orm).rectangle(box, fill=(255, int(rough * 255), int(metal * 255)))
    color.save(TEX / "bd_palette_diffuse.png")
    orm.save(TEX / "bd_palette_arm.png")


def kantha():
    """Nokshi kantha: running stitches, a lotus in the middle, leaves in the corners and a sawtooth border."""
    s = 1024
    im = Image.new("RGB", (s, s), (226, 214, 188))
    d = ImageDraw.Draw(im)
    red, blue, green, yellow = (168, 40, 36), (34, 62, 128), (44, 110, 70), (214, 148, 30)
    for y in range(8, s, 18):
        for x in range((y // 18) % 2 * 10, s, 26):
            d.line((x, y, x + 13, y), fill=(198, 184, 156), width=3)
    for k, c in ((20, red), (52, blue)):
        for x in range(k, s - k, 34):
            for a, b in (((x, k), (x + 17, k + 24)), ((x, s - k), (x + 17, s - k - 24))):
                d.polygon([a, b, (x + 34, a[1])], fill=c)
                d.polygon([(a[1], a[0]), (b[1], b[0]), (a[1], a[0] + 34)], fill=c)
    mid = s / 2
    for ring, count, length, wide, c in ((0, 16, 250, 40, red), (1, 12, 180, 38, yellow), (2, 8, 112, 30, blue)):
        for i in range(count):
            a = i / count * math.tau + ring * 0.2
            tip = (mid + math.cos(a) * length, mid + math.sin(a) * length)
            px, py = -math.sin(a) * wide, math.cos(a) * wide
            base = (mid + math.cos(a) * length * 0.45, mid + math.sin(a) * length * 0.45)
            d.polygon([(mid, mid), (base[0] + px, base[1] + py), tip, (base[0] - px, base[1] - py)], fill=c, outline=(240, 232, 210))
    d.ellipse((mid - 40, mid - 40, mid + 40, mid + 40), fill=green, outline=yellow, width=8)
    for cx, cy in ((200, 200), (824, 200), (200, 824), (824, 824)):
        for i in range(9):
            a = i / 9 * math.tau
            x, y = cx + math.cos(a) * 62, cy + math.sin(a) * 62
            d.ellipse((x - 26, y - 26, x + 26, y + 26), fill=(red, green, blue)[i % 3])
        d.ellipse((cx - 30, cy - 30, cx + 30, cy + 30), fill=yellow)
    im.filter(ImageFilter.GaussianBlur(0.7)).save(TEX / "bd_kantha_diffuse.jpg", quality=92)


def write_materials():
    out = ISLAND / "zones/bangla/materials"
    out.mkdir(parents=True, exist_ok=True)
    for name, spec in MATERIALS.items():
        if spec.get("glow"):
            color = spec["glow"]
            text = ('[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="res://zones/bangla/glow.gdshader" id="1"]\n\n'
                    f'[resource]\nshader = ExtResource("1")\nshader_parameter/color = Color({color[0]}, {color[1]}, {color[2]}, 1)\n'
                    f'shader_parameter/night_energy = {spec["energy"]}\n')
        else:
            albedo, normal, orm = spec["maps"]
            res = [("Shader", "res://shaders/building.gdshader"), ("Texture2D", f"res://textures/{albedo}"),
                   ("Texture2D", f"res://textures/{orm}"), ("Texture2D", "res://textures/fx/noise.png")]
            if normal:
                res.append(("Texture2D", f"res://textures/{normal}"))
            text = '[gd_resource type="ShaderMaterial" format=3]\n\n'
            text += "".join(f'[ext_resource type="{t}" path="{p}" id="{i}"]\n' for i, (t, p) in enumerate(res, 1))
            tint = spec.get("tint", (1, 1, 1))
            text += (f'\n[resource]\nshader = ExtResource("1")\nshader_parameter/albedo_tex = ExtResource("2")\n'
                     f'shader_parameter/orm_tex = ExtResource("3")\nshader_parameter/noise_tex = ExtResource("4")\n'
                     f'shader_parameter/tint = Color({tint[0]}, {tint[1]}, {tint[2]}, 1)\n'
                     f'shader_parameter/variation = {spec.get("variation", 0.14)}\n'
                     f'shader_parameter/roughness_scale = {spec.get("rough", 1.0)}\n'
                     f'shader_parameter/metallic_scale = {spec.get("metal", 1.0)}\n')
            if normal:
                text += f'shader_parameter/normal_tex = ExtResource("5")\nshader_parameter/normal_strength = {spec.get("bump", 1.0)}\n'
        (out / f"{name}.tres").write_text(text)


if __name__ == "__main__":
    tin()
    earth()
    bamboo_mat()
    bamboo_pole()
    palette()
    kantha()
    for f in [*TEX.glob("*nor_gl.jpg")]:
        write_import(f, compress__mode=2, compress__normal_map=1, mipmaps__generate="true")
    write_materials()
    print("textures and", len(MATERIALS), "materials written")
