"""Boulders, cliff pieces and river stones: broken, weathered icospheres."""
import math

from mathutils import Vector, noise

from nature_lib import UP, Plant, rng_for


def icosphere(steps):
    t = (1 + 5 ** 0.5) / 2
    verts = [Vector(v).normalized() for v in ((-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t),
                                              (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1))]
    faces = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
             (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(steps):
        cache, out = {}, []

        def middle(a, b):
            key = (min(a, b), max(a, b))
            if key not in cache:
                verts.append((verts[a] + verts[b]).normalized())
                cache[key] = len(verts) - 1
            return cache[key]
        for a, b, c in faces:
            ab, bc, ca = middle(a, b), middle(b, c), middle(c, a)
            out += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        faces = out
    return verts, faces


def stone(plant, seed, steps, size, centre, cuts, rough, moss, strata=0.0, turn=0.0):
    rng = rng_for(seed)
    verts, faces = icosphere(steps)
    planes = [(Vector((rng.gauss(0, 1), rng.gauss(0, 0.8), rng.gauss(0, 1))).normalized(), rng.uniform(0.55, 0.85)) for _ in range(cuts)]
    offset = Vector((rng.uniform(0, 90), rng.uniform(0, 90), rng.uniform(0, 90)))
    points, shades = [], []
    for v in verts:
        p = v.copy()
        for n, d in planes:
            over = p.dot(n) - d
            if over > 0:
                p -= n * over * 0.93
        big = noise.fractal(v * 1.4 + offset, 1.0, 2.0, 4)
        fine = noise.fractal(v * 5.0 + offset, 0.9, 2.1, 4)
        crack = max(0.0, 1.0 - abs(noise.noise(v * 2.7 + offset * 2)) * 7.0)
        p *= 1 + rough * (big * 0.9 + fine * 0.28) - rough * crack * 0.25
        if strata:
            layer = p.y * size.y * 1.5 + noise.noise(p * 1.9 + offset) * 2.0
            p.x *= 1 + strata * math.copysign(abs(math.sin(layer * math.pi)) ** 0.3, math.sin(layer * math.pi))
            p.z *= 1 + strata * math.copysign(abs(math.sin(layer * math.pi)) ** 0.3, math.sin(layer * math.pi))
        q = Vector((p.x * size.x, p.y * size.y, p.z * size.z))
        q = Vector((q.x * math.cos(turn) - q.z * math.sin(turn), q.y, q.x * math.sin(turn) + q.z * math.cos(turn)))
        points.append(q + centre)
        shades.append(max(0.3, min(1.0, 1.0 - crack * 0.45 + big * 0.25)))
    add_smooth(plant.bark, points, faces, shades, moss)


def add_smooth(surface, points, faces, shades, moss, limit=math.cos(math.radians(38))):
    """Smooth where the stone is round, sharp along its broken edges."""
    normals = []
    for a, b, c in faces:
        n = (points[b] - points[a]).cross(points[c] - points[a])
        normals.append(n)
    around = {}
    for i, face in enumerate(faces):
        for v in face:
            around.setdefault(v, []).append(i)
    made = {}
    for i, face in enumerate(faces):
        own = normals[i].normalized()
        ids = []
        for v in face:
            total = Vector((0, 0, 0))
            for j in around[v]:
                if normals[j].normalized().dot(own) > limit:
                    total += normals[j]
            total.normalize()
            key = (v, round(total.x, 2), round(total.y, 2), round(total.z, 2))
            if key not in made:
                made[key] = surface.vertex(points[v], total, (0, 0), 0, shade=shades[v])
                p = points[v]
                surface.col[made[key]][0] *= min(1.0, 0.45 + max(0.0, p.y) * 0.9)
                surface.col[made[key]][1] = moss
            ids.append(made[key])
        surface.tri(*ids)


def boulder(seed, size, moss, cuts=14, rough=0.2, sink=0.45):
    def build(level):
        plant = Plant(level == 1, "rock", "rock")
        stone(plant, seed, 4 if level == 0 else 2, Vector(size), Vector((0, size[1] * sink, 0)), cuts, rough, moss)
        return plant
    return build


def cliff(seed, pieces):
    def build(level):
        plant = Plant(level == 1, "rock", "rock")
        for i, (centre, size, turn) in enumerate(pieces):
            stone(plant, seed + i, 4 if level == 0 else 2, Vector(size), Vector(centre), 18, 0.17, 0.55,
                  0.035, turn)
        return plant
    return build


def river_stones(level):
    plant = Plant(level == 1, "rock", "rock")
    rng = rng_for(191)
    for i in range(16):
        a = i * 2.39996
        r = 1.3 * math.sqrt((i + 0.5) / 16)
        size = rng.uniform(0.1, 0.34) * (1.2 - r * 0.4)
        stone(plant, 200 + i, 2 if level == 0 else 1, Vector((size * rng.uniform(0.9, 1.5), size * 0.55, size)),
              Vector((math.cos(a) * r, size * 0.15, math.sin(a) * r)), 3, 0.08, 0.1, turn=rng.random() * 6.3)
    return plant


PLANTS = {
    "boulder_a": boulder(171, (1.5, 1.15, 1.25), 0.45),
    "boulder_b": boulder(173, (0.8, 0.75, 0.9), 0.2, 12),
    "boulder_c": boulder(179, (2.4, 1.1, 1.8), 1.0, 16, 0.16, 0.35),
    "boulder_d": boulder(181, (0.45, 0.38, 0.55), 0.6, 9),
    "cliff_a": cliff(183, [((0, 2.6, 0), (4.0, 3.6, 2.0), 0.0), ((3.3, 1.5, 0.4), (2.2, 2.4, 1.6), 0.5), ((-3.4, 1.1, 0.5), (2.0, 1.9, 1.7), -0.4)]),
    "cliff_b": cliff(187, [((0, 4.0, 0), (2.8, 5.2, 2.1), 0.2), ((2.4, 2.0, 0.7), (1.9, 3.0, 1.6), -0.5), ((-2.2, 1.2, 0.9), (1.6, 1.8, 1.4), 0.8)]),
    "river_stones": river_stones,
}
