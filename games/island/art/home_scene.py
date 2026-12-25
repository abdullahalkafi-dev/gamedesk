"""Writes zones/home/home.tscn: the models, the things players use, the places for finds and the plants.

.venv/Scripts/python games/island/art/home_scene.py
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

from home_plan import *
from zone_scene import ZoneScene

HX, HZ = HOUSE_AT


def main():
    s = ZoneScene("home", "Shared house", 120.0)
    for model in ("house", "garden", "jetty"):
        x, z = HOUSE_AT if model == "house" else (0, 0)
        s.piece(model, "home/" + model, x, 0, z, surface="" if model == "garden" else "wood")
    for i, (x, z) in enumerate(BEDS, 1):
        s.thing(f"Bed_{i}", (x + HX, UPPER + 0.25, z + HZ), (1.0, 0.4, 2.0), "Sleep")
    s.thing("Wardrobe", (WARDROBE[0] + HX, UPPER + 1.05, WARDROBE[1] + HZ + 0.45), (1.3, 2.0, 0.4), "Open the wardrobe")
    s.thing("Radio", (RADIO[0] + HX, RADIO[1] + 0.02, RADIO[2] + HZ - 0.02), (0.55, 0.4, 0.35), "Turn radio on", "radio")
    s.thing("Bonfire", (BONFIRE[0], 0.1, BONFIRE[1]), (1.3, 1.0, 1.3), "Put out the fire", "bonfire")
    for i, (x, y, z, power) in enumerate(LAMPS, 1):
        s.thing(f"Lamp_{i}", (x + HX, y, z + HZ), (0.4, 0.5, 0.4), "Turn lamp off", "switch_lamp", [f"power = {power}"])
    s.group("Shelves")
    for i, (x, y, z, yaw) in enumerate(shelves(), 1):
        s.marker(f"Shelf_{i}", (x + HX, y, z + HZ), yaw, "Shelves")
    s.marker("Mooring", (JETTY_X1 - 2.0, -3.0, JETTY_Z + 2.6), 90)
    s.piece("bench", "japan/bench", -2.2, 0, 16.0, 160, see=90, near=True)
    s.piece("bicycle", "japan/bicycle", -12.6, 0, 3.0, 80, see=60, near=True)
    s.piece("laundry", "japan/laundry", -17.0, 0, 2.0, 90, see=90, near=True)
    s.piece("woodpile", "japan/woodpile", -15.0, 0, -6.0, 90, see=60, near=True)
    s.piece("vegetable_plot", "japan/vegetable_plot", -16.0, 0, 9.0, see=80, near=True)
    s.piece("vegetable_plot_2", "japan/vegetable_plot", -16.0, 0, 13.0, see=80, near=True)
    s.piece("well", "japan/well", -15.0, 0, 18.0, see=120)
    for i, (x, z) in enumerate(((-9.3, 15.0), (-5.0, 9.0), (8.0, 7.0), (20.0, 2.4)), 1):
        s.piece(f"stone_lantern_{i}", "japan/stone_lantern", x, 0.0 if x < 14 else -1.55, z, see=120)
    s.fence("japan/fence_bamboo", [(-9.4, 25.0), (-2.0, 24.0), (9.0, 21.0), (12.0, 14.0)])
    s.fence("japan/fence_bamboo", [(-12.6, 25.0), (-20.0, 20.0), (-21.0, -3.0), (-16.0, -13.0), (-2.0, -15.0), (10.0, -13.0)])
    for kind, x, z in (("sakura_old", 11.0, -10.0), ("sakura", 10.5, 15.0), ("sakura", -3.0, 21.0), ("sakura", -15.0, 23.0),
                       ("mango", -18.0, -8.0), ("mango", 6.0, 18.5), ("banana", -15.5, -11.0), ("banana", -13.0, -12.0),
                       ("banana", -19.0, 5.0), ("coconut", -8.0, -13.0), ("bamboo", 4.0, -15.0), ("hydrangea", 5.0, 2.6),
                       ("hydrangea", -14.3, -2.0), ("flower_a", -9.6, 7.0), ("flower_b", -5.2, 6.6), ("flower_c", -13.0, 16.0)):
        s.tree(kind, x, z)
    s.save()


main()
