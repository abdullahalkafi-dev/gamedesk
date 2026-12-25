"""Builds the old wooden village school: the two floor house, the small hall with its stage, the yard and the scene.

blender -b --factory-startup -P games/island/art/school.py
"""
import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

from mathutils import Vector

import japan_kit as kit
import school_furniture as fur
import school_life as life
from japan_lib import ISLAND, Model

F0 = 0.42                # ground floor
H = 3.4                  # floor to floor
F1 = F0 + H
WALL = H - 0.2
CORRIDOR = 3.4           # z of the wall between the rooms and the corridor
FRONT, BACK, END = 6.0, -6.0, 20.0
HOUSE_AT = (-25.0, 0.0, 0.0)      # the house is turned so that its front faces east, towards the road
HALL_AT = (-12.0, 0.0, -29.0)
STAIR_X = 18.0
HOLE = (17.15, 18.85, -2.5, 3.4)  # x0, x1, z0, z1 of the well above each stair

markers = []             # (name, zone position, yaw in degrees)
counts = {}


def mark(kind, pos, yaw=0.0, house=True):
    counts[kind] = counts.get(kind, 0) + 1
    if house:            # the house is turned by 90 degrees
        pos = (HOUSE_AT[0] + pos[2], pos[1], HOUSE_AT[2] - pos[0])
        yaw += 90.0
    markers.append((f"{kind}_{counts[kind]}", pos, yaw))


def window_frame(m, centre, yaw, width, height):
    """A glazed school window: thin bars, a few panes left. `centre` is the middle of the sill."""
    with m.at(centre, yaw):
        for y in (0.02, height - 0.02):
            m.box((0, y, 0), (width, 0.06, 0.1), "timber", 0.008)
        for i in range(5):
            x = -width / 2 + width * i / 4
            m.box((x, height / 2, 0), (0.05 if i in (0, 2, 4) else 0.025, height, 0.07 if i in (0, 2, 4) else 0.035), "timber", skip="yY")
        for y in (height * 0.36, height * 0.7):
            m.box((0, y, 0), (width, 0.028, 0.04), "timber", skip="xX")
        for i in range(4):
            for y0, y1 in ((0.05, height * 0.36), (height * 0.36, height * 0.7), (height * 0.7, height - 0.05)):
                if m.rng.random() < 0.5:
                    x = -width / 2 + width * i / 4
                    pts = [(x + 0.02, y0 + 0.01, 0), (x + width / 4 - 0.02, y0 + 0.01, 0), (x + width / 4 - 0.02, y1 - 0.01, 0), (x + 0.02, y1 - 0.01, 0)]
                    if m.rng.random() < 0.2:          # broken: only a shard is left
                        pts = [pts[0], pts[1], (x + width / 9, y0 + (y1 - y0) * 0.6, 0)]
                    m.face(pts, "glass_dirty")
        m.solid((0, height / 2, 0), (width, height, 0.08))


def windowed_wall(m, p0, p1, y, style, centres, width=1.6, sill=0.9, head=2.4, doors=()):
    """A wall with windows at `centres` and doorways (centre, width) measured from p0."""
    openings = [(c, width, sill, head, "open") for c in centres] + [(c, w, 0.0, kit.DOOR_H, "door") for c, w in doors]
    kit.wall(m, p0, p1, y, WALL, style, openings, True)
    a, b = Vector((p0[0], 0, p0[1])), Vector((p1[0], 0, p1[1]))
    d = (b - a).normalized()
    yaw = math.degrees(math.atan2(-d.z, d.x))
    for c in centres:
        at = a + d * c
        window_frame(m, (at.x, y + sill, at.z), yaw, width - 0.12, head - sill)


def room_door(m, x, y, panel="wood", slide=1.0):
    m.door("slide", panel, (x, y, CORRIDOR + 0.09), 0.0, slide)


def corridor_wall(m, x0, x1, y, door_at, slide=1.0, panel="wood"):
    """The wall of one room towards the corridor: two high windows and a sliding door."""
    openings = [door_at]
    centres = []
    for c in (x0 + 0.9 + 1.5 * i for i in range(int((x1 - x0 - 0.3) / 1.5))):
        if abs(c - door_at) > 1.35 and c + 0.6 < x1:
            centres.append(c)
    windowed_wall(m, (x0, CORRIDOR), (x1, CORRIDOR), y, "mixed", [c - x0 for c in centres], 1.1, 1.3, 2.3,
                  [(o - x0, 1.2) for o in openings])
    room_door(m, door_at, y, panel, slide)


def floor_slab(m, x0, x1, z0, z1, y):
    """A solid floor with its ceiling below."""
    m.box(((x0 + x1) / 2, y - 0.11, (z0 + z1) / 2), (x1 - x0, 0.2, z1 - z0), "boards", solid=True, grain=0 if x1 - x0 > z1 - z0 else 2)


def planks(m, x0, x1, z0, z1, y):
    """Corridor boards laid across, with gaps and a few that have sunk or lifted."""
    n = int((x1 - x0) / 0.24)
    w = (x1 - x0) / n
    for i in range(n):
        lift = m.rng.choice((0.0, 0.0, 0.0, 0.004, -0.003)) 
        m.box((x0 + w * (i + 0.5), y + 0.003 + lift, (z0 + z1) / 2), (w - 0.012, 0.018, z1 - z0), "boards" if m.rng.random() < 0.8 else "timber", skip="yxX" if i % 2 else "y", grain=2)


