"""The branching trees. A tree is first grown as a skeleton of limbs and leaf clumps,
then meshed once in full detail and once lighter, so both levels keep the same shape."""
import math

from mathutils import Vector

from nature_lib import LAYERS, TAU, TINTS, UP, Plant, along, path_from, rand_unit, rng_for, side_of, turned

GOLDEN = 2.39996


class Tree:
    def __init__(self, seed, bark, tile=1.2):
        self.rng = rng_for(seed)
        self.seed = seed
        self.bark = LAYERS[bark]
        self.tile = tile
        self.bark_tint = 0
        self.limbs = []   # (depth, path, radii, extras)
        self.clumps = []  # (centre, size, layer, tint, face, roll, rand)
        self.crown = Vector((0, 4, 0))

    def limb(self, depth, path, r0, r1, curve=1.0, **extras):
        n = len(path) - 1
        radii = [r1 + (r0 - r1) * (1 - i / n) ** curve for i in range(n + 1)]
        self.limbs.append((depth, path, radii, extras))
        return path, radii

    def branches(self, depth, parent, count, length, angle, lift, end_lift=None, ratio=0.6, first=0.25, last=1.0,
                 steps=5, wiggle=0.25, flat=0.0, tip=0.012):
        """Children spiralling round a parent limb. `flat` squeezes their direction towards the horizon."""
        rng = self.rng
        path, radii = parent
        turn = rng.random() * TAU
        out = []
        for i in range(count):
            t = first + (last - first) * (i + rng.uniform(0.2, 0.8)) / count
            p, d = along(path, t)
            direction = turned(d, rng.uniform(*angle), turn + i * GOLDEN)
            direction.y *= 1 - flat
            r = radii[min(len(radii) - 1, int(t * (len(radii) - 1)))] * ratio
            child = path_from(rng, p, direction, rng.uniform(*length) * (1.1 - 0.3 * t), steps, wiggle, lift, end_lift)
            out.append(self.limb(depth, child, r, tip, 0.8))
        # The parent carries on as its own thinnest child.
        return out

    def clump(self, centre, size, layers, tint=0, up=0.6, chaos=0.7):
        rng = self.rng
        pick = rng.random() * sum(w for _, w in layers)
        for name, weight in layers:
            pick -= weight
            if pick <= 0:
                break
        face = ((centre - self.crown).normalized() * 0.6 + UP * up + rand_unit(rng) * chaos).normalized()
        self.clumps.append((centre, size * rng.uniform(0.8, 1.2), LAYERS[name], tint, face, rng.random() * TAU, rng.random()))

    def dress(self, limb, count, first, size, layers, scatter=0.12, **kw):
        """Leaf clumps along a limb, the last one on its tip."""
        rng = self.rng
        path = limb[0]
        for i in range(count):
            t = 1.0 if i == count - 1 else first + (1 - first) * (i + rng.random() * 0.8) / count
            p, _ = along(path, t)
            self.clump(p + rand_unit(rng) * scatter * rng.random() + UP * scatter * 0.3, size, layers, **kw)

    def mesh(self, level, sides=(16, 8, 5, 3), mid_every=4, mid_grow=1.85, mid_depth=2, lumps=0.0, twist=0.0, flare=0.5,
             bulge=0.35, shade=0.075, sway=1.0, lowest=0.34, mid_sides=(8, 4, 3, 3)):
        plant = Plant(merged=level == 1)
        for depth, path, radii, extras in self.limbs:
            if level == 1 and depth > mid_depth:
                continue
            n = (sides if level == 0 else mid_sides)[min(depth, 3)]
            points, rad = path, radii
            if level == 1 and len(path) > 3:
                points = path[:-1:2] + [path[-1]]
                rad = radii[:-1:2] + [radii[-1]]
            knot = lumps * (1.0 if depth == 0 else 0.5 if depth == 1 else 0.0)
            plant.tube(points, rad, n, extras.get("layer", self.bark), self.bark_tint, self.tile, knot,
                       twist if depth == 0 else 0.0, flare if depth == 0 else 0.0, self.seed + depth, v_tile=extras.get("v_tile", self.tile))
        extent = [0.0, 0.0]
        for centre, size, layer, tint, face, roll, rand in self.clumps:
            extent = [max(extent[0], centre.y + size * 0.4), max(extent[1], math.hypot(centre.x, centre.z) + size * 0.4)]
            plant.clumps.append((centre, size * size * 4))
        every = 1 if level == 0 else mid_every
        for i, (centre, size, layer, tint, face, roll, rand) in enumerate(self.clumps):
            if i % every:
                continue
            half = size * 0.5 * (1.0 if level == 0 else mid_grow)
            right = side_of(face)
            up = face.cross(right)
            right, up = right * math.cos(roll) + up * math.sin(roll), up * math.cos(roll) - right * math.sin(roll)
            plant.card(centre, right * half, up * half, layer, self.crown, tint, rand, bulge * half * 2)
        for _, path, _, _ in self.limbs:
            for p in path:
                extent = [max(extent[0], p.y), max(extent[1], math.hypot(p.x, p.z))]
        plant.bake(extent[0], extent[1], shade, lowest, sway)
        return plant


