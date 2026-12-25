"""Checks of human_01. Run:  blender -b human_01.blend --python validate.py
Prints one line per check (OK or FAIL), writes review/validation.txt and ends with an error code when something fails."""
import json
import os
import struct
import sys
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import body as B
import clips
import head as H
import rig as R

SC = bpy.context.scene
RIG = bpy.data.objects["RIG_human_01"]
PARTS = [o for o in bpy.data.collections["CHAR_human_01"].all_objects if o.type == "MESH"]
HEAD = bpy.data.objects["BODY_head"]
KEYS = HEAD.data.shape_keys
LINES, FAILED = [], []


def check(name, ok, text=""):
    LINES.append(f"{'OK  ' if ok else 'FAIL'}  {name}: {text}")
    print(LINES[-1], flush=True)
    if not ok:
        FAILED.append(name)


def note(name, text):
    LINES.append(f"info  {name}: {text}")
    print(LINES[-1], flush=True)


def points(me, attr="co"):
    a = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get(attr, a)
    return a.reshape(-1, 3).astype(float)


def posed(ob):
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    return points(ev.data)


def weights(ob):
    w = np.zeros((len(ob.data.vertices), len(R.NAMES)))
    idx = [R.NAMES.index(g.name) if g.name in R.NAMES else -1 for g in ob.vertex_groups]
    most = 0
    for v in ob.data.vertices:
        most = max(most, sum(g.weight > 0 for g in v.groups))
        for g in v.groups:
            w[v.index, idx[g.group]] += g.weight
    return w, most


for o in PARTS:                                            # look at every part, also the switched-off options
    for path in ("hide_viewport", "hide_render"):
        o.driver_remove(path)
        setattr(o, path, False)
W = {}

# 1 closed geometry, 2 weights
for o in PARTS:
    me = o.data
    use = np.zeros(len(me.edges), int)
    li = np.empty(len(me.loops), int)
    me.loops.foreach_get("edge_index", li)
    np.add.at(use, li, 1)
    area = np.empty(len(me.polygons))
    me.polygons.foreach_get("area", area)
    check(f"closed {o.name}", (use == 2).all(), f"{len(use)} edges, {(use != 2).sum()} open or shared by more than two faces, {(area < 1e-12).sum()} empty faces")
    W[o.name], most = weights(o)
    err = np.abs(W[o.name].sum(1) - 1).max()
    check(f"weights {o.name}", err < 1e-4 and most <= 4, f"largest error of the sum {err:.1e}, at most {most} bones per point")
visible = ["BODY_head", "HAIR_short", "BODY_arms", "OUTFIT_shirt", "OUTFIT_trousers", "OUTFIT_shoes"]
tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in PARTS}
total = sum(tris[n] for n in visible)
check("triangles", 40000 <= total <= 95000, f"{total} in the casual outfit; " + ", ".join(f"{k} {v}" for k, v in tris.items()))

# 3 every bone moves its own part and nothing else
RIG.animation_data.action = KEYS.animation_data.action = None
for k in KEYS.key_blocks[1:]:
    k.value = 0
for b in RIG.pose.bones:
    b.matrix_basis = Matrix()
bpy.context.view_layer.update()
names = visible + ["BODY_base"]
rest = {n: posed(bpy.data.objects[n]) for n in names}
kids = {n: {n} for n in R.NAMES}
for s in ("Left", "Right"):
    kids[s + "Hand"].add(s + "LowerArmTwist")                 # the forearm twist follows the hand on purpose
for n in reversed(R.NAMES):
    if R.BONES[n][2]:
        kids[R.BONES[n][2]] |= kids[n]
bad, least = [], (1e9, "")
for n in R.NAMES:
    pb = RIG.pose.bones[n]
    pb.rotation_quaternion = Quaternion((1, .6, .4), .35)
    bpy.context.view_layer.update()
    cols = [R.NAMES.index(k) for k in kids[n]]
    count = wrong = 0
    a, b = (np.array(pb.bone.head_local), np.array(pb.bone.tail_local))
    far = 0
    for m in names:
        moved = np.linalg.norm(posed(bpy.data.objects[m]) - rest[m], axis=1) > 1e-5
        share = W[m][:, cols].sum(1)
        wrong += (moved & (share < 1e-6)).sum()
        count += moved.sum()
        own = W[m][:, R.NAMES.index(n)] > .5
        if own.any():
            p = rest[m][own]
            t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
            far = max(far, np.linalg.norm(p - a - t[:, None] * (b - a), axis=1).max())
    pb.rotation_quaternion = Quaternion()
    if count < 60 or wrong or far > .24:
        bad.append((n, int(count), int(wrong), round(far, 3)))
    least = min(least, (count, n))