def shell(m):
    """Foundation, floors, walls, stairs and roof."""
    kit.foundation(m, END * 2, FRONT * 2, F0)
    m.box((0, F0 - 0.012, -1.3), (END * 2 - 0.1, 0.02, 9.3), "boards", skip="y", grain=2)
    planks(m, -END + 0.08, END - 0.08, CORRIDOR, FRONT - 0.08, F0)
    # The upper floor, with a well left open above both stairs.
    floor_slab(m, -HOLE[0], HOLE[0], BACK, CORRIDOR, F1)
    for s in (-1, 1):
        x0, x1 = sorted((s * HOLE[0], s * HOLE[1]))
        floor_slab(m, x0, x1, BACK, HOLE[2], F1)
        x0, x1 = sorted((s * HOLE[1], s * END))
        floor_slab(m, x0, x1, BACK, CORRIDOR, F1)
    floor_slab(m, -END, END, CORRIDOR, FRONT, F1)
    planks(m, -END + 0.08, END - 0.08, CORRIDOR, FRONT - 0.08, F1)
    m.box((0, F1 + WALL + 0.02, 0), (END * 2 - 0.1, 0.04, FRONT * 2 - 0.1), "boards", skip="Y", solid=True, grain=0)
    # Outer walls. The corridor side is all windows, with the entrance in the middle.
    bays = [-18.6 + 2.0 * i for i in range(19)]
    ground = [x for x in bays if not -3.2 < x < 1.2]
    windowed_wall(m, (-END, FRONT), (END, FRONT), F0, "mixed", [x + END for x in ground], 1.6, 0.85, 2.45, [(END - 1.55, 1.3), (END - 0.2, 1.3)])
    windowed_wall(m, (-END, FRONT), (END, FRONT), F1, "mixed", [x + END for x in bays], 1.6, 0.85, 2.45)
    for y in (F0, F1):
        windowed_wall(m, (END, BACK), (-END, BACK), y, "mixed", [END - x for x in (-15, -13, -9.2, -6.5, -2.8, 0.4, 3.6, 6.4, 8.9, 12, 14.6)], 1.5, 0.95, 2.35)
        windowed_wall(m, (END, FRONT), (END, BACK), y, "yakisugi", [1.6, 10.4], 1.3, 1.0, 2.3)
        windowed_wall(m, (-END, BACK), (-END, FRONT), y, "yakisugi", [1.6, 10.4], 1.3, 1.0, 2.3)
    # A trim board marks the upper floor outside.
    for z, s in ((FRONT, 1), (BACK, -1)):
        m.box((0, F1 - 0.1, z + s * 0.09), (END * 2 + 0.3, 0.24, 0.12), "timber", 0.015)
    kit.gable_roof(m, END * 2, FRONT * 2, F1 + WALL, 2.7, 0.9, 0.7, 0.8, "boards")
    # Entrance: a small tiled porch and a stone ramp up to the double door.
    m.box((-0.87, F0 / 2 - 0.03, FRONT + 0.55), (3.2, F0 - 0.08, 0.9), "stone", 0.04, solid=True)
    m.ramp((-0.87, 0.0, FRONT + 2.0), (-0.87, F0 - 0.05, FRONT + 0.95), 3.0)
    for i in range(2):
        m.box((-0.87, 0.07 + i * 0.12, FRONT + 1.75 - i * 0.35), (3.0, 0.13, 0.36), "stone", 0.025)
    kit.pent_roof(m, 4.2, F0 + 2.95, 1.7, (-0.87, 0, FRONT + 0.05))
    for x in (-2.8, 1.06):
        m.box((x, 1.5, FRONT + 1.55), (0.14, 3.0, 0.14), "timber", 0.015, solid=True, grain=1)
    # Stairs, dark and narrow, at both ends.
    for s in (-1, 1):
        x = s * STAIR_X
        n = 19
        for i in range(n):
            y = F0 + H * (i + 1) / n
            z = 3.25 - 0.3 * (i + 0.5)
            m.box((x, y - 0.03, z), (1.62, 0.05, 0.34), "timber", 0.008, grain=0)
            m.box((x, y - H / n / 2 - 0.05, z - 0.14), (1.6, H / n, 0.03), "boards", grain=0)
        m.ramp((x, F0, 3.3), (x, F1, -2.45), 1.62)
        for side in (-1, 1):
            m.beam((x + side * 0.83, F0 - 0.05, 3.3), (x + side * 0.83, F1 - 0.05, -2.45), 0.07, 0.3, "timber", 0.008)
            m.beam((x + side * 0.83, F0 + 0.95, 3.3), (x + side * 0.83, F1 + 0.95, -2.45), 0.06, 0.07, "timber", 0.01)
            m.solid((x + side * 0.88, F0 + 1.1, 1.5), (0.06, 2.2, 2.0))
            # Rails round the well upstairs.
            rx = x + side * 0.92
            m.box((rx, F1 + 0.95, 0.45), (0.08, 0.08, 5.9), "timber", 0.012)
            for i in range(9):
                m.box((rx, F1 + 0.47, -2.5 + i * 0.73), (0.06, 0.94, 0.06), "timber", 0.008)
            m.solid((rx, F1 + 0.5, 0.45), (0.08, 1.0, 5.9))


def ground_rooms(m):
    y = F0
    # nurse, staff, entrance hall (open), classroom, toilets
    for x in (-16.0, -11.0, -4.2, 2.4, 9.6, 16.0):
        kit.wall(m, (x, BACK), (x, CORRIDOR), y, WALL, "mixed", (), True)
    corridor_wall(m, -16.0, -11.0, y, -12.2, -1.0)
    corridor_wall(m, -11.0, -4.2, y, -5.6, -1.0, "lattice")
    corridor_wall(m, 2.4, 9.6, y, 3.7)
    corridor_wall(m, 9.6, 16.0, y, 10.9)


def upper_rooms(m):
    y = F1
    for x in (-16.0, -10.6, -5.2, 1.4, 6.8, 11.4, 16.0):
        kit.wall(m, (x, BACK), (x, CORRIDOR), y, WALL, "mixed", (), True)
    for x0, x1, door, slide in ((-16.0, -10.6, -11.9, -1.0), (-10.6, -5.2, -6.5, -1.0), (-5.2, 1.4, -3.9, 1.0),
                                (1.4, 6.8, 2.7, 1.0), (6.8, 11.4, 8.1, 1.0), (11.4, 16.0, 12.7, 1.0)):
        corridor_wall(m, x0, x1, y, door, slide, "lattice" if x0 in (-5.2, 1.4) else "wood")


