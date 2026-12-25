"""The small things of the raid: medkit, folded uniform, field computer, noise maker, secret files and charge.
Each stands on its own surface at y = 0 and faces +z.

blender -b --factory-startup -P art/camp_raid_things.py
"""
import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from camp_lib import Camp                                           # noqa: E402


def medkit(m):
    """A field first aid case: rounded lid, white disc with a red cross, latches and a carry handle."""
    m.box((0, 0.085, 0), (0.44, 0.17, 0.2), "paint_olive", 0.025)
    m.box((0, 0.22, 0), (0.45, 0.095, 0.21), "paint_olive", 0.03)
    m.box((0, 0.17, 0), (0.425, 0.014, 0.19), "rubber", 0.003)
    m.box((0, 0.13, 0.102), (0.17, 0.17, 0.006), "paint_white", 0.012)
    m.box((0, 0.13, 0.107), (0.12, 0.038, 0.006), "paint_red", 0.002)
    m.box((0, 0.13, 0.107), (0.038, 0.12, 0.006), "paint_red", 0.002)
    for x in (-0.15, 0.15):
        m.box((x, 0.175, 0.108), (0.045, 0.06, 0.014), "steel", 0.004)
        m.box((x, 0.2, 0.116), (0.028, 0.012, 0.01), "metal_dark", 0.002)
        for y in (0.012, 0.262):
            for z in (-0.096, 0.096):
                m.box((x * 1.4, y, z), (0.036, 0.022, 0.02), "metal_dark", 0.005)
    m.tube([(-0.09, 0.265, 0), (-0.075, 0.3, 0), (0.075, 0.3, 0), (0.09, 0.265, 0)], 0.013, "rubber", 8)
    for x in (-0.09, 0.09):
        m.box((x, 0.27, 0), (0.03, 0.018, 0.04), "steel", 0.004)


def uniform(m):
    """Folded shirt and trousers with the cap and the belt on top, and a pair of boots beside them."""
    for k, (w, d, turn, mat) in enumerate(((0.48, 0.36, -4, "canvas"), (0.46, 0.34, 3, "canvas"), (0.43, 0.32, -1, "paint_olive"))):
        m.box((0.004 * k, 0.03 + k * 0.058, 0), (w, 0.056, d), mat, 0.024, yaw=turn)
    top = 0.176
    for s in (-1, 1):
        m.face([(0, top + 0.003, -0.05), (s * 0.1, top + 0.012, -0.15), (s * 0.02, top + 0.006, -0.155)][::s], "canvas")
        m.box((s * 0.12, top + 0.002, 0.02), (0.11, 0.008, 0.09), "canvas", 0.003)
        m.cyl((s * 0.12, top + 0.004, 0.0), 0.009, 0.006, "metal_dark", 8)
    for k in range(3):
        m.cyl((0, top, -0.02 + k * 0.065), 0.008, 0.006, "metal_dark", 8)
    # the cap, crown and peak
    m.cyl((-0.06, top + 0.004, 0.05), 0.092, 0.06, "paint_olive", 16, top=0.082)
    m.box((-0.06, top + 0.012, 0.165), (0.14, 0.01, 0.075), "paint_olive", 0.004, pitch=8)
    m.cyl((-0.06, top + 0.064, 0.05), 0.012, 0.008, "paint_olive", 8)
    # the belt, coiled, with its buckle
    ring = [(0.11 + math.cos(a) * 0.075, top + 0.016, 0.06 + math.sin(a) * 0.075) for a in (math.tau * k / 18 for k in range(19))]
    m.tube(ring, 0.016, "black", 8, False)
    m.box((0.11, top + 0.02, 0.137), (0.052, 0.03, 0.022), "brass", 0.005)
    # boots
    for x, turn in ((0.33, -6), (0.46, 5)):
        with m.at((x, 0, -0.02), turn):
            m.box((0, 0.015, 0.035), (0.115, 0.03, 0.29), "rubber", 0.01)
            m.box((0, 0.062, 0.07), (0.105, 0.07, 0.2), "black", 0.03)
            m.cyl((0, 0.05, -0.045), 0.056, 0.17, "black", 12, top=0.062)
            m.cyl((0, 0.218, -0.045), 0.065, 0.016, "black", 12)
            for k in range(4):
                m.box((0, 0.1 + k * 0.028, 0.018), (0.052, 0.006, 0.008), "rope")


