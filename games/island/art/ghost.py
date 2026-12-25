"""The two ghosts, made from the game's own woman so that they walk with her skeleton: a gaunt face with sunken eyes
and a mouth that opens too wide, long thin fingers, strands of wet hair that fall over the real surface of the head, and
torn cloth. The onryo of the school wears a long white robe; the Nishi of the mansion an old white sari with a red
border, drawn over her head.

blender -b --factory-startup -P art/ghost.py
"""
import math
import os
import random

import bpy
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
SOURCE = os.path.join(HERE, "..", "characters", "models", "human_f.glb")
OUT = os.path.join(HERE, "..", "activities", "horror_models")
KEEP = ["BODY_head", "BODY_arms", "BODY_hands", "BODY_feet", "BODY_legs"]
FINGERS = ["Thumb", "Index", "Middle", "Ring", "Little"]
LONGER = 0.6                    # fingers grow by this share
# Blender axes: z is up, -y is the front, +x is her left.
EYES = [Vector((0.029, -0.066, 1.660)), Vector((-0.029, -0.066, 1.660))]
MOUTH = Vector((0.0, -0.085, 1.592))
# The levels for further off, by name suffix: share of the skin's faces; share, width and point step of the hair; cloth detail.
# Far hair is a few broad strands, because hundreds of thin ones shimmer at a distance.
LEVELS = {"": (1.0, 1.0, 1.0, 1, 1.0), "_mid": (0.3, 0.25, 3.0, 2, 0.5), "_far": (0.08, 0.07, 8.0, 4, 0.25)}


