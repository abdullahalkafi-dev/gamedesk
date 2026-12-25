"""The small things that make the river port look used: names on the boxes, puddles, ropes, nets, sacks,
cable drums, ways up, the dispatch office and the lamps of the three lanes. port_build.py calls dress()."""
import math
import random

LINES = ("MEGHNA LINES", "PADMA CARGO", "JAMUNA FREIGHT", "SURMA SHIPPING", "KARNAPHULI CO.", "HALDA RIVER")
LETTERS = ("MGLU", "PDCU", "JMFU", "SRSU", "KNPU", "HLDU")
# Cover in the wide open parts, clear of the walking lanes: (x, z, kind).
COVER = [(-18, 74, "sacks"), (10, 81, "drums"), (25, 99, "pallets"), (-27, 119, "nets"),
         (-16, -31, "pallets"), (12, -31, "sacks"), (60, 46, "drums"), (-14, 92, "nets"),
         (27, 120, "sacks"), (-2, 120, "pallets")]
PUDDLES = [(-30, -6, 3.2, 2.0), (-21, 21, 2.4, 3.4), (-6, -22, 4.0, 2.2), (9, 12, 2.0, 1.6), (27, -8, 3.6, 2.8),
           (47, 6, 2.2, 3.0), (-12, 58, 4.6, 2.6), (21, 72, 2.4, 2.4), (-45, 66, 3.0, 4.2), (36, 45, 2.0, 1.4),
           (-24, 106, 3.4, 2.2), (15, 137, 5.0, 2.4), (-6, 147, 3.0, 1.6), (47, 133, 2.8, 2.8), (62, 75, 1.8, 1.2),
           (-52, 30, 2.6, 2.0), (3, 100, 2.0, 2.6), (68, -20, 3.0, 2.2), (-38, -33, 2.4, 1.6)]
# The screens that hide the spawns, as port_build.py places them: (x, z, turned).
SCREENS = [(-38, -8, 0), (-38, 10, 0), (37, -14, 0), (37, 18, 0), (-31, -31, 1), (41, -29, 1), (-40, -22, 0), (-33, -27, 0),
           (-40, 23.8, 0), (-32, 29, 0), (44, -24, 0), (50, 26.5, 0), (40, 28, 0), (56, 32, 0)]
NOTICES = ("BERTH 1", "NO SMOKING", "KEEP CLEAR", "BERTH 2", "MAX 10 KM/H", "HARD HAT AREA", "YARD C")


def dress(kit, containers):
    rng = random.Random(9)
    markings(kit, containers, rng)
    puddles(kit, rng)
    quay(kit, rng)
    stains(kit, rng)
    screens(kit)
    lane_signs(kit)
    markers = []
    kit.group("Near_Dressing")
    for x, z, kind in COVER:
        {"sacks": sacks, "drums": cable_drum, "pallets": pallets, "nets": netted_bales}[kind](kit, x, z, rng)
        markers += [(x, z - 1.9, 0), (x, z + 1.9, math.pi)]
    ways_up(kit)
    office(kit, rng)
    litter(kit, rng)
    lane_lamps(kit)
    return markers


def markings(kit, containers, rng):
    """Owner and number on both long sides of every stacked container, under made-up names."""
    for n, (x, y, z, rotation) in enumerate(containers):
        owner = n % len(LINES)
        number = f"{LETTERS[owner]} {rng.randrange(100000, 999999)} {rng.randrange(10)}"
        along = (math.cos(rotation), -math.sin(rotation))
        out = (math.sin(rotation), math.cos(rotation))
        for side in (1, -1):
            turn = rotation if side == 1 else rotation + math.pi
            def at(a, h):
                return (x + along[0] * a * side + out[0] * 1.245 * side, y + h, z + along[1] * a * side + out[1] * 1.245 * side)
            kit.label(f"Mark_{n}_{side + 1}_a", LINES[owner], at(-2.6, 1.68), .0085, turn)
            kit.label(f"Mark_{n}_{side + 1}_b", number, at(3.6, 2.12), .0036, turn)
            kit.label(f"Mark_{n}_{side + 1}_c", "MAX 30 480 KG   TARE 2 230 KG", at(3.6, .52), .0022, turn)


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


