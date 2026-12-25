"""Reads the MakeHuman base mesh, targets, weights and accessories (all CC0, folder makehuman/) and fits them to our skeleton.
MakeHuman works in decimetres with y up; "body" positions are our metres (x left, f forward, z up)."""
import json
import os
from functools import lru_cache

import numpy as np

import body as B
from sdf import A, length, step

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "makehuman")
FINGER_BONES = {"Thumb": (1, ("Metacarpal", "Proximal", "Distal")), "Index": (2, ("Proximal", "Intermediate", "Distal")),
                "Middle": (3, ("Proximal", "Intermediate", "Distal")), "Ring": (4, ("Proximal", "Intermediate", "Distal")),
                "Little": (5, ("Proximal", "Intermediate", "Distal"))}
HEAD_SCALE, HAND_SCALE, FOOT_SCALE, GIRTH = 1.03, 1.02, 1.05, 1.04
EYES_AT = A([0, .0665, 1.660])


def path(name):
    return os.path.join(DATA, *name.split("/"))


def read_obj(name):
    """Points, map points, and faces per group as (point ids, map ids)."""
    v, vt, groups, faces = [], [], {}, None
    with open(path(name), encoding="utf-8", errors="replace") as file:
        for line in file:
            part = line.split()
            if not part:
                continue
            if part[0] == "v":
                v.append([float(c) for c in part[1:4]])
            elif part[0] == "vt":
                vt.append([float(c) for c in part[1:3]])
            elif part[0] == "g":
                faces = groups.setdefault(part[-1], [])
            elif part[0] == "f":
                if faces is None:
                    faces = groups.setdefault("", [])
                ids = [p.split("/") for p in part[1:]]
                faces.append((tuple(int(i[0]) - 1 for i in ids), tuple(int(i[1]) - 1 for i in ids if len(i) > 1 and i[1])))
    return A(v), A(vt), groups


@lru_cache(None)
def base():
    return read_obj("base.obj")


@lru_cache(None)
def target(name):
    rows = [line.split() for line in open(path("targets/" + name + ".target"), encoding="utf-8") if line.strip() and line[0] != "#"]
    a = A(rows, float).reshape(-1, 4)
    return a[:, 0].astype(int), a[:, 1:4]


def add(v, name, weight):
    ids, d = target(name)
    v[ids] += weight * d


@lru_cache(None)
def skeleton():
    with open(path("default.mhskel"), encoding="utf-8") as file:
        return json.load(file)


def joint(v, name):
    return v[skeleton()["joints"][name]].mean(0)


def head_of(v, bone):
    return joint(v, skeleton()["bones"][bone]["head"])


def tail_of(v, bone):
    return joint(v, skeleton()["bones"][bone]["tail"])


def character(female, race, features):
    """The mesh of one adult of 25: race is {asian, caucasian, african} shares, features {target: weight}."""
    v = base()[0].copy()
    sex = "female" if female else "male"
    total = sum(race.values())
    for name, k in race.items():
        add(v, f"macrodetails/{name}-{sex}-young", k / total)
    add(v, f"macrodetails/universal-{sex}-young-averagemuscle-averageweight", 1.0)
    for name, k in features.items():
        for side in (("l-", "r-") if "/*-" in name else ("",)):
            add(v, name.replace("*-", side), k)
    return v


def slim(v, jaw, nose, short):
    """Narrows the lower face towards the chin by the share jaw and the nose by the share nose, and takes the share short
    off the height below the nose."""
    eyes = v[14598:14742].mean(0)
    x, down, back = v[:, 0], eyes[1] - v[:, 1], eyes[2] - v[:, 2]
    low = step(.15, .75, down) * step(1.55, 1.15, down) * step(1.0, .6, back)
    middle = step(.10, .30, down) * step(.62, .48, down) * step(.26, .14, np.abs(x)) * step(.15, -.05, back)
    out = v.copy()
    out[:, 0] *= 1 - jaw * low - nose * middle
    out[:, 2] -= .11 * middle * step(.25, .45, down)                # a smaller tip
    out[:, 1] += short * np.clip(down - .15, 0, .8) * step(1.8, 1.15, down) * step(1.0, .6, back)
    for points in (v[14598:14670], v[14670:14742]):                  # the eyes are drawn longer and narrower
        middle_ = points.mean(0)
        off = v - middle_
        near = step(.34, .17, np.hypot(off[:, 0], off[:, 1] * 1.4)) * step(.5, .25, np.abs(off[:, 2]))
        out[:, 0] += .07 * off[:, 0] * near
        out[:, 1] -= .05 * off[:, 1] * near
    return out