def classroom(m, x0, x1, y, seed):
    """Desks in rows towards a blackboard on the back wall."""
    rng = m.rng
    mid = (x0 + x1) / 2
    cols = 3 if x1 - x0 > 6.0 else 2
    step = 1.6
    fur.chalkboard(m, (mid, y, BACK + 0.1), 0, min(3.4, x1 - x0 - 1.2), seed)
    fur.teacher_desk(m, (mid + 0.2, y, BACK + 1.35), 0)
    for row in range(4):
        for col in range(cols):
            x = mid + (col - (cols - 1) / 2) * step + rng.uniform(-0.07, 0.07)
            z = BACK + 3.0 + row * 1.35 + rng.uniform(-0.08, 0.08)
            tipped = rng.random() < 0.09
            fur.desk(m, (x, y, z), 180 + rng.uniform(-9, 9), tipped)
            if rng.random() < 0.85:
                fur.chair(m, (x + rng.uniform(-0.12, 0.12), y, z + 0.45), 180 + rng.uniform(-35, 35), rng.random() < 0.12)
    fur.papers(m, x0 + 0.4, BACK + 0.6, x1 - 0.4, 2.8, y, 16)
    fur.cobweb(m, (x0 + 0.09, y + WALL - 0.12, BACK + 0.09), 1, 1)
    # A row of children's paintings and a clock that has stopped.
    for i in range(3):
        with m.at((x0 + 0.085, y + 1.75 + rng.uniform(-0.05, 0.05), -3.4 + i * 1.1), 90, 0, rng.uniform(-6, 6)):
            m.box((0, 0, 0), (0.42, 0.56, 0.006), "old_paper")
            for _ in range(5):
                m.box((rng.uniform(-0.12, 0.12), rng.uniform(-0.18, 0.18), 0.005), (rng.uniform(0.05, 0.2), rng.uniform(0.02, 0.09), 0.002),
                      rng.choice(("cloth_red", "cloth_indigo", "cloth_green")), roll=rng.uniform(-40, 40))
    with m.at((x1 - 0.09, y + 2.55, -1.0), -90):
        m.tube([(0, 0, 0), (0, 0, 0.05)], 0.21, "timber", 18)
        m.tube([(0, 0, 0.05), (0, 0, 0.056)], 0.17, "old_paper", 18)
        m.box((0.02, 0.05, 0.062), (0.014, 0.11, 0.004), "lacquer", roll=-18)
        m.box((-0.04, -0.01, 0.062), (0.09, 0.016, 0.004), "lacquer", roll=8)


def furnish_ground(m):
    y = F0
    # Nurse room.
    for x, z in ((-15.3, -4.6), (-13.3, -4.6)):
        fur.bed(m, (x, y, z), m.rng.uniform(-3, 3))
    fur.sheet_hung(m, (-14.3, y + 2.1, -3.9), 0.9, 1.75)
    fur.sheet_hung(m, (-15.2, y + 2.1, -3.2), 1.3, 1.75)
    fur.locker(m, (-11.6, y, -4.9), -90)
    fur.shelves(m, (-15.7, y, 0.2), 90, 1.6, "jars")
    fur.teacher_desk(m, (-12.4, y, 0.6), 90)
    fur.chair(m, (-13.2, y, 0.8), 75)
    # Staff room: two rows of desks facing each other.
    for x in (-8.9, -6.4):
        for z in (-3.6, -1.8, 0.0):
            fur.teacher_desk(m, (x, y, z), 90 if x < -7.6 else -90)
            fur.chair(m, (x + (-0.75 if x < -7.6 else 0.75), y, z + m.rng.uniform(-0.2, 0.2)), 90 if x < -7.6 else -90, m.rng.random() < 0.3)
    fur.shelves(m, (-7.6, y, -5.7), 0, 2.4, "books")
    fur.shelves(m, (-10.7, y, -2.5), 90, 1.8, "boxes")
    fur.locker(m, (-4.9, y, -5.3), 0)
    fur.papers(m, -10.4, -5.0, -4.8, 2.5, y, 60)
    # Entrance hall: shoe lockers and the little shrine.
    for x in (-3.0, 1.2):
        fur.shoe_lockers(m, (x, y, -0.4), 90, 8)
    fur.altar(m, (-0.9, y, -5.55), 0)
    for x in (-2.6, 0.8):
        kit.wall(m, (x, BACK + 0.12), (x, BACK + 1.2), y, 2.4, "mixed", (), True)
    fur.papers(m, -3.6, -2.0, 1.8, 3.2, y, 8)
    # Toilets: a washing trough and three stalls, the third one shut tight.
    m.box((15.55, y + 0.72, -0.6), (0.6, 0.18, 3.0), "stone", 0.03, solid=True)
    m.box((15.55, y + 0.33, -0.6), (0.42, 0.62, 2.7), "earth", 0.02)
    for i in range(3):
        m.tube([(15.8, y + 1.1, -1.5 + i * 0.9), (15.6, y + 1.12, -1.5 + i * 0.9), (15.55, y + 1.02, -1.5 + i * 0.9)], 0.018, "brass", 8)
        m.box((15.88, y + 1.55, -1.5 + i * 0.9), (0.02, 0.6, 0.45), "glass_dirty")
    for i in range(4):
        x = 10.3 + i * 1.45
        m.box((x, y + 1.0, BACK + 0.85), (0.07, 1.9, 1.55), "boards", 0.008, grain=1, solid=True)
    for i, open_by in enumerate((-70, -25, 0)):
        x = 10.3 + i * 1.45
        with m.at((x + 0.06, y, BACK + 1.62), open_by):
            m.box((0.66, 1.05, 0), (1.3, 1.75, 0.045), "boards" if i < 2 else "yakisugi", 0.008, grain=1)
            m.tube([(1.15, 1.05, 0.02), (1.15, 1.05, 0.07)], 0.02, "iron", 8)
        m.box((x + 0.72, y + 0.04, BACK + 0.55), (0.42, 0.08, 0.6), "ceramic", 0.02)
    fur.cobweb(m, (15.9, y + WALL - 0.12, BACK + 0.09), -1, 1, 1.0)
    fur.papers(m, 10.2, -3.8, 15.0, 2.6, y, 7)
    classroom(m, 2.4, 9.6, y, 1)
    for x, z, a in ((1.91, 1.5, -90), (19.54, -4.5, -90), (-4.69, 1.5, -90), (-16.49, -4.5, -90)):
        fur.locker(m, (x, y, z), a)