def screens(kit):
    """Posts, a striped foot, ribs and a stencilled notice on both faces of the screens."""
    kit.group("Screens")
    for n, (x, z, turned) in enumerate(SCREENS):
        turn = math.pi / 2 if turned else 0.0
        along = (math.cos(turn), -math.sin(turn))
        out = (math.sin(turn), math.cos(turn))
        def at(a, h, off=0.0):
            return (x + along[0] * a + out[0] * off, h, z + along[1] * a + out[1] * off)
        for a in (-3.05, -1.0, 1.0, 3.05):
            kit.box("steel", at(a, 1.22), (.13, 2.28, .52), turn)
        for side in (1, -1):
            for i in range(20):
                kit.box("yellow" if i % 2 else "black", at(-2.85 + i * .3, .27, .215 * side), (.3, .3, .012), turn)
            kit.box("steel", at(0, 1.45, .22 * side), (6.0, .06, .03), turn)
            kit.label(f"Notice_{n}_{side + 1}", NOTICES[(n + side) % len(NOTICES)], at(-.05 * side, 1.82, .215 * side), .0047, turn if side == 1 else turn + math.pi)
            kit.box("red" if (n + side) % 3 else "blue", at(2.0 * side, 1.05, .22 * side), (.55, .42, .04), turn)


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
    # shelves with ledgers, a river chart, cabinets, chairs, a fan and a radio in the dispatch office
    for y in (3.75, 4.3, 4.85):
        kit.box("wood", (58.6, y, 93.35), (3.4, .05, .42))
        x = 57.05
        while x < 60.1:
            w = rng.uniform(.06, .13)
            h = rng.uniform(.27, .42)
            kit.box(rng.choice(("red", "blue", "green", "cream", "black")), (x + w / 2, y + .025 + h / 2, 93.38), (w, h, .3))
            x += w + rng.uniform(.005, .05)
    for i in range(3):
        kit.box("steel", (70.9, 3.8, 87.4 + i * .72), (.62, 1.5, .66), solid=True)
        for y in (3.45, 3.95, 4.45):
            kit.box("black", (70.57, y, 87.4 + i * .72), (.04, .05, .3))
    kit.box("cream", (63.9, 4.5, 93.55), (3.6, 1.7, .05))
    hanging(kit, "blue", (62.3, 4.1, 93.5), (65.5, 4.9, 93.5), .35, .09, 9)
    for dx, dy in ((-.9, .3), (.2, -.2), (1.1, .45), (.6, .1)):
        kit.box("red", (63.9 + dx, 4.45 + dy, 93.5), (.07, .07, .04))
    kit.box("glow", (60.0, 5.68, 89.5), (1.3, .06, .3))
    kit.lamp((60.0, 5.3, 89.5), 1.8, 6, True)
    kit.label("Chart", "MEGHNA RIVER BERTHS", (63.9, 5.2, 93.5), .0032, math.pi)
    for x, z in ((66.3, 91.3), (61.0, 89.0)):
        kit.box("black", (x, 3.52, z), (.5, .08, .5))
        kit.box("black", (x, 3.9, z + .24), (.5, .6, .07))
        for dx in (-.2, .2):
            for dz in (-.2, .2):
                kit.box("steel", (x + dx, 3.28, z + dz), (.05, .48, .05))
    kit.box("black", (66.8, 4.02, 89.9), (.34, .2, .18))
    kit.beam("steel", (66.9, 4.1, 89.9), (67.05, 4.55, 89.9), .015)
    kit.box("white", (68.1, 3.93, 89.8), (.3, .012, .42), .3)
    kit.cylinder("orange", (68.5, 3.97, 90.2), .05, .11, 10)
    for i in range(4):
        a = i * math.tau / 4 + .5
        kit.beam("steel", (64, 5.6, 90), (64 + .7 * math.cos(a), 5.6, 90 + .7 * math.sin(a)), .14, .02)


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
    for x, z in ((-20, -34), (22, -34), (-9, 18), (24, 5), (-20, 68), (16, 90)):
        kit.cylinder("steel", (x, 2.3, z), .09, 4.4, 8)
        kit.cylinder("concrete", (x, .3, z), .28, .4, 10)
        kit.beam("steel", (x, 4.45, z), (x, 4.45, z + .7), .08)
        kit.box("black", (x, 4.46, z + .9), (.42, .16, .5))
        kit.box("glow", (x, 4.36, z + .9), (.32, .05, .4))
        kit.collide((x, 2.3, z), (.2, 4.4, .2), "metal")
        kit.lamp((x, 4.1, z + .9), 3.2, 12)
