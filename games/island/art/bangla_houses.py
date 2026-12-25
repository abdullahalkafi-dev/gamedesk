"""The village houses, their doors and the furniture inside them."""
import math
from mathutils import Vector

from bangla_common import sign_uv as SIGN
from bangla_lib import Asset, TAU
import bangla_parts as P

PLINTH, WALL, DOOR_W, DOOR_H = 0.45, 2.6, 1.12, 2.16

#        w,   d,  veranda, walls,      roof,        kind,  door x, enterable, shutters, door model
HOUSES = {
    "house_a": (6.4, 4.4, 1.6, "tin_green", "tin_silver", "hip", 0.0, True, "wood_blue", "door_blue"),
    "house_b": (6.0, 4.2, 1.5, "bera", "tin_blue", "gable", -0.6, True, "wood_green", "door_green"),
    "house_c": (6.6, 4.6, 1.6, "tin_blue", "tin_rust", "hip", 0.5, True, "wood", "door_wood"),
    "house_d": (5.6, 3.8, 1.2, "tin_rust", "tin_rust", "gable", 0.6, False, "wood_green", "door_green"),
    "house_e": (5.4, 3.6, 1.3, "bera", "tin_silver", "gable", 0.0, False, "wood", "door_wood"),
    "house_f": (6.0, 4.0, 1.4, "tin_silver", "tin_red", "hip", -0.5, False, "wood_blue", "door_blue"),
    "house_g": (5.0, 3.8, 1.2, "tin_green", "tin_green", "hip", 0.0, False, "wood", "door_wood"),
}
DOORS = {"door_blue": ("wood_blue", "wood_light"), "door_green": ("wood_green", "wood_light"), "door_wood": ("wood", "wood_dark")}