def expression(female, units):
    """Offsets (decimetres) of a mix of expression units {name: weight}, averaged over two looks."""
    out = np.zeros_like(base()[0])
    for unit, k in units.items():
        for race in ("asian", "caucasian"):
            add(out, f"expression/{race}/{unit}", k / 2)
    return out


# ------------------------------------------------------------------ to body metres
def frame(a, w):
    """Columns: along a, w made square to it, and the third axis."""
    a = a / length(a)
    w = w - a * (w @ a)
    w = w / length(w)
    return np.stack([a, w, np.cross(a, w)], 1)


def turn_to(a, b):
    """The smallest rotation that takes direction a to direction b."""
    a, b = a / length(a), b / length(b)
    c, x = a @ b, np.cross(a, b)
    k = A([[0, -x[2], x[1]], [x[2], 0, -x[0]], [-x[1], x[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


class Body:
    """The joints of one character and, per our bone, how a point of it moves onto our skeleton."""

    def __init__(self, v):
        self.v = v
        self.floor = v[:13380, 1].min()

    def m(self, p):
        """MakeHuman position to unfitted body metres."""
        p = np.asarray(p)
        return np.stack([p[..., 0], p[..., 2], p[..., 1] - self.floor], -1) * .1

    def at(self, bone, side="", tail=False):
        return self.m((tail_of if tail else head_of)(self.v, bone + side))

    def eyes(self):
        return self.m(np.concatenate([self.v[14598:14670], self.v[14670:14742]]).mean(0))

    def eye(self, side):
        return self.m(self.v[14598:14670].mean(0) if side > 0 else self.v[14670:14742].mean(0))

    def torso_shift(self):
        chest = self.m(self.v[:13380])
        near = (np.abs(chest[:, 2] - self.at("spine01")[2]) < .03) & (np.abs(chest[:, 0]) < .14)
        return -.010 - (chest[near, 1].max() + chest[near, 1].min()) / 2

    def head_fit(self, p):
        return EYES_AT + HEAD_SCALE * (p - self.eyes())

    def hand_frame(self, side):
        wrist = self.at("wrist", side)
        along = self.at("finger3-1", side) - wrist
        across = self.at("finger2-1", side) - self.at("finger5-1", side)
        return wrist, frame(along, across)

    def fingers(self):
        """Finger joints in our arm frame: millimetres from the wrist (along, towards thumb, back of hand)."""
        wrist, f = self.hand_frame(".L")                  # the third axis of a left hand is the back of the hand
        out = {}
        for name, (n, _) in FINGER_BONES.items():
            pts = [self.at(f"finger{n}-{i}", ".L") for i in (1, 2, 3)] + [self.at(f"finger{n}-3", ".L", True)]
            out[name] = (A(pts) - wrist) @ f * HAND_SCALE * 1000
        return out

    def moves(self, bones):
        """{our bone: (matrix, offset)} for the skeleton {name: (head, tail, parent)}."""
        out = {}

        def put(name, src, dst, mat):
            out[name] = (mat, dst - mat @ src)

        def stretch(name, a, b, c, d, girth):
            u = (b - a) / length(b - a)
            s = length(d - c) / length(b - a)
            put(name, a, c, turn_to(b - a, d - c) @ (girth * np.eye(3) + (s - girth) * np.outer(u, u)))

        shift = A([0, self.torso_shift(), 0])
        ours = lambda name: bones[name][0]
        for name, a, b in (("Hips", "spine05", "spine04"), ("Spine", "spine04", "spine02"), ("Chest", "spine02", "spine01"),
                           ("UpperChest", "spine01", "neck01")):
            lo, hi = self.at(a), self.at(b)
            c, d = ours(name), bones[name][1]
            mat = np.diag([GIRTH, GIRTH, (d[2] - c[2]) / (hi[2] - lo[2])])
            put(name, lo, A([0, GIRTH * (lo[1] + shift[1]), c[2]]), mat)
        neck = self.at("neck01")
        stretch("Neck", neck, self.at("head"), ours("Neck"), self.head_fit(self.at("head")), HEAD_SCALE)
        for name in ("Head", "Jaw", "LeftEye", "RightEye"):
            out[name] = (np.eye(3) * HEAD_SCALE, EYES_AT - HEAD_SCALE * self.eyes())
        for side, n in ((".L", "Left"), (".R", "Right")):
            mirror = A([1 if side == ".L" else -1, 1, 1])
            shoulder, elbow = self.at("upperarm01", side), self.at("lowerarm01", side)
            wrist, hand = self.hand_frame(side)
            thumbward = hand[:, 1]
            stretch(n + "Shoulder", self.at("clavicle", side), shoulder, ours(n + "Shoulder"), ours(n + "UpperArm"), GIRTH)
            for names, a, b, c, d in (((n + "UpperArm",), shoulder, elbow, ours(n + "UpperArm"), ours(n + "LowerArm")),
                                      ((n + "LowerArm", n + "LowerArmTwist"), elbow, wrist, ours(n + "LowerArm"), ours(n + "Hand"))):
                fa, fb = frame(b - a, thumbward), frame(d - c, B.THUMBWARD)
                scale = np.diag([length(d - c) / length(b - a), GIRTH, GIRTH])
                for name in names:
                    put(name, a, c, fb @ scale @ fa.T)
            turn = frame(B.ARM * mirror, B.THUMBWARD) @ hand.T * HAND_SCALE
            put(n + "Hand", wrist, ours(n + "Hand"), turn)
            for finger, (_, parts) in FINGER_BONES.items():
                for part in parts:
                    out[n + finger + part] = out[n + "Hand"]
            hip, knee, ankle = self.at("upperleg01", side), self.at("lowerleg01", side), self.at("foot", side)
            stretch(n + "UpperLeg", hip, knee, ours(n + "UpperLeg"), ours(n + "LowerLeg"), GIRTH)
            stretch(n + "LowerLeg", knee, ankle, ours(n + "LowerLeg"), ours(n + "Foot"), GIRTH)
            sole = ours(n + "Foot") * A([1, 1, 0]) + A([0, 0, ankle[2] * FOOT_SCALE])
            ball = (self.at("toe1-1", side) + self.at("toe5-1", side)) / 2
            yaw = turn_to((ball - ankle) * A([1, 1, 0]), (ours(n + "Toes") - ours(n + "Foot")) * A([1, 1, 0]))
            for name in (n + "Foot", n + "Toes"):
                put(name, ankle, sole, yaw * FOOT_SCALE)
        return out


def our_bone(name, names):
    """Our bone for a MakeHuman bone name, walking up to a parent that has one."""
    bones = skeleton()["bones"]
    while name:
        stem, _, side = name.partition(".")
        n = {"L": "Left", "R": "Right"}.get(side, "")
        found = None
        if stem.startswith("finger"):
            finger, part = stem[6:].split("-")
            for label, (k, parts) in FINGER_BONES.items():
                if k == int(finger):
                    found = n + label + parts[int(part) - 1]
        elif stem.startswith("metacarpal") or stem == "wrist":
            found = n + "Hand"
        elif stem.startswith("toe"):
            found = n + "Toes"
        else:
            found = {"root": "Hips", "pelvis": "Hips", "spine05": "Hips", "spine04": "Spine", "spine03": "Spine", "spine02": "Chest",
                     "spine01": "UpperChest", "breast": "UpperChest", "neck01": "Neck", "neck02": "Neck", "neck03": "Neck",
                     "head": "Head", "jaw": "Jaw", "clavicle": n + "Shoulder", "shoulder01": n + "Shoulder",
                     "upperarm01": n + "UpperArm", "upperarm02": n + "UpperArm", "lowerarm01": n + "LowerArm",
                     "lowerarm02": n + "LowerArmTwist", "upperleg01": n + "UpperLeg", "upperleg02": n + "UpperLeg",
                     "lowerleg01": n + "LowerLeg", "lowerleg02": n + "LowerLeg", "foot": n + "Foot"}.get(stem)
        if found in names:
            return found
        name = bones[name]["parent"]
    return "Head"


def weights(names):
    """MakeHuman's skin weights summed into our bones: points x bones."""
    with open(path("default_weights.mhw"), encoding="utf-8") as file:
        raw = json.load(file)["weights"]
    w = np.zeros((len(base()[0]), len(names)))
    for bone, pairs in raw.items():
        col = names.index(our_bone(bone, names))
        for i, k in pairs:
            w[i, col] += k
    w[w.sum(1) == 0, names.index("Head")] = 1
    return w / w.sum(1, keepdims=True)


class Fit:
    """Carries points of one character onto our skeleton, by their skin weights."""

    def __init__(self, body, bones, names):
        moves = body.moves(bones)
        self.body = body
        self.mats = A([moves[n][0] for n in names])
        self.offs = A([moves[n][1] for n in names])

    def __call__(self, v, w):
        """v in MakeHuman space, w the weights of those points."""
        p = self.body.m(v)
        out = np.einsum("nb,bij,nj->ni", w, self.mats, p, optimize=True) + w @ self.offs
        return out

    def offset(self, d, w):
        """The same for a difference between two shapes."""
        p = np.stack([d[:, 0], d[:, 2], d[:, 1]], -1) * .1
        return np.einsum("nb,bij,nj->ni", w, self.mats, p, optimize=True)


# ------------------------------------------------------------------ accessories bound to the base mesh
class Accessory:
    """A MakeHuman mesh (.mhclo + .obj) that follows the body."""

    def __init__(self, folder, name):
        refs, k, off, scales, on = [], [], [], {}, False
        obj = None
        for line in open(path(f"{folder}/{name}.mhclo"), encoding="utf-8", errors="replace"):
            part = line.split()
            if not part or part[0] == "#":
                continue
            if on and part[0].lstrip("-").isdigit():
                if len(part) == 1:
                    refs.append([int(part[0])] * 3)
                    k.append([1.0, 0, 0])
                    off.append([0.0, 0, 0])
                else:
                    refs.append([int(i) for i in part[:3]])
                    k.append([float(i) for i in part[3:6]])
                    off.append([float(i) for i in part[6:9]])
            elif part[0] == "verts":
                on = True
            elif part[0].endswith("_scale"):
                scales["xyz".index(part[0][0])] = (int(part[1]), int(part[2]), float(part[3]))
            elif part[0] == "obj_file":
                obj = part[1]
            elif part[0] == "delete_verts":                       # a list of hidden body points follows
                on = False
        self.refs, self.k, self.off, self.scales = A(refs), A(k), A(off), scales
        self.v0, self.uv, groups = read_obj(f"{folder}/{obj}")
        self.faces = [f for g in groups.values() for f in g]
        assert len(self.v0) == len(self.refs), (name, len(self.v0), len(self.refs))

    def points(self, v):
        """Positions in MakeHuman space on the character v."""
        p = (v[self.refs] * self.k[..., None]).sum(1)
        for axis, (a, b, d) in self.scales.items():
            p[:, axis] += self.off[:, axis] * abs(v[a, axis] - v[b, axis]) / d
        return p

    def carried(self, a):
        """Values per body point (weights, offsets) read at the accessory's points."""
        return (a[self.refs] * self.k[..., None]).sum(1)