def furnish_upper(m):
    y = F1
    for x, z, a in ((-4.71, 1.5, 90), (19.54, -4.5, -90), (-16.49, -4.5, -90)):
        fur.locker(m, (x, y, z), a)
    classroom(m, -16.0, -10.6, y, 2)
    classroom(m, -10.6, -5.2, y, 3)
    classroom(m, 6.8, 11.4, y, 4)
    classroom(m, 11.4, 16.0, y, 5)
    # Music room.
    fur.piano(m, (-2.9, y, -2.6), 25)
    fur.shelves(m, (0.0, y, -5.7), 0, 2.2, "books")
    fur.locker(m, (0.7, y, -2.2), -90)
    for i, (x, z, a) in enumerate(((-1.3, 0.0, 180), (-0.2, 0.3, 196), (-1.8, 1.5, 168), (0.0, 1.8, 150))):
        fur.chair(m, (x, y, z), a, i == 3)
        if i < 3:
            m.tube([(x, y, z - 0.5), (x, y + 1.0, z - 0.5)], 0.012, "iron", 6)
            m.box((x, y + 1.08, z - 0.48), (0.42, 0.28, 0.015), "iron", pitch=-22)
            m.box((x, y + 1.09, z - 0.467), (0.3, 0.21, 0.006), "old_paper", pitch=-22)
    for i, x in enumerate((-4.2, -3.0, -1.8, -0.6)):          # portraits without faces
        with m.at((x, y + 2.35, BACK + 0.09), 0, 0, m.rng.uniform(-5, 5)):
            m.box((0, 0, 0), (0.5, 0.62, 0.04), "timber", 0.008)
            m.box((0, 0, 0.022), (0.4, 0.52, 0.004), "old_paper")
            m.rock((0, 0.07, 0.024), (0.15, 0.19, 0.006), "lacquer" if i % 2 else "timber", 1, 0.0)
            m.prism([(-0.15, -0.26), (0.15, -0.26), (0.1, -0.08), (0.0, -0.03), (-0.1, -0.08)], 0.024, 0.027, "lacquer" if i % 2 else "timber")
    fur.papers(m, -4.8, -4.5, 1.0, 2.6, y, 24)
    # Science room.
    fur.anatomy_model(m, (2.5, y, -5.0), 18)
    fur.skeleton(m, (6.2, y, -5.1), -24)
    fur.shelves(m, (4.3, y, -5.7), 0, 2.0, "jars")
    fur.shelves(m, (1.7, y, -2.2), 90, 1.6, "jars")
    for z in (-2.4, 0.4):
        m.box((4.4, y + 0.82, z), (2.6, 0.08, 1.0), "timber", 0.015, grain=0)
        for x in (3.25, 5.55):
            m.box((x, y + 0.4, z), (0.1, 0.8, 0.85), "timber", 0.01)
        m.solid((4.4, y + 0.43, z), (2.6, 0.86, 1.0))
        for i in range(4):
            fur.jar(m, (3.5 + i * 0.55 + m.rng.uniform(-0.1, 0.1), y + 0.86, z + m.rng.uniform(-0.25, 0.25)), 0.8)
        for x in (3.7, 5.1):
            fur.chair(m, (x, y, z + 0.85), 180 + m.rng.uniform(-30, 30), m.rng.random() < 0.3)
    fur.locker(m, (6.3, y, 1.9), -90)
    fur.cobweb(m, (1.49, y + WALL - 0.12, BACK + 0.09), 1, 1, 1.1)


def furnish_corridor(m):
    for y in (F0, F1):
        for x in (-13.6, -8.2, 7.6, 13.4):
            if y == F0 or x != 7.6:
                m.box((x, y + 0.14, CORRIDOR + 0.22), (0.34, 0.28, 0.3), "boards", 0.02)          # bucket
                m.tube([(x - 0.14, y + 0.28, CORRIDOR + 0.22), (x, y + 0.42, CORRIDOR + 0.22), (x + 0.14, y + 0.28, CORRIDOR + 0.22)], 0.006, "iron", 5)
        fur.locker(m, (-15.0, y, CORRIDOR + 0.45), 0)
        fur.locker(m, (15.0, y, CORRIDOR + 0.45), 0)
        fur.papers(m, -14, CORRIDOR + 0.3, 14, FRONT - 0.3, y + 0.016, 22)
        for x in (-19.9, 19.9):
            fur.cobweb(m, (x, y + WALL - 0.1, FRONT - 0.1), -1 if x > 0 else 1, -1, 1.0)
        for x in (-9.0, 4.6):                                   # notice boards
            with m.at((x, y, CORRIDOR + 0.09)):
                m.box((0, 2.62, 0.02), (1.1, 0.5, 0.03), "boards", 0.006, grain=0)
                for i in range(5):
                    m.box((-0.42 + i * 0.2, 2.62 + m.rng.uniform(-0.04, 0.04), 0.04), (0.16, 0.24, 0.004), "old_paper", roll=m.rng.uniform(-12, 12))