def smooth(low, high, x):
    t = min(max((x - low) / (high - low), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def near(point, centre, size):
    """1 at `centre`, 0 from `size` away; `size` may differ along the axes."""
    off = point - centre
    d = math.sqrt(sum((off[i] / size[i]) ** 2 for i in range(3)))
    return 1.0 - smooth(0.0, 1.0, d)


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SOURCE)
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for obj in list(bpy.data.objects):
        if obj.type == "MESH" and obj.name not in KEEP:
            bpy.data.objects.remove(obj)
    bones = {b.name: rig.matrix_world @ b.head_local for b in rig.data.bones}
    return rig, bones


def material(name):
    found = bpy.data.materials.get(name)
    if found is None:
        found = bpy.data.materials.new(name)
    return found


# ---------------------------------------------------------------- face, body, hands
def weights_of(obj, vertex):
    return {obj.vertex_groups[g.group].name: g.weight for g in vertex.groups}


def move_all(obj, moves):
    """Adds a move to the vertex in every shape key, so that the shapes keep working."""
    keys = obj.data.shape_keys
    for index, offset in moves.items():
        if keys:
            for block in keys.key_blocks:
                block.data[index].co += offset
        obj.data.vertices[index].co += offset


def drop_faces(obj, names):
    import bmesh
    slots = [i for i, m in enumerate(obj.data.materials) if m.name in names]
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    bmesh.ops.delete(mesh, geom=[f for f in mesh.faces if f.material_index in slots], context="FACES")
    mesh.to_mesh(obj.data)
    mesh.free()


def gaunt_head(obj):
    drop_faces(obj, ["BROW", "LASH"])
    mesh = obj.data
    mesh.calc_loop_triangles()
    eye_slot = [i for i, m in enumerate(mesh.materials) if m.name == "EYE"]
    eyeball = {v for p in mesh.polygons if p.material_index in eye_slot for v in p.vertices}
    normals = [v.normal.copy() for v in mesh.vertices]
    moves = {}
    for v in mesh.vertices:
        p = v.co.copy()
        push = Vector()
        for eye in EYES:
            if v.index in eyeball:
                if (p - eye).length < 0.03:
                    push.y += 0.006                                 # the eyes lie deep
            else:
                push.y += 0.011 * near(p, eye + Vector((0, -0.01, -0.002)), (0.03, 0.04, 0.024))
                push.y -= 0.004 * near(p, eye + Vector((0, -0.012, 0.022)), (0.032, 0.04, 0.012))   # the brow bone
        if v.index not in eyeball:
            for side in (-1.0, 1.0):
                cheek = near(p, Vector((0.047 * side, -0.065, 1.612)), (0.034, 0.05, 0.032))
                temple = near(p, Vector((0.072 * side, -0.035, 1.675)), (0.03, 0.04, 0.035))
                push -= normals[v.index] * (0.011 * cheek + 0.006 * temple)
            chin = (1.0 - smooth(1.555, 1.600, p.z)) * smooth(1.50, 1.54, p.z) * smooth(0.02, 0.05, -p.y)
            push.z -= 0.012 * chin
        neck = smooth(1.43, 1.49, p.z) * (1.0 - smooth(1.53, 1.575, p.z))
        push.x -= p.x * 0.2 * neck
        push.y -= (p.y - 0.02) * 0.2 * neck
        if push.length > 1e-5:
            moves[v.index] = push
    move_all(obj, moves)
    wide_mouth(obj)


def wide_mouth(obj):
    """One shape, "scream": the jaw falls far further than a jaw can."""
    keys = obj.data.shape_keys.key_blocks
    base = [k.co.copy() for k in keys["Basis"].data]
    jaw = [keys["jawOpen"].data[i].co - keys["Basis"].data[i].co for i in range(len(base))]
    wide = [keys["mouthFunnel"].data[i].co - keys["Basis"].data[i].co for i in range(len(base))]
    most = max(d.length for d in jaw)
    for block in reversed(list(keys)[1:]):
        obj.shape_key_remove(block)
    scream = obj.shape_key_add(name="scream", from_mix=False)
    for i, co in enumerate(base):
        share = jaw[i].length / most
        stretch = Vector((0.0, 0.004, -0.030)) * smooth(0.25, 0.9, share)
        gape = Vector((co.x * 0.45 * smooth(0.02, 0.4, share), 0.0, 0.0))       # and wider than it can
        scream.data[i].co = co + jaw[i] * 2.3 + wide[i] * 0.4 + stretch + gape


def thin_limbs(obj, bones, chains, by):
    """Draws the limb in towards its bones."""
    moves = {}
    for v in obj.data.vertices:
        best = None
        for chain in chains:
            for a, b in zip(chain, chain[1:]):
                p, q = bones[a], bones[b]
                t = min(max((v.co - p).dot(q - p) / (q - p).length_squared, 0.0), 1.0)
                foot = p.lerp(q, t)
                if best is None or (v.co - foot).length < (v.co - best[0]).length:
                    best = (foot, t)
        joint = abs(best[1] - 0.5) * 2.0                              # knuckles, elbows and knees stay thick
        moves[v.index] = (best[0] - v.co) * by * (1.0 - 0.6 * joint ** 4)
    move_all(obj, moves)


def long_fingers(obj, bones):
    moves = {}
    for v in obj.data.vertices:
        weights = weights_of(obj, v)
        for side in ("Left", "Right"):
            for finger in FINGERS:
                names = [n for n in weights if n.startswith(side + finger) and "Metacarpal" not in n]
                share = sum(weights[n] for n in names)
                if share < 0.05:
                    continue
                root = bones[side + finger + "Proximal"]
                along = (bones[side + finger + "Distal"] - root).normalized()
                s = (v.co - root).dot(along)
                if s <= 0.0:
                    continue
                across = v.co - root - along * s
                stretch = LONGER * (0.6 if finger == "Thumb" else 1.0)
                moves[v.index] = moves.get(v.index, Vector()) + (along * s * stretch - across * 0.24) * min(share, 1.0)
    move_all(obj, moves)


def use_colour(mesh, name):
    at = mesh.color_attributes.find(name)
    mesh.color_attributes.active_color_index = at
    mesh.color_attributes.render_color_index = at


def paint_skin(obj):
    """Vertex colour for the shader: red around the eyes, green on lips and inside the mouth, blue on finger tips."""
    mesh = obj.data
    jaw_region = {}
    if mesh.shape_keys:
        keys = mesh.shape_keys.key_blocks
        for i in range(len(mesh.vertices)):
            jaw_region[i] = (keys["scream"].data[i].co - keys["Basis"].data[i].co).length
    for old in list(mesh.color_attributes.keys()):
        mesh.color_attributes.remove(mesh.color_attributes[old])
    colour = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for v in mesh.vertices:
        p = v.co
        eyes = max(max(near(p, e + Vector((0, -0.01, -0.006)), (0.030, 0.05, 0.030)) for e in EYES),
                   0.7 * max(near(p, e + Vector((0, -0.012, -0.022)), (0.028, 0.05, 0.016)) for e in EYES))
        lips = near(p, MOUTH, (0.032, 0.035, 0.014))
        if jaw_region and p.y > -0.07:
            lips = max(lips, near(p, MOUTH + Vector((0, 0.03, -0.004)), (0.035, 0.04, 0.03)))
        tips = 0.0
        for side in ("Left", "Right"):
            for finger in FINGERS:
                names = [n for n in weights_of(obj, v) if n == side + finger + "Distal"]
                if names:
                    tips = 1.0
        scalp = smooth(1.705, 1.735, p.z + p.y * 0.25)                 # no white skin in the parting
        colour.data[v.index].color = (max(eyes, scalp), lips, tips, 1.0)
    use_colour(mesh, colour.name)


def rest_uv(obj):
    """A second UV set holding the place on the body, so that veins and cracks stay put and need no seams."""
    mesh = obj.data
    layer = mesh.uv_layers.get("Rest") or mesh.uv_layers.new(name="Rest")
    for loop in mesh.loops:
        p = mesh.vertices[loop.vertex_index].co
        layer.data[loop.index].uv = (p.x + p.y * 0.73, p.z + p.y * 0.31)


# ---------------------------------------------------------------- meshes of our own
class Shell:
    """A mesh that is built vertex by vertex, each with bone weights and a colour."""

    def __init__(self):
        self.points, self.faces, self.weights, self.colours = [], [], [], []
        self.flung = {}             # vertex number to where the scream throws it

    def add(self, point, weights, colour=(0, 0, 0, 1)):
        self.points.append(point)
        self.weights.append(weights)
        self.colours.append(colour)
        return len(self.points) - 1

    def grid(self, rows, closed=True):
        """Faces between rows of vertex numbers. A number of None is a tear."""
        for a, b in zip(rows, rows[1:]):
            count = len(a) if closed else len(a) - 1
            for i in range(count):
                quad = [a[i], a[(i + 1) % len(a)], b[(i + 1) % len(b)], b[i]]
                if None not in quad:
                    self.faces.append(quad)

    def make(self, name, rig, mat):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(p) for p in self.points], [], self.faces)
        mesh.materials.append(material(mat))
        for poly in mesh.polygons:
            poly.use_smooth = True
        colour = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.colours):
            colour.data[i].color = c
        use_colour(mesh, "Col")
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        if self.flung:
            obj.shape_key_add(name="Basis")
            shape = obj.shape_key_add(name="scream", from_mix=False)
            for i, offset in self.flung.items():
                shape.data[i].co = self.points[i] + offset
        groups = {}
        for i, weights in enumerate(self.weights):
            total = sum(weights.values())
            for bone, weight in weights.items():
                if weight > 0.001:
                    group = groups.get(bone) or groups.setdefault(bone, obj.vertex_groups.new(name=bone))
                    group.add([i], weight / total, "REPLACE")
        obj.parent = rig
        obj.modifiers.new("rig", "ARMATURE").object = rig
        rest_uv(obj)
        return obj