def house(name):
    w, d, ver, walls, roof, kind, door_x, enterable, shutter, door = HOUSES[name]
    a = Asset(name, seed=int(w * 100))
    hw, hd, z = w / 2, d / 2, PLINTH
    edge = -hd - ver
    P.plinth(a, -hw - 0.35, hw + 0.35, edge, hd + 0.35, PLINTH)
    P.steps(a, door_x, edge, PLINTH, 1.7)
    P.fine[0] = enterable
    ribbed = walls.startswith("tin")
    inner = "bera" if enterable else walls
    du = door_x + hw  # door centre measured along the front wall
    wins = [u for u in (du - 1.85, du + 1.85) if 0.65 < u < w - 0.65]
    front = [(du - DOOR_W / 2, du + DOOR_W / 2, 0, DOOR_H)] + [(u - 0.45, u + 0.45, 0.85, 1.85) for u in wins]
    side = [(d / 2 - 0.45, d / 2 + 0.45, 0.85, 1.85)]
    back = [(w * 0.3 - 0.4, w * 0.3 + 0.4, 0.95, 1.8)]
    for start, end, holes, yaw in (((-hw, -hd), (hw, -hd), front, 0), ((hw, -hd), (hw, hd), side, math.pi / 2),
                                   ((hw, hd), (-hw, hd), back, math.pi), ((-hw, hd), (-hw, -hd), side, -math.pi / 2)):
        if not enterable:  # windows stay, the doorway is filled by the closed leaf
            P.wall(a, start, end, z, WALL, walls, None, holes, 0.06, ribbed, col=False)
        else:
            P.wall(a, start, end, z, WALL, walls, inner, holes, 0.1, ribbed)
        along = Vector((end[0] - start[0], end[1] - start[1], 0)).normalized()
        for u0, u1, v0, v1 in holes:
            if v0 < 0.1:
                continue
            p = Vector((start[0], start[1], 0)) + along * ((u0 + u1) / 2)
            out = along.cross(Vector((0, 0, 1)))
            p += out * 0.06
            P.window(a, (p.x, p.y, yaw), z + v0, u1 - u0, v1 - v0, shutter=shutter, glow=not enterable)
    if not enterable:
        a.collider((0, 0, z + WALL / 2), (w, d, WALL))
    # wooden frame: corner posts and a wall plate, as the real houses are built
    for x in (-hw, hw):
        for y in (-hd, hd):
            a.pole((x, y, z), (x, y, z + WALL), 0.075, "wood_dark", 8)
    for p, q in (((-hw, -hd), (hw, -hd)), ((hw, -hd), (hw, hd)), ((hw, hd), (-hw, hd)), ((-hw, hd), (-hw, -hd))):
        a.pole((*p, z + WALL - 0.04), (*q, z + WALL - 0.04), 0.06, "wood_dark", 6)
        a.pole((*p, z + 0.08), (*q, z + 0.08), 0.05, "wood_dark", 6) if abs(p[1] - q[1]) > 0.1 or p[1] > 0 else None
    P.door_frame(a, (door_x, -hd - 0.03, 0), z, DOOR_W, DOOR_H)
    if enterable:
        a.door((door_x - DOOR_W / 2 + 0.01, -hd + 0.02, z), 0, door)
        a.spot("lamp_inside", (0, 0, z + 2.3))
        a.light((0, 0.2, z + 2.25), energy=1.1, reach=5.5)
        a.ball((0, 0.2, z + 2.42), 0.05, "glow_bulb", 8)
        a.tube([(0, 0.2, z + 2.47), (0, 0.2, z + WALL)], 0.006, "p:black", 4)
    else:
        with a.push((door_x - DOOR_W / 2, -hd - 0.02, z)):
            P.door_leaf(a, DOOR_W, DOOR_H, *DOORS[door], carved=False)
    # veranda: posts, rail pieces and the lean-to roof
    post_y = edge + 0.18
    xs = [-hw - 0.1, -hw / 2.4, hw / 2.4, hw + 0.1]
    xs = [x if abs(x - door_x) > 0.75 else door_x + math.copysign(0.85, x - door_x) for x in xs]
    z_low, z_high = z + 2.17, z + WALL - 0.04
    for x in xs:
        P.post(a, x, post_y, z, z_low + 0.04, "wood_dark" if walls.startswith("tin") else "bamboo", 0.06)
        a.tube([(x, post_y, z_low - 0.32), (x + 0.28, post_y, z_low)], 0.022, "wood_dark", 6)
        a.tube([(x, post_y, z_low - 0.32), (x - 0.28, post_y, z_low)], 0.022, "wood_dark", 6)
    a.pole((-hw - 0.3, post_y, z_low + 0.02), (hw + 0.3, post_y, z_low + 0.02), 0.05, "bamboo", 8)
    P.shed_roof(a, -hw - 0.45, hw + 0.45, edge - 0.22, -hd, z_low, z_high + 0.08, roof)
    top = z + WALL
    if kind == "hip":
        P.hip_roof(a, w, d, top, 1.45, 0.5, roof)
    else:
        P.gable_roof(a, w, d, top, 1.35, 0.5, roof, walls if walls != "bera" else "bera")
    if enterable:  # ceiling of bamboo mat, so the room is closed
        a.quad((-hw, hd, top), (hw, hd, top), (hw, -hd, top), (-hw, -hd, top), "bera", 1.0)
    lamp_x = door_x + 0.85
    a.ball((lamp_x, -hd - 0.14, z + 2.3), 0.055, "glow_bulb", 8)
    a.box((lamp_x, -hd - 0.08, z + 2.37), (0.05, 0.14, 0.05), "p:iron", 0.008)
    a.light((lamp_x, -hd - 0.45, z + 2.05), energy=0.9, reach=6.0, outdoor=True)
    # things every veranda collects
    for i in range(a.rng.randint(1, 3)):
        kolshi(a, (hw - 0.15 - i * 0.42, -hd - 0.35, z), a.rng.uniform(0.8, 1.05))
    if name in ("house_a", "house_d", "house_f"):
        bench(a, (-hw + 1.0, -hd - 0.45, z), 1.5)
    a.export()
    P.fine[0] = True


