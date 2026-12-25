"""Decides where every tree, bush and rock of the island stands. Run it after build_terrain.py and build_cover.py.

.venv/Scripts/python tools/place_plants.py [preview.png]

Writes into games/island/world/terrain:
  plants.json   plant names and how many of each
  plants.r32    for each plant x, y, z, turn, size as float32, in the order of plants.json
Grass and rice are not here: the game grows them around the camera.
"""
import json, pathlib, sys
from collections import defaultdict
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter
from scipy.spatial import cKDTree

WORLD = pathlib.Path(__file__).resolve().parent.parent / "games/island/world"
LAYOUT = json.loads((WORLD / "layout.json").read_text())
SIZE, CELL = LAYOUT["size"], LAYOUT["cell"]
N = int(SIZE / CELL) + 1
HEIGHT = np.fromfile(WORLD / "terrain/height.r32", "<f4").reshape(N, N)
ROAD, PADDY, FOREST, FREE = np.moveaxis(np.asarray(Image.open(WORLD / "terrain/mask.png"), float) / 255, 2, 0)
COVER = np.asarray(Image.open(WORLD / "terrain/cover.png"), float) / 10     # metres to the nearest floor, wall, yard or path
SLOPE = np.hypot(*np.gradient(HEIGHT, CELL))
TO_WATER = distance_transform_edt(HEIGHT > 0) * CELL     # metres to the nearest water
TO_LAND = distance_transform_edt(HEIGHT < 0) * CELL
ROADS = json.loads((WORLD / "terrain/roads.json").read_text())["roads"]
AXIS = np.linspace(-SIZE / 2, SIZE / 2, N)
RNG = np.random.default_rng(77)

# mixes: plant, share, metres kept free around it, sizes
MIX = {
    "sakura": [("sakura_mid", 5, 7.5, .85, 1.15), ("sakura_old", 1.6, 11, .9, 1.15), ("sakura_young", 2, 5, .8, 1.2), ("sakura_weep", 1, 9, .9, 1.1), ("maple_green", 1.5, 6, .85, 1.15), ("pine_cloud", .8, 7, .8, 1.2)],
    "bamboo": [("bamboo_clump_a", 4, 4.6, .85, 1.15), ("bamboo_clump_b", 4, 4.0, .85, 1.15), ("bamboo_stem", 6, 1.9, .8, 1.2), ("maple_red", .3, 6, .85, 1.1)],
    "haunted": [("dead_a", 2, 7, .85, 1.2), ("dead_b", 3, 6, .85, 1.2), ("dead_c", 1.5, 6, .85, 1.2), ("cedar", 4, 7, .9, 1.25), ("banyan", .5, 17, .9, 1.1), ("pine_forest", 2, 6.5, .9, 1.25)],
    "palm": [("coconut_a", 4, 7, .85, 1.15), ("coconut_b", 4, 6.5, .85, 1.15), ("banana_a", 2, 4.5, .85, 1.15), ("banana_b", 2, 4, .85, 1.15), ("betel", 2.5, 3.5, .85, 1.15), ("mango_a", 1.6, 10, .85, 1.15), ("mango_b", 1.6, 8, .85, 1.15), ("bamboo_clump_a", .5, 6, .85, 1.1)],
    "pine": [("pine_forest", 6, 6.5, .8, 1.25), ("cedar", 4, 7, .8, 1.25), ("maple_red", .5, 7, .85, 1.15), ("pine_cloud", .4, 7, .8, 1.2)],
    "broad": [("mango_a", 2.5, 10, .85, 1.15), ("mango_b", 3, 8, .85, 1.15), ("maple_green", 3, 7, .85, 1.15), ("banyan", .15, 18, .9, 1.1), ("sakura_mid", .5, 8, .85, 1.15), ("cedar", .6, 7, .8, 1.1)],
}
# gardens between the houses: zone, mix, trees a square metre, bushes, bushes a square metre
GARDENS = [
    ("bangla", "palm", .020, ["bush_a", "bush_b", "banana_a", "bush_c", "flower_a"], .030),
    ("bazaar", "bazaar", .006, ["bush_a", "bush_b", "flower_a", "flower_b", "flower_c"], .012),
    ("japan", "japan", .012, ["bush_a", "bush_b", "hydrangea", "hydrangea", "flower_b"], .030),
    ("shrine", "japan", .012, ["bush_b", "fern", "hydrangea"], .025),
    ("pagoda", "japan", .012, ["bush_b", "fern", "hydrangea"], .025),
    ("onsen", "japan", .010, ["bush_b", "fern", "hydrangea"], .025),
    ("mansion", "haunted", .008, ["thorn", "bush_c", "grass_tall", "fern"], .030),
    ("school", "haunted", .010, ["thorn", "bush_c", "grass_tall", "fern"], .030),
]
MIX["bazaar"] = [("mango_b", 3, 9, .85, 1.1), ("sakura_mid", 3, 9, .9, 1.1), ("coconut_a", 2, 8, .85, 1.1), ("maple_green", 1, 8, .85, 1.1)]
MIX["japan"] = [("sakura_mid", 4, 8, .9, 1.15), ("sakura_young", 2, 6, .85, 1.15), ("pine_cloud", 2, 7, .8, 1.2), ("maple_green", 1.5, 7, .85, 1.1), ("maple_red", 1, 7, .85, 1.1)]
STRENGTH = {"sakura": 1.0, "bamboo": 5.0, "haunted": 5.0, "palm": 1.0, "pine": 1.2, "broad": 0.22}


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def cell(x, z):
    return int(round((z + SIZE / 2) / CELL)), int(round((x + SIZE / 2) / CELL))


