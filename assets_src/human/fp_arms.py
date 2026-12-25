"""The first-person arms of one body: hands and forearms of the same mesh as the person, plus the sleeve of every outfit.
They are written as their own small file, with only the bones of the arms, for characters/arms.gd to pose."""
import os

import bpy
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree

import body as B
import clothes as C
import mh
import rig as R
import tactical as T
from sdf import A, step
from spec import V

FROM = 140.0          # millimetres along the arm where the bare skin starts, under every sleeve
TRIANGLES = 5200      # one arm with its hand
TOP = 45.0            # where the sleeves are closed, behind the camera
RINGS, AROUND = 6.0, 32
# name: (end along the arm, room over the skin, radius profile as (along, radius) in millimetres, how deep the folds are)
SLEEVES = {
    "tshirt": (205, 4.5, [(45, 56), (120, 53), (205, 47)], 1.6),
    "panjabi": (505, 5.0, [(45, 57), (120, 52), (260, 46), (330, 43), (450, 37), (505, 33)], 2.6),
    "kameez": (425, 4.0, [(45, 55), (120, 50), (260, 43), (330, 41), (425, 35)], 2.2),
    "happi": (335, 7.0, [(45, 58), (150, 62), (335, 68)], 2.6),
    "jacket": (325, 13.0, [(45, 60), (125, 56), (190, 50), (260, 50), (295, 56), (325, 45)], 4.0),
    "tactical": (315, 3.0, [(45, 50), (120, 45), (230, 37), (315, 33)], .7),
    "rashguard": (505, 2.2, [(45, 52), (120, 46), (260, 36), (330, 36), (505, 26)], .7),
}


def skeleton():
    """The bones of both arms, placed like those of the whole person."""
    arm = bpy.data.armatures.new("RIG_arms")
    ob = bpy.data.objects.new("RIG_arms", arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    for n in ("Left", "Right"):
        side = 1 if n == "Left" else -1
        names = [n + k for k in ("UpperArm", "LowerArm", "LowerArmTwist", "Hand")]
        names += [b for b in R.NAMES if b.startswith(n) and any(f in b for f in mh.FINGER_BONES)]
        for name in names:
            head, tail, parent = R.BONES[name]
            e = arm.edit_bones.new(name)
            e.head, e.tail = R.to_blender(head), R.to_blender(tail)
            e.align_roll(Vector((B.BACK[0] * side, 0, B.BACK[2])))
            if parent in arm.edit_bones:
                e.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def mirrored(p):
    """The same point on the left side, where the arm frame is measured."""
    return p * np.where(p[..., :1] < 0, A([-1, 1, 1]), A([1, 1, 1]))


def arm_weights(p, a):
    """Upper arm, lower arm, twist and hand by the distance along the arm, so skin and sleeve bend alike."""
    w = R.Weights(len(p))
    for n, share in (("Left", (p[:, 0] > 0).astype(float)), ("Right", (p[:, 0] <= 0).astype(float))):
        R.arm_weights(w, a, share, n)
    return w.done()


def smooth(ob, weights, levels):
    """A rounder mesh with the same map and weights, thinned again to what the arms may cost."""
    for i, name in enumerate(R.NAMES):
        col = weights[:, i]
        if col.any():
            group = ob.vertex_groups.new(name=name)
            for v in np.nonzero(col)[0]:
                group.add([int(v)], float(col[v]), "REPLACE")
    sub = ob.modifiers.new("round", "SUBSURF")
    sub.levels = levels
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons) * 4 ** levels
    cut = ob.modifiers.new("thin", "DECIMATE")
    cut.ratio = min(TRIANGLES * 2 / tris, 1.0)
    cut.use_symmetry, cut.symmetry_axis = True, "X"
    mesh = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    ob.modifiers.clear()
    ob.data = mesh


