"""The small things that make the river port look used: names on the boxes, puddles, ropes, the screens,
the tea corner, ways up, the dispatch office, the lamps and the goods of port_goods.py. port_build.py calls dress()."""
import math
import random

import port_goods as goods

# Cover in the wide open parts, clear of the walking lanes: (x, z, kind).
COVER = [(-18, 74, "sacks"), (10, 81, "drum"), (25, 99, "pallets"), (-27, 119, "nets"),
         (-16, -31, "pallets"), (12, -31, "sacks"), (60, 46, "drum"), (-14, 92, "nets"),
         (27, 120, "sacks"), (-2, 120, "pallets")]
PUDDLES = [(-30, -6, 3.2, 2.0), (-21, 21, 2.4, 3.4), (-6, -22, 4.0, 2.2), (9, 12, 2.0, 1.6), (27, -8, 3.6, 2.8),
           (47, 6, 2.2, 3.0), (-12, 58, 4.6, 2.6), (21, 72, 2.4, 2.4), (-45, 66, 3.0, 4.2), (36, 45, 2.0, 1.4),
           (-24, 106, 3.4, 2.2), (15, 137, 5.0, 2.4), (-6, 147, 3.0, 1.6), (47, 133, 2.8, 2.8), (62, 75, 1.8, 1.2),
           (-52, 30, 2.6, 2.0), (3, 100, 2.0, 2.6), (68, -20, 3.0, 2.2), (-38, -33, 2.4, 1.6)]
# The screens that hide the spawns: (x, z, turned, what it is).
SCREENS = [(-38, -8, 0, "brick"), (-38, 10, 0, "sacks"), (37, -14, 0, "boxes"), (37, 18, 0, "brick"), (-31, -31, 1, "tin"), (41, -29, 1, "sacks"),
           (-40, -22, 0, "boxes"), (-33, -27, 0, "tin"), (-40, 23.8, 0, "tin"), (-32, 29, 0, "boxes"), (44, -24, 0, "tin"), (50, 26.5, 0, "brick"),
           (40, 28, 0, "sacks"), (56, 32, 0, "boxes")]
# Lorries stand here, outside the fences too: (x, z, turn, colour, solid ground inside the arena).
LORRIES = [(62, -18, 0.0, "teal"), (-34, 78, math.pi / 2, "blue"), (36, 108, math.pi, "green"), (64, 139, -math.pi / 2, "orange"),
           (-20, -47, 0.0, "blue"), (22, -47, math.pi, "teal"), (-52, 56, math.pi / 2, "green")]


def dress(kit, containers):
    rng = random.Random(9)
    markings(kit, containers, rng)
    puddles(kit, rng)
    quay(kit, rng)
    stains(kit, rng)
    screens(kit, rng)
    lane_signs(kit)
    markers = []
    kit.group("Goods")
    builders = {"sacks": sacks, "drum": cable_drum, "pallets": pallets, "nets": netted_bales}
    for x, z, turn, colour in LORRIES:
        goods.lorry(goods.At(kit, x, z, turn), rng, colour)
        if z > -40 and x > -44:
            markers += [(x, z - 2.4, 0), (x, z + 2.4, math.pi)]
    goods.tea_corner(kit, -27, 90, math.pi / 2)
    goods.tea_corner(kit, -68, 6, math.pi / 2)
    for x, z, turn in ((-8, 140, .2), (48, 141, -.3)):
        kit.prop("bangla/net_rack", (x, .12, z), turn)
        kit.collide((x, 1.2, z), (4.8, 2.2, .7), "cloth", turn)
    for x, z, turn in ((45, 62, .3), (63, 90, 1.5), (-30, 141, 0.0)):
        kit.prop("bangla/jute", (x, .14, z), turn)
        kit.collide((x, .8, z), (2.0, 1.5, .9), "cloth", turn)
    for x, z, turn in ((-42.9, -30, 1.6), (29.9, 68, 1.6), (-19, 24.3, .1), (73.8, 96, 1.5), (-60.3, -17, 1.6)):
        kit.prop("japan/bicycle", (x, .12, z), turn)
    for x, z, kind in COVER:
        if kit.free(x, z, 1.7, .7, .2):
            builders[kind](kit, x, z, rng)
            markers += [(x, z - 1.9, 0), (x, z + 1.9, math.pi)]
    ways_up(kit)
    office(kit, rng)
    litter(kit, rng)
    lane_lamps(kit)
    goods.yard_walls(kit, rng)
    markers += lane_cover(kit, rng)
    kit.group("Goods")
    for x, z in goods.fill(kit, rng, builders):
        markers += [(x, z - 1.7, 0), (x, z + 1.7, math.pi)]
    goods.ground_wear(kit, rng)
    return markers