# ---------------------------------------------------------------- hair
def surface(objects):
    points, faces = [], []
    for obj in objects:
        base = len(points)
        points += [v.co.copy() for v in obj.data.vertices]
        faces += [[base + i for i in p.vertices] for p in obj.data.polygons]
    return BVHTree.FromPolygons(points, faces)


def keep_off(tree, point, gap):
    where, normal, _, distance = tree.find_nearest(point, 0.12)
    if where is None:
        return point
    if (point - where).dot(normal) < 0.0 or distance < gap:
        return where + normal * gap
    return point


def lock(tree, rng, root, first, length, gap, steps=12):
    """The path of one lock of hair: it leaves the skin along `first`, falls, and lies on what is below."""
    points, direction, p = [root], first.normalized(), root.copy()
    step = length / steps
    for i in range(steps):
        direction = (direction * 0.55 + Vector((rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), -0.62))).normalized()
        p = keep_off(tree, p + direction * step, gap)
        direction = (p - points[-1]).normalized()
        points.append(p.copy())
    return points


def part(point, kind):
    """The curtain of hair is open just enough for one eye and, lower down, half the mouth."""
    if point.y > -0.03 or not 1.49 < point.z < 1.71:
        return point
    mouth = 1.0 - smooth(1.60, 1.66, point.z)
    middle = 0.030 - 0.022 * mouth
    half = 0.017 + 0.008 * mouth
    if kind == "nishi":                                        # her sari leaves the mouth free, one side of the face bare
        middle, half = 0.012 + 0.012 * (1.0 - mouth), 0.020
    off = point.x - middle
    if abs(off) >= half:
        return point
    return Vector((middle + math.copysign(half + (half - abs(off)) * 0.25, off), point.y, point.z))


