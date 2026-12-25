"""Where things stand in the village (Godot zone coordinates: x east, z south, metres)."""
import math

PONDS = [(-52, -62, 21), (58, 58, 16), (-88, 70, 13)]

# name: (centre x, z, yard radius, [(model, bearing from the centre in degrees, distance)])
# bearing 0 is south, 90 is east; every house faces the centre of its yard
BARIS = {
    "north": (-4, -108, 10.5, [("house_a", 180, 11), ("house_d", 92, 11), ("house_e", 270, 11), ("kitchen", 38, 10)]),
    "west": (-104, -48, 10.0, [("house_b", 200, 10.5), ("house_f", 290, 11), ("house_g", 20, 11), ("kitchen", 112, 9.5)]),
    "middle": (-40, 36, 11.0, [("house_c", 180, 11.5), ("house_g", 88, 11.5), ("house_a", 272, 11.5), ("kitchen", 36, 10.5), ("house_e", 0, 13)]),
    "south": (-30, 108, 10.5, [("house_b", 0, 11), ("house_f", 95, 11), ("house_d", 265, 11), ("kitchen", 215, 10)]),
    "pond": (18, 80, 9.5, [("house_c", 270, 10), ("house_e", 0, 10.5), ("house_g", 185, 10.5)]),
    "east": (106, -22, 9.5, [("house_b", 180, 10), ("house_d", 92, 10), ("house_f", 350, 10), ("kitchen", 265, 9)]),
}

SCHOOL = (92, -96, 0)
FIELD = (92, -68, 30, 24)  # centre and size; goals at its east and west ends
MOSQUE = (-4, -44, 90)     # the door looks east, the prayer faces west
TEA_STALL = (10, 11, -142)
BRICK_HOUSE = (54, 112, 160)
PUCCA_HOUSE = (42, -13, 0)

LANES = [  # (width, points)
    (4.0, [(80, -145), (62, -112), (38, -72), (20, -38), (8, -12), (0, 1)]),
    (4.0, [(148, 20), (110, 12), (70, 9), (36, 8), (14, 3), (0, 1)]),
    (3.6, [(-150, -20), (-112, -16), (-70, -8), (-34, -2), (0, 1)]),
]
PATHS = [  # footpaths
    (1.6, [(38, -72), (24, -92), (-4, -108)]),
    (1.6, [(-70, -8), (-88, -28), (-104, -48)]),
    (1.6, [(-34, -2), (-36, 16), (-40, 36)]),
    (1.6, [(-40, 36), (-46, 62), (-38, 86), (-30, 108)]),
    (1.6, [(0, 1), (6, 34), (10, 58), (18, 80)]),
    (1.6, [(70, 9), (88, -6), (106, -22)]),
    (1.6, [(38, -72), (60, -68), (78, -70), (92, -86)]),
    (1.6, [(8, -12), (6, -28), (8, -44)]),
    (1.6, [(18, 80), (36, 100), (54, 106)]),
    (1.4, [(-40, 36), (-62, 48), (-76, 57)]),
    (1.4, [(18, 80), (34, 70), (44, 66)]),
    (1.4, [(-4, -44), (-20, -52), (-31, -58)]),
]


def polar(cx, cz, bearing, dist):
    a = math.radians(bearing)
    return cx + math.sin(a) * dist, cz + math.cos(a) * dist


def facing(x, z, tx, tz):
    """Yaw in degrees that turns a model's front towards (tx, tz)."""
    return math.degrees(math.atan2(tx - x, tz - z))