BLOSSOM = (("sakura_a", 0.52), ("sakura_b", 0.38), ("sakura_bud", 0.10))


def sakura(seed, height, trunk_r, fork, limbs, reach, per_limb, per_branch, clump, lean=0.15, lumps=0.0):
    """Short trunk, wide spreading limbs, blossom in clouds along the twigs."""
    t = Tree(seed, "bark_sakura", 1.1)
    rng = t.rng
    trunk = path_from(rng, Vector((0, -0.3, 0)), Vector((lean, 1, lean * 0.4)), fork + 0.3, 8, 0.18, 0.3)
    base = t.limb(0, trunk, trunk_r, trunk_r * 0.72, 0.6)
    top = trunk[-1]
    t.crown = Vector((top.x, fork + (height - fork) * 0.25, top.z))
    turn = rng.random() * TAU
    rise = height - fork
    main = []
    for i in range(limbs):
        a = turn + i * TAU / limbs + rng.uniform(-0.3, 0.3)
        leader = i == 0
        tilt = 0.22 if leader else rng.uniform(0.75, 1.15)
        d = Vector((math.cos(a) * math.sin(tilt), math.cos(tilt), math.sin(a) * math.sin(tilt)))
        length = rise * 0.95 if leader else reach * rng.uniform(0.88, 1.08)
        start = along(trunk, rng.uniform(0.86, 1.0))[0]
        path = path_from(rng, start, d, length, 7, 0.30, 0.55, -0.45)
        main.append(t.limb(1, path, trunk_r * (0.5 if leader else 0.56), 0.03, 0.85))
    for limb in main:
        secondary = t.branches(2, limb, per_limb, (reach * 0.32, reach * 0.55), (0.7, 1.25), 0.35, -0.1,
                               0.55, 0.22, 0.98, 5, 0.35, flat=0.25)
        t.dress(limb, 9, 0.35, clump, BLOSSOM, 0.25)
        for branch in secondary:
            twigs = t.branches(3, branch, per_branch, (reach * 0.12, reach * 0.24), (0.6, 1.3), 0.25, -0.2,
                               0.5, 0.2, 0.95, 3, 0.35)
            t.dress(branch, 6, 0.3, clump, BLOSSOM, 0.22, chaos=1.0)
            for twig in twigs:
                t.dress(twig, 4, 0.3, clump * 0.92, BLOSSOM, 0.16, chaos=1.1)
    return t