def lane_cover(kit, rng):
    """Something to duck behind every few metres along the three lanes, on alternating sides of the middle line,
    so no lane is one long line of sight."""
    kit.group("LaneCover")
    places = []
    for lane, spans in ((-34.5, ((-34, 68),)), (21.9, ((-40, -26), (29, 70))), (54.0, ((-36, 68),))):
        for start, end in spans:
            x, n = start, 0
            while x <= end:
                z = lane + (.65 if n % 2 else -.65)
                px = x + rng.uniform(-.7, .7)
                if kit.free(px, z, 1.2, .7, .15):
                    at = goods.At(kit, px, z)
                    kind = ("sacks", "tin", "crates", "sacks", "covered", "tin")[n % 6]
                    if kind == "sacks":
                        goods.sack_wall(at, rng, 2.4, 4)
                    elif kind == "tin":
                        goods.tin_wall(goods.At(kit, px, z, math.pi / 2), rng, 2.2)
                    elif kind == "crates":
                        goods.tea_crates(at, rng)
                    else:
                        goods.covered(at, rng)
                    places += [(px - 1.8, z, -math.pi / 2), (px + 1.8, z, math.pi / 2)]
                x += 9.0
                n += 1
    return places


def markings(kit, containers, rng):
    """Owner and number on both long sides of every stacked container, under made-up names."""
    kit.group("Markings")
    for n, (x, y, z, rotation) in enumerate(containers):
        along = (math.cos(rotation), -math.sin(rotation))
        out = (math.sin(rotation), math.cos(rotation))
        number = rng.randrange(8)
        for side in (1, -1):
            turn = rotation if side == 1 else rotation + math.pi
            def at(a, h):
                return (x + along[0] * a * side + out[0] * 1.245 * side, y + h, z + along[1] * a * side + out[1] * 1.245 * side)
            goods.sign(kit, f"owner_{n % 6}", at(-2.6, 1.6), turn, 4.6)
            goods.sign(kit, f"number_{number}", at(3.8, 2.1), turn, 1.7)


def puddles(kit, rng):
    kit.group("Puddles")
    for x, z, rx, rz in PUDDLES:
        turn = rng.uniform(0, math.tau)
        c, s = math.cos(turn), math.sin(turn)
        corner = lambda u, v: (x + c * u * rx + s * v * rz, .146, z - s * u * rx + c * v * rz)
        kit.quad("puddle", [corner(-1, -1), corner(-1, 1), corner(1, 1), corner(1, -1)], uv=[(-1, -1), (-1, 1), (1, 1), (1, -1)])


def stains(kit, rng):
    """Old oil and tyre marks, so the wide quay is not one even grey."""
    kit.group("Stains")
    for _ in range(90):
        x, z = rng.uniform(-42, 72), rng.uniform(-38, 146)
        rx, rz = rng.uniform(.5, 2.6), rng.uniform(.25, 1.3)
        turn = rng.uniform(0, math.tau)
        c, s = math.cos(turn), math.sin(turn)
        corner = lambda u, v: (x + c * u * rx + s * v * rz, .144, z - s * u * rx + c * v * rz)
        kit.quad("stain", [corner(-1, -1), corner(-1, 1), corner(1, 1), corner(1, -1)], uv=[(-1, -1), (-1, 1), (1, 1), (1, -1)])


def screens(kit, rng):
    """What hides a spawn: a brick wall with posters, sacks, tin sheets or a short container."""
    kit.group("Screens")
    for x, z, turned, kind in SCREENS:
        turn = math.pi / 2 if turned else 0.0
        at = goods.At(kit, x, z, turn)
        if kind == "brick":
            goods.brick_wall(at, rng)
        elif kind == "sacks":
            goods.sack_wall(at, rng)
        elif kind == "tin":
            goods.tin_wall(at, rng)
        else:
            goods.box_wall(at, rng, rng.choice(("red", "green", "blue", "rust", "orange")))
        kit.occlude((x, 1.15, z), (6.0, 2.1, .3), turn)