def hair_weights(z):
    low = 1.0 - smooth(1.36, 1.56, z)
    return {"Head": 1.0 - low, "UpperChest": low}


def strands(shell, tree, rng, kind, guide, count, spread, shade, broad=1.0, step=1):
    """Fine strands round one guide: together at the root and the tip, so that they read as wet locks."""
    for _ in range(count):
        offset = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 0.4))) * spread
        width = rng.uniform(0.00045, 0.0010) * broad
        cut = rng.uniform(0.62, 1.0)
        last = int(len(guide) * cut)
        rows = []
        tone = shade * rng.uniform(0.6, 1.4)
        front = [q.x + offset.x - 0.008 for q in guide[:last] if q.y < -0.03 and 1.46 < q.z < 1.72]
        aside = Vector()        # the whole strand goes to its own side of the face, so none is torn in two
        if front:
            mean = sum(front) / len(front)
            aside.x = math.copysign(max(0.075 - abs(mean), 0.0), mean)
        for i in sorted(set(range(0, last, step)) | {last - 1}):
            t = i / max(last - 1, 1)
            swell = math.sin(min(t * 1.25, 1.0) * math.pi) * 0.9 + 0.25 * t
            curl = Vector((noise.noise(guide[i] * 23.0 + offset * 900.0), noise.noise(guide[i] * 19.0 - offset * 700.0), 0.0)) * 0.006 * t
            p = guide[i] + offset * swell + curl
            if i < last - 2:
                p = keep_off(tree, p, 0.0015)
            p = part(p, kind)
            ahead = guide[min(i + 1, len(guide) - 1)] - guide[max(i - 1, 0)]
            side = ahead.cross(Vector((p.x, p.y - 0.02, 0.0)).normalized()).normalized() * width * (1.0 - 0.75 * t)
            weights = hair_weights(p.z)
            colour = (t, tone, 0.0, 1.0)
            rows.append([shell.add(p - side, weights, colour), shell.add(p + side, weights, colour)])
            for vertex in rows[-1]:
                shell.flung[vertex] = aside * smooth(0.08, 0.4, t)
        shell.grid(rows, closed=False)


def locks(head, body, kind):
    """Where the locks of hair run; every level of detail hangs its strands on the same ones."""
    rng = random.Random(41 if kind == "onryo" else 17)
    tree = surface([head, body])
    skull = surface([head])
    found = []                  # guide, strands, spread, shade
    crown = Vector((0.0, 0.005, 1.70))
    for i in range(150):
        around = rng.uniform(-math.pi, math.pi)                    # 0 is the face side
        up = rng.uniform(0.25, 1.35)
        out = Vector((math.sin(around) * math.cos(up), -math.cos(around) * math.cos(up), math.sin(up)))
        hit = skull.ray_cast(crown + out * 0.3, -out)[0]
        if hit is None:
            continue
        root = hit + out * 0.003
        front = abs(around) < 1.0
        first = out.copy()
        first.z *= 0.2
        length = rng.uniform(0.34, 0.66)
        if front:
            if kind == "onryo":
                if 0.10 < around < 0.52:                           # a parting: one eye looks through
                    continue
                first += Vector((0.0, -0.9, 0.35))
                length = rng.uniform(0.26, 0.52)
            else:
                if around < -0.05:                                 # her right side falls over the face, the left is swept back
                    first += Vector((-0.1, -0.8, 0.3))
                    length = rng.uniform(0.30, 0.58)
                else:
                    first += Vector((0.9, 0.1, 0.0))
        else:
            length = rng.uniform(0.45, 0.82)
        guide = lock(tree, rng, root, first, length, 0.006 if front else 0.009)
        found.append((guide, 15 if front else 22, rng.uniform(0.004, 0.009), rng.uniform(0.7, 1.3)))
    # a few loose hairs stand away from the rest
    for i in range(140):
        around = rng.uniform(-math.pi, math.pi)
        out = Vector((math.sin(around), -math.cos(around), rng.uniform(0.2, 1.2))).normalized()
        hit = skull.ray_cast(crown + out * 0.3, -out)[0]
        if hit is None or (kind == "onryo" and 0.10 < around < 0.52):
            continue
        guide = lock(tree, rng, hit + out * 0.002, out, rng.uniform(0.2, 0.7), 0.012)
        found.append((guide, 1, 0.004, 1.4))
    return tree, found


