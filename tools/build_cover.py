"""Finds out where the places cover the ground, and paints where grass and rice grow.

.venv/Scripts/python tools/build_cover.py [path of godot]      run it again after a place changed

Writes into games/island/world/terrain, both 2048 x 2048, one pixel a metre:
  cover.png   distance to the nearest building, floor, yard, path or tree marker, 10 levels a metre
  grass.png   R meadow grass, G rice (young in the north, ripe in the south), B tall wild grass
Needs height.r32 and mask.png from build_terrain.py. Follow it with place_plants.py.
"""
import json, pathlib, subprocess, sys, tempfile
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

ROOT = pathlib.Path(__file__).resolve().parent.parent
GAME, TERRAIN = ROOT / "games/island", ROOT / "games/island/world/terrain"
GODOT = sys.argv[1] if len(sys.argv) > 1 else "godot"
SIZE = 2048
STEP = 0.35             # metres between two test points on a triangle
LOW, HIGH = -0.6, 1.6   # a surface this far from the ground counts as covering it


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ground(x, z):
    return map_coordinates(HEIGHT, [(z + SIZE / 2) / 2, (x + SIZE / 2) / 2], order=1, mode="nearest")


HEIGHT = np.fromfile(TERRAIN / "height.r32", "<f4").reshape(1025, 1025).astype(float)
with tempfile.TemporaryDirectory() as folder:
    target = pathlib.Path(folder) / "faces.f32"
    subprocess.run([sys.executable, ROOT / "tools/gpu.py", "--", GODOT, "--path", GAME, "--windowed", "--resolution", "320x180",
                    "-s", "art/cover_faces.gd", "--", target.as_posix()], check=True)
    faces = np.fromfile(target, "<f4").reshape(-1, 3, 3)
    markers = np.array(json.loads(pathlib.Path(f"{target}.json").read_text())).reshape(-1, 2)

# ---------- covered pixels
covered = np.zeros((SIZE, SIZE), bool)
low = faces[:, :, 1].min(1) - ground(faces[:, :, 0].mean(1), faces[:, :, 2].mean(1))
faces = faces[(low < HIGH + 2) & np.isfinite(low)]
longest = np.max([np.hypot(*(faces[:, i] - faces[:, i - 1])[:, [0, 2]].T) for i in range(3)], axis=0)
cuts = np.clip(np.ceil(longest / STEP).astype(int), 1, 400)
for n in np.unique(cuts):
    group = faces[cuts == n]
    a, b = np.meshgrid(np.arange(n + 1) / n, np.arange(n + 1) / n)
    a, b = a[a + b <= 1.0001], b[a + b <= 1.0001]
    for part in np.array_split(group, max(1, len(group) * len(a) // 4_000_000)):
        p = (part[:, None, 0] * (1 - a - b)[None, :, None] + part[:, None, 1] * a[None, :, None] + part[:, None, 2] * b[None, :, None]).reshape(-1, 3)
        above = p[:, 1] - ground(p[:, 0], p[:, 2])
        p = p[(above > LOW) & (above < HIGH)]
        i = np.floor(p[:, [2, 0]] + SIZE / 2).astype(int)
        i = i[((i >= 0) & (i < SIZE)).all(1)]
        covered[i[:, 0], i[:, 1]] = True
distance = distance_transform_edt(~covered)
with_trees = covered.copy()
with_trees[tuple(np.floor(markers[:, ::-1] + SIZE / 2).astype(int).T)] = True
Image.fromarray(np.clip(distance_transform_edt(~with_trees) * 10, 0, 255).astype("uint8")).save(TERRAIN / "cover.png")

# ---------- grass and rice
axis = np.arange(SIZE) + 0.5 - SIZE / 2
X, Z = np.meshgrid(axis, axis)
height = ground(X.ravel(), Z.ravel()).reshape(SIZE, SIZE)
slope = np.hypot(*np.gradient(height))
pixel = [(Z.ravel() + SIZE / 2) / 2, (X.ravel() + SIZE / 2) / 2]
road, paddy, forest, free = (map_coordinates(band, pixel, order=1, mode="nearest").reshape(SIZE, SIZE)
                             for band in np.moveaxis(np.asarray(Image.open(TERRAIN / "mask.png"), float) / 255, 2, 0))
rng = np.random.default_rng(5)
patch = sum(gaussian_filter(rng.standard_normal((SIZE, SIZE)), s, mode="wrap") * s for s in (3, 9, 26))
patch = (patch - patch.mean()) / patch.std()
open_ground = smooth(1.1, 2.2, height) * (1 - smooth(0.45, 0.72, slope)) * (1 - smooth(0.1, 0.45, road)) * (1 - smooth(0.05, 0.3, paddy))
open_ground *= smooth(0.0, 2.5, distance)
meadow = open_ground * (1 - forest * 0.55) * (1 - free * 0.45 * smooth(0.6, -0.8, patch)) * (0.72 + 0.28 * smooth(-1.5, 0.5, patch))
tall = open_ground * smooth(0.7, 1.7, patch) * smooth(3, 9, distance) * (1 - free * 0.5)
rice = smooth(0.5, 0.9, paddy) * smooth(0.0, 1.5, distance)
Image.fromarray((np.clip(np.dstack([meadow, rice, tall]), 0, 1) * 255).astype("uint8")).save(TERRAIN / "grass.png")
print(f"{len(faces):,} triangles near the ground, {covered.mean() * SIZE * SIZE:,.0f} m2 covered, meadow on {(meadow > 0.3).mean() * 100:.0f} %")