def kolshi(a, pos, s=1.0, mat="p:clay"):
    with a.push(pos, a.rng.random() * TAU, scale=s):
        a.lathe([(0, 0), (0.09, 0), (0.17, 0.07), (0.2, 0.15), (0.17, 0.25), (0.08, 0.31), (0.07, 0.36), (0.11, 0.39), (0.085, 0.4), (0.05, 0.38)], mat, 14)


def bench(a, pos, length, mat="wood"):
    with a.push(pos):
        a.box((0, 0, 0.42), (length, 0.34, 0.05), mat)
        for x in (-length / 2 + 0.12, length / 2 - 0.12):
            for y in (-0.11, 0.11):
                a.box((x, y, 0.2), (0.06, 0.06, 0.4), mat)


def doors():
    for name, (mat, trim) in DOORS.items():
        a = Asset(name, seed=3)
        P.door_leaf(a, DOOR_W - 0.02, DOOR_H - 0.01, mat, trim)
        a.export()


def bed(name, quilt):
    a = Asset(name, seed=5)  # a wooden bed with a high headboard and an embroidered quilt
    for x in (-0.95, 0.95):
        for y, h in ((-0.68, 0.62), (0.68, 0.62)):
            a.box((x, y, h / 2), (0.09, 0.09, h), "wood_dark", 0.015)
            a.ball((x, y, h + 0.04), 0.055, "wood_dark", 8)
    a.box((0, 0, 0.36), (1.95, 1.42, 0.14), "wood_dark", 0.012)
    a.box((-0.97, 0, 0.72), (0.06, 1.3, 0.55), "wood_dark", 0.02)
    for i in range(5):
        a.lathe([(0.02, 0), (0.035, 0.12), (0.018, 0.3), (0, 0.32)], "p:wood", 8, (-0.93, -0.48 + i * 0.24, 0.6))
    a.box((0.02, 0, 0.49), (1.86, 1.34, 0.13), "p:cream", 0.045)
    n = 14
    for i in range(n):
        for j in range(n):
            def p(u, v):
                x, y = -0.5 + 1.42 * u, -0.74 + 1.48 * v
                drop = max(0.0, abs(y) - 0.67) * 2.2
                return Vector((x, y, 0.565 - drop + 0.008 * math.sin(u * 17) * math.sin(v * 13)))
            st = [(i / n, j / n), ((i + 1) / n, j / n), ((i + 1) / n, (j + 1) / n), (i / n, (j + 1) / n)]
            a.face([p(*t) for t in st], quilt, st, True)
    for y in (-0.33, 0.33):
        a.box((-0.72, y, 0.63), (0.3, 0.5, 0.13), "p:white", 0.06)
        a.box((-0.72, y, 0.7), (0.2, 0.34, 0.012), "p:pink", 0.004)
    a.collider((0, 0, 0.35), (2.05, 1.45, 0.7))
    a.export()


def poster(name):
    a = Asset(f"furn_{name}", seed=13)
    a.box((0, 0.012, 0), (0.52, 0.014, 0.76), "wood_dark", 0.004)
    a.quad((-0.24, 0, -0.36), (0.24, 0, -0.36), (0.24, 0, 0.36), (-0.24, 0, 0.36), name, 0, [(0, 0), (1, 0), (1, 1), (0, 1)])
    a.export()


