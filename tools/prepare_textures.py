"""Prepares game textures: copies map textures, builds the gun textures (colour, normal,
occlusion/roughness/metal; "guns" as argument does only these), draws noise and decals."""
import json, pathlib, shutil, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
PH, GUNS = ROOT / "assets_src/polyhaven", ROOT / "assets_src/weapons"
TEX, WEAPONS = ROOT / "games/island/textures", ROOT / "games/island/weapons"


def load(path, mode):
    return Image.open(path).convert(mode).resize((2048, 2048), Image.LANCZOS)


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


def grey(path, size=2048):
    return np.array(Image.open(path).convert("L").resize((size, size), Image.LANCZOS), float) / 255


def save_jpg(array, path):
    Image.fromarray((np.clip(array, 0, 1) * 255 + .5).astype("uint8")).save(path, quality=92, subsampling=0)


def supplied_normal(path, flip_green):
    n = np.array(load(path, "RGB"))
    n[n.sum(axis=2) < 60] = (128, 128, 255)  # some maps have unpainted black holes
    if flip_green:
        n[..., 1] = 255 - n[..., 1]
    return n / 255


def gun_maps(name, size=2048):
    """Baked occlusion and edge mask, and a fine grain for worn surfaces."""
    rng = np.random.default_rng(sum(map(ord, name)))
    ao, edge = (grey(GUNS / name / f"baked_{k}.png", size) for k in ("ao", "edge"))
    grain = np.array(Image.fromarray((tiling_noise(1024, 96, rng) * 255).astype("uint8")).resize((size, size))) / 255
    return ao, edge, grain


def factory(name, colour, wear=.55):
    """Plain dark gun finish: paint rubbed off the edges, dirt in the corners, fine grain."""
    ao, edge, grain = gun_maps(name)
    worn_edge = np.clip(edge * (grain * 1.7 - .25), 0, 1) * wear
    albedo = np.array(colour) / 255 * (.93 + .14 * grain)[..., None]
    albedo += (np.array((132, 134, 138)) / 255 - albedo) * worn_edge[..., None]
    albedo *= (.55 + .45 * ao)[..., None]
    save_jpg(albedo, WEAPONS / f"{name}_factory.jpg")
    return ao, .5 + .1 * (grain - .5) - .2 * worn_edge, .45 + .4 * worn_edge


def skin(name, skin_name, source, size):
    ao, edge, grain = gun_maps(name, size)
    image = source if isinstance(source, Image.Image) else Image.open(source).convert("RGB")
    albedo = np.array(image.resize((size, size), Image.LANCZOS)) / 255
    albedo += (np.array((150, 150, 150)) / 255 - albedo) * (np.clip(edge * (grain * 1.6 - .5), 0, 1) * .4)[..., None]
    save_jpg(albedo, WEAPONS / f"{name}_{skin_name}.jpg")


def gun_surface(name, ao, rough, metal, normal):
    save_jpg(np.dstack([ao, rough, metal]), WEAPONS / f"{name}_orm.jpg")
    save_jpg(normal, WEAPONS / f"{name}_normal.jpg")


def guns():
    m = GUNS / "m416"
    smooth = np.array(Image.open(m / "m416_m416_MetallicSmoothness.png").convert("RGBA").resize((2048, 2048), Image.LANCZOS)) / 255
    ao, edge, grain = gun_maps("m416")
    albedo = np.array(load(m / "m416_m416_AlbedoTransparency.png", "RGB")) / 255
    worn_edge = np.clip(edge * (grain * 1.7 - .4), 0, 1)
    albedo += (.42 - albedo) * (worn_edge * .45)[..., None]
    albedo = .05 + .95 * albedo
    save_jpg(albedo, WEAPONS / "m416_factory.jpg")
    skin("m416", "desert", tinted(albedo, (168, 140, 100)), 2048)
    gun_surface("m416", ao, np.clip(1 - smooth[..., 3] - .12 * worn_edge, .2, 1), smooth[..., 0], supplied_normal(m / "m416_m416_Normal.png", False))

    s = GUNS / "shotgun"
    load(s / "DefaultMaterial_BC.png", "RGB").save(WEAPONS / "shotgun_factory.jpg", quality=92, subsampling=0)
    gun_surface("shotgun", *(grey(s / f"DefaultMaterial_{k}.png") for k in ("AO", "R", "M")), supplied_normal(s / "DefaultMaterial_N.png", True))

    a = GUNS / "akm"
    load(a / "Wp_Gun_AKM_d.tga.png", "RGB").save(WEAPONS / "akm_factory.jpg", quality=92, subsampling=0)
    rm = np.array(load(a / "Wp_Gun_AKM_rm.tga.png", "RGB")) / 255
    gun_surface("akm", grey(a / "Wp_Gun_AKM_ao.tga.png") * (.4 + .6 * grey(a / "baked_ao.png")), rm[..., 1], rm[..., 2],
                supplied_normal(a / "Wp_Gun_AKM_n.tga.png", True))

    w = GUNS / "m24"
    load(w / "T_1P_M24_BC.png", "RGB").save(WEAPONS / "m24_factory.jpg", quality=92, subsampling=0)
    packed = np.array(load(w / "T_1P_M24_M.png", "RGB")) / 255
    gun_surface("m24", packed[..., 2], packed[..., 0], packed[..., 1], supplied_normal(w / "T_1P_M24_N.png", True))

    for name, stem in (("ump", "ump_Material__172"), ("bizon", "Bizon_Material__84"), ("deagle", "ESe_Material__106")):
        d = GUNS / name
        size = Image.open(d / f"{stem}_color.tga").width
        skin(name, "street", d / f"{stem}_color.tga", size)
        colour = {"ump": (34, 36, 39), "bizon": (38, 37, 36), "deagle": (78, 80, 86)}[name]
        ao, rough, metal = factory(name, colour)
        if name == "deagle":
            rough, metal = rough - .14, metal + .4
        gun_surface(name, ao, rough, metal, supplied_normal(d / f"{stem}_nmap.tga", False))

    for name, colour, skins in (("aug", (44, 50, 38), ("bloody", "venom")), ("p90", (32, 33, 35), ("egyptian", "sunrise")),
                                ("mac10", (40, 41, 44), ("naruto", "venom"))):
        for k in skins:
            skin(name, "scroll" if k == "naruto" else k, GUNS / name / f"{k}.png", 1024)
        gun_surface(name, *factory(name, colour), np.array(Image.open(GUNS / name / "baked_normal.png").convert("RGB")) / 255)

    for f in WEAPONS.glob("*_normal.jpg"):
        write_import(f, compress__mode=2, compress__normal_map=1, mipmaps__generate="true")