def lamps(m):
    """A few weak bulbs that still work; the rest of the school is dark but for the candles."""
    for x, y in ((-13.0, F0), (13.0, F0), (0.0, F1)):
        m.lamp((x, y + 2.7, (CORRIDOR + FRONT) / 2), 0.14, 5.5)
    for x, y in ((-8, F0), (-2, F1)):
        m.lamp((x, y + 2.6, -1.5), 0.08, 5.0)
    for x, y in ((-13, F0), (0, F0), (13, F0), (-13, F1), (0, F1), (13, F1)):   # the globes that hold them
        m.tube([(x, y + WALL - 0.02, 4.7), (x, y + 2.86, 4.7)], 0.008, "iron", 5)
        m.lathe((x, y + 2.62, 4.7), [(0.02, 0.0), (0.11, 0.05), (0.13, 0.13), (0.08, 0.22), (0.03, 0.24)], "glass_dirty", 12)


def house_markers():
    for p in ((-15.4, F0, 1.7), (-13.6, F0, -2.4), (-7.6, F0, -4.7), (-10.0, F0, 1.6), (4.2, F0, -5.0), (8.8, F0, 2.2), (11.0, F0, -3.6), (14.4, F0, -3.6),
              (-3.6, F0, -5.3), (-14.0, F1, -5.2), (-9.4, F1, -5.2), (-4.5, F1, -4.9), (-0.5, F1, 2.6), (2.4, F1, -3.8), (5.6, F1, 2.5), (10.6, F1, -4.9),
              (15.2, F1, -5.2), (-18.6, F1, -4.6), (18.7, F1, 4.6), (19.0, F0, 1.0)):
        mark("Item", p)
    for p, a in (((-11.6, F0, -4.9), -90), ((-4.9, F0, -5.3), 0), ((0.7, F1, -2.2), -90), ((6.3, F1, 1.9), -90), ((-15.0, F0, 3.85), 0), ((15.0, F0, 3.85), 0),
                 ((-15.0, F1, 3.85), 0), ((15.0, F1, 3.85), 0), ((6.2, F0, -4.65), 180), ((-13.1, F1, -4.65), 180), ((9.3, F1, -4.65), 180), ((14.0, F1, -4.65), 180),
                 ((13.95, F0, -5.0), 0), ((-12.4, F0, 0.6), -90)):
        mark("Hide", p, a)
    for p, a in (((1.91, F0, 1.5), -90), ((-4.71, F1, 1.5), 90), ((19.54, F0, -4.5), -90), ((-4.69, F0, 1.5), -90),
                 ((19.54, F1, -4.5), -90), ((-16.49, F1, -4.5), -90), ((-16.49, F0, -4.5), -90)):
        mark("Hide", p, a)
    for y in (F0, F1):
        for x in (-18.0, -12.0, -6.0, 0.0, 6.0, 12.0, 18.0):
            mark("Patrol", (x, y, 4.7))
    for p in ((-13.6, F0, -1.0), (-7.6, F0, 1.6), (-0.9, F0, -3.6), (6.0, F0, 2.3), (12.5, F0, 0.6),
              (-13.3, F1, 2.4), (-2.5, F1, 1.2), (2.6, F1, -1.0), (13.7, F1, 2.4)):
        mark("Patrol", p)
    for p in ((17.0, F1, 4.7), (-1.0, F1, 2.0), (-13.6, F0, 2.0)):
        mark("GhostSpawn", p)
    for x in (-13.0, -7.3, -2.0, 3.5, 9.0, 13.8):
        mark("Board", (x, F0, 4.6))
        mark("Board", (x + 2.1, F1, 4.9))
    mark("Board", (-1.0, F0, 0.8))
    mark("Board", (-1.6, F1, -0.5))
    mark("Altar", (-0.9, F0 + 0.49, -5.41))