def weeping(seed):
    """Limbs rise and bow, then thin strands of blossom hang almost to the ground."""
    t = Tree(seed, "bark_sakura", 1.1)
    rng = t.rng
    trunk = path_from(rng, Vector((0, -0.3, 0)), Vector((0.12, 1, 0.05)), 3.1, 8, 0.2, 0.3)
    t.limb(0, trunk, 0.34, 0.24, 0.6)
    top = trunk[-1]
    t.crown = Vector((top.x, 3.8, top.z))
    for i in range(6):
        a = i * TAU / 6 + rng.uniform(-0.3, 0.3)
        tilt = 0.15 if i == 0 else rng.uniform(0.55, 0.95)
        d = Vector((math.cos(a) * math.sin(tilt), math.cos(tilt), math.sin(a) * math.sin(tilt)))
        path = path_from(rng, along(trunk, rng.uniform(0.85, 1.0))[0], d, rng.uniform(2.6, 3.4), 7, 0.25, 0.4, -1.1)
        limb = t.limb(1, path, 0.17, 0.025)
        arms = t.branches(2, limb, 4, (0.8, 1.6), (0.6, 1.2), 0.3, -0.8, 0.5, 0.25, 0.95, 4, 0.3)
        for carrier in [limb] + arms:
            t.dress(carrier, 7, 0.25, 0.55, BLOSSOM, 0.2)
            for _ in range(5):
                start = along(carrier[0], rng.uniform(0.3, 1.0))[0]
                drop = min(start.y - 0.7, rng.uniform(1.4, 3.3))
                if drop < 0.5:
                    continue
                out = Vector((start.x - top.x, 0, start.z - top.z)).normalized()
                strand = path_from(rng, start, out * 0.45 + UP * 0.1, drop * 1.12, 6, 0.10, -1.2, -3.0)
                t.limb(3, strand, 0.013, 0.004)
                for k in range(int(drop * 4.6)):
                    p = along(strand, 0.12 + 0.88 * (k + rng.random()) / int(drop * 4.6))[0]
                    t.clump(p + rand_unit(rng) * 0.05, 0.36, BLOSSOM, up=0.05, chaos=0.5)
    return t


def broad(seed, height, trunk_r, fork, limbs, reach, layers, clump, per_limb=5, per_branch=4, bark="bark_brown",
          tint=0, tilt=(0.5, 1.15), flat=0.15, up=0.6, chaos=0.7):
    """A dome of leaves: mango, and with flat layered limbs the maple."""
    t = Tree(seed, bark, 1.2)
    rng = t.rng
    trunk = path_from(rng, Vector((0, -0.3, 0)), Vector((rng.uniform(-0.12, 0.12), 1, rng.uniform(-0.12, 0.12))), fork + 0.3, 6, 0.15, 0.3)
    t.limb(0, trunk, trunk_r, trunk_r * 0.7, 0.6)
    t.crown = Vector((0, fork + (height - fork) * 0.3, 0))
    turn = rng.random() * TAU
    for i in range(limbs):
        a = turn + i * TAU / limbs + rng.uniform(-0.3, 0.3)
        lean = 0.1 if i == 0 else rng.uniform(*tilt)
        d = Vector((math.cos(a) * math.sin(lean), math.cos(lean), math.sin(a) * math.sin(lean)))
        length = (height - fork) * 0.85 if i == 0 else reach * rng.uniform(0.85, 1.1)
        path = path_from(rng, along(trunk, rng.uniform(0.75, 1.0))[0], d, length, 6, 0.3, 0.45, -0.2)
        limb = t.limb(1, path, trunk_r * 0.5, 0.025)
        for branch in t.branches(2, limb, per_limb, (reach * 0.3, reach * 0.55), (0.6, 1.2), 0.3, -0.1, 0.55, 0.2, 0.98, 4, 0.3, flat):
            t.dress(branch, 4, 0.4, clump, layers, 0.2, tint=tint, up=up, chaos=chaos)
            for twig in t.branches(3, branch, per_branch, (reach * 0.1, reach * 0.22), (0.6, 1.2), 0.2, -0.1, 0.5, 0.2, 0.95, 2, 0.3, flat):
                t.dress(twig, 2, 0.5, clump, layers, 0.1, tint=tint, up=up, chaos=chaos)
        t.dress(limb, 6, 0.45, clump, layers, 0.25, tint=tint, up=up, chaos=chaos)
    return t


