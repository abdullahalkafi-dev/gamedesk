"""Cuts away ground that lies over the asphalt, where a path that was built later raised it.

.venv/Scripts/python tools/clear_roads.py      on the finished ground; build_terrain.py does it by itself

Changes height.r32 and the normals in shape.png in games/island/world/terrain. Then run build_cover.py and place_plants.py.
"""
import json, pathlib
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree

UNDER = 0.07        # the ground lies this far below the road
SHOULDER = 1.2      # level ground beside the asphalt, metres
BANK = 7.0          # the slope up to the old ground, metres at least


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def clear(height, roads, size, cell):
    """Only lowers ground, and only near points where it covers the road, so other banks keep their shape."""
    axis = np.linspace(-size / 2, size / 2, height.shape[0])
    for road in roads:
        if road["kind"] != "asphalt":
            continue
        line = np.array(road["points"])
        half = road["width"] / 2
        far = half + SHOULDER + BANK + 12
        near_x = np.flatnonzero((axis > line[:, 0].min() - far) & (axis < line[:, 0].max() + far))
        near_z = np.flatnonzero((axis > line[:, 2].min() - far) & (axis < line[:, 2].max() + far))
        x, z = np.meshgrid(axis[near_x], axis[near_z])
        d, i = cKDTree(line[:, [0, 2]]).query(np.column_stack([x.ravel(), z.ravel()]))
        d, i = d.reshape(x.shape), i.reshape(x.shape)
        part = height[np.ix_(near_z, near_x)]
        over = np.maximum(part - (line[i, 1] - UNDER), 0)
        covered = np.zeros(len(line))
        np.maximum.at(covered, i[d < half + cell], over[d < half + cell])
        wanted = np.clip(gaussian_filter1d((covered > UNDER).astype(float), 3) * 3, 0, 1)
        slope = BANK + np.minimum(over * 2.6, 12)
        height[np.ix_(near_z, near_x)] = part - over * wanted[i] * (1 - smooth(half + SHOULDER, half + SHOULDER + slope, d))
    return height


def normals(height, cell):
    gz, gx = np.gradient(height, cell)
    length = np.sqrt(gx ** 2 + gz ** 2 + 1)
    return 0.5 - gx / length / 2, 0.5 - gz / length / 2


if __name__ == "__main__":
    world = pathlib.Path(__file__).resolve().parent.parent / "games/island/world"
    layout = json.loads((world / "layout.json").read_text())
    n = int(layout["size"] / layout["cell"]) + 1
    old = np.fromfile(world / "terrain/height.r32", "<f4").reshape(n, n).astype(float)
    new = clear(old.copy(), json.loads((world / "terrain/roads.json").read_text())["roads"], layout["size"], layout["cell"])
    new.astype("<f4").tofile(world / "terrain/height.r32")
    shape = np.array(Image.open(world / "terrain/shape.png"))
    changed = np.abs(new - old) > 0.001
    around = np.maximum.reduce([np.roll(changed, s, a) for s in (-1, 0, 1) for a in (0, 1)])
    for band, value in enumerate(normals(new, layout["cell"])):
        shape[..., band][around] = (np.clip(value, 0, 1) * 255 + 0.5).astype("uint8")[around]
    Image.fromarray(shape).save(world / "terrain/shape.png")
    print(f"{changed.sum()} ground points lowered, by {(old - new).max():.2f} m at most")