def hall():
    """The little gym hall with a stage, and the store under it."""
    m = Model("hall", "school", 11)
    w, d, floor, height = 12.0, 9.0, 0.12, 3.6
    stage, edge = 1.15, -1.6
    m.box((0, floor / 2, 0), (w, floor, d), "boards", skip="y", grain=2, solid=True)
    m.ramp((0, 0, d / 2 + 0.5), (0, floor, d / 2), 3.0)
    hw, hd = w / 2, d / 2
    kit.wall(m, (-hw, hd), (hw, hd), floor, height, "yakisugi", [(2.0, 1.4, 1.1, 2.4, "window"), (6.0, 2.6, 0.0, 2.15, "open"), (10.0, 1.4, 1.1, 2.4, "window")], True)
    for p0, p1 in (((hw, hd), (hw, -hd)), ((-hw, -hd), (-hw, hd))):
        windowed_wall_hall(m, p0, p1, floor, height, [1.8, 4.5, 7.2])
    kit.wall(m, (hw, -hd), (-hw, -hd), floor, height, "yakisugi", (), True)
    kit.gable_roof(m, w, d, floor + height, 2.3, 0.7, 0.5, 0.7, "boards")
    m.door("slide", "wood", (-0.66, floor, hd + 0.1), 0.0, -1.0)
    # The stage: a deck on posts with a plank front and a low hatch left open.
    m.box((0, floor + stage - 0.04, (-hd + edge) / 2), (w - 0.14, 0.09, edge + hd), "hinoki", 0.012, grain=0)
    m.solid((0, floor + stage - 0.04, (-hd + edge) / 2), (w - 0.14, 0.09, edge + hd))
    x = -hw + 0.2
    while x < hw - 0.2:
        if not -0.95 < x + 0.14 < 0.95:
            m.box((x + 0.14, floor + (stage - 0.08) / 2, edge - 0.02), (0.27, stage - 0.08, 0.035), "boards", 0.006, grain=1)
        x += 0.28
    for s in (-1, 1):
        m.solid((s * (hw / 2 + 0.45), floor + stage / 2, edge - 0.02), (hw - 0.9, stage, 0.06))
        with m.at((s * 0.94, floor, edge), s * 68 if s < 0 else 64):
            m.box((-s * 0.44, 0.52, 0), (0.88, 1.0, 0.035), "boards", 0.006, grain=0)
    for x, z, size in ((-3.4, -2.7, 0.6), (-2.6, -3.4, 0.45), (2.9, -2.9, 0.55), (3.8, -3.6, 0.5), (1.5, -3.8, 0.4)):
        m.box((x, floor + size / 2, z), (size, size, size), "boards", 0.015, yaw=m.rng.uniform(-25, 25))
    fur.cobweb(m, (-0.93, floor + stage - 0.12, edge - 0.1), 1, -1, 0.45)
    # Curtain, podium, a vaulting box and balls on the floor.
    for s in (-1, 1):
        fur.sheet_hung(m, (s * 4.6, floor + 3.45, edge - 0.25), 2.2, 2.25, "cloth_red", 6, 0.1)
    fur.sheet_hung(m, (0, floor + 3.6, edge - 0.3), 7.2, 0.55, "cloth_red", 16, 0.07)
    m.box((0.2, floor + stage + 0.5, -3.0), (0.9, 1.0, 0.55), "timber", 0.02, solid=True)
    for i in range(5):
        m.box((3.7, floor + 0.1 + i * 0.2, 1.2), (1.3 - i * 0.12, 0.19, 0.6 - i * 0.03), "boards" if i < 4 else "cloth_white", 0.02, grain=0)
    m.solid((3.7, floor + 0.5, 1.2), (1.3, 1.0, 0.6))
    for x, z in ((-3.9, 2.0), (-2.7, 0.4), (4.6, 3.4)):
        m.rock((x, floor + 0.11, z), (0.22, 0.22, 0.22), "rubber", 3, 0.02)
    fur.papers(m, -4.5, -1.0, 4.5, 3.5, floor, 18)
    for x in (-hw + 0.1, hw - 0.1):
        fur.cobweb(m, (x, floor + height - 0.15, hd - 0.1), -1 if x > 0 else 1, -1, 1.2)
    m.lamp((0, floor + 3.0, 1.0), 0.1, 7.0)
    # A basketball hoop on the wall and two long benches.
    m.box((-hw + 0.2, floor + 2.7, 1.0), (0.05, 0.8, 1.2), "boards", 0.008)
    m.tube([(-hw + 0.23 + 0.23 * (1 - math.cos(i / 12 * math.tau)), floor + 2.5, 1.0 + 0.23 * math.sin(i / 12 * math.tau)) for i in range(13)], 0.014, "iron", 6, False)
    for z in (0.0, 2.6):
        m.box((-4.9, floor + 0.42, z), (0.34, 0.07, 1.9), "boards", 0.01, grain=2, solid=True)
        for s in (-0.8, 0.8):
            m.box((-4.9, floor + 0.2, z + s), (0.3, 0.4, 0.08), "timber", 0.01)

    ox, _, oz = HALL_AT
    for p in ((-4.6, floor, 3.0), (2.2, floor, -0.8)):
        mark("Item", (ox + p[0], p[1], oz + p[2]), 0, False)
    for p, a in (((0.0, floor, -2.1), 0), ((-4.6, floor, -0.9), 0), ((4.9, floor, 1.2), -90)):
        mark("Hide", (ox + p[0], p[1], oz + p[2]), a, False)
    for p in ((0.0, floor, 1.0), (-3.5, floor, 2.5)):
        mark("Patrol", (ox + p[0], p[1], oz + p[2]), 0, False)
    mark("Board", (ox - 1.0, floor, oz + 2.0), 0, False)
    return m


def windowed_wall_hall(m, p0, p1, y, height, centres):
    kit.wall(m, p0, p1, y, height, "yakisugi", [(c, 1.5, 1.7, 2.9, "open") for c in centres], True)
    a, b = Vector((p0[0], 0, p0[1])), Vector((p1[0], 0, p1[1]))
    d = (b - a).normalized()
    for c in centres:
        at = a + d * c
        window_frame(m, (at.x, y + 1.7, at.z), math.degrees(math.atan2(-d.z, d.x)), 1.38, 1.2)


def tuft(m, x, z, mat, height):
    for _ in range(7):
        a, h = m.rng.uniform(0, math.tau), height * m.rng.uniform(0.5, 1.1)
        w = Vector((math.cos(a), 0, math.sin(a))) * 0.018
        base = Vector((x + m.rng.uniform(-0.09, 0.09), 0.0, z + m.rng.uniform(-0.09, 0.09)))
        tip = base + Vector((math.sin(a) * h * 0.45, h, -math.cos(a) * h * 0.45))
        m.face([base - w, base + w, tip], mat)
        m.face([base + w, base - w, tip], mat)


def fence_run(m, a, b):
    a, b = Vector((a[0], 0, a[1])), Vector((b[0], 0, b[1]))
    length = (b - a).length
    d = (b - a) / length
    n = max(1, round(length / 1.9))
    yaw = math.degrees(math.atan2(-d.z, d.x))
    for i in range(n + 1):
        p = a + d * (length * i / n)
        m.box((p.x, 0.62, p.z), (0.13, 1.3, 0.13), "timber", 0.015, roll=m.rng.uniform(-4, 4), grain=1)
    for i in range(n):
        p = a + d * (length * (i + 0.5) / n)
        broken = m.rng.random() < 0.1
        with m.at((p.x, 0, p.z), yaw):
            for y in (0.4, 0.98):
                m.box((0, y, 0), (length / n, 0.09, 0.05), "boards", 0.008, roll=m.rng.uniform(-2, 2) - (14 if broken and y > 0.5 else 0), grain=0)
            x = -length / n / 2 + 0.1
            while x < length / n / 2 - 0.05:
                if m.rng.random() > (0.55 if broken else 0.08):
                    m.box((x, 0.64 + m.rng.uniform(-0.04, 0.04), 0.04), (0.13, 1.08, 0.022), "boards", 0.005, roll=m.rng.uniform(-3, 3), grain=1)
                x += 0.19
    m.solid(((a.x + b.x) / 2, 0.7, (a.z + b.z) / 2), (length, 1.4, 0.1), yaw)