bpy.context.view_layer.update()
check("bones", not bad, f"{len(R.NAMES)} bones turned one by one; each moves only points of its own part (fewest: {least[1]}, {least[0]} points); problems: {bad or 'none'}")

# 4 every shape key changes only its own region (head's own frame, mm: x to its left, forward, up)
base = points(KEYS.key_blocks[0]) if hasattr(KEYS.key_blocks[0], "vertices") else np.array([d.co for d in KEYS.key_blocks[0].data])
mm = (base * [1, -1, 1] - np.asarray(B.HEAD_AT)) * 1000
AREA = {"eye": (-32, 40), "brow": (-12, 85), "mouth": (-125, -4), "jaw": (-190, 12), "nose": (-75, 30), "cheek": (-125, 0)}
worst = []
for k in KEYS.key_blocks[1:]:
    d = (np.array([q.co for q in k.data]) - base) * [1000, -1000, 1000]
    size = np.linalg.norm(d, axis=1)
    on = size > .15
    n = k.name
    kind = "eye" if n.startswith("eye") else "brow" if n.startswith("brow") else "nose" if n.startswith("nose") else "cheek" if n.startswith("cheek") else "mouth" if n.startswith("mouth") else "jaw"
    if n == "viseme_rest":
        if on.any():
            worst.append((n, "should change nothing"))
        continue
    lo, hi = AREA[kind]
    z, x = mm[on, 2], mm[on, 0]
    if not on.any() or size.max() < 1:
        worst.append((n, f"too small {size.max():.2f} mm"))
    elif z.min() < lo or z.max() > hi:
        worst.append((n, f"reaches from {z.min():.0f} to {z.max():.0f} mm"))
    elif n.endswith("Left") and x.min() < -8 or n.endswith("Right") and x.max() > 8:
        worst.append((n, "touches the other side"))
check("shape keys", not worst, f"{len(KEYS.key_blocks) - 1} keys, each stays in its own area and side; problems: {worst or 'none'}")


# 5..7 the clips
def surface(ob, keep=None):
    p = posed(ob)
    polys = [tuple(f.vertices) for f in ob.data.polygons]
    if keep is not None:
        polys = [f for f in polys if all(keep[i] for i in f)]
    return BVHTree.FromPolygons([Vector(q) for q in p], polys)


def inside(tree, pts):
    """How deep points lie inside a closed surface, metres (0 = outside)."""
    out = np.zeros(len(pts))
    for i, q in enumerate(pts):
        q = Vector(q)
        co, no, _, dist = tree.find_nearest(q, .12)
        if co is not None and (q - co).dot(no) < 0:
            hits, o, dv = 0, q.copy(), Vector((.13, .21, .97)).normalized()          # count the walls on the way out
            while hits < 20:
                c, _, _, _ = tree.ray_cast(o, dv)
                if c is None:
                    break
                hits, o = hits + 1, c + dv * 1e-5
            out[i] = dist if hits % 2 else 0
    return out


ob = {n: bpy.data.objects[n] for n in names}
col = lambda m, *b: W[m][:, [R.NAMES.index(n) for n in b]].sum(1)
arm_out, leg = {}, {}
for s in ("Left", "Right"):
    arm_out[s] = col("BODY_arms", *[n for n in R.NAMES if n.startswith(s) and ("Hand" in n or "Thumb" in n or any(f in n for f in ("Index", "Middle", "Ring", "Little")) or "LowerArm" in n)]) > .98
    leg[s] = col("OUTFIT_trousers", s + "UpperLeg", s + "LowerLeg") > .9
