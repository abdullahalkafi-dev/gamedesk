"""Names shared by the texture, model and scene scripts: the flat colour palette, the materials and the sign cells."""
import json, pathlib

PALETTE_COLUMNS = 8
# signs whose background is a painted picture from textures/art; the Bangla text is added on the empty part
ART_BOARDS = ("tea_bn", "village_tea", "fish", "sweets", "fabric")
ATLAS = 2048
# name: (colour, roughness, metallic)
PALETTE = {
    "black": ((24, 24, 26), .5, 0), "white": ((232, 230, 220), .6, 0), "cream": ((226, 208, 164), .7, 0), "grey": ((120, 122, 122), .6, 0),
    "red": ((176, 36, 30), .55, 0), "vermilion": ((206, 62, 30), .45, 0), "orange": ((224, 118, 28), .55, 0), "yellow": ((232, 184, 36), .55, 0),
    "green": ((38, 118, 62), .55, 0), "leaf": ((74, 122, 40), .8, 0), "dark_green": ((24, 72, 52), .55, 0), "mint": ((132, 190, 164), .6, 0),
    "blue": ((32, 82, 164), .5, 0), "sky": ((100, 164, 208), .55, 0), "navy": ((26, 38, 76), .7, 0), "purple": ((98, 46, 122), .65, 0),
    "pink": ((216, 88, 132), .6, 0), "magenta": ((170, 30, 100), .6, 0), "brown": ((104, 66, 38), .7, 0), "tan": ((172, 132, 84), .75, 0),
    "wood": ((122, 82, 46), .6, 0), "dark_wood": ((62, 40, 26), .55, 0), "iron": ((52, 50, 50), .5, .6), "steel": ((172, 176, 180), .28, .9),
    "brass": ((184, 140, 62), .3, .9), "clay": ((158, 84, 52), .85, 0), "clay_dark": ((104, 58, 40), .8, 0), "straw": ((196, 160, 72), .9, 0),
    "jute": ((160, 124, 70), .95, 0), "paddy": ((214, 168, 56), .85, 0), "rice": ((236, 228, 206), .8, 0), "soot": ((34, 28, 24), .95, 0),
    "glass": ((36, 58, 68), .08, .3), "mirror": ((196, 210, 214), .03, 1), "water": ((40, 66, 62), .04, .2), "tea": ((168, 100, 48), .15, 0),
    "banana": ((226, 190, 44), .6, 0), "mango": ((226, 142, 30), .55, 0), "apple": ((172, 30, 34), .35, 0), "melon": ((54, 108, 48), .45, 0),
    "fish": ((150, 162, 172), .25, .6), "fried": ((196, 110, 30), .35, 0), "puri": ((206, 148, 66), .45, 0), "noodle": ((226, 196, 116), .5, 0),
    "denim": ((54, 80, 120), .9, 0), "maroon": ((110, 26, 40), .7, 0), "teal": ((20, 122, 124), .6, 0), "indigo": ((46, 48, 118), .75, 0),
    "stone": ((142, 136, 124), .9, 0), "rope": ((150, 128, 90), .95, 0), "net": ((70, 84, 78), .9, 0), "rubber": ((30, 30, 32), .85, 0),
}


def _maps(name, normal=None):
    return (f"{name}_diffuse.jpg", normal or f"{name}_nor_gl.jpg", f"{name}_arm.jpg")


def _tin(colour):
    return {"maps": (f"bd_tin_{colour}_diffuse.jpg", "bd_tin_nor_gl.jpg", f"bd_tin_{colour}_arm.jpg"), "variation": .2}