def furniture():
    bed("furn_bed", "kantha_1")
    bed("furn_bed_b", "kantha_2")
    for name in ("poster_1", "poster_2", "poster_3"):
        poster(name)

    a = Asset("furn_alna", seed=6)  # clothes rack
    for x in (-0.55, 0.55):
        a.box((x, 0, 0.03), (0.07, 0.42, 0.06), "wood")
        a.pole((x, 0, 0.05), (x, 0, 1.45), 0.025, "wood", 8)
        a.ball((x, 0, 1.49), 0.04, "wood", 8)
    for z in (0.3, 0.9, 1.4):
        a.pole((-0.55, 0, z), (0.55, 0, z), 0.018, "wood", 6)
    for x, mat, z, width, drop in ((-0.32, "jamdani", 1.4, 0.3, 0.55), (0.05, "p:teal", 1.4, 0.34, 0.65), (0.36, "p:yellow", 1.4, 0.24, 0.45),
                                   (-0.2, "gamcha", 0.9, 0.42, 0.4), (0.25, "p:white", 0.9, 0.34, 0.35)):
        for y in (-0.03, 0.03):
            a.cloth((x - width / 2, y, z + 0.02), (x + width / 2, y, z + 0.02), drop, mat, 1.5, 0.018, 6, 3)
    a.collider((0, 0, 0.75), (1.2, 0.3, 1.5))
    a.export()

    a = Asset("furn_almirah", seed=7)  # painted steel cupboard with a mirror
    a.box((0, 0, 0.98), (0.95, 0.5, 1.8), "p:mint", 0.02, col=True)
    for x in (-0.23, 0.23):
        a.box((x, -0.255, 0.98), (0.45, 0.012, 1.72), "p:mint", 0.006)
        a.box((x * 0.25, -0.272, 1.0), (0.025, 0.03, 0.13), "p:steel", 0.006)
    a.box((0.24, -0.266, 1.25), (0.3, 0.008, 1.0), "p:mirror", 0.002)
    for x in (-0.4, 0.4):
        for y in (-0.19, 0.19):
            a.box((x, y, 0.04), (0.07, 0.07, 0.08), "p:iron")
    a.box((-0.1, 0, 1.96), (0.55, 0.36, 0.16), "p:navy", 0.02)
    a.export()

    a = Asset("furn_trunk", seed=8)  # tin trunk on two bricks, a second small one on top
    for x in (-0.3, 0.3):
        a.box((x, 0, 0.05), (0.12, 0.45, 0.1), "brick")
    a.box((0, 0, 0.3), (0.85, 0.5, 0.4), "p:dark_green", 0.02, col=True)
    for x in (-0.28, 0.28):
        a.box((x, 0, 0.3), (0.05, 0.515, 0.415), "p:steel", 0.008)
    a.box((0, -0.26, 0.4), (0.07, 0.02, 0.09), "p:brass", 0.006)
    a.box((0.05, 0.02, 0.62), (0.55, 0.36, 0.22), "p:maroon", 0.02)
    a.cloth((-0.45, -0.27, 0.515), (-0.1, -0.27, 0.515), 0.18, "p:white", 2, 0.008, 6, 2, 0.3)
    a.export()

    a = Asset("furn_showcase", seed=9)  # glass-front cabinet with the good cups and plates
    for x in (-0.6, 0, 0.6):
        for y in (-0.19, 0.19):
            a.box((x, y, 0.78), (0.045, 0.045, 1.56), "wood_dark")
    for z in (0.12, 0.62, 1.06, 1.54):
        a.box((0, 0, z), (1.26, 0.42, 0.04), "wood_dark")
    a.box((0, 0.2, 0.83), (1.22, 0.02, 1.44), "wood", 0.003)
    a.box((0, -0.02, 0.37), (1.18, 0.36, 0.46), "wood_dark", 0.01)
    for x in (-0.3, 0.3):
        a.ball((x * 0.2, -0.22, 0.4), 0.022, "p:brass", 8)
    for z in (0.66, 1.1):
        for i in range(5):
            x = -0.46 + i * 0.23
            a.lathe([(0, 0), (0.04, 0), (0.05, 0.07), (0.045, 0.07), (0.035, 0.012), (0, 0.012)], ["p:white", "p:sky", "p:pink"][i % 3], 10, (x, -0.05, z))
            with a.push((x, 0.13, z + 0.11), 0, math.pi / 2 - 0.15):
                a.lathe([(0, 0), (0.1, 0.008), (0.105, 0.016), (0.06, 0.012), (0, 0.012)], "p:white" if i % 2 else "p:steel", 14)
    a.ball((-0.3, 0, 1.66), 0.1, "p:red", 10)
    a.lathe([(0.06, 0), (0.09, 0.12), (0.035, 0.22), (0.05, 0.27)], "p:brass", 12, (0.3, 0, 1.56))
    a.collider((0, 0, 0.78), (1.26, 0.42, 1.56))
    a.export()

    a = Asset("furn_table", seed=10)  # table with a fan, a water jug, glasses and books
    a.box((0, 0, 0.73), (1.1, 0.65, 0.05), "wood")
    for x in (-0.48, 0.48):
        for y in (-0.26, 0.26):
            a.box((x, y, 0.36), (0.06, 0.06, 0.72), "wood")
    a.cloth((-0.56, -0.335, 0.757), (0.56, -0.335, 0.757), 0.14, "p:pink", 3, 0.012, 14, 2, 0.35)
    a.box((0, 0, 0.758), (1.12, 0.67, 0.006), "p:pink", 0.002)
    with a.push((-0.3, 0.05, 0.76)):  # table fan
        a.lathe([(0.14, 0), (0.13, 0.03), (0.04, 0.05), (0.025, 0.2)], "p:sky", 14)
        a.ball((0, 0.03, 0.3), 0.07, "p:sky", 10)
        for r, y in ((0.19, -0.07), (0.19, 0.0)):
            a.tube([(math.cos(i / 24 * TAU) * r, y, 0.3 + math.sin(i / 24 * TAU) * r) for i in range(25)], 0.005, "p:steel", 4, False)
        for i in range(12):
            t = i / 12 * TAU
            a.tube([(0, -0.085, 0.3), (math.cos(t) * 0.19, -0.07, 0.3 + math.sin(t) * 0.19), (math.cos(t) * 0.19, 0, 0.3 + math.sin(t) * 0.19)], 0.003, "p:steel", 4, False)
        for i in range(3):
            with a.push((0, -0.035, 0.3), 0, 0, i / 3 * TAU):
                a.card((0.02, 0, 0.02), (0.1, 0.012, 0.06), (0.06, 0, 0.16), (-0.02, -0.012, 0.13), "p:teal")
    a.lathe([(0.07, 0), (0.09, 0.1), (0.05, 0.18), (0.055, 0.21)], "p:steel", 14, (0.15, 0.1, 0.76))
    for x, y in ((0.32, -0.08), (0.4, 0.04)):
        a.lathe([(0.028, 0), (0.036, 0.11), (0.033, 0.11), (0.026, 0.008), (0, 0.008)], "p:steel", 10, (x, y, 0.76))
    for i, mat in enumerate(("p:blue", "p:red", "p:green")):
        a.box((0.02, -0.14, 0.78 + i * 0.035), (0.24, 0.17, 0.032), mat, 0.004, yaw=i * 0.12 - 0.1)
    a.collider((0, 0, 0.38), (1.1, 0.65, 0.76))
    a.export()

    a = Asset("furn_mat", seed=11)  # floor mat
    a.box((0, 0, 0.008), (1.8, 1.2, 0.016), "p:straw", 0.005)
    for x in (-0.82, -0.7, 0.7, 0.82):
        a.box((x, 0, 0.0175), (0.06, 1.2, 0.004), "p:red" if abs(x) > 0.75 else "p:green", 0.001)
    a.export()


def calendar():
    a = Asset("furn_calendar", seed=12)
    a.quad((-0.22, 0, -0.3), (0.22, 0, -0.3), (0.22, 0, 0.3), (-0.22, 0, 0.3), "signs", 0, SIGN("calendar"))
    a.tube([(-0.23, -0.004, 0.3), (0.23, -0.004, 0.3)], 0.008, "p:steel", 5)
    a.tube([(-0.1, 0, 0.3), (0, 0.004, 0.37), (0.1, 0, 0.3)], 0.003, "p:black", 4)
    a.export()


def build():
    for name in HOUSES:
        house(name)
    doors()
    furniture()
    calendar()