shoe = {s: col("OUTFIT_shoes", s + "Foot", s + "Toes") > .5 for s in ("Left", "Right")}
low = min(o.min() for o in (rest["OUTFIT_shoes"][:, 2],))
for clip, (fn, frames, loops) in clips.CLIPS.items():
    clips.show(RIG, HEAD, clip)
    deep = {"arm in body": 0, "leg in leg": 0}
    at = {}
    lowest = 1.0
    for fr in np.unique(np.linspace(1, frames + 1, 23).round().astype(int)):
        SC.frame_set(int(fr))
        arms, tr, shoes = posed(ob["BODY_arms"]), posed(ob["OUTFIT_trousers"]), posed(ob["OUTFIT_shoes"])
        lowest = min(lowest, shoes[:, 2].min())
        solid = [surface(ob["OUTFIT_shirt"]), surface(ob["OUTFIT_trousers"])]
        for s in ("Left", "Right"):
            for t in solid:
                d = inside(t, arms[arm_out[s]][::3]).max()
                if d > deep["arm in body"]:
                    deep["arm in body"], at["arm in body"] = d, int(fr)
        one = BVHTree.FromPolygons([Vector(q) for q in tr], [tuple(f.vertices) for f in ob["OUTFIT_trousers"].data.polygons if all(leg["Right"][i] for i in f.vertices)])
        for pts in (tr[leg["Left"]][::2], shoes[shoe["Left"]][::4]):
            for q in pts:                                              # open tube: use the facing of the nearest wall
                co, no, _, dist = one.find_nearest(Vector(q), .05)
                if co is not None and (Vector(q) - co).dot(no) < 0 and abs((Vector(q) - co).normalized().dot(no)) > .9 and dist > deep["leg in leg"]:
                    deep["leg in leg"], at["leg in leg"] = dist, int(fr)
    check(f"crossing {clip}", max(deep.values()) < .015, ", ".join(f"{k} {v * 1000:.0f} mm" + (f" (frame {at[k]})" if v else "") for k, v in deep.items()))
    if not clip.startswith(("sit", "turn")):
        check(f"ground {clip}", -.006 < lowest < .012, f"lowest point of the shoes {lowest * 1000:.1f} mm")
    if loops:
        SC.frame_set(1)
        a = {b.name: b.matrix.copy() for b in RIG.pose.bones}
        SC.frame_set(frames + 1)
        gap = max((RIG.pose.bones[n].matrix.translation - m.translation).length for n, m in a.items())
        check(f"loop {clip}", gap < 1e-4, f"first and last frame differ by {gap * 1000:.3f} mm")

for clip, speed, limit in (("walk", clips.WALK_SPEED, 20), ("run", clips.RUN_SPEED, 40)):
    clips.show(RIG, HEAD, clip)
    frames = clips.CLIPS[clip][1]
    P = []
    for fr in range(1, frames + 2):
        SC.frame_set(fr)
        p = posed(ob["OUTFIT_shoes"])
        p[:, 1] -= speed * (fr - 1) / clips.FPS                      # the character walks towards -Y
        P.append(p)
    for s in ("Left", "Right"):
        drift, longest, run = np.zeros(2), 0, 0
        for i in range(2 * frames):                                    # two rounds, so that every step is seen whole
            a, b = P[i % frames], P[i % frames + 1]
            touch = shoe[s] & (a[:, 2] < .003) & (b[:, 2] < .003)
            if touch.sum() < 3:
                drift, run = np.zeros(2), 0
                continue
            drift = drift + (b - a)[touch][:, :2].mean(0)
            longest = max(longest, np.linalg.norm(drift))
        check(f"foot sliding {clip} {s}", longest * 1000 < limit, f"{longest * 1000:.1f} mm during one step at {speed} m/s (limit {limit})")

# talking and blinking are really in the clips
for clip, need in (("idle", ["eyeBlinkLeft", "eyeBlinkRight"]), ("talk", ["viseme_" + v for v in ("A", "E", "I", "O", "U", "MBP", "FV", "L")] + ["eyeBlinkLeft"])):
    clips.show(RIG, HEAD, clip)
    top = {n: 0 for n in need}
    for fr in range(1, clips.CLIPS[clip][1] + 2):
        SC.frame_set(fr)
        for n in need:
            top[n] = max(top[n], KEYS.key_blocks[n].value)
    check(f"face in {clip}", min(top.values()) > .6, ", ".join(f"{k} {v:.2f}" for k, v in top.items()))

# the closed eye: no part of the eyeball shows through the lids
clips.show(RIG, HEAD, "idle")
KEYS.animation_data.action = None
KEYS.key_blocks["eyeBlinkLeft"].value = KEYS.key_blocks["eyeBlinkRight"].value = 1
SC.frame_set(1)
KEYS.key_blocks["eyeBlinkLeft"].value = KEYS.key_blocks["eyeBlinkRight"].value = 1
bpy.context.view_layer.update()
p = posed(HEAD)
slot = [m.name for m in HEAD.data.materials]
eye = {i for f in HEAD.data.polygons if slot[f.material_index] == "EYE" for i in f.vertices}
skin = BVHTree.FromPolygons([Vector(q) for q in p], [tuple(f.vertices) for f in HEAD.data.polygons if slot[f.material_index] == "SKIN"])
hm = RIG.pose.bones["Head"].matrix @ RIG.data.bones["Head"].matrix_local.inverted()
ahead = (hm.to_3x3() @ Vector((0, -1, 0))).normalized()
seen = sum(skin.ray_cast(Vector(p[i]) + ahead * 1e-5, ahead)[0] is None for i in eye)
if seen:
    note("open spots", str([[round(c * 1000, 1) for c in (hm.inverted() @ Vector(p[i]) - Vector((0, 0, 1.660)))] for i in eye if skin.ray_cast(Vector(p[i]) + ahead * 1e-5, ahead)[0] is None]))
check("closed eyes", seen == 0, f"{seen} of {len(eye)} eyeball points can still be seen from the front")
for k in KEYS.key_blocks[1:]:
    k.value = 0