# name: how it looks. "tile" is the size in metres that one copy of the texture covers.
MATERIALS = {
    "tin_green": {**_tin("green"), "tile": 1.52}, "tin_blue": {**_tin("blue"), "tile": 1.52}, "tin_silver": {**_tin("silver"), "tile": 1.52},
    "tin_rust": {**_tin("rust"), "tile": 1.52}, "tin_red": {**_tin("red"), "tile": 1.52},
    "mud": {"maps": _maps("bd_earth"), "tile": 2.0, "metal": 0},
    "mud_path": {"maps": _maps("bd_earth"), "tile": 3.2, "tint": (.86, .84, .8), "variation": .24, "metal": 0},
    **{f"edge_{name}": {**spec, "shader": "ground_edge"} for name, spec in (
        ("mud", {"maps": _maps("bd_earth"), "tile": 2.0, "metal": 0}),
        ("mud_path", {"maps": _maps("bd_earth"), "tile": 3.2, "tint": (.86, .84, .8), "variation": .24, "metal": 0}),
        ("cobble", {"maps": _maps("cobblestone_floor_08"), "tile": 2.2, "tint": (1.1, 1.0, .9), "metal": 0, "rough": 1.35, "bump": .8}))},
    "bera": {"maps": _maps("bd_bera"), "tile": 1.0},
    "bamboo": {"maps": _maps("bd_bamboo"), "tile": 0.6},
    "wood": {"maps": _maps("weathered_brown_planks"), "tile": 1.6, "metal": 0},
    "wood_dark": {"maps": _maps("japanese_cedar_planks"), "tile": 1.6, "tint": (.55, .46, .4), "metal": 0},
    "wood_light": {"maps": _maps("japanese_cedar_planks"), "tile": 1.6, "tint": (1.15, 1.02, .86), "metal": 0},
    "wood_blue": {"maps": _maps("weathered_brown_planks"), "tile": 1.6, "tint": (.55, 1.05, 1.6), "metal": 0},
    "wood_green": {"maps": _maps("weathered_brown_planks"), "tile": 1.6, "tint": (.55, 1.25, .85), "metal": 0},
    "brick": {"maps": _maps("red_brick_03"), "tile": 2.0, "metal": 0},
    "brick_old": {"maps": _maps("red_brick_plaster_patch_02"), "tile": 2.6, "metal": 0},
    "plaster_white": {"maps": _maps("painted_plaster_wall"), "tile": 2.5, "tint": (1.1, 1.08, 1.02), "metal": 0},
    "plaster_cream": {"maps": _maps("painted_plaster_wall"), "tile": 2.5, "tint": (1.12, .98, .7), "metal": 0},
    "plaster_pink": {"maps": _maps("painted_plaster_wall"), "tile": 2.5, "tint": (1.1, .76, .68), "metal": 0},
    "concrete": {"maps": _maps("concrete_floor_worn_001"), "tile": 2.0, "metal": 0},
    "cobble": {"maps": _maps("cobblestone_floor_08"), "tile": 2.2, "tint": (1.1, 1.0, .9), "metal": 0, "rough": 1.35, "bump": .8},
    "thatch": {"maps": _maps("thatch_roof_angled"), "tile": 1.6, "tint": (1.5, 1.3, .8), "metal": 0},
    "tiles": {"maps": _maps("grey_roof_tiles"), "tile": 2.0, "tint": (.7, .78, .9), "metal": 0},
    "palette": {"maps": ("bd_palette_diffuse.png", None, "bd_palette_arm.png"), "variation": .06},
    **{name: {"maps": (f"art/{name}.jpg", None, "bd_signs_arm.png"), "variation": .04, "rough": 1.4}
       for name in ("kantha_1", "kantha_2", "rickshaw_back_1", "rickshaw_back_2", "rickshaw_hood", "poster_1", "poster_2", "poster_3")},
    "gamcha": {"maps": ("art/gamcha_1.jpg", None, "bd_signs_arm.png"), "tile": 0.55, "variation": .04, "rough": 1.4},
    "jamdani": {"maps": ("art/jamdani_1.jpg", None, "bd_signs_arm.png"), "tile": 0.7, "variation": .04, "rough": 1.3},
    **{f"board_{name}": {"maps": (f"bd_board_{name}.jpg", None, "bd_signs_arm.png"), "variation": .04} for name in ART_BOARDS},
    "signs": {"maps": ("bd_signs_diffuse.jpg", None, "bd_signs_arm.png"), "variation": .05},
    "glow_window": {"glow": (1.0, .64, .28), "energy": 2.2},
    "glow_bulb": {"glow": (1.0, .82, .52), "energy": 7.0},
    "glow_red": {"glow": (1.0, .16, .06), "energy": 2.6},
    "glow_paper": {"glow": (1.0, .72, .4), "energy": 2.4},
}


def sign_uv(name):
    """Corners of a sign atlas cell for a face given as bottom left, bottom right, top right, top left."""
    x, y, w, h = json.loads(pathlib.Path(__file__).with_name("bangla_signs.json").read_text())[name]
    u0, u1, v0, v1 = (x + 1) / ATLAS, (x + w - 1) / ATLAS, 1 - (y + h - 1) / ATLAS, 1 - (y + 1) / ATLAS
    return [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