def banyan(seed):
    """Several grown-together stems, very long level limbs and roots that hang down to the ground."""
    t = Tree(seed, "bark_brown", 1.6)
    rng = t.rng
    for i in range(6):
        a = i * TAU / 6
        foot = Vector((math.cos(a) * 0.85, -0.3, math.sin(a) * 0.85))
        path = path_from(rng, foot, Vector((-math.cos(a) * 0.22, 1, -math.sin(a) * 0.22)), 4.2, 7, 0.22, 0.3)
        t.limb(0, path, rng.uniform(0.38, 0.55), 0.3, 0.6)
    t.crown = Vector((0, 4.0, 0))
    layers = (("broad", 0.6), ("leaf_big", 0.4))
    for i in range(9):
        a = i * TAU / 9 + rng.uniform(-0.25, 0.25)
        tilt = 0.2 if i % 4 == 0 else rng.uniform(1.0, 1.4)
        d = Vector((math.cos(a) * math.sin(tilt), math.cos(tilt), math.sin(a) * math.sin(tilt)))
        path = path_from(rng, Vector((math.cos(a) * 0.3, rng.uniform(2.8, 4.0), math.sin(a) * 0.3)), d,
                         4.0 if i % 4 == 0 else rng.uniform(5.6, 7.2), 9, 0.25, 0.35, -0.15)
        limb = t.limb(1, path, 0.3, 0.04)
        for branch in t.branches(2, limb, 6, (1.3, 2.6), (0.6, 1.2), 0.4, -0.05, 0.55, 0.2, 0.98, 4, 0.3, 0.2):
            t.dress(branch, 6, 0.3, 1.05, layers, 0.35)
            for twig in t.branches(3, branch, 2, (0.5, 0.9), (0.6, 1.2), 0.2, -0.1, 0.5, 0.3, 0.9, 2, 0.3):
                t.dress(twig, 3, 0.4, 0.95, layers, 0.2)
        t.dress(limb, 8, 0.45, 0.9, layers, 0.3)
        for _ in range(4):
            p = along(path, rng.uniform(0.3, 0.8))[0]
            thick = rng.random() < 0.22
            length = p.y + 0.2 if thick else rng.uniform(1.0, p.y * 0.9)
            root = path_from(rng, p, -UP, length, 6, 0.10 if thick else 0.18, -0.6)
            t.limb(1 if thick else 2, root, 0.11 if thick else 0.025, 0.09 if thick else 0.006)
    return t


def pine_cloud(seed):
    """A bent trunk whose level limbs end in flat cushions of needles."""
    t = Tree(seed, "bark_pine", 1.0)
    rng = t.rng
    trunk = [Vector(p) for p in ((0, -0.3, 0), (0.05, 0.7, 0), (0.45, 1.5, 0.12), (0.62, 2.4, 0.1), (0.3, 3.2, -0.1),
                                 (-0.05, 3.9, -0.12), (0.1, 4.6, 0), (0.28, 5.2, 0.05))]
    t.limb(0, trunk, 0.27, 0.07, 0.8)
    t.crown = Vector((0.2, 2.5, 0))
    pads = [(0.30, 0.4, 2.3, 1.05), (0.40, 3.3, 2.0, 0.95), (0.55, 1.7, 1.9, 0.85), (0.66, 5.0, 1.7, 0.8),
            (0.78, 2.6, 1.4, 0.7), (0.86, 0.3, 1.2, 0.65), (1.0, 0.0, 0.0, 0.95)]
    for at, turn, reach, radius in pads:
        p = along(trunk, at)[0]
        centre = p + Vector((math.cos(turn), 0, math.sin(turn))) * reach
        if reach:
            path = [p, p.lerp(centre, 0.35) - UP * 0.1, p.lerp(centre, 0.7) - UP * 0.12, centre]
            t.limb(1, path, 0.09, 0.02)
        for i in range(int(radius * radius * 62)):
            r = math.sqrt(rng.random()) * radius
            a = rng.random() * TAU
            q = centre + Vector((math.cos(a) * r, (1 - (r / radius) ** 2) * radius * 0.42 + rng.uniform(-0.1, 0.12), math.sin(a) * r))
            t.clump(q, 0.46, (("pine", 1),), up=1.6, chaos=0.35)
            if i % 7 == 0:
                t.limb(2, [centre - UP * 0.05, centre.lerp(q, 0.6), q], 0.02, 0.006)
    return t


