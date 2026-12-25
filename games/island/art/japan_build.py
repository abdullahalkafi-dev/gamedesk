"""Builds the models of the Japanese places.

blender -b --factory-startup -P games/island/art/japan_build.py -- [name ...]
Without names it builds everything.
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

import japan_houses as houses


def main():
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    builders = dict(houses.HOUSES)
    for name, build in builders.items():
        if not wanted or name in wanted:
            build().save()
    if not wanted or "doors" in wanted:
        for model in houses.door_models():
            model.save(ground=False)


main()
