"""Grass, rice, reeds, ferns, shrubs, flowers and water plants."""
import math

from mathutils import Matrix, Vector

from nature_lib import LAYERS, TAU, TINTS, UP, Plant, path_from, rand_unit, rng_for, side_of

GOLDEN = 2.39996


def blades(plant, rng, count, height, spread, width, layer, bend=0.45, tint="none", segments=2, centre=Vector((0, 0, 0))):
    """Tapering, bowed blades. Sway grows towards the tip."""
    s = plant.leaf
    for i in range(count):
        a = i * GOLDEN + rng.uniform(-0.5, 0.5)
        out = Vector((math.cos(a), 0, math.sin(a)))
        root = centre + out * spread * math.sqrt((i + rng.random()) / count) - UP * 0.03
        h = height * rng.uniform(0.6, 1.1)
        lean = bend * rng.uniform(0.3, 1.3)
        face = Matrix.Rotation(rng.uniform(-0.7, 0.7), 3, UP) @ out
        across = face.cross(UP).normalized() * width * rng.uniform(0.7, 1.2)
        rand = rng.random()
        rows = []
        for k in range(segments + 1):
            t = k / segments
            p = root + UP * (h * (t - 0.22 * lean * t * t)) + out * (h * lean * t * t * 0.6)
            normal = UP * 0.9 + out * 0.45 + face * 0.2
            half = across * (1 - t * t * 0.9) if k < segments else across * 0.0
            row = [s.vertex(p - half, normal - across * 6, (0.5 - 0.5 * (1 - t), 1 - t), layer, TINTS[tint], 0.25 * t, rand, 0.45 + 0.55 * t)]
            row.append(row[0] if k == segments else
                       s.vertex(p + half, normal + across * 6, (0.5 + 0.5 * (1 - t), 1 - t), layer, TINTS[tint], 0.25 * t, rand, 0.45 + 0.55 * t))
            for v in row:
                s.col[v][1] = t
            rows.append(row)
        for k in range(segments):
            (a0, a1), (b0, b1) = rows[k], rows[k + 1]
            if k == segments - 1:
                s.tri(a0, a1, b0)
            else:
                s.quad(a0, a1, b1, b0)


def grass(seed, count, height, spread, width, layer="blade_green", bend=0.45, tint="none", far=(0.35, 2.4)):
    def build(level):
        rng = rng_for(seed)
        plant = Plant(level == 1, "grass")
        if level == 0:
            blades(plant, rng, count, height, spread, width, LAYERS[layer], bend, tint, 3 if height > 0.4 else 2)
        else:
            blades(plant, rng, max(5, int(count * far[0])), height * 0.95, spread * 1.6, width * far[1], LAYERS[layer], bend, tint, 1)
        return plant
    return build


def rice_gold(level):
    rng = rng_for(31)
    plant = Plant(level == 1, "grass")
    stalks = 26 if level == 0 else 8
    blades(plant, rng, stalks, 0.72, 0.16, 0.008 if level == 0 else 0.022, LAYERS["blade_gold"], 0.35, segments=3 if level == 0 else 1)
    heads = 18 if level == 0 else 6
    for i in range(heads):
        a = i * GOLDEN
        top = Vector((math.cos(a) * 0.13, rng.uniform(0.55, 0.72), math.sin(a) * 0.13))
        out = Vector((math.cos(a), 0, math.sin(a)))
        path = [top, top + out * 0.07 + UP * 0.05, top + out * 0.14 - UP * 0.01, top + out * 0.18 - UP * 0.1]
        first = len(plant.leaf.pos)
        plant.strip(path, [0.006, 0.02, 0.018, 0.003], side_of(out), LAYERS["blade_gold"], 0.6, TINTS["lime"], rng.random())
        for v in range(first, len(plant.leaf.pos)):
            plant.leaf.col[v][1] = 0.9
    return plant


def reed(level):
    rng = rng_for(37)
    plant = Plant(level == 1, "grass")
    blades(plant, rng, 34 if level == 0 else 12, 1.5, 0.4, 0.014 if level == 0 else 0.035, LAYERS["blade_green"], 0.25,
           segments=4 if level == 0 else 2)
    for i in range(6 if level == 0 else 3):
        a = i * GOLDEN
        foot = Vector((math.cos(a) * 0.2, 0, math.sin(a) * 0.2))
        tip = foot + Vector((math.cos(a) * 0.12, rng.uniform(1.25, 1.65), math.sin(a) * 0.12))
        first = len(plant.leaf.pos)
        axis = (tip - foot).normalized()
        plant.strip([foot, foot.lerp(tip, 0.5), tip - axis * 0.24], [0.006] * 3, side_of(axis), LAYERS["blade_dry"])
        for turn in (0, 1):
            across = Matrix.Rotation(turn * math.pi / 2, 3, axis) @ side_of(axis)
            plant.strip([tip - axis * 0.24, tip - axis * 0.2, tip - axis * 0.04, tip], [0.006, 0.022, 0.022, 0.005],
                        across, LAYERS["blade_dry"], 0.0, TINTS["brown_leaf"])
        for v in range(first, len(plant.leaf.pos)):
            plant.leaf.col[v][1] = max(0.0, plant.leaf.pos[v].y / 1.6)
    return plant