def computer(m):
    """A folding field desk with a hardened laptop showing the camp plan, a radio set and a mug."""
    for x in (-0.38, 0.38):
        m.tube([(x, 0, -0.24), (x, 0.72, 0.22)], 0.017, "metal_dark", 8)
        m.tube([(x, 0, 0.24), (x, 0.72, -0.22)], 0.017, "metal_dark", 8)
    m.tube([(-0.38, 0.36, 0), (0.38, 0.36, 0)], 0.012, "metal_dark", 8)
    m.box((0, 0.74, 0), (0.92, 0.035, 0.6), "planks", 0.008)
    with m.at((-0.06, 0.758, 0.02), 4):
        m.box((0, 0.022, 0.05), (0.44, 0.04, 0.3), "paint_olive", 0.012)
        m.box((0, 0.045, 0.02), (0.36, 0.006, 0.15), "black", 0.002)
        for row in range(4):
            for k in range(11):
                m.box((-0.16 + k * 0.032, 0.05, -0.03 + row * 0.032), (0.024, 0.006, 0.024), "rubber", 0.002)
        m.box((0, 0.048, 0.155), (0.11, 0.004, 0.06), "rubber", 0.002)
        with m.at((0, 0.048, -0.1), 0, -14):
            m.box((0, 0.15, -0.014), (0.44, 0.3, 0.026), "paint_olive", 0.012)
            m.face([(-0.19, 0.035, 0.001), (0.19, 0.035, 0.001), (0.19, 0.27, 0.001), (-0.19, 0.27, 0.001)], "screen",
                   uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
            for x in (-0.205, 0.205):
                for y in (0.015, 0.285):
                    m.box((x, y, -0.012), (0.035, 0.035, 0.034), "rubber", 0.008)
    # radio set with knobs, dial and whip aerial
    m.box((0.33, 0.828, -0.17), (0.2, 0.14, 0.14), "paint_olive", 0.012)
    m.box((0.33, 0.85, -0.098), (0.13, 0.045, 0.004), "black")
    for k in range(3):
        m.tube([(0.28 + k * 0.05, 0.8, -0.1), (0.28 + k * 0.05, 0.8, -0.078)], 0.014, "black", 10)
    m.tube([(0.4, 0.9, -0.2), (0.42, 1.45, -0.23)], [0.006, 0.003], "black", 6)
    m.cyl((-0.37, 0.758, 0.16), 0.036, 0.085, "paint_white", 14)
    m.tube([(-0.335, 0.83, 0.16), (-0.31, 0.8, 0.16), (-0.335, 0.775, 0.16)], 0.007, "paint_white", 6)
    m.tube([(0.14, 0.762, 0.17), (0.3, 0.762, 0.22), (0.38, 0.77, 0.0), (0.35, 0.8, -0.1)], 0.006, "black", 6, False)


def noise(m):
    """A palm sized noise maker: speaker slots, a stubby aerial and a red lamp."""
    m.box((0, 0.045, 0), (0.15, 0.09, 0.11), "metal_dark", 0.018)
    m.box((0, 0.045, 0.056), (0.11, 0.065, 0.006), "black", 0.004)
    for k in range(5):
        m.box((0, 0.022 + k * 0.012, 0.061), (0.095, 0.004, 0.004), "steel", 0.001)
    m.tube([(-0.05, 0.09, -0.02), (-0.053, 0.17, -0.025)], [0.008, 0.005], "black", 8)
    m.cyl((-0.053, 0.168, -0.025), 0.008, 0.012, "black", 8)
    m.cyl((0.04, 0.09, 0), 0.02, 0.008, "steel", 12)
    m.cyl((0.04, 0.097, 0), 0.015, 0.016, "red_glow", 12, top=0.008)
    for x in (-0.078, 0.078):
        m.box((x, 0.045, 0), (0.008, 0.1, 0.12), "rubber", 0.003)


def files(m):
    """A locked document case with papers in folders and a stamped red file on top."""
    m.box((0, 0.028, 0), (0.4, 0.052, 0.29), "black", 0.012)
    for x in (-0.11, 0.11):
        m.box((x, 0.035, 0.147), (0.045, 0.03, 0.012), "brass", 0.003)
    m.tube([(-0.05, 0.03, 0.146), (-0.05, 0.03, 0.172), (0.05, 0.03, 0.172), (0.05, 0.03, 0.146)], 0.008, "black", 8)
    for k, (turn, mat) in enumerate(((5, "cardboard"), (-7, "paint_white"), (2, "cardboard"))):
        m.box((0.01 * k, 0.062 + k * 0.012, -0.005), (0.32, 0.01, 0.23), mat, 0.002, yaw=turn)
    with m.at((0.015, 0.093, -0.005), -5):
        m.box((0, 0, 0), (0.31, 0.01, 0.22), "paint_red", 0.002)
        m.box((-0.09, 0.0, -0.122), (0.09, 0.01, 0.03), "paint_red", 0.002)
        m.box((0.02, 0.007, 0.0), (0.14, 0.003, 0.07), "paint_white", 0.001)
        for k in range(3):
            m.box((0.02, 0.009, -0.018 + k * 0.018), (0.11 - k * 0.02, 0.001, 0.005), "black")


def charge(m):
    """Three blocks of explosive strapped together, with a timer showing red and two wires."""
    for x in (-0.085, 0.0, 0.085):
        m.box((x, 0.04, 0), (0.078, 0.075, 0.23), "beige", 0.01)
    for z in (-0.07, 0.07):
        m.box((0, 0.042, z), (0.265, 0.083, 0.035), "black", 0.006)
    m.box((0, 0.098, 0), (0.14, 0.036, 0.09), "metal_dark", 0.006)
    m.box((-0.015, 0.118, 0), (0.08, 0.004, 0.045), "red_glow", 0.001)
    m.cyl((0.047, 0.116, 0), 0.012, 0.014, "paint_red", 10)
    for s, mat in ((-1, "paint_red"), (1, "paint_yellow")):
        m.tube([(s * 0.04, 0.11, -0.045), (s * 0.08, 0.13, -0.09), (s * 0.085, 0.09, -0.125), (s * 0.085, 0.05, -0.115)], 0.006, mat, 6)


for name, builder in (("medkit", medkit), ("uniform", uniform), ("computer", computer), ("noise", noise), ("files", files), ("charge", charge)):
    model = Camp("thing_" + name, 7)
    builder(model)
    model.save(True)