def yard():
    """The overgrown yard: fence and gate, swings, the dry well and weeds."""
    m = Model("yard", "school", 23)
    ring = [(1.5, 4.6), (1.5, -24.0), (-5.0, -35.0), (-25.0, -35.0), (-33.5, -24.0), (-33.5, 22.0), (-24.0, 33.0), (-6.0, 33.0), (1.5, 24.0), (1.5, 7.4)]
    for a, b in zip(ring, ring[1:]):
        fence_run(m, a, b)
    for z in (4.5, 7.5):
        m.box((1.5, 1.35, z), (0.45, 2.7, 0.45), "stone", 0.04, solid=True)
        m.box((1.5, 2.76, z), (0.6, 0.14, 0.6), "stonecap", 0.04)
    m.box((1.76, 1.7, 4.5), (0.04, 1.3, 0.28), "boards", 0.006, grain=1)
    for i in range(9):
        m.box((1.79, 2.2 - i * 0.12, 4.5 + m.rng.uniform(-0.02, 0.02)), (0.006, 0.07, m.rng.uniform(0.07, 0.17)), "lacquer")
    with m.at((1.5, 0, 7.25), 24):                                   # one gate leaf left standing open
        m.box((-0.9, 0.75, 0), (1.6, 0.08, 0.06), "iron", 0.01)
        m.box((-0.9, 1.35, 0), (1.6, 0.08, 0.06), "iron", 0.01)
        for i in range(11):
            m.tube([(-0.15 - i * 0.15, 0.1, 0), (-0.15 - i * 0.15, 1.6, 0)], 0.014, "iron", 6)
    # Swings.
    with m.at((-9.0, 0, 19.0), 72):
        for x in (-1.8, 1.8):
            for z in (-0.8, 0.8):
                m.beam((x, 0, z), (x, 2.55, 0), 0.11, 0.11, "timber", 0.015)
            m.solid((x, 0.9, 0), (0.15, 1.8, 1.0))
        m.tube([(-1.95, 2.55, 0), (1.95, 2.55, 0)], 0.07, "timber", 10)
        for x, swing in ((-0.85, 9), (0.85, None)):
            if swing is None:                       # a broken one hangs by one rope
                m.tube([(x - 0.24, 2.5, 0), (x - 0.24, 0.3, 0.02)], 0.011, "rope", 6)
                m.box((x - 0.05, 0.18, 0.03), (0.52, 0.045, 0.17), "boards", 0.008, roll=-38)
                m.tube([(x + 0.24, 2.5, 0), (x + 0.24, 1.7, 0)], 0.011, "rope", 6)
                continue
            with m.at((x, 2.5, 0), 0, swing):
                for s in (-0.24, 0.24):
                    m.tube([(s, 0, 0), (s, -1.95, 0)], 0.011, "rope", 6)
                m.box((0, -1.96, 0), (0.54, 0.045, 0.19), "boards", 0.008, grain=0)
    # The dry well with its broken roof.
    with m.at((-7.0, 0, 28.0)):
        for row in range(4):
            for i in range(14):
                a = math.tau * (i + 0.5 * (row % 2)) / 14
                m.box((0.82 * math.sin(a), 0.11 + row * 0.21, 0.82 * math.cos(a)), (0.37, 0.2, 0.24), "stone", 0.035, yaw=math.degrees(a) + m.rng.uniform(-4, 4))
        m.lathe((0, 0.02, 0), [(0.7, 0.0), (0.0, 0.01)], "lacquer", 16)
        for i in range(8):
            a = math.tau * i / 8
            m.solid((0.82 * math.sin(a), 0.45, 0.82 * math.cos(a)), (0.66, 0.9, 0.24), math.degrees(a))
        for x in (-1.0, 1.0):
            m.box((x, 1.2, 0), (0.12, 2.4, 0.12), "timber", 0.015, solid=True, grain=1)
        m.tube([(-1.1, 2.1, 0), (1.1, 2.1, 0)], 0.06, "timber", 8)
        m.tube([(0.1, 2.05, 0), (0.1, 1.1, 0.02)], 0.01, "rope", 5)
        for s, roll in ((-1, 26), (1, -32)):
            m.box((s * 0.55, 2.52, 0), (1.25, 0.05, 1.3), "yakisugi", 0.008, roll=roll, pitch=3 * s)
        with m.at((1.35, 0, 0.4), 30, 0, 74):
            m.lathe((0, 0, 0), [(0.0, 0.0), (0.16, 0.01), (0.2, 0.32), (0.19, 0.33), (0.15, 0.05)], "boards", 12)
    # Lanterns, a fallen log, stepping stones from the gate to the porch and to the hall.
    for x, z in ((-0.4, 2.6), (-0.4, 9.4)):
        m.box((x, 0.08, z), (0.5, 0.16, 0.5), "stone", 0.03, solid=True)
        m.cyl((x, 0.16, z), 0.11, 0.8, "stone", 8)
        m.box((x, 1.1, z), (0.36, 0.28, 0.36), "stonecap", 0.03)
        m.rock((x, 1.38, z), (0.6, 0.24, 0.6), "stonecap", 2, 0.06)
    for i in range(17):
        x = 0.4 - i * 1.06
        m.rock((x, 0.01, 6.0 - min(i, 12) * 0.42), (0.62, 0.09, 0.52), "rock", 1, 0.2)
    for i in range(14):
        m.rock((-9.0 - 0.2 * i + 0.25 * math.sin(i), 0.01, -1.0 - i * 1.55), (0.56, 0.09, 0.5), "rock", 1, 0.2)
    m.tube([(-14.0, 0.2, 27.0), (-11.6, 0.18, 28.4), (-10.2, 0.14, 28.6)], [0.22, 0.18, 0.12], "timber", 10)
    # Weeds and dead leaves, thick along the fence.
    for _ in range(2100):
        x, z = m.rng.uniform(-32.8, 0.9), m.rng.uniform(-34.3, 32.3)
        inside_house = -31.6 < x < -17.4 and -21.5 < z < 21.5
        inside_hall = -18.6 < x < -5.4 and -34.2 < z < -23.6
        on_path = abs(z - (6.0 - min(max((0.4 - x) / 1.06, 0), 12) * 0.42)) < 1.1 and x > -18
        if inside_house or inside_hall or on_path or abs(x + z) > 62:
            continue
        near_edge = x < -31 or x > -0.5 or abs(z) > 30 or x > -18.8 and x < -16.8 and abs(z) < 22
        if near_edge or m.rng.random() < 0.55:
            tuft(m, x, z, "rope" if m.rng.random() < 0.55 else "leaf", 0.55 if near_edge else 0.24)
    for _ in range(1100):
        x, z = m.rng.uniform(-18.0, 0.5), m.rng.uniform(-23.0, 30.0)
        a, s = m.rng.uniform(0, math.tau), m.rng.uniform(0.03, 0.065)
        u, v = Vector((math.cos(a), 0, math.sin(a))) * s, Vector((-math.sin(a), 0, math.cos(a))) * s * 0.55
        c = Vector((x, 0.012 + m.rng.uniform(0, 0.01), z))
        m.face([c - u, c + v, c + u, c - v], m.rng.choice(("earth", "rope", "timber")))
    for x, z in ((-2.0, -18.0), (-4.0, 30.0), (-31.0, 27.0), (-30.0, -30.0), (-1.0, 20.0)):
        for _ in range(3):
            m.rock((x + m.rng.uniform(-0.6, 0.6), 0.3, z + m.rng.uniform(-0.6, 0.6)), (1.1, 0.8, 1.1), "leaf", 3, 0.55)

    life.yard(m, mark)

    for i in range(8):
        mark("Start", (4.0 - (i % 2) * 1.0, 0.1, 3.3 + (i // 2) * 1.6), -90, False)
    for p in ((3.4, 0.1, 6.0), (-15.0, 0.1, 32.2), (-30.0, 0.1, -29.0)):
        mark("Exit", p, 0, False)
    for p in ((-6.0, 0.1, 19.0), (-7.0, 0.1, 26.4), (-28.0, 0.1, 27.0)):
        mark("Item", p, 0, False)
    for p in ((-3.0, 0.1, 6.0), (-10.0, 0.1, 12.0), (-10.0, 0.1, -12.0), (-12.0, 0.1, 27.0), (-25.0, 0.1, 27.0), (-13.0, 0.1, -22.0)):
        mark("Patrol", p, 0, False)
    return m


def scene():
    out = ISLAND / "zones" / "school"
    text = ["[gd_scene format=3]\n",
            '[ext_resource type="Script" path="res://zones/school/school.gd" id="school"]',
            '[ext_resource type="Script" path="res://zones/japan/piece.gd" id="piece"]',
            '[ext_resource type="PackedScene" path="res://zones/school/models/fx.glb" id="fx"]']
    if (out / "navigation.tres").exists():
        text.append('[ext_resource type="NavigationMesh" path="res://zones/school/navigation.tres" id="nav"]')
    text.append('\n[node name="School" type="Node3D"]\nscript = ExtResource("school")\ntitle = "Old village school"\nnear_distance = 120.0\n')
    text.append('[node name="Near" type="Node3D" parent="."]\n')
    for name, at, yaw in (("house", HOUSE_AT, 90.0), ("hall", HALL_AT, 0.0), ("yard", (0.0, 0.0, 0.0), 0.0)):
        c, s = round(math.cos(math.radians(yaw)), 4), round(math.sin(math.radians(yaw)), 4)
        text.append(f'[node name="{name.capitalize()}" type="Node3D" parent="."]\ntransform = Transform3D({c:g}, 0, {s:g}, 0, 1, 0, {-s:g}, 0, {c:g}, {at[0]}, {at[1]}, {at[2]})\n'
                    f'script = ExtResource("piece")\nmodel = "school/{name}"\n')
    text.append(f'[node name="Fx" parent="." instance=ExtResource("fx")]\ntransform = Transform3D(0, 0, 1, 0, 1, 0, -1, 0, 0, {HOUSE_AT[0]}, {HOUSE_AT[1]}, {HOUSE_AT[2]})\n')
    text.append('[node name="Markers" type="Node3D" parent="."]\n')
    for name, p, yaw in markers:
        c, s = round(math.cos(math.radians(yaw)), 5), round(math.sin(math.radians(yaw)), 5)
        text.append(f'[node name="{name}" type="Marker3D" parent="Markers"]\ntransform = Transform3D({c:g}, 0, {s:g}, 0, 1, 0, {-s:g}, 0, {c:g}, {p[0]:.3f}, {p[1]:.3f}, {p[2]:.3f})\n')
    if (out / "navigation.tres").exists():
        text.append('[node name="NavigationRegion3D" type="NavigationRegion3D" parent="."]\nnavigation_mesh = ExtResource("nav")\n')
    (out / "school.tscn").write_text("\n".join(text), encoding="utf-8", newline="\n")


def house():
    m = Model("house", "school", 7)
    shell(m)
    ground_rooms(m)
    upper_rooms(m)
    lamps(m)
    with m.inside():
        furnish_ground(m)
        furnish_upper(m)
        furnish_corridor(m)
        life.rooms(m, mark)
    house_markers()
    return m


def main():
    fx = Model("fx", "school", 5)
    life.overlay(fx)
    main_house = house()
    with main_house.inside():
        life.walls(main_house, fx)
    builds = (main_house, hall(), yard(), fx)
    if "scene" not in sys.argv:
        for model in builds:
            model.save(model.name != "fx")
    scene()


main()