def hair(rig, tree, found, kind, suffix):
    _, share, broad, step, _ = LEVELS[suffix]
    rng = random.Random(3)
    shell = Shell()
    for guide, count, spread, shade in found:
        if count == 1 and suffix:                                  # the loose hairs are too fine to see from afar
            continue
        strands(shell, tree, rng, kind, guide, max(round(count * share), 1), spread, shade, broad, step)
    shell.make("HAIR" + suffix, rig, "HAIR")


# ---------------------------------------------------------------- cloth
def torso_weights(z, x, y):
    stops = [(0.96, "Hips"), (1.06, "Spine"), (1.18, "Chest"), (1.32, "UpperChest")]
    weights = {}
    for (low, a), (high, b) in zip(stops, stops[1:]):
        if low <= z < high:
            t = (z - low) / (high - low)
            weights = {a: 1.0 - t, b: t}
    if not weights:
        weights = {"Hips" if z < 1.0 else "UpperChest": 1.0}
    shoulder = smooth(1.34, 1.44, z) * smooth(0.09, 0.17, abs(x))
    if shoulder > 0.0:
        side = "Left" if x > 0 else "Right"
        weights = {k: v * (1.0 - shoulder) for k, v in weights.items()}
        weights[side + "UpperArm"] = shoulder * 0.55
        weights[side + "Shoulder"] = shoulder * 0.45
    return weights


def skirt_weights(z, x):
    if z >= 0.96:
        return torso_weights(z, x, 0)
    legs = smooth(0.0, 0.3, 0.96 - z) * 0.85
    left = smooth(-0.11, 0.11, x)
    shin = smooth(0.0, 0.2, 0.52 - z) * 0.7
    return {"Hips": 1.0 - legs, "LeftUpperLeg": legs * left * (1.0 - shin), "RightUpperLeg": legs * (1.0 - left) * (1.0 - shin),
            "LeftLowerLeg": legs * left * shin, "RightLowerLeg": legs * (1.0 - left) * shin}


# height, half width, half depth, centre y
TORSO = [(1.475, 0.050, 0.050, 0.030), (1.445, 0.125, 0.070, 0.026), (1.405, 0.192, 0.098, 0.016), (1.330, 0.162, 0.122, 0.000),
         (1.240, 0.142, 0.118, 0.000), (1.120, 0.124, 0.102, 0.006), (1.000, 0.168, 0.128, 0.010), (0.900, 0.192, 0.142, 0.012),
         (0.700, 0.200, 0.150, 0.012), (0.450, 0.205, 0.158, 0.012), (0.200, 0.225, 0.180, 0.012), (0.035, 0.265, 0.220, 0.020)]


def ring_at(z):
    for a, b in zip(TORSO, TORSO[1:]):
        if a[0] >= z >= b[0]:
            t = (a[0] - z) / (a[0] - b[0])
            return [a[i] + (b[i] - a[i]) * t for i in range(1, 4)]
    return list(TORSO[0][1:] if z > TORSO[0][0] else TORSO[-1][1:])


def body_cloth(shell, rng, top, bottom, around, down, folds, hem_tear, holes, border=0.0, wrap=0.0):
    rows = []
    hems = [bottom + max(noise.noise(Vector((i * 0.33, 7.1, 0))) * 2.0, 0) * hem_tear + rng.uniform(0, hem_tear * 0.5) for i in range(around)]
    for j in range(down + 1):
        row = []
        for i in range(around):
            a = math.tau * i / around
            z = top + (hems[i] - top) * j / down
            rx, ry, cy = ring_at(z)
            low = smooth(1.15, 0.2, z)
            fold = (math.sin(a * folds + z * 5.0 + 2.0 * noise.noise(Vector((a, z * 2.0, 0)))) * (0.016 + 0.10 * low)
                    + math.sin(a * (folds * 2 + 3) - z * 11.0) * (0.008 + 0.03 * low)
                    + noise.noise(Vector((math.cos(a) * 4.0, math.sin(a) * 4.0, z * 9.0))) * 0.07)
            grow = 1.0 + fold * (0.35 + 0.65 * smooth(1.40, 1.0, z))
            p = Vector((math.sin(a) * rx * grow, cy - math.cos(a) * ry * grow, z))
            if z > 1.36 and math.cos(a) > 0.75:                     # the collar opens in a narrow V
                p.z -= 0.10 * smooth(0.75, 1.0, math.cos(a)) * smooth(1.36, 1.475, z)
            if wrap > 0.0 and z < 1.0:                              # pleats at the front of a sari
                front = smooth(0.82, 0.98, math.cos(a))
                p.y -= front * (0.012 + 0.016 * abs(math.sin(a * 46.0)))
            torn = holes > 0.0 and z < 0.75 and noise.noise(Vector((a * 2.3, z * 7.0, 3.3))) > 1.0 - holes * 2.2
            edge = 1.0 if border > 0.0 and (z - hems[i]) < border else 0.0
            dirt = smooth(0.75, 0.0, z) + max(noise.noise(Vector((a * 1.7, z * 3.0, 1.0))), 0.0) * 0.7
            row.append(None if torn else shell.add(p, skirt_weights(z, p.x), (j / down, min(dirt, 1.0), edge, 1.0)))
        rows.append(row)
    shell.grid(rows)


