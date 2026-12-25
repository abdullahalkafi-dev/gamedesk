"""Measures of the lighthouse that the models, the scene and the stair script share. Metres, Godot's axes."""
import math

TURNS, SLICES = 6, 24
BOTTOM, TOP = 0.3, 18.0
START = math.pi + 0.55             # angle of the first step, just past the door (x = cos, z = sin)
COLUMN = 0.3
INNER_BOTTOM, INNER_TOP = 3.0, 2.2
LANDING = 0.28 * math.tau
LAMP_ROOM, GALLERY = 2.3, 3.65
LAMP_DOOR = 0.14 * math.tau        # the door to the gallery, measured from START
DOOR_TOP = BOTTOM + 2.2
TELESCOPE = (2.95, 0.6)            # on the gallery (x, z), looking out to sea
HUT_AT = (-11.2, -8.5)
