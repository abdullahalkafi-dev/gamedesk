"""Skeleton, skin weights and posing helpers. Positions are body metres (x left, f forward, z up); Blender uses y = -f.
Bone names are the ones Godot's humanoid profile uses; Unity and Unreal map them without trouble."""
import bpy
import numpy as np
from mathutils import Matrix, Vector
import body as B
import head as H
from sdf import A, length, step

BONES = {}                      # name: (head, tail, parent)


def _bones():
    b = BONES
    up = lambda p, d: A(p) + A(d)
    b["Hips"] = (A([0, -.005, .960]), A([0, -.004, 1.045]), None)
    b["Spine"] = (A([0, -.004, 1.045]), A([0, -.006, 1.165]), "Hips")
    b["Chest"] = (A([0, -.006, 1.165]), A([0, -.018, 1.295]), "Spine")
    b["UpperChest"] = (A([0, -.018, 1.295]), A([0, -.034, 1.480]), "Chest")
    b["Neck"] = (A([0, -.034, 1.480]), A([0, -.014, 1.585]), "UpperChest")
    b["Head"] = (A([0, -.014, 1.585]), A([0, -.014, 1.780]), "Neck")
    piv = B.HEAD_AT + H.JAW_PIVOT / 1000
    b["Jaw"] = (piv, B.HEAD_AT + A([0, .080, -.100]), "Head")
    for s, n in ((1, "Left"), (-1, "Right")):
        m = A([s, 1, 1])
        eye = B.HEAD_AT + H.EYE / 1000
        b[n + "Eye"] = (eye * m, (eye + A([0, .03, 0])) * m, "Head")
        elbow, wrist = B.from_arm(A([[B.UPPER, 0, 0]]))[0], B.from_arm(A([[B.WRIST, 0, 0]]))[0]
        elbow = elbow + A([0, -.004, 0])                      # a hint of bend, so the elbow knows its way
        b[n + "Shoulder"] = (A([.022, -.004, 1.435]) * m, B.SHOULDER * m, "UpperChest")
        b[n + "UpperArm"] = (B.SHOULDER * m, elbow * m, n + "Shoulder")
        b[n + "LowerArm"] = (elbow * m, wrist * m, n + "UpperArm")
        b[n + "LowerArmTwist"] = ((elbow + (wrist - elbow) * .5) * m, wrist * m, n + "LowerArm")
        b[n + "Hand"] = (wrist * m, B.from_arm(A([[B.WRIST + 85, 0, 0]]))[0] * m, n + "LowerArm")
        for f, (pts, _) in B.FINGERS.items():
            q = B.from_arm(pts + A([B.WRIST, 0, 0])) * m
            names = ("Metacarpal", "Proximal", "Distal") if f == "Thumb" else ("Proximal", "Intermediate", "Distal")
            for i, k in enumerate(names):
                b[n + f + k] = (q[i], q[i + 1], n + "Hand" if i == 0 else n + f + names[i - 1])
        b[n + "UpperLeg"] = (B.HIP * m, B.KNEE * m, "Hips")
        b[n + "LowerLeg"] = (B.KNEE * m, B.ANKLE * m, n + "UpperLeg")
        b[n + "Foot"] = (B.ANKLE * m, B.BALL * m, n + "LowerLeg")
        b[n + "Toes"] = (B.BALL * m, B.TOE * m, n + "Foot")


_bones()
NAMES = list(BONES)


def to_blender(p):
    return Vector((p[0], -p[1], p[2]))


