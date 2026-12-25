"""Makes the island's ground from world/layout.json.

.venv/Scripts/python tools/build_terrain.py [preview.png]

Writes into games/island/world/terrain:
  height.r32   1025 x 1025 float32 heights in metres, row by row from north to south
  mask.png     R road and dirt path, G rice paddy, B forest, A free of plants (zones, roads)
  shape.png    RG ground normal (x, z), B stone path
  flow.png     RG direction of the river current, B its strength
  ../../textures/ground_albedo.jpg, ground_normal.jpg: the eight ground materials, stacked
  roads.json   road centre lines with heights, bridges, and the mountain stream above the waterfall
"""
import json, pathlib, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

import clear_roads

ROOT = pathlib.Path(__file__).resolve().parent.parent / "games/island/world"
LAYOUT = json.loads((ROOT / "layout.json").read_text())
SIZE, CELL = LAYOUT["size"], LAYOUT["cell"]
N = int(SIZE / CELL) + 1
AXIS = np.linspace(-SIZE / 2, SIZE / 2, N)
X, Z = np.meshgrid(AXIS, AXIS)
RNG = np.random.default_rng(11)


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(wave, seed):
    """Soft noise from -1 to 1 whose hills are about `wave` metres apart."""
    cells = int(SIZE / wave) + 4
    grid = np.random.default_rng(seed).random((cells, cells)) * 2 - 1
    return map_coordinates(grid, [(Z + SIZE / 2) / wave + 1.5, (X + SIZE / 2) / wave + 1.5], order=3)


def layers(wave, count, seed, gain=0.5, ridged=False):
    total, size = 0, 1.0
    for i in range(count):
        n = noise(wave / 2 ** i, seed + i)
        total = total + size * ((1 - np.abs(n) * 2) if ridged else n)
        size *= gain
    return total