# 8 the game files
clips.show(RIG, HEAD, "walk")
SC.frame_set(9)
ref = posed(ob["OUTFIT_trousers"])
want = {"human_01.glb": visible, "human_01_driver.glb": ["BODY_head", "OPTION_racing_suit", "OPTION_gloves", "OUTFIT_shoes", "OPTION_helmet"], "human_01_all_parts.glb": [o.name for o in PARTS]}
for name, parts in want.items():
    path = os.path.join(HERE, "game", name)
    raw = open(path, "rb").read()
    g = json.loads(raw[20:20 + struct.unpack("<I", raw[12:16])[0]])
    joints = {g["nodes"][i]["name"] for i in g["skins"][0]["joints"]}
    anims = {a["name"] for a in g["animations"]}
    ex = next(m for m in g["meshes"] if "head" in m["name"])
    keys = ex.get("extras", {}).get("targetNames", [])
    ok = joints == set(R.NAMES) and anims == set(clips.CLIPS) and set(keys) == {k.name for k in KEYS.key_blocks[1:]} and {n["name"] for n in g["nodes"] if "mesh" in n} == set(parts)
    face = [a for a in g["animations"] if any(c["target"]["path"] == "weights" for c in a["channels"])]
    lens = {a["name"]: max(g["accessors"][s["input"]]["max"][0] for s in a["samplers"]) for a in g["animations"]}
    times = max(abs(lens[c] - v[1] / clips.FPS) for c, v in clips.CLIPS.items())
    check(f"file {name}", ok and len(face) == len(anims) and times < .02, f"{len(raw) / 1e6:.1f} MB, {len(joints)} bones, {len(keys)} shape keys, {len(anims)} clips, face curves in {len(face)}, length error {times:.3f} s, parts {len(parts)}")

before = set(bpy.data.objects)
acts = set(bpy.data.actions)
bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "game", "human_01.glb"))
new = [o for o in bpy.data.objects if o not in before]
arm = next(o for o in new if o.type == "ARMATURE")
get = lambda n: next(o for o in new if o.type == "MESH" and o.name.startswith(n))
got = {a.name.split(".")[0]: a for a in bpy.data.actions if a not in acts}
kb = get("BODY_head").data.shape_keys
check("read back", {b.name for b in arm.data.bones} == set(R.NAMES) and {k.name for k in kb.key_blocks[1:]} == {k.name for k in KEYS.key_blocks[1:]} and set(clips.CLIPS) <= set(got),
      f"{len(arm.data.bones)} bones, {len(kb.key_blocks) - 1} shape keys, clips {sorted(got)}")
arm.animation_data_create()
for t in list(arm.animation_data.nla_tracks):
    t.mute = True
arm.animation_data.action = got["walk"]
arm.animation_data.action_slot = next(s for s in got["walk"].slots if s.target_id_type == "OBJECT")
best = 1e9
for fr in (8, 9):                                                      # the reader starts at frame 0 or 1
    SC.frame_set(fr)
    t = get("OUTFIT_trousers")
    ev = t.evaluated_get(bpy.context.evaluated_depsgraph_get())
    q = points(ev.data) @ np.array(ev.matrix_world.to_3x3()).T + np.array(ev.matrix_world.translation)
    tree = BVHTree.FromPolygons([Vector(x) for x in ref], [tuple(f.vertices) for f in ob["OUTFIT_trousers"].data.polygons])
    best = min(best, max(tree.find_nearest(Vector(x))[3] for x in q[::5]))
check("read back shape", best < .001, f"trousers in walk frame 9 differ by at most {best * 1000:.2f} mm from the .blend")
arm.animation_data.action = None
for b in arm.pose.bones:
    b.matrix_basis = Matrix()
bpy.context.view_layer.update()
allp = np.concatenate([posed(get(n)) @ np.array(get(n).matrix_world.to_3x3()).T for n in visible])
f = posed(get("BODY_head")) @ np.array(get("BODY_head").matrix_world.to_3x3()).T
nose = f[(f[:, 2] > 1.58) & (f[:, 2] < 1.66)]
check("size and direction", 1.74 < np.ptp(allp[:, 2]) < 1.83 and -nose[:, 1].min() > nose[:, 1].max(), f"{np.ptp(allp[:, 2]):.3f} m tall, looks along -Y in Blender, +Z in glTF")

LINES.append(f"\n{len([l for l in LINES if l.startswith('OK')])} checks passed, {len(FAILED)} failed")
print(LINES[-1])
os.makedirs(os.path.join(HERE, "review"), exist_ok=True)
open(os.path.join(HERE, "review", "validation.txt"), "w", encoding="utf-8").write("\n".join(LINES) + "\n")
sys.stdout.flush()
os._exit(1 if FAILED else 0)