def build():
    arm = bpy.data.armatures.new("RIG_human_01")
    ob = bpy.data.objects.new("RIG_human_01", arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    for n, (h, t, parent) in BONES.items():
        e = arm.edit_bones.new(n)
        e.head, e.tail = to_blender(h), to_blender(t)
        side = -1 if n.startswith("Right") else 1
        if any(k in n for k in ("Arm", "Hand", "Shoulder", "Index", "Middle", "Ring", "Little", "Thumb")):
            e.align_roll(Vector((B.BACK[0] * side, 0, B.BACK[2])))          # z axis towards the back of the hand
        elif "Leg" in n:
            e.align_roll(Vector((0, -1, 0)))
        else:
            e.align_roll(Vector((0, 0, 1)) if any(k in n for k in ("Foot", "Toes", "Eye", "Jaw")) else Vector((0, -1, 0)))
        if parent:
            e.parent = arm.edit_bones[parent]
            e.use_connect = (e.head - e.parent.tail).length < 1e-5 and "Twist" not in n
    # controls: goals for hands and feet, and where elbows and knees point
    for s, n in ((1, "Left"), (-1, "Right")):
        for name, src, off, size in ((n + "HandGoal", n + "Hand", (0, 0, 0), .10), (n + "FootGoal", n + "Foot", (0, 0, 0), .12)):
            e = arm.edit_bones.new("CTRL_" + name)
            r = arm.edit_bones[src]
            e.head, e.tail, e.roll = r.head, r.head + (r.tail - r.head).normalized() * size, r.roll
            e.use_deform = False
        for name, at in ((n + "Elbow", BONES[n + "LowerArm"][0] + A([0, -.45, -.10])), (n + "Knee", BONES[n + "LowerLeg"][0] + A([0, .55, 0]))):
            e = arm.edit_bones.new("CTRL_" + name)
            e.head, e.tail = to_blender(at), to_blender(at + A([0, 0, .06]))
            e.use_deform = False
    bpy.ops.object.mode_set(mode="OBJECT")
    ob["ik_hands"], ob["ik_feet"] = 0.0, 0.0
    for k, d in (("ik_hands", "Hands follow the CTRL hand goals"), ("ik_feet", "Feet follow the CTRL foot goals")):
        ob.id_properties_ui(k).update(min=0, max=1, description=d)

    def drive(con, prop):
        fc = con.driver_add("influence")
        v = fc.driver.variables.new()
        v.name, v.targets[0].id, v.targets[0].data_path = "k", ob, f'["{prop}"]'
        fc.driver.expression = "k"
    for n in ("Left", "Right"):
        for limb, end, pole, prop in (("LowerArm", "Hand", "Elbow", "ik_hands"), ("LowerLeg", "Foot", "Knee", "ik_feet")):
            c = ob.pose.bones[n + limb].constraints.new("IK")
            c.target, c.subtarget, c.chain_count = ob, f"CTRL_{n}{end}Goal", 2
            c.pole_target, c.pole_subtarget = ob, f"CTRL_{n}{pole}"
            c.pole_angle = 0
            drive(c, prop)
            c = ob.pose.bones[n + end].constraints.new("COPY_ROTATION")
            c.target, c.subtarget = ob, f"CTRL_{n}{end}Goal"
            drive(c, prop)
        c = ob.pose.bones[n + "LowerArmTwist"].constraints.new("COPY_ROTATION")
        c.name = "half the turn of the hand"
        c.target, c.subtarget, c.use_x, c.use_z = ob, n + "Hand", False, False
        c.target_space = c.owner_space = "LOCAL"
        c.influence = .5
    for pb in ob.pose.bones:
        pb.rotation_mode = "QUATERNION"
    ctrl = arm.collections.new("Controls")
    deform = arm.collections.new("Skeleton")
    for b in arm.bones:
        (ctrl if b.name.startswith("CTRL_") else deform).assign(b)
    arm.display_type = "STICK"
    fix_poles(ob)
    return ob


def fix_poles(ob):
    """Choose the pole angle that keeps each limb exactly in its rest pose."""
    bpy.context.view_layer.update()
    ob["ik_hands"], ob["ik_feet"] = 1.0, 1.0
    for n in ("Left", "Right"):
        for limb, up in (("LowerArm", "UpperArm"), ("LowerLeg", "UpperLeg")):
            con = next(c for c in ob.pose.bones[n + limb].constraints if c.type == "IK")
            best = None
            for deg in list(range(-180, 180, 10)):
                con.pole_angle = np.radians(deg)
                e = _limb_error(ob, n + up, n + limb)
                best = min(best or (9, 0), (e, deg))
            for d in np.linspace(-10, 10, 41):
                con.pole_angle = np.radians(best[1] + d)
                e = _limb_error(ob, n + up, n + limb)
                if e < best[0]:
                    best = (e, best[1] + d)
            con.pole_angle = np.radians(best[1])
            assert best[0] < .02, (n + limb, best)
    ob["ik_hands"], ob["ik_feet"] = 0.0, 0.0
    ob.update_tag()
    bpy.context.view_layer.update()


def _limb_error(ob, *names):
    ob.update_tag()
    bpy.context.view_layer.update()
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    return sum(max(abs(ev.pose.bones[n].matrix[i][j] - ob.data.bones[n].matrix_local[i][j]) for i in range(3) for j in range(3)) for n in names)


# ------------------------------------------------------------------ skin weights
class Weights:
    def __init__(self, n):
        self.w = np.zeros((n, len(NAMES)))

    def add(self, bone, v):
        self.w[:, NAMES.index(bone)] += v

    def done(self, most=4):
        w = self.w
        low = np.sort(w, 1)[:, -most][:, None]
        w = np.where(w >= low, w, 0)
        w[w < .004] = 0
        return w / w.sum(1, keepdims=True)


def split(x, cuts):
    """Shares of len(cuts)+1 neighbours along x; cuts are (centre, half width)."""
    shares, left = [], np.ones_like(x)
    for c, h in cuts:
        s = step(c - h, c + h, x)
        shares.append(left * (1 - s))
        left = left * s
    return shares + [left]


def arm_weights(W, a, share, n, hand_local=None):
    """a: mm along the arm. share: how much of each point belongs to the arm."""
    up, low, tw, ha = split(a, [(B.UPPER, 38), (B.UPPER + 165, 75), (B.WRIST - 4, 17)])
    W.add(n + "UpperArm", share * up)
    W.add(n + "LowerArm", share * low)
    W.add(n + "LowerArmTwist", share * tw)
    if hand_local is None:
        W.add(n + "Hand", share * ha)
        return
    p = hand_local
    dist = {}
    for f, (pts, rad) in B.FINGERS.items():
        best = np.full(len(p), 1e9)
        for i in range(3):
            ab = pts[i + 1] - pts[i]
            t = np.clip(((p - pts[i]) @ ab) / (ab @ ab), 0, 1)
            best = np.minimum(best, length(p - pts[i] - t[:, None] * ab) - rad[i])
        dist[f] = best
    names = list(dist)
    D = np.stack([dist[f] for f in names], 1)
    near = np.exp(-np.maximum(D - D.min(1, keepdims=True), 0) / 1.6)
    near /= near.sum(1, keepdims=True)
    left = np.ones(len(p))
    for i, f in enumerate(names):
        pts, rad = B.FINGERS[f]
        t = np.zeros(len(p))                                   # running position along the finger, joints at 1, 2
        d0 = pts[1] - pts[0]
        s0 = ((p - pts[0]) @ d0) / length(d0)
        for k in (0, 1, 2):
            d = pts[k + 1] - pts[k]
            n0 = length(d)
            s = ((p - pts[k]) @ d) / n0
            if k:
                t = np.where(s > -rad[k], np.maximum(t, k + np.maximum(s, -rad[k]) / n0 * 1.0), t)
            else:
                t = np.clip(s / n0, -2, .999)
        root = step(-13, 11, s0) if f != "Thumb" else step(-6, 26, s0)
        mine = near[:, i] * root * share * ha
        lens = [length(pts[k + 1] - pts[k]) for k in range(3)]
        a1, a2, a3 = split(t, [(1.0, rad[1] * .75 / lens[1]), (2.0, rad[2] * .75 / lens[2])])
        parts = ("Metacarpal", "Proximal", "Distal") if f == "Thumb" else ("Proximal", "Intermediate", "Distal")
        for nm, q in zip(parts, (a1, a2, a3)):
            W.add(n + f + nm, mine * q)
        left = left - near[:, i] * root
    W.add(n + "Hand", share * ha * np.clip(left, 0, 1))


def body_weights(p, loose_hem=False):
    """For everything around torso, arms and legs. p in body metres."""
    W = Weights(len(p))
    x, f, z = p[:, 0], p[:, 1], p[:, 2]
    rest = np.ones(len(p))
    for n, s in (("Left", 1), ("Right", -1)):
        a = B.to_arm(p * A([s, 1, 1]))
        along, across = a[:, 0], a[:, 2]
        far = step(60, 130, along)                                      # beyond the armpit only the sleeve itself
        inside = step(-112 - 4 * far, -62 - 28 * far, across)
        arm = step(-34, 104, along + .10 * np.maximum(across, 0)) * inside * (x * s > 0)     # a long, soft bend at the shoulder
        arm_weights(W, along, arm, n)
        rest = rest - arm
    legs = step(1.005, .840, z + .28 * np.maximum(f, 0) - .10 * np.maximum(-f, 0))
    if loose_hem:
        legs = legs * .62
    legs = legs * rest
    lr = np.where(z < .80, (x > 0).astype(float), step(-.030, .030, x))
    for n, k in (("Left", lr), ("Right", 1 - lr)):
        th, sh, ft = split(-(z + .10 * np.clip(f, -.05, .05)), [(-B.KNEE[2], .055), (-.075, .03)])
        if True:
            sh, ft = sh + ft, ft * 0
        W.add(n + "UpperLeg", legs * k * th)
        W.add(n + "LowerLeg", legs * k * sh)
    rest = rest - legs
    hp, sp, ch, uc, nk = split(z, [(1.030, .055), (1.160, .055), (1.290, .055), (1.500, .030)])
    for n, s in (("Left", 1), ("Right", -1)):
        c = uc * step(.03, .13, x * s) * step(1.34, 1.44, z) * .85
        W.add(n + "Shoulder", rest * c)
        uc = uc - c
    for b, v in (("Hips", hp), ("Spine", sp), ("Chest", ch), ("UpperChest", uc), ("Neck", nk)):
        W.add(b, rest * v)
    return W.done()


def head_weights(mm):
    """mm: points in the head's own frame."""
    W = Weights(len(mm))
    z = mm[:, 2]
    hd = step(-132, -74, z + .55 * (mm[:, 1] + 10))
    jaw = H.lower_part(mm) * hd
    W.add("Head", hd - jaw)
    W.add("Jaw", jaw)
    W.w += (1 - hd)[:, None] * body_weights(mm / 1000 + B.HEAD_AT)              # below the neck the same as the clothes
    return W.done()


def one_bone(n, bone):
    W = Weights(n)
    W.add(bone, np.ones(n))
    return W.done()


def shoe_weights(p, n):
    W = Weights(len(p))
    t = step(B.BALL[1] - .022, B.BALL[1] + .022, p[:, 1])
    W.add(n + "Foot", 1 - t)
    W.add(n + "Toes", t)
    return W.done()