def conifer(seed, height, trunk_r, start, spread, tiers, per_tier, bark, card, clump, droop, taper=0.9, rise=0.1):
    """A straight trunk with whorls of branches: forest pine and cedar."""
    t = Tree(seed, bark, 1.2)
    rng = t.rng
    trunk = path_from(rng, Vector((0, -0.3, 0)), UP, height + 0.3, 10, 0.05, 0.4)
    t.limb(0, trunk, trunk_r, 0.02, 0.9)
    t.crown = Vector((0, height * 0.55, 0))
    for i in range(tiers):
        f = i / tiers
        y = start + (height - start - 0.5) * f + rng.uniform(-0.2, 0.2)
        p = along(trunk, (y + 0.3) / (height + 0.3))[0]
        reach = spread * (1 - f) ** taper + 0.45
        turn = rng.random() * TAU
        for k in range(per_tier):
            a = turn + k * TAU / per_tier + rng.uniform(-0.35, 0.35)
            d = Vector((math.cos(a), rise + f * 0.6, math.sin(a)))
            path = path_from(rng, p + UP * rng.uniform(-0.2, 0.2), d, reach * rng.uniform(0.75, 1.1), 4, 0.15, -droop, droop * 0.4)
            limb = t.limb(1 if reach > spread * 0.5 else 2, path, 0.012 + reach * 0.018, 0.006)
            count = max(3, int(reach * 4.6))
            for j in range(count):
                q = along(path, 0.2 + 0.8 * (j + 0.5) / count)[0]
                across = side_of(d) * rng.uniform(-0.3, 0.3) * reach * 0.5
                t.clump(q + across, clump * (1 - 0.3 * f), ((card, 1),), up=1.2, chaos=0.45)
    for i in range(9):
        t.clump(trunk[-1] - UP * i * 0.17, clump * (0.45 + i * 0.05), ((card, 1),), up=0.2, chaos=0.9)
    return t


def dead(seed, height, trunk_r, limbs, twist_amount=0.5):
    """Bare, crooked and broken: for the foggy forest."""
    t = Tree(seed, "bark_brown", 1.0)
    rng = t.rng
    t.bark_tint = TINTS["dead_wood"]
    trunk = path_from(rng, Vector((0, -0.3, 0)), Vector((rng.uniform(-0.3, 0.3), 1, rng.uniform(-0.3, 0.3))), height * 0.75, 9, twist_amount * 0.45, 1.0)
    t.limb(0, trunk, trunk_r, trunk_r * 0.3, 0.7)
    t.crown = Vector((0, height * 0.55, 0))
    for i in range(limbs):
        a = i * GOLDEN + rng.uniform(-0.4, 0.4)
        at = 0.35 + 0.65 * (i + 0.5) / limbs
        p = along(trunk, at)[0]
        tilt = rng.uniform(0.5, 1.4)
        d = Vector((math.cos(a) * math.sin(tilt), math.cos(tilt), math.sin(a) * math.sin(tilt)))
        path = path_from(rng, p, d, rng.uniform(0.3, 0.6) * height * (1.1 - at * 0.5), 7, 0.6, 0.5, -0.35)
        limb = t.limb(1, path, trunk_r * 0.55 * (1.2 - at), 0.012)
        for branch in t.branches(2, limb, 4, (0.4, height * 0.2), (0.7, 1.4), 0.2, -0.3, 0.6, 0.2, 0.95, 4, 0.6):
            t.branches(3, branch, 3, (0.2, 0.6), (0.6, 1.3), 0.0, -0.5, 0.6, 0.2, 0.95, 3, 0.55, tip=0.004)
    t.clumps = []
    return t


def thorn(seed):
    """A tangle of thin arching canes with spikes."""
    t = Tree(seed, "bark_brown", 0.8)
    rng = t.rng
    t.bark_tint = TINTS["dead_wood"]
    t.crown = Vector((0, 0.5, 0))
    for i in range(16):
        a = i * GOLDEN
        d = Vector((math.cos(a) * 0.8, rng.uniform(0.5, 1.6), math.sin(a) * 0.8))
        path = path_from(rng, Vector((math.cos(a) * 0.15, -0.05, math.sin(a) * 0.15)), d, rng.uniform(1.0, 1.9), 7, 0.45, -0.2, -1.6)
        cane = t.limb(1 if i < 8 else 2, path, 0.026, 0.005)
        t.branches(3, cane, 5, (0.12, 0.45), (0.8, 1.5), -0.2, None, 0.6, 0.15, 0.95, 2, 0.5, tip=0.001)
        for k in range(8):
            p, direction = along(path, 0.1 + 0.11 * k)
            t.limb(3, [p, p + turned(direction, 1.4, k * GOLDEN) * 0.07], 0.01, 0.001)
    return t


