"""Measures of the shared house that both the models and the zone scene need. Metres, Godot's axes."""

HOUSE_AT = (-4.0, -2.0)            # the house model in the zone (x, z)
FLOOR = 0.45
UPPER = 3.7
UPPER_WALL = 2.5
# main block, kitchen wing, verandas (inside the house model)
X0, X1, Z0, Z1 = -4.5, 7.5, -6.0, 2.0
WING_X, WING_Z0 = -9.5, -5.0
FRONT, EAST = 4.6, 9.8
# stair along the north wall, from its foot to its head
STAIR_FOOT, STAIR_HEAD, STAIR_Z0, STAIR_Z1 = 1.4, -3.2, -5.93, -4.5
OPEN_END = 0.5                     # the hole in the upper floor ends here
CORRIDOR = -3.0
ROOMS_AT = 1.5                     # wall between the two bedrooms
RELICS_AT = 3.5                    # wall of the relic room
BEDS = [(x, 0.7) for x in (-3.75, -2.4, -0.55, 0.8, 2.25, 3.6, 5.45, 6.8)]
WARDROBE = (4.5, -5.93)
RADIO = (2.45, FLOOR + 1.0, -5.68)


def shelves():
    """42 places for finds: (x, y, z, yaw) in the house; the last three are open plinths for tall things."""
    spots = []
    for level in (0.45, 1.0, 1.55):
        spots += [(4.0 + 0.72 * i, FLOOR + level, -5.68, 0) for i in range(4)]
        spots += [(7.2, FLOOR + level, -5.25 + 0.72 * i, -90) for i in range(9)]
    spots += [(5.3, FLOOR + 0.72, z, -90) for z in (-3.2, -1.6, 0.0)]
    return spots


LAMPS = [(-3.7, FLOOR + 0.62, 1.4, 1.0), (-8.9, FLOOR + 1.45, 0.9, 0.8), (-3.9, UPPER + 0.62, -2.4, 0.7),
         (6.9, UPPER + 0.62, -2.4, 0.7), (2.6, FLOOR + 2.1, 4.35, 0.9)]
BONFIRE = (2.0, 12.0)              # in the zone
JETTY_Z, JETTY_X0, JETTY_X1, JETTY_Y = 4.0, 26.0, 41.0, -2.38
