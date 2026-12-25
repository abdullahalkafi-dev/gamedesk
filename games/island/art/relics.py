"""Builds the island's Japanese, Bangladeshi and exploration relics.

blender -b --factory-startup -P games/island/art/relics.py -- [name ...]
Without names it builds all of them into activities/relics/models. Paint the atlas first with relics_tex.py.
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

import relics_bangla
import relics_island
import relics_japan
from relics_lib import Mesh

OUT = pathlib.Path(__file__).resolve().parent.parent / "activities/relics/models"


def main():
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    builders = {**relics_japan.BUILD, **relics_bangla.BUILD, **relics_island.BUILD}
    bad = []
    for name, build in builders.items():
        if wanted and name not in wanted:
            continue
        for detail in (1.0, 0.85, 0.72, 0.6, 0.5, 0.42, 0.36):
            mesh = Mesh(seed=len(name), detail=detail)
            build(mesh)
            count = mesh.triangles()
            if count <= 7900:
                break
        size = mesh.export(OUT / f"{name}.glb")
        print(f"MODEL {name}: {count} triangles, {size.x:.3f} x {size.y:.3f} x {size.z:.3f} m, detail {detail}")
        if not 1500 <= count <= 8000:
            bad.append(f"{name} {count}")
    print("OUT OF RANGE:", ", ".join(bad) if bad else "none")


main()