def curve(points, step=2.0):
    """Smooth line through the points, with extra columns (width) carried along."""
    p = np.array(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        n = max(2, int(np.hypot(*(c - b)[:2]) / step))
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.vstack(out + [p[-2][None]])


def distance_to(line, reach):
    """Distance from each ground point to the line, and the number of the nearest line point."""
    best, index = np.full((N, N), 1e9), np.zeros((N, N), int)
    r = int(reach / CELL) + 1
    for i, p in enumerate(line):
        cx, cz = int((p[0] + SIZE / 2) / CELL), int((p[1] + SIZE / 2) / CELL)
        s = np.s_[max(0, cz - r):max(0, cz + r + 1), max(0, cx - r):max(0, cx + r + 1)]
        d = np.hypot(X[s] - p[0], Z[s] - p[1])
        near = d < best[s]
        best[s] = np.where(near, d, best[s])
        index[s] = np.where(near, i, index[s])
    return best, index


def at(height, x, z):
    return map_coordinates(height, [(np.asarray(z) + SIZE / 2) / CELL, (np.asarray(x) + SIZE / 2) / CELL], order=1, mode="nearest")


# ---------- the raw island: mountains in the north, low delta in the south
edge = np.maximum(np.abs(X), np.abs(Z)) * 0.55 + np.hypot(X, Z) * 0.45 + layers(520, 4, 44) * 135
land = 1 - smooth(800, 985, edge)
north = smooth(-60, -900, Z)
plain = 5 + layers(380, 4, 1) * 4 + smooth(300, -200, Z) * 6
hills = (layers(520, 5, 20, 0.45) * 0.5 + 0.55) * 95 + np.clip(layers(300, 5, 30, 0.5, True), 0, 2) * 42
west = np.exp(-(((X + 760) / 230) ** 2 + ((Z + 30) / 260) ** 2))
east = np.exp(-(((X - 640) / 260) ** 2 + ((Z + 520) / 260) ** 2))
height = plain + hills * north ** 1.35 + west * (12 + layers(140, 3, 60) * 6) + east * (40 + layers(200, 4, 65, 0.5, True) * 22)
peak = np.exp(-(((X + 40) / 250) ** 2 + ((Z + 850) / 170) ** 2))
height += peak * (110 + layers(180, 5, 70, 0.5, True) * 34)
height = height * land + (1 - land) * (-16 + layers(300, 3, 80) * 3)
shore = smooth(6, -4, height) * smooth(500, 900, np.maximum(np.abs(X), np.abs(Z)))
wide = smooth(350, 600, Z)
height = height * (1 - shore) + (gaussian_filter(height, 9) * (1 - wide) + gaussian_filter(height, 20) * wide) * shore  # gentle beaches
for x, z, r, top in LAYOUT["islets"]:
    d = np.hypot(X - x, Z - z) + layers(40, 3, 120) * 7
    height = np.maximum(height, top - (top + 40) * smooth(r * 0.2, r * 3.2, d) ** 1.3)

# ---------- flat places, terraces, ponds and rivers
free = np.zeros((N, N))
for name, zone in LAYOUT["zones"].items():
    d = np.hypot(X - zone["pos"][0], Z - zone["pos"][1])
    w = 1 - smooth(zone["radius"], zone["radius"] + zone["blend"], d)
    height = height * (1 - w) + zone["y"] * w
    if name != "paddy":
        free = np.maximum(free, 1 - smooth(zone["radius"] - 6, zone["radius"] + 6, d))
t = LAYOUT["terraces"]
d = np.hypot(X - t["pos"][0], Z - t["pos"][1])
w = (1 - smooth(t["radius"] - 25, t["radius"], d)) * (1 - free)
steps = height / t["step"]
level = np.floor(steps) + smooth(0.80, 0.98, steps % 1)
height = height * (1 - w) + level * t["step"] * w
paddy = w * (1 - smooth(0.70, 0.80, steps % 1))
z = LAYOUT["zones"]["paddy"]
d = np.hypot(X - z["pos"][0], Z - z["pos"][1])
fields = 1 - smooth(z["radius"], z["radius"] + 25, d)
bund = np.minimum(np.abs((X + Z * 0.15 + noise(90, 90) * 5) % 34 - 17), np.abs((Z - X * 0.1 + noise(90, 91) * 5) % 26 - 13))
bund = 1 - smooth(0.6, 1.8, np.minimum(17 - np.abs((X + Z * 0.15 + noise(90, 90) * 5) % 34 - 17), 13 - np.abs((Z - X * 0.1 + noise(90, 91) * 5) % 26 - 13)))
height += fields * (bund * 0.45 - 0.55)
paddy = np.maximum(paddy, fields * (1 - bund))

flow, current = np.zeros((N, N, 2)), np.zeros((N, N))
for river in LAYOUT["rivers"]:
    line = curve(river["points"])
    d, i = distance_to(line, 190)
    half = line[i, 2] * (1 + 0.10 * noise(60, 95))
    bed = -5.5 + 4.6 * smooth(0.35, 0.95, d / half) + layers(30, 2, 96) * 0.4
    bank = smooth(half * 0.95, half + 26 + np.clip(height, 0, 60) * 0.9, d)
    height = np.where(d < half * 0.95, np.minimum(height, bed), height * bank + np.minimum(height, -0.9) * (1 - bank))
    paddy *= smooth(half + 4, half + 14, d)
    along = np.gradient(line[:, :2], axis=0)
    along /= np.linalg.norm(along, axis=1)[:, None]
    strength = 1 - smooth(half * 0.8, half * 1.4, d)
    flow, current = np.where((strength > current)[..., None], along[i], flow), np.maximum(current, strength)
for x, z, r in LAYOUT["ponds"]:
    d = np.hypot(X - x, Z - z) + noise(16, 97) * 1.2
    height = np.where(d < r + 5, height * smooth(r - 4, r + 3, d) + -3.0 * (1 - smooth(r - 4, r + 3, d)), height)

# ---------- waterfall: a bowl of cliffs round the river's source, fed by a mountain stream
fall = LAYOUT["waterfall"]
d = np.hypot(X - fall["pool"][0], Z - fall["pool"][1]) + noise(9, 140) * 1.6
north_side = smooth(-0.25, 0.35, (fall["pool"][1] - Z) / np.maximum(d, 1))
rim = fall["pool_radius"]
cliff = (fall["height"] + noise(14, 141) * 2.5) * smooth(rim + 1, rim + 5, d) * north_side * (1 - smooth(70, 130, d))
height = np.where(d < rim + 1, np.minimum(height, -4.2 + 3.6 * smooth(rim * 0.5, rim, d)), np.where(cliff > 1, np.maximum(height, cliff), height))
line = curve(fall["stream"], 1.0)
bed = np.maximum.accumulate(gaussian_filter(at(gaussian_filter(height, 2), line[:, 0], line[:, 1]), 6)[::-1])[::-1]
bed = np.maximum(bed, fall["height"] - 1.5)  # level at the lip, then the water drops
d, i = distance_to(np.column_stack([line, bed]), 40)
w = (1 - smooth(3.5, 14, d)) * (np.hypot(X - fall["pool"][0], Z - fall["pool"][1]) > rim + 3)
height = height * (1 - w) + (bed[i] - 1.0 * (1 - smooth(1.5, 4.5, d))) * w
free = np.maximum(free, 1 - smooth(5, 8, d))
stream = [[round(float(v), 2) for v in (p[0], h - 0.45, p[1])] for p, h in zip(line, bed)]

height -= smooth(925, 1010, np.maximum(np.abs(X), np.abs(Z))) * 22  # deep water at the border of the map

# ---------- roads: heights smoothed along the road, the ground follows
roads, paint, stone = [], np.zeros((N, N)), np.zeros((N, N))
for road in LAYOUT["roads"]:
    line = curve(road["points"])
    on_bridge = np.zeros(len(line), bool)
    for key, column in (("bridge", 0), ("bridge_z", 1)):
        if key in road:
            on_bridge = (line[:, column] > road[key][0]) & (line[:, column] < road[key][1])
    y = at(gaussian_filter(height, 2.5), line[:, 0], line[:, 1])
    if on_bridge.any():
        a, b = np.flatnonzero(on_bridge)[[0, -1]]
        y[a:b + 1] = np.linspace(max(y[a - 6], 3.4), max(y[min(b + 6, len(y) - 1)], 3.4), b - a + 1)
    y = np.maximum(y, 1.4)
    limit = 2.0 * (0.11 if road["width"] > 5 else 0.20)
    ends = np.linspace(0, 1, len(y))
    for _ in range(400):  # smooth until no part is too steep; the ends stay where the next road or place begins
        soft = np.convolve(np.pad(y, 8, "edge"), np.ones(17) / 17, "valid")
        soft += (y[0] - soft[0]) * (1 - smooth(0, 0.12, ends)) + (y[-1] - soft[-1]) * smooth(0.88, 1, ends)
        y = soft
        if np.abs(np.diff(y)).max() < limit:
            break
    if on_bridge.any():  # an arch, high enough for boats
        t = np.linspace(0, 1, b - a + 1)
        y[a:b + 1] = np.maximum(y[a:b + 1], y[a] + (y[b] - y[a]) * t) + np.sin(np.pi * t) * 2.2
    d, i = distance_to(np.column_stack([line, y]), 90)
    half = road["width"] / 2
    bank = 7 + np.clip(gaussian_filter(np.abs(height - y[i]), 3) * 2.6, 0, 70)  # deeper cuts get wider, gentler sides
    w = (1 - smooth(half + 1.2, half + 1.2 + bank, d)) * ~on_bridge[i]
    height = height * (1 - w) + (y[i] - 0.07) * w
    painted = (1 - smooth(half - 0.6, half + 1.6, d)) * ~on_bridge[i]
    if road["kind"] == "stone":
        stone = np.maximum(stone, painted)
    else:
        paint = np.maximum(paint, painted)
    free = np.maximum(free, (1 - smooth(half + 1.5, half + 4, d)) * ~on_bridge[i])
    paddy *= smooth(half + 1.5, half + 4, d)
    roads.append({"id": road["id"], "kind": road["kind"], "width": road["width"],
                  "points": [[round(float(v), 3) for v in (p[0], h, p[1])] for p, h in zip(line, y)],
                  "bridge": [int(a), int(b)] if on_bridge.any() else None})

height = clear_roads.clear(height, roads, SIZE, CELL)  # later paths may have raised the ground over a road

# ---------- masks and files
slope = np.hypot(*np.gradient(height, CELL))
forest = np.clip(0.5 + layers(150, 4, 100) * 0.9 + north * 0.35, 0, 1)
for name, spots in LAYOUT["forests"].items():
    for x, z, r in spots:
        if name in ("bamboo", "haunted"):
            forest = np.maximum(forest, 1 - smooth(r * 0.7, r, np.hypot(X - x, Z - z)))
forest *= (1 - free) * (1 - paddy) * smooth(1.2, 3.0, height) * (1 - smooth(0.75, 1.1, slope))
out = ROOT / "terrain"
out.mkdir(exist_ok=True)
height.astype("<f4").tofile(out / "height.r32")
save = lambda name, *bands: Image.fromarray((np.clip(np.dstack(bands), 0, 1) * 255 + 0.5).astype("uint8")).save(out / name)
save("mask.png", paint, paddy, forest, free)
save("shape.png", *clear_roads.normals(height, CELL), stone)
flow = gaussian_filter(flow, (4, 4, 0))
save("flow.png", flow[..., 0] / 2 + 0.5, flow[..., 1] / 2 + 0.5, gaussian_filter(current, 3))
(out / "roads.json").write_text(json.dumps({"roads": roads, "stream": stream}, separators=(",", ":")))
print(f"heights {height.min():.1f} to {height.max():.1f} m, land {(height > 0).mean() * 100:.0f} %, "
      "steepest:", ", ".join(f"{r['id']} {np.abs(np.diff([p[1] for p in r['points']])).max() * 50:.0f} %" for r in roads))

# ---------- ground materials: colours balanced to fit together, stacked for a texture array
GROUND = [("forrest_ground_01", (80, 104, 44)), ("brown_mud_leaves_01", (104, 106, 58)), ("mud_forest", (64, 60, 38)), ("rock_face_03", (122, 116, 107)),
          ("coast_sand_01", (204, 186, 148)), ("brown_mud_02", (88, 73, 54)), ("brown_mud_dry", (146, 118, 84)), ("cobblestone_floor_08", (140, 138, 132))]
source, colours, bumps = ROOT.parents[2] / "assets_src/polyhaven", [], []
for name, tone in GROUND:
    c = np.asarray(Image.open(source / name / "diffuse.jpg").convert("RGB"), float)
    colours.append(np.clip(c * (0.45 + 0.55 * np.array(tone) / c.mean((0, 1))) * (np.array(tone).sum() / c.mean((0, 1)).sum()) ** 0.55, 0, 255))
    colours[-1] *= np.array(tone) / colours[-1].mean((0, 1))
    n = np.asarray(Image.open(source / name / "nor_gl.jpg").convert("RGB"))
    r = np.asarray(Image.open(source / name / "arm.jpg").convert("RGB"))
    bumps.append(np.dstack([n[..., 0], n[..., 1], r[..., 1]]))
for name, parts in (("ground_albedo", colours), ("ground_normal", bumps)):
    Image.fromarray(np.clip(np.vstack(parts), 0, 255).astype("uint8")).save(ROOT.parent / f"textures/{name}.jpg", quality=93, subsampling=0)

if len(sys.argv) > 1:
    gy, gx = np.gradient(gaussian_filter(height, 0.7), CELL)
    light = np.clip(0.75 - gx * 0.9 - gy * 0.7, 0.25, 1.35)[..., None]
    c = np.full((N, N, 3), (98, 128, 66), float)
    c += (np.array((62, 92, 52)) - c) * forest[..., None]
    c += (np.array((150, 178, 78)) - c) * paddy[..., None]
    c += (np.array((128, 120, 110)) - c) * smooth(0.6, 0.95, slope)[..., None]
    c += (np.array((214, 196, 150)) - c) * (smooth(1.7, 0.9, height) * (1 - free))[..., None]
    c += (np.array((190, 150, 120)) - c) * (free * 0.5)[..., None]
    c += (np.array((70, 70, 74)) - c) * paint[..., None]
    c = c * light
    c = np.where((height < 0)[..., None], np.array((60, 130, 160)) * np.exp(height / 14)[..., None], c)
    Image.fromarray(np.clip(c, 0, 255).astype("uint8")).save(sys.argv[1])
