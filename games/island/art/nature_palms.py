"""Coconut and betel palms, banana plants and bamboo."""
import math

from mathutils import Vector

from nature_lib import LAYERS, TAU, TINTS, UP, Plant, along, path_from, rand_unit, rng_for, side_of

GOLDEN = 2.39996


def frond(plant, rng, start, out, rise, length, width, steps, layer, fold, droop, tint=0):
    """A leaf that leaves the stem at `rise` and bows under its own weight."""
    path = path_from(rng_for(rng.randrange(10000)), start, out * math.cos(rise) + UP * math.sin(rise), length, steps, 0.03, -droop * 0.3, -droop)
    widths = [width * (0.12 if k == 0 else math.sin(math.pi * min(0.93, k / steps * 0.82 + 0.14)) ** 0.6) for k in range(steps + 1)]
    plant.strip(path, widths, side_of(out), layer, fold, tint, rng.random(), 0.1, 0.8, 0.4)


def coconut(seed, height, lean):
    def build(level):
        rng = rng_for(seed)
        plant = Plant(level == 1)
        near = level == 0
        steps = 14 if near else 7
        path = [Vector((lean * (i / steps) ** 2, -0.3 + (height + 0.3) * i / steps, lean * 0.25 * math.sin(i / steps * 3))) for i in range(steps + 1)]
        radii = [0.19 - 0.07 * i / steps for i in range(steps + 1)]
        plant.tube(path, radii, 12 if near else 6, LAYERS["bark_palm"], tile=0.9, flare=0.9, seed=seed, v_tile=1.0)
        top = path[-1]
        count = 22 if near else 13
        for i in range(count):
            a = i * GOLDEN
            age = i / count
            out = Vector((math.cos(a), 0, math.sin(a)))
            dry = i >= count - 2
            frond(plant, rng, top + out * 0.1, out, 1.25 - 1.7 * age + rng.uniform(-0.15, 0.15), rng.uniform(3.2, 4.0),
                  rng.uniform(0.55, 0.68) * (1.0 if near else 1.15), 9 if near else 4, LAYERS["frond"], 0.22, 1.5 + 0.6 * (1 - age),
                  TINTS["brown_leaf"] if dry else 0)
        for i in range(7 if near else 3):
            a = i * GOLDEN
            plant.ball(top + Vector((math.cos(a) * 0.2, -0.22 - 0.07 * (i % 3), math.sin(a) * 0.2)), 0.13, LAYERS["white"],
                       TINTS["lime"] if i % 3 else TINTS["brown_leaf"], 1.25, 0.35)
        plant.ball(top, 0.18, LAYERS["bark_bamboo"], 0, 1.6)
        plant.clumps = [(top + Vector((math.cos(i) * 0.5, -0.3, math.sin(i) * 0.5)), 3.0) for i in range(6)]
        plant.bake(height + 2.0, 3.4, shade=0.02, lowest=0.6, sway=0.9)
        return plant
    return build


def betel(level):
    rng = rng_for(131)
    plant = Plant(level == 1)
    near = level == 0
    path = [Vector((0.25 * (i / 8) ** 2, -0.3 + 9.3 * i / 8, 0)) for i in range(9)]
    plant.tube(path, [0.095 - 0.025 * i / 8 for i in range(9)], 8 if near else 5, LAYERS["bark_palm"], TINTS["lime"], 0.6, flare=0.7, v_tile=0.7)
    top = path[-1]
    plant.tube([top, top + Vector((0.03, 0.6, 0)), top + Vector((0.06, 1.2, 0))], [0.085, 0.07, 0.04], 8 if near else 5,
               LAYERS["bark_bamboo"], 0, 0.5, v_tile=1.4)
    crown = top + Vector((0.06, 1.15, 0))
    for i in range(11 if near else 8):
        a = i * GOLDEN
        out = Vector((math.cos(a), 0, math.sin(a)))
        frond(plant, rng, crown, out, 1.2 - 1.3 * i / 11, rng.uniform(2.1, 2.6), 0.55, 8 if near else 3, LAYERS["frond"], 0.45, 1.6)
    for i in range(14 if near else 0):
        plant.ball(top + Vector((math.cos(i * GOLDEN) * 0.14, -0.1 - 0.02 * i, math.sin(i * GOLDEN) * 0.14)), 0.05,
                   LAYERS["white"], TINTS["brown_leaf"], 1.3, 0.55)
    plant.bake(11.0, 2.4, sway=0.9)
    return plant