# id -> (builder, mesh settings)
TREES = {
    "sakura_old": (lambda: sakura(101, 8.6, 0.62, 2.0, 6, 5.4, 6, 5, 0.70, 0.1, 0.22),
                   {"lumps": 0.22, "twist": 0.9, "flare": 0.85, "sides": (20, 8, 4, 3), "shade": 0.06, "mid_every": 7, "mid_grow": 2.2}),
    "sakura_mid": (lambda: sakura(203, 6.4, 0.3, 1.8, 6, 3.7, 5, 5, 0.66, 0.18),
                   {"lumps": 0.10, "twist": 0.5, "sides": (14, 8, 4, 3), "mid_every": 4}),
    "sakura_young": (lambda: sakura(307, 4.4, 0.13, 1.5, 5, 2.2, 4, 4, 0.50, 0.08),
                     {"sides": (9, 6, 4, 3), "flare": 0.3, "mid_every": 3, "mid_grow": 1.65, "mid_sides": (6, 4, 3, 3)}),
    "sakura_weep": (lambda: weeping(411), {"lumps": 0.15, "twist": 0.7, "flare": 0.7, "sides": (14, 7, 4, 3), "mid_depth": 1,
                                          "mid_every": 6, "mid_grow": 2.0}),
    "mango_a": (lambda: broad(511, 8.0, 0.36, 2.2, 6, 3.4, (("mango", 0.8), ("broad", 0.2)), 0.85, 6, 3), {"mid_every": 5, "mid_grow": 2.0}),
    "mango_b": (lambda: broad(523, 6.4, 0.27, 1.7, 5, 2.8, (("mango", 0.8), ("broad", 0.2)), 0.8, 6, 3), {"mid_every": 5, "mid_grow": 2.0}),
    "maple_green": (lambda: broad(601, 5.2, 0.19, 1.2, 5, 2.7, (("maple", 1),), 0.66, 6, 3, "bark_sakura", TINTS["maple_green"],
                                  (0.6, 1.3), 0.55, 1.4, 0.35), {"lumps": 0.1, "sides": (10, 7, 4, 3), "mid_every": 6, "mid_grow": 2.1}),
    "maple_red": (lambda: broad(617, 4.6, 0.17, 1.0, 5, 2.5, (("maple", 1),), 0.62, 6, 3, "bark_sakura", TINTS["maple_red"],
                                (0.6, 1.3), 0.55, 1.4, 0.35), {"lumps": 0.1, "sides": (10, 7, 4, 3), "mid_every": 6, "mid_grow": 2.1}),
    "banyan": (lambda: banyan(701), {"sides": (12, 8, 4, 3), "flare": 1.0, "lumps": 0.2, "mid_every": 7, "mid_grow": 2.3,
                                     "mid_depth": 1, "shade": 0.035, "sway": 0.5, "mid_sides": (7, 4, 3, 3)}),
    "pine_cloud": (lambda: pine_cloud(801), {"lumps": 0.12, "twist": 0.6, "sides": (14, 8, 4, 3), "shade": 0.05, "sway": 0.6,
                                             "mid_every": 4, "mid_grow": 1.9, "mid_depth": 1}),
    "pine_forest": (lambda: conifer(821, 11.0, 0.24, 4.2, 2.6, 9, 5, "bark_pine", "pine", 0.85, 0.35), {"mid_every": 4, "mid_depth": 1, "shade": 0.05}),
    "cedar": (lambda: conifer(901, 14.0, 0.38, 2.6, 2.7, 20, 6, "bark_cedar", "cedar", 0.95, 0.7, 0.75, -0.05),
              {"sides": (14, 4, 3, 3), "flare": 0.8, "mid_every": 5, "mid_grow": 2.1, "mid_depth": 0, "shade": 0.045, "sway": 0.6}),
    "dead_a": (lambda: dead(911, 6.5, 0.34, 7), {"lumps": 0.25, "twist": 1.2, "flare": 0.9, "mid_depth": 2, "sides": (14, 8, 5, 3)}),
    "dead_b": (lambda: dead(929, 8.5, 0.28, 8, 0.35), {"lumps": 0.2, "twist": 0.8, "sides": (12, 8, 5, 3)}),
    "dead_c": (lambda: dead(937, 4.5, 0.4, 5, 0.9), {"lumps": 0.35, "twist": 1.6, "flare": 1.0, "sides": (16, 8, 5, 3)}),
    "thorn": (lambda: thorn(951), {"sides": (5, 4, 3, 3), "flare": 0.0, "mid_depth": 2, "mid_sides": (3, 3, 3, 3)}),
}