def sleeve(shell, rng, bones, side, reach, wide, hang, border=0.0, fine=1.0):
    """A tube along the arm; `reach` is how far down (1 is the wrist), `hang` how much cloth drops below it."""
    shoulder, elbow, wrist = bones[side + "UpperArm"], bones[side + "LowerArm"], bones[side + "Hand"]
    start = shoulder.lerp(bones[side + "Shoulder"], 0.35)
    around, down = max(round(36 * fine), 10), max(round(24 * fine), 8)
    rows = []
    for j in range(down + 1):
        t = j / down * reach
        if t < 0.5:
            centre, axis, weights = start.lerp(elbow, t * 2), elbow - start, {side + "UpperArm": 1.0}
            blend = smooth(0.38, 0.5, t) * 0.5
        else:
            centre, axis, weights = elbow.lerp(wrist, t * 2 - 1), wrist - elbow, {side + "LowerArm": 1.0}
            blend = 0.0
        if t < 0.62:
            blend = smooth(0.38, 0.62, t)
            weights = {side + "UpperArm": 1.0 - blend, side + "LowerArm": blend}
        if t < 0.12:
            weights = {side + "UpperArm": 0.6 + t * 3.0, "UpperChest": 0.4 - t * 3.0}
        axis = axis.normalized()
        u = axis.cross(Vector((0, 1, 0))).normalized()
        v = axis.cross(u).normalized()
        if u.z > 0:
            u = -u                                                  # u points down and in
        row = []
        ragged = rng.uniform(0.0, 0.05) if j == down else 0.0
        for i in range(around):
            a = math.tau * i / around
            out = u * math.cos(a) + v * math.sin(a)
            radius = 0.052 + (wide - 0.052) * (j / down) ** 1.6
            radius *= 1.0 + 0.16 * math.sin(a * 7 + j * 0.8) * (0.3 + j / down) + noise.noise(out * 3 + centre * 9) * 0.2
            drop = Vector((0, 0, -1)) * hang * max(math.cos(a), 0.0) ** 2 * (j / down) ** 1.4
            p = centre + out * radius + drop - axis * ragged * max(math.sin(a * 5), 0)
            edge = 1.0 if border > 0.0 and j >= down - 1 else 0.0
            row.append(shell.add(p, weights, (0.3 + 0.7 * j / down, smooth(0.6, 1.0, j / down) * 0.8, edge, 1.0)))
        rows.append(row)
    shell.grid(rows)


def sash(shell, height, tail):
    """A loose cord round the waist with two ends hanging."""
    rows = []
    for j, dz in enumerate((0.028, 0.0, -0.028)):
        rx, ry, cy = ring_at(height + dz)
        out = 1.09 + (0.03 if j == 1 else 0.0)
        rows.append([shell.add(Vector((math.sin(a) * rx * out, cy - math.cos(a) * ry * out, height + dz + 0.012 * math.sin(a * 2))),
                               torso_weights(height, 0, 0), (0.5, 0.75, 0.0, 1.0)) for a in (math.tau * i / 48 for i in range(48))])
    shell.grid(rows)
    for side, length in ((-0.035, tail), (0.01, tail * 0.7)):
        strip = []
        for j in range(12):
            z = height - 0.02 - length * j / 11
            rx, ry, cy = ring_at(z)
            x = side + 0.01 * math.sin(j * 1.3)
            strip.append([shell.add(Vector((x + d, cy - ry * 1.16, z)), skirt_weights(z, x), (0.6, 0.6, 0.0, 1.0)) for d in (-0.014, 0.014)])
        shell.grid(strip, closed=False)