def banana(seed, scale):
    def build(level):
        rng = rng_for(seed)
        plant = Plant(level == 1)
        near = level == 0
        for stem, (x, z, tall) in enumerate(((0, 0, 1.0), (0.55, 0.25, 0.62), (-0.35, 0.45, 0.4))):
            height = 2.3 * tall * scale
            top = Vector((x * 1.2, height, z * 1.2))
            plant.tube([Vector((x, -0.2, z)), Vector((x * 1.08, height * 0.5, z * 1.08)), top], [0.15 * tall, 0.12 * tall, 0.07 * tall],
                       10 if near else 5, LAYERS["bark_banana"], tile=0.8, v_tile=1.0)
            count = (11 if near else 8) if stem == 0 else (6 if near else 4)
            for i in range(count):
                a = i * GOLDEN + stem
                age = i / count
                out = Vector((math.cos(a), 0, math.sin(a)))
                foot = top - UP * age * 0.5 * tall
                rise = 1.35 - 1.3 * age + rng.uniform(-0.15, 0.15)
                dry = age > 0.82
                if dry:
                    rise = -0.9
                stalk = foot + (out * math.cos(rise) + UP * math.sin(rise)) * 0.45 * tall
                plant.tube([foot, stalk], [0.035 * tall, 0.02 * tall], 5 if near else 3, LAYERS["bark_banana"], TINTS["lime"], 0.3)
                frond(plant, rng, stalk, out, rise, rng.uniform(1.7, 2.3) * tall * scale, (0.2 if dry else 0.46) * tall * scale,
                      9 if near else 4, LAYERS["banana"], 0.16, 0.4 if dry else 1.2, TINTS["brown_leaf"] if dry else 0)
        if near:
            hang = Vector((0.35, 2.3 * scale - 0.35, 0.1))
            for i in range(26):
                a = i * GOLDEN
                plant.ball(hang + Vector((math.cos(a) * 0.1, -i * 0.018, math.sin(a) * 0.1)), 0.035, LAYERS["white"],
                           TINTS["lime"], 2.2, 0.5)
            plant.ball(hang - UP * 0.62, 0.08, LAYERS["white"], TINTS["maple_red"], 1.7, 0.6)
        plant.bake(4.0 * scale, 2.2, sway=0.55)
        return plant
    return build


def culm(plant, rng, foot, direction, height, radius, near, leaves=1.0):
    """One bamboo stem: jointed, bowing at the top, with leaf sprays up its upper half."""
    path = path_from(rng_for(rng.randrange(10000)), foot, direction, height, 8 if near else 4, 0.03, 0.15, -0.55)
    radii = [radius * (1 - 0.6 * (i / (len(path) - 1)) ** 2) for i in range(len(path))]
    plant.tube(path, radii, 7 if near else 4, LAYERS["bark_bamboo"], 0, 0.4, repeat_u=1, v_tile=0.38)
    top = path[-1]
    count = int((30 if near else 9) * leaves)
    for i in range(count):
        t = 0.45 + 0.55 * (i + rng.random()) / count
        p, d = along(path, t)
        a = i * GOLDEN
        out = Vector((math.cos(a), 0, math.sin(a)))
        reach = rng.uniform(0.2, 0.75) * (1.2 - t * 0.6)
        q = p + out * reach + UP * rng.uniform(0.0, 0.3)
        if near:
            plant.tube([p, p.lerp(q, 0.6) + UP * 0.1, q], [0.008, 0.005, 0.003], 3, LAYERS["bark_bamboo"], repeat_u=1, v_tile=0.3)
        face = (out * 0.5 + UP * 0.8 + rand_unit(rng) * 0.6).normalized()
        right = side_of(face)
        half = rng.uniform(0.32, 0.46) * (1.0 if near else 1.75)
        plant.card(q, right * half, face.cross(right) * half, LAYERS["bamboo"], Vector((foot.x, q.y - 1.0, foot.z)), 0, rng.random(), half * 0.5)
        plant.clumps.append((q, 0.35 if near else 1.1))
    return top


def bamboo(seed, stems, spread, height, radius):
    def build(level):
        rng = rng_for(seed)
        plant = Plant(level == 1)
        for i in range(stems):
            a = i * GOLDEN
            r = spread * math.sqrt((i + 0.5) / stems) if stems > 1 else 0.0
            foot = Vector((math.cos(a) * r, -0.15, math.sin(a) * r))
            lean = 0.16 * r / max(spread, 0.01)
            direction = Vector((math.cos(a) * lean + rng.uniform(-0.03, 0.03), 1, math.sin(a) * lean + rng.uniform(-0.03, 0.03)))
            if level == 1 and stems > 10 and i % 3 == 2:
                continue
            culm(plant, rng, foot, direction, height * rng.uniform(0.75, 1.1), radius * rng.uniform(0.8, 1.15), level == 0,
                 (1.0 if stems < 16 else 0.6) * (1.2 if level == 1 and stems > 10 else 1.0))
        plant.bake(height, spread + 1.2, shade=0.05, lowest=0.45, sway=1.0)
        return plant
    return build


PLANTS = {
    "coconut_a": coconut(111, 8.6, 2.6),
    "coconut_b": coconut(117, 6.6, 1.3),
    "betel": betel,
    "banana_a": banana(141, 1.0),
    "banana_b": banana(149, 0.78),
    "bamboo_clump_a": bamboo(151, 22, 0.9, 9.5, 0.048),
    "bamboo_clump_b": bamboo(157, 14, 0.65, 7.0, 0.035),
    "bamboo_stem": bamboo(163, 1, 0.0, 10.5, 0.06),
}