def lane_signs(kit):
    """A sign at both ends of each of the three lanes, so a team can say where it is."""
    kit.group("Signs")
    for name, z in (("TANK ROW", -34.5), ("THE YARD", 22), ("SHED SIDE", 54)):
        for x, turn in ((-42.4, -math.pi / 2), (73.4, math.pi / 2)):
            kit.cylinder("steel", (x, 1.7, z - 1.1), .06, 3.4, 8)
            kit.cylinder("steel", (x, 1.7, z + 1.1), .06, 3.4, 8)
            kit.box("teal", (x, 3.0, z), (.08, .75, 2.6))
            face = x + (.05 if turn > 0 else -.05) * -1
            kit.label(f"Lane_{name}_{int(x)}".replace(" ", "_"), name, (face, 3.0, z), .0058, -turn)


def coil(kit, x, y, z, radius, turns=3):
    for level in range(turns):
        r = radius - level * .035
        points = [(x + r * math.cos(i * math.tau / 14), y + .05 + level * .065, z + r * math.sin(i * math.tau / 14)) for i in range(15)]
        for a, b in zip(points, points[1:]):
            kit.beam("rope", a, b, .075)


def hanging(kit, mat, a, b, sag, width, parts=8):
    """A line that sags between two points."""
    points = []
    for i in range(parts + 1):
        t = i / parts
        points.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - sag * 4 * t * (1 - t), a[2] + (b[2] - a[2]) * t))
    for p, q in zip(points, points[1:]):
        kit.beam(mat, p, q, width)