def fern(level):
    rng = rng_for(41)
    plant = Plant(level == 1)
    count, steps = (13, 6) if level == 0 else (7, 3)
    for i in range(count):
        a = i * GOLDEN
        out = Vector((math.cos(a), 0, math.sin(a)))
        length = rng.uniform(0.75, 1.15)
        path = path_from(rng_for(i), Vector((0, 0.02, 0)) + out * 0.05, out * 0.55 + UP * rng.uniform(0.7, 1.5), length, steps, 0.05, -1.7)
        widths = [0.05 + 0.17 * math.sin(math.pi * min(0.95, k / steps * 0.85 + 0.12)) for k in range(steps + 1)]
        plant.strip(path, widths, side_of(out), LAYERS["fern"], 0.25, rand=rng.random())
    plant.bake(0.7, 1.0, sway=0.6)
    return plant


def shrub(seed, radius, height, layer, cards, size, flowers=None, flower_count=0, flower_size=0.3, tint="none"):
    """A round bush of leaf clumps, optionally with flower heads on its outside."""
    def build(level):
        rng = rng_for(seed)
        plant = Plant(level == 1)
        crown = Vector((0, height * 0.25, 0))
        every, grow = (1, 1.0) if level == 0 else (4, 1.8)
        for i in range(cards):
            a = i * GOLDEN
            up = (i + 0.5) / cards
            ring = math.sqrt(1 - up * up)
            centre = Vector((math.cos(a) * ring * radius, height * 0.12 + up * (height - size * 0.45), math.sin(a) * ring * radius))
            centre = centre.lerp(crown, rng.uniform(0.0, 0.35))
            face = ((centre - crown).normalized() + rand_unit(rng) * 0.7 + UP * 0.4).normalized()
            half = size * 0.5 * rng.uniform(0.8, 1.2) * grow
            roll = rng.random() * TAU
            right = Matrix.Rotation(roll, 3, face) @ side_of(face)
            rand = rng.random()
            plant.clumps.append((centre, size * size * 4))
            if i % every == 0:
                plant.card(centre, right * half, face.cross(right) * half, LAYERS[layer], crown, TINTS[tint], rand, half * 0.7)
        for i in range(flower_count):
            a = i * GOLDEN + 0.7
            up = 0.25 + 0.75 * (i + 0.5) / flower_count
            ring = math.sqrt(1 - up * up * 0.85)
            centre = Vector((math.cos(a) * ring * radius * 1.02, height * 0.2 + up * height * 0.72, math.sin(a) * ring * radius * 1.02))
            face = ((centre - crown).normalized() + UP * 0.5).normalized()
            right = side_of(face)
            half = flower_size * 0.5 * rng.uniform(0.8, 1.15)
            rand = rng.random()
            head_tint = TINTS["pink"] if i % 3 == 0 else 0
            if flowers == "hydrangea":
                plant.dome(centre - face * half * 0.4, face, half, LAYERS[flowers], head_tint, rand, 9 if level == 0 else 5)
            else:
                plant.card(centre, right * half, face.cross(right) * half, LAYERS[flowers], crown, head_tint, rand, half * 0.3)
        plant.bake(height, radius, shade=0.06, lowest=0.5, sway=0.5)
        return plant
    return build