def skin(rig, part, log):
    """Both arms with hands, cut from the person's skin."""
    v0, weights, ids, faces, uv = part
    v = v0[ids]
    a = B.to_arm(mirrored(v))[:, 0]
    hand = step(B.WRIST - 40, B.WRIST - 6, a)[:, None]
    w = arm_weights(v, a) * (1 - hand) + weights[ids] * hand
    me = bpy.data.meshes.new("ARM")
    me.from_pydata((v * A([1, -1, 1])).tolist(), [], faces)
    me.polygons.foreach_set("use_smooth", [True] * len(faces))
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", uv.astype(np.float32).ravel())
    ob = bpy.data.objects.new("ARM", me)
    bpy.context.scene.collection.objects.link(ob)
    smooth(ob, w, 1)
    ob.data.materials.clear()
    material = bpy.data.materials.new("SKIN")
    ob.data.materials.append(material)
    white = ob.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    white.data.foreach_set("color", np.ones(len(ob.data.vertices) * 4, np.float32))
    ob.data.color_attributes.active_color = white
    ob.parent = rig
    ob.modifiers.new("Skeleton", "ARMATURE").object = rig
    log(f"ARM: {sum(len(p.vertices) - 2 for p in ob.data.polygons)} triangles for both")


class Cross:
    """The outline of the skin of the left arm around any place along it."""

    def __init__(self, v):
        self.a = B.to_arm(v)

    def ring(self, a, angles):
        near = self.a[np.abs(self.a[:, 0] - a) < 14]
        if len(near) < 8:
            near = self.a[np.argsort(np.abs(self.a[:, 0] - max(a, 130)))[:60]]
        centre = (near[:, 1:].max(0) + near[:, 1:].min(0)) / 2
        off = near[:, 1:] - centre
        at = np.arctan2(off[:, 1], off[:, 0])
        r = np.linalg.norm(off, axis=1)
        out = np.array([r[np.abs(np.angle(np.exp(1j * (at - t)))) < .45].max(initial=0) for t in angles])
        return centre, np.where(out > 0, out, np.median(r))


def sleeve(rig, name, cross, make, geo):
    end, ease, profile, deep = SLEEVES[name]
    angles = np.arange(AROUND) * 2 * np.pi / AROUND
    along = np.linspace(TOP, end, int((end - TOP) / RINGS) + 1)
    rings = [cross.ring(a, angles) for a in along]
    centres = np.array([c for c, _ in rings])
    radii = np.array([r for _, r in rings])
    for _ in range(12):                                   # the cloth bridges the small dips of the skin
        centres[1:-1] = (centres[:-2] + centres[1:-1] + centres[2:]) / 3
        radii[1:-1] = np.maximum(radii[1:-1], (radii[:-2] + radii[1:-1] + radii[2:]) / 3)
    base = np.interp(along, *np.array(profile).T) * V["arm"]
    r = np.maximum(radii + ease, base[:, None])
    s, t = along[:, None], angles[None, :]
    # creases that gather in the crook of the elbow and above the cuff, and a few long loose folds
    elbow = np.exp(-((s - B.UPPER) / 55) ** 2)
    cuff = np.exp(-((s - end + 55) / 30) ** 2) * (end > 400)
    wave = np.sin(s / 7.5 + 2.2 * np.sin(t * 2 + s / 60) + np.sin(t * 3 - 1.3))
    r = r + deep * (elbow * 1.5 + cuff) * np.abs(wave) ** .6 * np.sign(wave)
    r = r + deep * .8 * np.sin(t * 3 + s / 45) * np.sin(s / 33 + t)
    r = np.maximum(r, radii + 1.6)
    drop = step(130, 320, along)[:, None] * 17 if name == "happi" else 0 * along[:, None]
    w = centres[:, :1] + r * np.cos(t)
    back = centres[:, 1:] + r * np.sin(t)
    back = back - drop * np.maximum(-np.sin(t), 0) ** 2          # the wide coat sleeve hangs below the arm
    points = np.stack([np.repeat(s, AROUND, 1), w, back], -1)
    # the hem: a rolled edge, then the cloth turns inside and goes back up
    last = points[-1]
    mid = last.mean(0)
    mid = A([end, mid[1], mid[2]])
    hem = []
    for step_along, out in ((-7, 1.5), (-.5, 1.8), (1.2, -.2), (-.5, -2.6), (-30, -3.0)):
        off = last - mid
        off[:, 0] = 0
        hem.append(mid + off * (1 + out / np.linalg.norm(off, axis=1, keepdims=True)) + A([step_along, 0, 0]))
    grid = np.concatenate([points[along < end - 9], np.array(hem)])
    rows = len(grid)
    v = grid.reshape(-1, 3)
    faces = [(i * AROUND + j, (i + 1) * AROUND + j, (i + 1) * AROUND + (j + 1) % AROUND, i * AROUND + (j + 1) % AROUND)
             for i in range(rows - 1) for j in range(AROUND)]
    faces.append(tuple(range(AROUND)))
    shade = np.ones(len(v))
    shade[:(rows - 5) * AROUND] = 1 - .16 * np.clip(-wave, 0, 1)[:rows - 5].ravel() * np.clip(elbow + cuff, 0, 1).repeat(AROUND, 1)[:rows - 5].ravel()
    shade[-2 * AROUND:] = .55
    left = B.from_arm(v)
    both = np.concatenate([left, left * A([-1, 1, 1])])
    faces += [tuple(i + len(v) for i in f[::-1]) for f in faces]
    a = np.concatenate([v[:, 0], v[:, 0]])
    uv = np.tile(np.stack([np.tile(np.arange(AROUND) / AROUND * 1.2, rows), v[:, 0] / 240], 1), (2, 1))
    corner = np.array([uv[i] for f in faces for i in f])
    seam = corner.copy()                                        # the last strip of a ring must not run back over the cloth
    start = 0
    for f in faces:
        n = len(f)
        u = seam[start:start + n, 0]
        if n == 4 and u.max() - u.min() > .6:
            u[u < .6] += 1.2
        start += n
    ob = make("SLEEVE_" + name, geo(both, faces, ["TOP"]), arm_weights(both, a), rig, uv=seam,
              paint=np.tile(shade, 2)[:, None] * np.ones((1, 3)), uv2=np.stack([both[:, 0], both[:, 2]], 1))
    ob.data.validate()


