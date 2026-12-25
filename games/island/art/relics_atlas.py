"""Where every painted tile sits in the relics' shared 2048 atlas. Read by the painter and the model builder."""
SIDE = 2048

# name: (width, height), packed in rows from the top, tallest first
SIZES = {
    "daruma_face": (384, 384), "noh_face": (384, 384), "kitsune_face": (384, 384), "kantha": (512, 512),
    "alpona": (384, 384), "kintsugi": (512, 256), "photo": (256, 256), "hagoita": (256, 384),
    "fan": (512, 256), "pati": (512, 256), "lantern": (512, 256), "brocade": (256, 256),
    "neko_face": (256, 256), "neko_body": (256, 256), "kokeshi_face": (256, 256), "kokeshi_body": (256, 256),
    "koi_black": (256, 256), "koi_red": (256, 256), "koi_blue": (256, 256), "sail": (256, 256),
    "dial": (256, 256), "letter": (256, 256), "doll_face": (256, 256), "diary": (256, 256),
    "brass_etched": (256, 256), "iron": (256, 256), "rust": (256, 256), "hide": (256, 256),
    "drum_paint": (256, 256), "weave": (256, 256), "clay_band": (256, 256), "inlay": (256, 256),
    "red_lacquer": (128, 128), "black_lacquer": (128, 128), "gold": (128, 128), "brass": (128, 128),
    "bronze": (128, 128), "silver": (128, 128), "chrome": (128, 128), "wood": (256, 128),
    "wood_dark": (256, 128), "wood_pale": (256, 128), "clay": (128, 128), "porcelain": (128, 128),
    "cloth_red": (128, 128), "cloth_indigo": (128, 128), "cloth_white": (128, 128), "cloth_green": (128, 128),
    "cloth_pink": (128, 128), "cloth_mustard": (128, 128), "paper": (128, 128), "pages": (128, 128),
    "jute": (128, 128), "leather": (128, 128), "leaf": (128, 128), "ink": (128, 128),
    "white": (128, 128), "black_hair": (128, 128), "flame": (128, 128), "seed": (128, 128), "omamori": (128, 384),
    "blade": (512, 128), "ito": (256, 128), "wax": (128, 128), "stone": (128, 128),
    "shell": (256, 256), "conch_lip": (128, 128), "char": (128, 128), "jade": (128, 128),
}


def pack():
    order = sorted(SIZES, key=lambda n: (-SIZES[n][1], -SIZES[n][0], n))
    free = [(0, 0, SIDE, SIDE)]
    rects = {}
    for name in order:
        w, h = SIZES[name]
        fit = min((r for r in free if r[2] >= w and r[3] >= h), key=lambda r: (r[1], r[0]))
        free.remove(fit)
        x, y, fw, fh = fit
        rects[name] = (x, y, w, h)
        if fw > w:
            free.append((x + w, y, fw - w, h))
        if fh > h:
            free.append((x, y + h, fw, fh - h))
    return rects


TILES = pack()