def ground(x, z):
    u, v = (x + SIZE / 2) / CELL, (z + SIZE / 2) / CELL
    i, j = min(int(u), N - 2), min(int(v), N - 2)
    a, b = u - i, v - j
    return (HEIGHT[j, i] * (1 - a) + HEIGHT[j, i + 1] * a) * (1 - b) + (HEIGHT[j + 1, i] * (1 - a) + HEIGHT[j + 1, i + 1] * a) * b


class Spacing:
    """Keeps things apart: remembers circles in a coarse grid."""
    def __init__(self):
        self.cells = defaultdict(list)

    def fits(self, x, z, r):
        cx, cz = int(x // 20), int(z // 20)
        for i in range(cx - 1, cx + 2):
            for j in range(cz - 1, cz + 2):
                for px, pz, pr in self.cells[i, j]:
                    if (x - px) ** 2 + (z - pz) ** 2 < ((r + pr) * 0.5) ** 2:
                        return False
        return True

    def add(self, x, z, r):
        self.cells[int(x // 20), int(z // 20)].append((x, z, r))


plants = defaultdict(list)
trees = Spacing()
low = Spacing()


def put(name, x, z, size, sink=0.0, spacing=None, room=0.0, y=None):
    if spacing is not None:
        if not spacing.fits(x, z, room):
            return False
        spacing.add(x, z, room)
    plants[name].append((x, (ground(x, z) if y is None else y) - sink * size, z, RNG.uniform(0, 2 * np.pi), size))
    return True


def spots(per_square_metre, chance):
    """Random points whose density follows the map `chance` (0 to 1)."""
    n = RNG.poisson(SIZE * SIZE * per_square_metre)
    p = RNG.uniform(-SIZE / 2 + 4, SIZE / 2 - 4, (n, 2))
    j, i = np.round((p[:, 1] + SIZE / 2) / CELL).astype(int), np.round((p[:, 0] + SIZE / 2) / CELL).astype(int)
    return p[RNG.random(n) < chance[j, i]]


zones = {}
for name, circles in LAYOUT["forests"].items():
    zones[name] = np.zeros((N, N))
    for x, z, r in circles:
        d = np.hypot(AXIS[None, :] - x, AXIS[:, None] - z)
        zones[name] = np.maximum(zones[name], 1 - smooth(r * 0.65, r, d))

open_ground = (FREE < 0.25) & (PADDY < 0.2) & (ROAD < 0.1)
dry = smooth(0.8, 1.6, HEIGHT)

# ---------- rows of cherry trees along the northern roads and the river
for road in ROADS:
    if road["id"] not in ("north", "ring_n", "south"):
        continue
    p = np.array(road["points"])
    along = np.gradient(p[:, [0, 2]], axis=0)
    along /= np.linalg.norm(along, axis=1)[:, None]
    south = road["id"] == "south"
    for side in (-1, 1):
        travelled = RNG.uniform(0, 10)
        for i in range(1, len(p)):
            travelled -= np.hypot(*(p[i] - p[i - 1])[[0, 2]])
            on_bridge = road["bridge"] and road["bridge"][0] - 8 < i < road["bridge"][1] + 8
            if travelled > 0 or on_bridge:
                continue
            travelled = RNG.uniform(11, 17)
            off = road["width"] / 2 + RNG.uniform(3.6, 5.0)
            x, z = p[i, 0] - along[i, 1] * off * side, p[i, 2] + along[i, 0] * off * side
            j, k = cell(x, z)
            if SLOPE[j, k] < 0.7 and HEIGHT[j, k] > 1.2 and PADDY[j, k] < 0.2:
                name = RNG.choice(["coconut_a", "coconut_b", "mango_b"] if south else ["sakura_mid", "sakura_mid", "sakura_old", "sakura_young"])
                put(name, x, z, RNG.uniform(.9, 1.15), 0.08, trees, 8)
banks = (TO_WATER > 5) & (TO_WATER < 13) & (SLOPE < 0.6) & open_ground & (HEIGHT > 0.9)
row = np.zeros((N, N))
row[(AXIS > -560) & (AXIS < 70)] = 1
for x, z in spots(0.05, banks * row * (np.abs(AXIS)[None, :] < 230)):
    put(RNG.choice(["sakura_mid", "sakura_old", "sakura_weep", "sakura_young"], p=[.45, .2, .25, .1]), x, z, RNG.uniform(.9, 1.15), 0.08, trees, 10)

# ---------- palms leaning over the southern beaches
beach = (TO_WATER > 4) & (TO_WATER < 26) & (HEIGHT > 0.9) & (HEIGHT < 6) & open_ground & (AXIS[:, None] > 150)
for x, z in spots(0.02, beach * 0.35):
    put(RNG.choice(["coconut_a", "coconut_b"]), x, z, RNG.uniform(.85, 1.2), 0.1, trees, 7)

# ---------- woods
weights = np.stack([zones[k] * STRENGTH[k] for k in STRENGTH])
wood = np.clip(FOREST + 0.03, 0, 1) * open_ground * dry * (1 - smooth(0.7, 1.0, SLOPE))
names = list(STRENGTH)
for x, z in spots(0.09, wood):
    j, i = cell(x, z)
    w = weights[:, j, i]
    if w.sum() < 0.05:
        continue
    mix = MIX[names[RNG.choice(len(w), p=w / w.sum())]]
    share = np.array([m[1] for m in mix], float)
    name, _, room, small, large = mix[RNG.choice(len(mix), p=share / share.sum())]
    put(name, x, z, RNG.uniform(small, large), 0.10, trees, room * (1.15 if FOREST[j, i] > 0.4 else 2.2))

# ---------- gardens
def covered(x, z):
    return COVER[int(z + SIZE / 2), int(x + SIZE / 2)]


for zone, kind, tree_density, bushes, bush_density in GARDENS:
    place = LAYOUT["zones"][zone]
    inside = np.hypot(AXIS[None, :] - place["pos"][0], AXIS[:, None] - place["pos"][1]) < place["radius"] * 1.12
    ground_ok = inside * dry * (PADDY < 0.1) * (ROAD < 0.1) * (SLOPE < 0.7) * (HEIGHT > 1.0)
    mix = MIX[kind]
    share = np.array([m[1] for m in mix], float)
    for x, z in spots(tree_density, ground_ok):
        name, _, room, small, large = mix[RNG.choice(len(mix), p=share / share.sum())]
        if covered(x, z) > min(room * 0.55, 5.0):
            put(name, x, z, RNG.uniform(small, large), 0.10, trees, room * 1.2)
    for x, z in spots(bush_density, ground_ok):
        if covered(x, z) > 1.5 and trees.fits(x, z, 0.6):
            put(RNG.choice(bushes), x, z, RNG.uniform(.7, 1.15), 0.03, low, 2.2)

# ---------- undergrowth
def undergrowth(names, density, chance, room, small, large, sink=0.03):
    for x, z in spots(density, chance * open_ground):
        if trees.fits(x, z, 0.6):
            put(RNG.choice(names), x, z, RNG.uniform(small, large), sink, low, room)


north, south = smooth(60, -200, AXIS)[:, None], smooth(0, 200, AXIS)[:, None]
gentle = (SLOPE < 0.8) * dry
undergrowth(["bush_a", "bush_b", "bush_c"], 0.020, (FOREST * 0.6 + 0.10) * gentle * (1 - zones["haunted"] * 0.8), 2.4, .75, 1.25)
undergrowth(["fern"], 0.035, FOREST * gentle * np.clip(north + zones["haunted"] + 0.2, 0, 1), 1.3, .7, 1.3)
undergrowth(["thorn"], 0.03, zones["haunted"] * gentle, 2.6, .8, 1.3)
undergrowth(["hydrangea"], 0.012, np.clip(zones["sakura"] - zones["bamboo"], 0, 1) * gentle, 2.0, .8, 1.2)
undergrowth(["flower_a", "flower_b", "flower_c"], 0.035, gaussian_filter((RNG.random((N, N)) > 0.985) * 1.0, 5) * 38 * gentle * (1 - FOREST), 0.9, .75, 1.2)
undergrowth(["grass_tall"], 0.05, (zones["haunted"] * 0.8 + smooth(3, 1.2, HEIGHT) * 0.25 + FOREST * 0.10) * gentle, 0.9, .75, 1.25)

# ---------- water plants
calm = np.zeros((N, N))
for x, z, r in LAYOUT["ponds"]:
    calm = np.maximum(calm, np.hypot(AXIS[None, :] - x, AXIS[:, None] - z) < r + 4)
inland = np.maximum(np.abs(AXIS)[None, :], np.abs(AXIS)[:, None]) < 780
edge = smooth(-0.7, -0.35, HEIGHT) * smooth(0.5, 0.1, HEIGHT) * inland * (FREE < 0.6) * (PADDY < 0.05) * (TO_WATER < 6)
for x, z in spots(0.6, edge * np.clip(gaussian_filter(RNG.random((N, N)), 6) * 12 - 5.6, 0, 1) * (0.25 + south)):
    put("reed", x, z, RNG.uniform(.75, 1.2), 0.05, low, 0.8)
for x, z in spots(0.10, calm * (HEIGHT < -0.8) * 0.8):
    put("lotus", x, z, RNG.uniform(.8, 1.2), 0, low, 2.6, y=0.0)
quiet = (HEIGHT < -0.6) * (TO_LAND < 9) * (PADDY < 0.05) * inland * south
for x, z in spots(0.05, np.clip(quiet * 0.35 + calm * (HEIGHT < -0.6) * 0.3, 0, 1)):
    put("water_hyacinth", x, z, RNG.uniform(.7, 1.3), 0, low, 1.6, y=0.0)

# ---------- fallen petals round the cherry trees
for name in ("sakura_old", "sakura_mid", "sakura_weep"):
    for x, _, z, _, size in list(plants[name]):
        for _ in range(3 if name != "sakura_mid" else 2):
            a, d = RNG.uniform(0, 2 * np.pi), RNG.uniform(0.5, 4.5)
            px, pz = x + np.cos(a) * d, z + np.sin(a) * d
            j, i = cell(px, pz)
            if HEIGHT[j, i] < -0.2:
                put("petals_water", px, pz, RNG.uniform(.7, 1.5), y=0.0)
            elif SLOPE[j, i] < 0.35:
                put("petals_ground", px, pz, RNG.uniform(.7, 1.4), y=ground(px, pz) + 0.03)

# ---------- rocks
steep = smooth(0.85, 1.25, SLOPE) * (FREE < 0.5) * (ROAD < 0.1)
for x, z in spots(0.012, steep * (HEIGHT > 1.5)):
    put(RNG.choice(["cliff_a", "cliff_b"]), x, z, RNG.uniform(.8, 1.4), 0.8, trees, 11)
for x, z in spots(0.006, np.clip(steep + FOREST * north * 0.25 + 0.02, 0, 1) * open_ground * (HEIGHT > 0.5)):
    put(RNG.choice(["boulder_a", "boulder_b", "boulder_c", "boulder_d"]), x, z, RNG.uniform(.5, 1.5), 0.35, trees, 5)
shore = smooth(-1.2, -0.4, HEIGHT) * smooth(1.0, 0.3, HEIGHT) * (FREE < 0.6) * (TO_WATER < 8)
for x, z in spots(0.03, shore * inland * north):
    put("river_stones", x, z, RNG.uniform(.7, 1.4), 0.1, low, 2.6)
pool = LAYOUT["waterfall"]["pool"]
near_fall = np.hypot(AXIS[None, :] - pool[0], AXIS[:, None] - pool[1]) < 34
for x, z in spots(0.03, np.clip(shore * inland * (0.10 + north * 0.35) + shore * near_fall, 0, 1)):
    put(RNG.choice(["boulder_a", "boulder_b", "boulder_c"]), x, z, RNG.uniform(.35, 1.2), 0.45, low, 5)
coast = (HEIGHT > -2) & (HEIGHT < 0.7) & ~inland
for x, z in spots(0.004, coast * smooth(0.12, 0.4, SLOPE)):
    put(RNG.choice(["boulder_a", "boulder_c", "boulder_d"]), x, z, RNG.uniform(.8, 1.8), 0.5, low, 6)

# ---------- nothing grows out of a road, or up through the deck of a bridge
for road in ROADS:
    if road["kind"] != "asphalt":
        continue
    line = np.array(road["points"])
    room = np.full(len(line), road["width"] / 2 + 0.6)
    if road["bridge"]:
        room[max(road["bridge"][0] - 4, 0):road["bridge"][1] + 5] += 1.9      # the deck is wider, and palms lean
    tree = cKDTree(line[:, [0, 2]])
    for name in set(plants) - {"lotus", "water_hyacinth", "petals_water"}:
        d, i = tree.query(np.array([(p[0], p[2]) for p in plants[name]]).reshape(-1, 2))
        plants[name] = [p for p, near in zip(plants[name], d < room[i]) if not near]

order = sorted(k for k in plants if plants[k])
np.concatenate([np.array(plants[k], "<f4") for k in order]).tofile(WORLD / "terrain/plants.r32")
(WORLD / "terrain/plants.json").write_text(json.dumps({k: len(plants[k]) for k in order}))
print(sum(map(len, plants.values())), "plants:", ", ".join(f"{k} {len(plants[k])}" for k in order))

if len(sys.argv) > 1:
    picture = Image.open(sys.argv[1]).convert("RGB").resize((2050, 2050))
    draw = ImageDraw.Draw(picture)
    for k in order:
        colour = (255, 150, 190) if "sakura" in k else (120, 110, 100) if k[:5] in ("bould", "cliff", "river") else (90, 70, 60) if "dead" in k else (150, 200, 60) if k[:4] in ("bamb", "coco", "bana", "bete") else (20, 70, 35)
        if k in ("fern", "petals_ground", "petals_water", "river_stones", "grass_tall") or "bush" in k or "flower" in k:
            continue
        for x, _, z, _, s in plants[k]:
            draw.ellipse([x + 1024 - 2.5, z + 1024 - 2.5, x + 1026.5, z + 1026.5], fill=colour)
    picture.save(sys.argv[1].replace(".png", "_plants.png"))