def tinted(albedo, colour):
    """Recolours the dark parts of a finish, keeping its detail."""
    light = albedo.mean(axis=2, keepdims=True)
    return Image.fromarray((np.clip((.45 + 1.4 * light) * np.array(colour) / 255, 0, 1) * 255).astype("uint8"))


def weapon_fx(out):
    """Smoke puff, scorch mark and the bullet holes for every material."""
    out.mkdir(exist_ok=True)
    rng = np.random.default_rng(11)
    y, x = np.mgrid[-1:1:256j, -1:1:256j]
    r, a = np.hypot(x, y), np.arctan2(y, x)
    lumps, detail = (np.array(Image.fromarray((tiling_noise(512, c, rng) * 255).astype("uint8")).resize((256, 256))) / 255 for c in (4, 9))

    def rgba(colour, alpha, name):
        img = np.zeros((256, 256, 4))
        img[..., :3], img[..., 3] = colour, alpha
        Image.fromarray((np.clip(img, 0, 1) * 255).astype("uint8"), "RGBA").save(out / name)

    round_off = np.clip((.98 - r) * 3.5, 0, 1)  # nothing may reach the edge of the picture
    puff = np.clip(1 - r * (1.05 + .7 * (lumps - .5)), 0, 1) ** 1.2 * (.55 + .75 * detail) * round_off
    rgba(np.dstack([.78 + .22 * detail - .12 * y] * 3), puff, "puff.png")
    rgba((.02, .018, .015), np.clip(1.15 - r * (1.2 + lumps), 0, 1) * (.6 + .5 * detail) * round_off, "scorch.png")
    jag = r * (1 + .3 * np.cos(a * 7 + lumps * 5))
    metal = np.clip((.2 - r) * 14, 0, 1)
    ring = np.exp(-((r - .27) / .06) ** 2)
    colour = np.dstack([.04 + .62 * ring * (1 - metal)] * 3)
    rgba(colour, np.clip(metal + ring + .25 * np.clip(.6 - jag, 0, 1), 0, 1), "hole_metal.png")
    splinter = np.clip(1 - np.abs(x) / (.07 + .1 * detail) - np.abs(y) / .9, 0, 1) * 2
    core = np.clip((.24 - jag) * 8, 0, 1)
    wood = np.dstack([.55 - .5 * core, .38 - .35 * core, .2 - .18 * core])
    rgba(wood, np.clip(core + splinter, 0, 1), "hole_wood.png")
    rgba((.09, .06, .035), np.clip((.45 - jag) * 3, 0, 1) * (.5 + detail * .7), "hole_earth.png")
    cracks = np.clip(1 - np.abs(np.sin(a * 4.5 + lumps * 4)) * r * 14, 0, 1) * np.clip((.95 - r) * 2, 0, 1)
    rings = np.exp(-((r - .34 - .08 * (detail - .5)) / .02) ** 2)
    centre = np.clip((.13 - jag) * 12, 0, 1)
    rgba(np.dstack([.92 - .85 * centre] * 3), np.clip(centre + .8 * cracks + .55 * rings, 0, 1), "hole_glass.png")
    fray = np.clip(1 - np.abs(np.sin(a * 11 + detail * 6)) * 2.5, 0, 1) * np.clip((.45 - r) * 5, 0, 1)
    tear = np.clip((.2 - jag) * 9, 0, 1)
    rgba(np.dstack([.05 + .35 * fray * (1 - tear)] * 3), np.clip(tear + .7 * fray, 0, 1), "hole_cloth.png")


if __name__ == "__main__":
    if "guns" in sys.argv:
        guns()
        weapon_fx(TEX / "fx")
        sys.exit()
    TEX.mkdir(parents=True, exist_ok=True)
    ground = set(json.loads((ROOT / "assets_src/lists/ground.json").read_text())["textures"]) - {"cobblestone_floor_08"}  # stacked by build_terrain.py
    for d in PH.iterdir():
        if d.is_dir() and d.name not in ground:
            for f in d.rglob("*.jpg"):
                if any(k in f.name for k in ("_glass_", "_spec_", "_opacity_", "_emissive_")):
                    continue
                shutil.copy2(f, TEX / (f.name if "textures" in f.parts else f"{d.name}_{f.name}"))

    draw_fx(TEX / "fx")
    guns()
    weapon_fx(TEX / "fx")
    for f in TEX.glob("*nor_gl*.jpg"):
        write_import(f, compress__mode=2, compress__normal_map=1, mipmaps__generate="true")
    for k in ("ground", "struct", "props"):
        write_import(ROOT / f"games/island/zones/port/yard/lightmap_{k}.exr", compress__mode=2, mipmaps__generate="false")
    print(len(list(TEX.iterdir())), "map textures")