def anchal(shell, rng):
    """The free end of the sari: from the right hip across the breast to the left shoulder, over the head and down."""
    across = 14
    rows = []
    for j in range(22):                                            # the band across the body
        t = j / 21
        z = 1.00 + 0.43 * t
        rx, ry, cy = ring_at(z)
        row = []
        for i in range(across):
            s = i / (across - 1) - 0.5
            a = -1.1 + 2.0 * t + s * (1.25 - 0.55 * t)
            fold = 1.12 + 0.05 * math.sin(s * 28 + t * 6) + 0.02 * noise.noise(Vector((i * 0.7, j * 0.4, 0)))
            p = Vector((math.sin(a) * rx * fold, cy - math.cos(a) * ry * fold, z + s * 0.05 * (1.0 - t)))
            row.append(shell.add(p, torso_weights(z, p.x, p.y), (t, 0.2, 1.0 if i in (0, across - 1) else 0.0, 1.0)))
        rows.append(row)
    shell.grid(rows, closed=False)
    veil = []                                                      # thin cloth laid over the hair, falling to the shoulders
    path = [(-0.062, 1.738, 0.104), (-0.048, 1.762, 0.110), (-0.018, 1.782, 0.115), (0.028, 1.790, 0.118), (0.080, 1.774, 0.121), (0.128, 1.724, 0.122),
            (0.135, 1.640, 0.116), (0.140, 1.530, 0.135), (0.165, 1.430, 0.190), (0.185, 1.300, 0.175), (0.195, 1.150, 0.170),
            (0.205, 1.000, 0.175), (0.215, 0.850, 0.170), (0.220, 0.720, 0.160)]
    across = 30
    for j, (y, z, half) in enumerate(path):
        row = []
        for i in range(across):
            s = i / (across - 1) * 2.0 - 1.0
            a = max(-1.0, min(s / 0.45, 1.0)) * 1.15               # over the head; beyond that it hangs
            fall = smooth(0.45, 1.0, abs(s)) if z > 1.6 else 0.0
            crease = noise.noise(Vector((s * 4.0, j * 0.9, 5.0))) * 0.014 * smooth(1.0, 4.0, j)
            x = math.sin(a) * half * (1.0 + 0.04 * math.sin(s * 17 + j)) * (1.0 + crease * 2.0)
            zz = z - (1.0 - math.cos(a)) * (0.13 if z > 1.6 else 0.06) + crease + 0.004 * math.sin(s * 23)
            yy = y + 0.008 * math.sin(s * 13 + j * 0.7) + crease
            if fall > 0.0:
                fold = math.sin(s * 34 + j * 0.9) * 0.016 * fall
                x += math.copysign(0.085 * fall + fold, s)
                zz += (1.40 + 0.012 * math.sin(j * 2.1) - zz) * fall
                yy += (-0.035 - yy) * 0.55 * fall + fold
            p = Vector((x, yy, zz))
            high = smooth(1.45, 1.66, zz)
            weights = {"Head": high, "UpperChest": (1.0 - high) * smooth(0.9, 1.2, zz), "Hips": 1.0 - smooth(0.9, 1.2, zz)}
            edge = 1.0 if i in (0, 1, across - 2, across - 1) or j <= 1 else 0.0
            torn = j == len(path) - 1 and rng.random() < 0.4
            row.append(None if torn else shell.add(p, weights, (j / (len(path) - 1), 0.1 + 0.8 * smooth(1.1, 0.7, z), edge, 1.0)))
        veil.append(row)
    shell.grid(veil, closed=False)


def bangles(rig, bones):
    """Conch white and red bangles of a married woman, loose on the thin wrists."""
    for name, mat, offsets in (("SHAKHA", "SHAKHA", (0.0, 0.024)), ("POLA", "POLA", (0.012, 0.036))):
        shell = Shell()
        for side in ("Left", "Right"):
            elbow, wrist = bones[side + "LowerArm"], bones[side + "Hand"]
            axis = (wrist - elbow).normalized()
            u = axis.cross(Vector((0, 1, 0))).normalized()
            v = axis.cross(u)
            for back in offsets:
                centre = wrist - axis * (0.012 + back)
                rows = []
                for i in range(21):
                    a = math.tau * i / 20
                    out = u * math.cos(a) + v * math.sin(a)
                    rows.append([shell.add(centre + out * (0.028 + 0.0035 * math.cos(b)) + axis * 0.0035 * math.sin(b),
                                           {side + "LowerArm": 1.0}) for b in (math.tau * k / 8 for k in range(8))])
                shell.grid(rows)
        shell.make(name, rig, mat)


