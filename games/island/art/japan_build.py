"""Builds the models of the Japanese places.

blender -b --factory-startup -P games/island/art/japan_build.py -- [name ...]
Without names it builds everything.
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

import japan_houses as houses
import japan_onsen as onsen
import japan_pagoda as pagoda
import japan_props as props
import japan_shrine as shrine
import japan_village as village


def main():
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    builders = {**houses.HOUSES, **props.PROP_MODELS}
    builders.update({f"torii_{size}": lambda size=size: shrine.torii(size) for size in shrine.TORII})
    for name, build in builders.items():
        if not wanted or name in wanted:
            build().save()
    if not wanted or "doors" in wanted:
        for model in houses.door_models():
            model.save(ground=False)

    for part in (shrine, pagoda, onsen):
        if not wanted or part.__name__[6:] in wanted:
            for build in part.MODELS:
                build().save()
            part.scene()
    if not wanted or "village" in wanted:
        for model, ground in village.models():
            model.save(ground)
        village.scene()


main()
