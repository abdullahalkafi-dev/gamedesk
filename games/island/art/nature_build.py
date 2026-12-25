"""Builds the plant and rock meshes and writes one raw file per plant and detail level for the packer.
Run: blender -b --factory-startup --python art/nature_build.py -- <out folder> [ids...]"""
import importlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True

import nature_lib  # noqa: E402
from nature_trees import TREES  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, ONLY = ARGS[0], ARGS[1:]


def builders():
    """id -> function(level) -> Plant"""
    out = {}
    for plant_id, (grow, settings) in TREES.items():
        cache = {}

        def build(level, grow=grow, settings=settings, cache=cache):
            if "tree" not in cache:
                cache["tree"] = grow()
            return cache["tree"].mesh(level, **settings)
        out[plant_id] = build
    for name in ("nature_palms", "nature_small", "nature_rocks"):
        path = os.path.join(os.path.dirname(os.path.abspath(__file__)), name + ".py")
        if os.path.exists(path):
            out.update(importlib.import_module(name).PLANTS)
    return out


os.makedirs(OUT, exist_ok=True)
for plant_id, build in builders().items():
    if ONLY and plant_id not in ONLY:
        continue
    counts = []
    for level in (0, 1):
        plant = build(level)
        if plant is None:
            continue
        nature_lib.write(os.path.join(OUT, f"{plant_id}_{level}.bin"), plant)
        points = [p for _, s in plant.surfaces for p in s.pos]
        counts.append((plant.triangles, round(max(p.y for p in points), 2), round(max(abs(p.x) + 0 for p in points), 1),
                       round(max(abs(p.z) for p in points), 1)))
    print("BUILT", plant_id, counts, flush=True)