def quay(kit, rng):
    kit.group("Quay")
    for n, x in enumerate(range(-34, 79, 13)):
        # hazard stripes on the edge, a rope to the wall and coils beside every other bollard
        for i in range(14):
            kit.box("yellow" if i % 2 else "black", (x - 4.6 + i * .5, .14, 151.75), (.5, .06, .4))
        if n % 2 == 0:
            coil(kit, x + 1.25, .1, 149.2 + rng.uniform(-.3, .3), .46)
        hanging(kit, "rope", (x, .75, 150), (x + rng.uniform(-3, 3), -.3, 152.1), .1, .06, 5)
    for x in (-27.5, -1, 25, 51):
        ring = [(x + .36 * math.cos(i * math.tau / 12), 1.02 + .36 * math.sin(i * math.tau / 12), 151.62) for i in range(13)]
        for i, (a, b) in enumerate(zip(ring, ring[1:])):
            kit.beam("white" if (i // 3) % 2 else "orange", a, b, .13)
        kit.box("steel", (x, .55, 151.7), (.09, 1.1, .09))
    for x0 in (-34, 18, 44):
        hanging(kit, "rope", (x0, .8, 150), (x0 + 13, .8, 150), .55, .07, 10)
    # Loose cables hang from the two cranes.
    for x in (2, 57):
        hanging(kit, "black", (x - 7.2, 13.0, 115), (x - 7.2, 7.4, 139), 1.6, .08, 12)
        hanging(kit, "rope", (x + 6.6, 19.4, 139), (x + 6.6, 1.5, 141.5), .5, .05, 8)


def sacks(kit, x, z, rng):
    for level in range(3):
        count = 4 - (level == 2)
        for i in range(count):
            px = x + (i - (count - 1) / 2) * .86 + rng.uniform(-.04, .04)
            for row in (-.22, .22):
                kit.box("sack", (px, .24 + level * .36, z + row + rng.uniform(-.03, .03)), (.8, .3, .42), rng.uniform(-.07, .07))
                kit.box("sack", (px, .24 + level * .36, z + row), (.66, .36, .34), rng.uniform(-.05, .05))
            kit.box("rope", (px, .24 + level * .36, z), (.05, .37, .9))
    kit.collide((x, .66, z), (3.5, 1.15, .95), "cloth")


def cable_drum(kit, x, z, rng):
    for dx, r in ((-1.15, .82), (.95, .7)):
        for side in (-.42, .42):
            flange(kit, x + dx, r, z + side, r)
        kit.box("black", (x + dx, r, z), (r * 1.15, r * 1.15, .74))
        kit.collide((x + dx, r, z), (r * 1.8, r * 2, .95), "wood")
    hanging(kit, "black", (x - .6, 1.0, z), (x + 1.6, .16, z + 1.0), .15, .07, 6)


def flange(kit, x, y, z, r):
    """A round wooden face that stands upright."""
    for i in range(12):
        a, b = i * math.tau / 12, (i + 1) * math.tau / 12
        points = [(x, y, z), (x + r * math.cos(a), y + r * math.sin(a), z), (x + r * math.cos(b), y + r * math.sin(b), z), (x, y, z)]
        kit.quad("wood", points)
        kit.quad("wood", points[::-1])
        kit.beam("steel", points[1], points[2], .09)


def pallet(kit, x, y, z, turn=0.0):
    for dz in (-.45, 0, .45):
        kit.box("wood", (x + math.sin(turn) * dz, y + .06, z + math.cos(turn) * dz), (1.2, .1, .14), turn)
    for dx in (-.48, -.16, .16, .48):
        kit.box("wood", (x + math.cos(turn) * dx, y + .13, z - math.sin(turn) * dx), (.24, .03, 1.05), turn)


def pallets(kit, x, z, rng):
    for dx, high in ((-1.25, 9), (0, 7), (1.3, 4)):
        for i in range(high):
            pallet(kit, x + dx + rng.uniform(-.03, .03), .1 + i * .15, z, rng.uniform(-.05, .05))
        kit.collide((x + dx, .1 + high * .075, z), (1.2, high * .15, 1.05), "wood")


def netted_bales(kit, x, z, rng):
    for dx, h in ((-.95, 1.25), (.3, 1.4), (1.35, .8)):
        kit.box("sack", (x + dx, .1 + h / 2, z + rng.uniform(-.1, .1)), (1.15, h, .95), rng.uniform(-.09, .09))
        for y in (.35, h - .1):
            kit.box("rope", (x + dx, .1 + y, z), (1.2, .05, 1.0))
    top = [(x - 1.75, .15, z + .75), (x - 1.45, 1.42, z + .42), (x + .9, 1.58, z + .4), (x + 1.95, .15, z + .8)]
    for side in (1, -1):
        p = [(px, py, z + (pz - z) * side) for px, py, pz in top]
        kit.quad("mesh", p[::side], uv=[(0, 0), (0, 3), (5, 3), (5, 0)])
    kit.quad("mesh", [(x - 1.45, 1.42, z - .42), (x - 1.45, 1.42, z + .42), (x + .9, 1.58, z + .4), (x + .9, 1.58, z - .4)],
             uv=[(0, 0), (1.7, 0), (1.7, 5), (0, 5)])
    kit.collide((x + .15, .8, z), (3.0, 1.4, 1.0), "cloth")


def ways_up(kit):
    """Planks onto the single containers in the open, with cleats."""
    for start, end in (((-1.2, .1, 49), (-6.9, 2.69, 49)), ((-14.4, .1, 83), (-20.1, 2.69, 83)), ((34.2, .1, 35), (39.9, 2.69, 35))):
        kit.ramp("wood", start, end, 1.25, rails=False)
        for i in range(1, 10):
            t = i / 10
            kit.box("black", (start[0] + (end[0] - start[0]) * t, start[1] + (end[1] - start[1]) * t + .03, start[2]), (.07, .05, 1.2))


def office(kit, rng):
    """Three rooms upstairs: records, the clerks with the river map, and the berth master."""
    # ledgers on shelves in the records room
    for y in (3.75, 4.3, 4.85):
        kit.box("wood", (58.4, y, 93.35), (3.4, .05, .42))
        x = 56.85
        while x < 59.9:
            w = rng.uniform(.06, .13)
            h = rng.uniform(.27, .42)
            kit.box(rng.choice(("red", "blue", "green", "cream", "black")), (x + w / 2, y + .025 + h / 2, 93.38), (w, h, .3))
            x += w + rng.uniform(.005, .05)
    for i in range(3):
        kit.box("steel", (56.5, 3.8, 89.6 + i * .72), (.62, 1.5, .66), solid=True)
        for y in (3.45, 3.95, 4.45):
            kit.box("black", (56.83, y, 89.6 + i * .72), (.04, .05, .3))
    # desks with files and loose papers
    for x, z in ((58.6, 89.4), (64.4, 91.4), (69.2, 90.2)):
        kit.box("wood", (x, 3.82, z), (1.6, .08, .85), solid=True)
        for dx in (-.72, .72):
            kit.box("steel", (x + dx, 3.42, z), (.07, .74, .75))
        for _ in range(9):
            kit.box("white", (x + rng.uniform(-.6, .6), 3.87 + rng.uniform(0, .004), z + rng.uniform(-.28, .28)), (.21, .006, .3), rng.uniform(0, 3.1))
        for i in range(rng.randrange(3, 7)):
            kit.box(rng.choice(("red", "green", "cream")), (x + .55, 3.88 + i * .045, z - .15), (.24, .04, .32), rng.uniform(-.15, .15))
        kit.cylinder("orange", (x - .55, 3.91, z + .2), .045, .1, 10)
        kit.box("black", (x, 3.52, z + .85), (.5, .08, .5))
        kit.box("black", (x, 3.9, z + 1.08), (.5, .6, .07))
        for dx in (-.2, .2):
            for dz in (-.2, .2):
                kit.box("steel", (x + dx, 3.28, z + .85 + dz), (.05, .48, .05))
    for _ in range(14):
        kit.box("white", (rng.uniform(57, 71), 3.056 + rng.uniform(0, .004), rng.uniform(87, 92.8)), (.21, .004, .3), rng.uniform(0, 3.1))
    # a steel almirah, a bench for callers and a water jar in the corners
    for x, z in ((65.8, 92.9), (70.9, 93.0)):
        kit.box("teal", (x, 4.0, z), (.95, 1.9, .5), solid=True)
        for dx in (-.07, .07):
            kit.box("steel", (x + dx, 4.0, z - .26), (.03, .3, .03))
        kit.box("black", (x, 4.0, z - .253), (.015, 1.8, .01))
    for x, z in ((65.0, 86.6), (68.6, 93.1)):
        kit.box("wood", (x, 3.5, z), (1.8, .07, .42), solid=True)
        for dx in (-.8, .8):
            kit.box("wood", (x + dx, 3.28, z), (.08, .44, .38))
    for x, z in ((56.6, 86.7), (71.0, 86.7)):
        kit.cylinder("rust", (x, 3.3, z), .2, .5, 12, .12)
        kit.cylinder("steel", (x, 3.62, z), .07, .14, 10)
    # patches where the paint has flaked off: on the back wall, the end walls and beside the door
    flaking = random.Random(3)
    for x, z, along, size in ((67.6, 93.6, 0, .42), (61.5, 93.6, 0, .3), (58.0, 93.6, 0, .26), (56.1, 92.0, 1, .4),
                              (71.5, 90.1, 1, .24), (60.3, 86.1, 0, .28)):
        y = flaking.uniform(4.6, 5.0) if size < .35 else 4.65
        ring = []
        for i in range(10):
            r = size * flaking.uniform(.55, 1.0)
            a, h = r * math.cos(i * math.tau / 10), y + r * .75 * math.sin(i * math.tau / 10)
            ring.append((x, h, z + a) if along else (x + a, h, z))
        # turned to face into the room
        if z > 90 and not along or along and x < 60:
            ring.reverse()
        middle = (x, y, z)
        for p, q in zip(ring, ring[1:] + ring[:1]):
            kit.quad("cement", [middle, p, q, middle])
    # the river map, a wall board and posters
    kit.box("cream", (63.7, 4.5, 93.57), (3.6, 1.7, .05))
    hanging(kit, "blue", (62.1, 4.1, 93.52), (65.3, 4.9, 93.52), .35, .09, 9)
    for dx, dy in ((-.9, .3), (.2, -.2), (1.1, .45), (.6, .1)):
        kit.box("red", (63.7 + dx, 4.45 + dy, 93.52), (.07, .07, .04))
    kit.label("Chart", "MEGHNA RIVER BERTHS", (63.7, 5.2, 93.52), .0032, math.pi)
    goods.sign(kit, "poster_1", (68.3, 4.5, 93.59), math.pi, .75)
    goods.sign(kit, "jetty", (70.4, 4.5, 93.59), math.pi, 1.5)
    goods.sign(kit, "smoke", (60.62, 4.55, 92.2), -math.pi / 2, 1.3)
    kit.box("black", (71.1, 4.02, 92.6), (.34, .2, .18))
    # a lamp and a fan in each room
    for x in (58.4, 63.7, 69.1):
        kit.box("glow", (x, 5.7, 88.4), (1.1, .05, .26))
        kit.lamp((x, 5.3, 89.5), 1.6, 5.5, True)
        kit.cylinder("steel", (x, 5.55, 90.6), .025, .36, 8)
        kit.cylinder("black", (x, 5.36, 90.6), .13, .1, 10)
        for i in range(3):
            a = i * math.tau / 3 + x
            kit.beam("cream", (x, 5.36, 90.6), (x + .75 * math.cos(a), 5.36, 90.6 + .75 * math.sin(a)), .15, .02)


def litter(kit, rng):
    """Drums, cones, tyres and planks against the walls, never in the middle of a lane."""
    for x, z in ((-42, 46), (-42, 48), (-42.6, 47), (74, 20), (74, 22), (28, 55), (30, 54.6), (-62, 52), (73, 66), (-30, 148)):
        mat = rng.choice(("blue", "teal", "rust"))
        kit.cylinder(mat, (x, .56, z), .29, .9, 14)
        for y in (.28, .84):
            kit.cylinder("steel", (x, y, z), .3, .04, 14)
        kit.collide((x, .56, z), (.55, .9, .55), "metal")
    for x, z in ((-19, 12), (-18.4, 13.1), (33, 52), (49, -30), (-8, 140), (-6.6, 140.4)):
        kit.box("orange", (x, .14, z), (.42, .05, .42))
        kit.cylinder("orange", (x, .46, z), .14, .62, 10, .025)
        kit.cylinder("white", (x, .5, z), .1, .12, 10, .075)
    for x, z in ((71, -30), (-41, 80), (73, 40)):
        for i in range(3):
            kit.cylinder("rubber", (x + rng.uniform(-.08, .08), .24 + i * .25, z), .55, .23, 16)
        kit.collide((x, .5, z), (1.0, .8, 1.0), "cloth")
    for _ in range(70):
        x, z = rng.uniform(-40, 70), rng.choice((rng.uniform(-39, -34), rng.uniform(52, 56), rng.uniform(145, 148)))
        kit.box(rng.choice(("wood", "rust", "cream")), (x, .13, z), (rng.uniform(.15, .9), .03, rng.uniform(.05, .16)), rng.uniform(0, math.tau))


def lane_lamps(kit):
    """Posts with a hooded lamp, so each lane has its own pools of light at night."""
    kit.group("LaneLamps")
    for x, z in ((-20, -34), (22, -34), (52, -34), (-30, 54), (8, 56), (50, 52), (-20, 68), (16, 90), (-32, -5), (32, 4), (-10, 118), (38, 132), (-30, 144), (66, 70)):
        kit.cylinder("steel", (x, 2.3, z), .09, 4.4, 8)
        kit.cylinder("concrete", (x, .3, z), .28, .4, 10)
        kit.beam("steel", (x, 4.45, z), (x, 4.45, z + .7), .08)
        kit.box("black", (x, 4.46, z + .9), (.42, .16, .5))
        kit.box("glow", (x, 4.36, z + .9), (.32, .05, .4))
        kit.collide((x, 2.3, z), (.2, 4.4, .2), "metal")
        kit.lamp((x, 4.1, z + .9), 3.6, 14)
    # short posts by the yard's stairs and at each spawn
    for x, z in ((-28, 8.6), (30, 8.4), (-13, 37), (11, 13), (-42, -15), (-42, 16), (48.5, -18), (48.5, 20), (-30.5, 80)):
        kit.cylinder("steel", (x, 1.7, z), .06, 3.4, 8)
        kit.box("glow", (x, 3.45, z), (.3, .12, .3))
        kit.collide((x, 1.7, z), (.15, 3.4, .15), "metal")
        kit.lamp((x, 3.3, z), 2.4, 11)