def cloth(rig, bones, kind, suffix):
    fine = LEVELS[suffix][4]
    rng = random.Random(9 if kind == "onryo" else 5)
    shell = Shell()
    if kind == "onryo":
        body_cloth(shell, rng, 1.475, 0.045, round(112 * fine), round(74 * fine), 9, 0.09, 0.16)
        for side in ("Left", "Right"):
            sleeve(shell, rng, bones, side, 0.93, 0.105, 0.24, fine=fine)
        sash(shell, 1.10, 0.5)
    else:
        body_cloth(shell, rng, 1.475, 0.055, round(128 * fine), round(74 * fine), 7, 0.035, 0.08, border=0.055, wrap=1.0)
        for side in ("Left", "Right"):
            sleeve(shell, rng, bones, side, 0.36, 0.058, 0.0, border=1.0, fine=fine)
        anchal(shell, rng)
        if not suffix:
            bangles(rig, bones)
    shell.make("CLOTH" + suffix, rig, "CLOTH")


def coarser(parts):
    """Copies of the skin with fewer faces, for further off: the scream is only ever seen close."""
    for suffix, levels in LEVELS.items():
        if not suffix:
            continue
        for name, obj in parts.items():
            copy = obj.copy()
            copy.data = obj.data.copy()
            copy.name = name + suffix
            bpy.context.collection.objects.link(copy)
            copy.shape_key_clear()
            modifier = copy.modifiers.new("fewer", "DECIMATE")
            modifier.ratio = levels[0]
            bpy.context.view_layer.objects.active = copy
            bpy.ops.object.modifier_move_to_index(modifier=modifier.name, index=0)
            bpy.ops.object.modifier_apply(modifier=modifier.name)


def pupils(rig, bones):
    """A small pale ring in each black eye: what one sees first in the dark."""
    shell = Shell()
    for eye in EYES:
        centre = Vector((eye.x, -0.0705, eye.z))
        rows = []
        for radius in (0.0032, 0.0015):
            rows.append([shell.add(centre + Vector((math.cos(a) * radius, (radius - 0.0032) * 0.4, math.sin(a) * radius)), {"Head": 1.0})
                         for a in (math.tau * i / 16 for i in range(16))])
        shell.grid(rows)
    shell.make("PUPIL", rig, "PUPIL")


def build(kind):
    rig, bones = load()
    parts = {o.name: o for o in bpy.data.objects if o.type == "MESH" and o.name in KEEP}
    head, arms, hands = parts["BODY_head"], parts["BODY_arms"], parts["BODY_hands"]
    gaunt_head(head)
    for side in ("Left", "Right"):
        for finger in FINGERS:
            assert side + finger + "Distal" in bones
    thin_limbs(arms, bones, [[s + "UpperArm", s + "LowerArm", s + "Hand"] for s in ("Left", "Right")], 0.2)
    long_fingers(hands, bones)
    thin_limbs(parts["BODY_legs"], bones, [[s + "UpperLeg", s + "LowerLeg", s + "Foot"] for s in ("Left", "Right")], 0.2)
    for obj in parts.values():
        paint_skin(obj)
        rest_uv(obj)
    tree, found = locks(head, arms, kind)
    for suffix in LEVELS:
        hair(rig, tree, found, kind, suffix)
        cloth(rig, bones, kind, suffix)
    coarser(parts)
    pupils(rig, bones)
    os.makedirs(OUT, exist_ok=True)
    total = {suffix or "near": sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects
                                   if o.type == "MESH" and (o.name.endswith(suffix) if suffix else not o.name.endswith(("_mid", "_far"))))
             for suffix in LEVELS}
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "ghost_%s.glb" % kind), export_format="GLB", export_animations=False,
                              export_morph=True, export_morph_normal=False, export_skins=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_apply=False, export_materials="EXPORT", export_image_format="NONE")
    print("ghost", kind, "triangles", total)


for ghost in ("onryo", "nishi"):
    build(ghost)