def flowers(seed, layer, count, size):
    """A patch of flower cards standing at different turns."""
    def build(level):
        rng = rng_for(seed)
        plant = Plant(level == 1)
        for i in range(count if level == 0 else max(3, count // 3)):
            a = i * GOLDEN
            foot = Vector((math.cos(a), 0, math.sin(a))) * 0.36 * math.sqrt(i / count)
            half = size * 0.5 * rng.uniform(0.7, 1.15)
            face = Vector((math.cos(a * 3.1), 0, math.sin(a * 3.1)))
            right = face.cross(UP)
            up = (UP + face * rng.uniform(-0.45, -0.1)).normalized()
            first = len(plant.leaf.pos)
            plant.card(foot + up * half, right * half, up * half, LAYERS[layer], foot - UP * 0.5, 0, rng.random(), lift=1.0, round_=0.2)
            for v in range(first, len(plant.leaf.pos)):
                plant.leaf.col[v][1] = max(0.0, plant.leaf.pos[v].y * 1.5)
                plant.leaf.col[v][2] *= 0.4
        return plant
    return build


def disc(plant, centre, radius, layer, turn=0.0, tint=0, tilt=Vector((0, 1, 0))):
    """A flat picture lying level: lily pads and fallen petals."""
    s = plant.leaf
    x = Vector((math.cos(turn), 0, math.sin(turn)))
    x = (x - tilt * x.dot(tilt)).normalized()
    z = x.cross(tilt)
    ids = [s.vertex(centre + (x * u + z * v) * radius, tilt, (u * 0.5 + 0.5, v * 0.5 + 0.5), layer, tint)
           for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    s.quad(*ids)


def lotus_flower(plant, rng, base, size):
    petal = LAYERS["petal"]
    for ring, (count, tilt, length) in enumerate(((9, 1.15, 1.0), (7, 0.7, 0.9), (5, 0.28, 0.7))):
        for i in range(count):
            a = i * TAU / count + ring * 0.4
            out = Vector((math.cos(a), 0, math.sin(a)))
            d = out * math.sin(tilt) + UP * math.cos(tilt)
            path = [base, base + d * size * length * 0.5 + out * size * 0.06, base + d * size * length + UP * size * 0.12]
            plant.strip(path, [size * 0.08, size * 0.24, 0.004], side_of(out), petal, 0.5, TINTS["pink"], rng.random(), flutter=0.0)
    plant.ball(base + UP * size * 0.2, size * 0.18, LAYERS["white"], TINTS["brown_leaf"], 0.6)


def lotus(level):
    rng = rng_for(53)
    plant = Plant(level == 1, "float", "float")
    for i in range(9):
        a = i * GOLDEN
        centre = Vector((math.cos(a), 0, math.sin(a))) * 1.1 * math.sqrt((i + 0.3) / 9)
        tilt = Vector((rng.uniform(-0.12, 0.12), 1, rng.uniform(-0.12, 0.12))).normalized()
        disc(plant, centre + UP * (0.012 + 0.004 * i), rng.uniform(0.24, 0.42), LAYERS["lotus_pad"], rng.random() * TAU, tilt=tilt)
    if level == 0:
        for x, z, h in ((0.2, 0.1, 0.34), (-0.5, -0.35, 0.16), (0.55, -0.5, 0.1)):
            lotus_flower(plant, rng, Vector((x, h, z)), 0.2)
            if h > 0.15:
                plant.tube([Vector((x, -0.1, z)), Vector((x, h, z))], [0.012, 0.012], 4, LAYERS["blade_green"])
    else:
        disc(plant, Vector((0.2, 0.3, 0.1)), 0.14, LAYERS["petals"], tint=TINTS["pink"])
    return plant


def hyacinth(level):
    rng = rng_for(59)
    plant = Plant(level == 1, "float", "float")
    for r in range(7 if level == 0 else 4):
        a = r * GOLDEN
        centre = Vector((math.cos(a), 0, math.sin(a))) * 0.55 * math.sqrt(r / 7)
        for i in range(9 if level == 0 else 5):
            b = i * GOLDEN
            out = Vector((math.cos(b), 0, math.sin(b)))
            up = rng.uniform(0.04, 0.17)
            path = [centre, centre + out * 0.07 + UP * up * 0.8, centre + out * 0.13 + UP * up, centre + out * 0.19 + UP * up * 0.8]
            plant.strip(path, [0.012, 0.055, 0.065, 0.008], side_of(out), LAYERS["blade_green"], 0.35, 0, rng.random(), flutter=0.0)
        if r % 3 == 0 and level == 0:
            for turn in (0.0, math.pi / 2):
                right = Vector((math.cos(turn), 0, math.sin(turn)))
                plant.card(centre + UP * 0.2, right * 0.12, UP * 0.14, LAYERS["flower_violet"], centre, 0, 0.5, lift=1.0, round_=0.2)
    return plant


def petal_disc(radius, name):
    def build(level):
        if level == 1:
            return None
        plant = Plant(False, name)
        disc(plant, Vector((0, 0.015, 0)), radius, LAYERS["petals"])
        return plant
    return build


PLANTS = {
    "grass_tall": grass(11, 30, 0.62, 0.26, 0.017, bend=0.55),
    "grass_short": grass(13, 24, 0.23, 0.26, 0.017, bend=0.5, far=(0.4, 2.4)),
    "rice_young": grass(17, 30, 0.34, 0.11, 0.008, bend=0.3, tint="lime"),
    "rice_gold": rice_gold,
    "reed": reed,
    "fern": fern,
    "bush_a": shrub(61, 0.75, 1.1, "leaf_small", 80, 0.55),
    "bush_b": shrub(67, 1.1, 1.6, "leaf_big", 80, 0.75),
    "bush_c": shrub(71, 0.8, 1.2, "leaf_small", 75, 0.55, "flower_white", 26, 0.3),
    "hydrangea": shrub(73, 0.7, 1.05, "leaf_big", 55, 0.55, "hydrangea", 17, 0.36),
    "flower_a": flowers(81, "flower_yellow", 14, 0.3),
    "flower_b": flowers(83, "flower_white", 12, 0.34),
    "flower_c": flowers(87, "flower_violet", 12, 0.36),
    "lotus": lotus,
    "water_hyacinth": hyacinth,
    "petals_ground": petal_disc(0.9, "leaf"),
    "petals_water": petal_disc(1.2, "float"),
}
