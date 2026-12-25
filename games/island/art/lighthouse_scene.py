"""Writes zones/lighthouse/lighthouse.tscn.

.venv/Scripts/python games/island/art/lighthouse_scene.py
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

from lighthouse_plan import *
from zone_scene import ZoneScene


def main():
    s = ZoneScene("lighthouse", "Lighthouse", 160.0)
    s.piece("tower", "lighthouse/tower")
    s.piece("hut", "lighthouse/hut", HUT_AT[0], 0, HUT_AT[1], surface="wood")
    s.piece("cape", "lighthouse/cape")
    s.node("Stair", "stair", kind="StaticBody3D")
    s.node("Beam", "beam", (0, TOP + 1.6, 0))
    s.thing("Telescope", (TELESCOPE[0], TOP + 1.2, TELESCOPE[1]), (0.9, 0.5, 0.5), "Look through the telescope")
    s.marker("Lookout", (3.0, TOP + 1.65, -0.8), -90)
    s.thing("Lamp_1", (HUT_AT[0] + 1.55, 0.94, HUT_AT[1] + 1.2), (0.4, 0.5, 0.4), "Turn lamp off", "switch_lamp", ["power = 0.8"])
    s.fence("japan/fence_wood", [(-2.0, -16.0), (9.0, -13.0), (15.0, -5.0), (16.0, 5.0), (10.0, 13.0), (-2.0, 16.0), (-13.0, 13.0)])
    for kind, x, z in (("pine", -18.0, -12.0), ("pine", -15.0, 9.0), ("pine", -6.0, -17.0), ("pine", -19.0, 6.0),
                       ("bush_b", -8.0, -11.0), ("bush_a", -15.0, -6.5), ("flower_a", -7.6, -5.6), ("flower_b", -13.8, -5.2),
                       ("grass_tall", 9.0, 9.0), ("grass_tall", 12.0, -9.0), ("grass_tall", -4.0, 12.0), ("fern", 5.0, -12.0)):
        s.tree(kind, x, z)
    s.save()


main()