def gloves(rig, part, make, geo):
    """Fingerless gloves over both hands."""
    v0, _, ids, _, _ = part
    mesh = next(o for o in rig.children if o.name.startswith("ARM")).data
    v = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", v)
    v = v.reshape(-1, 3) * A([1, -1, 1])
    faces = [tuple(p.vertices) for p in mesh.polygons]
    bone = np.array(R.NAMES)[mh.weights(R.NAMES).argmax(1)][ids]
    tree = KDTree(len(ids))
    for i, p in enumerate(v0[ids]):
        tree.insert(p, i)
    tree.balance()
    near = [tree.find(p)[1] for p in v]
    a = B.to_arm(mirrored(v))[:, 0]
    keep, faces, slot, lift = T.glove(v, faces, bone[near], a, B.WRIST)
    n = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("normal", n)
    n = n.reshape(-1, 3)[keep] * A([1, -1, 1])
    out = v[keep] + n * lift[:, None]
    hand = step(B.WRIST - 40, B.WRIST - 6, a[keep])[:, None]
    weights = arm_weights(out, a[keep]) * (1 - hand) + mh.weights(R.NAMES)[ids][np.array(near)[keep]] * hand
    make("GLOVES", geo(out, faces, ["GLOVE", "GEAR"], slot), weights, rig)


def build(folder, sex, part, make, geo, collection, log):
    """part: (skin points, skin weights, point ids, faces, map places) of the arm faces of the whole person."""
    rig = skeleton()
    bpy.context.scene.collection.objects.unlink(rig)
    collection.objects.link(rig)
    skin(rig, part, log)
    gloves(rig, part, make, geo)
    v0, _, ids, _, _ = part
    cross = Cross(v0[ids][v0[ids][:, 0] > 0])
    for name in SLEEVES:
        sleeve(rig, name, cross, make, geo)
    path = os.path.join(folder, "models", f"arms_{sex}.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False, export_animations=False,
                              export_skins=True, export_def_bones=False, export_influence_nb=4, export_morph=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_image_format="NONE",
                              export_extras=False, export_cameras=False, export_lights=False, export_texcoords=True)
    log(f"arms file {path}: {os.path.getsize(path) / 1e3:.0f} KB")
