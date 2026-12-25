"""Review pictures of human_01. Run:  blender -b human_01.blend --python render_review.py -- [part,part]
Parts: body, face, talk, mood, hands, walk, run, moves, sit, driver, coupe, colors. Without a list all of them are made."""
import os
import sys
import tempfile
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path[:0] = [HERE, os.path.join(ROOT, "lib")]
import clips
import studio

OUT = os.path.join(HERE, "review")
TMP = tempfile.mkdtemp(prefix="human_01_")
COUPE = os.path.join(ROOT, "cars", "01_retro_coupe", "retro_coupe.blend")
want = sys.argv[sys.argv.index("--") + 1].split(",") if "--" in sys.argv else None
SC = bpy.context.scene
RIG, HEAD = bpy.data.objects["RIG_human_01"], bpy.data.objects["BODY_head"]
KEYS = HEAD.data.shape_keys
RIG.hide_render = True
SC.render.engine = "BLENDER_EEVEE"
SC.eevee.taa_render_samples = 48
START = {k: (list(RIG[k]) if hasattr(RIG[k], "__len__") else RIG[k]) for k in ("outfit", "gloves", "helmet", "skin_color", "hair_color", "shirt_color", "trouser_color", "suit_color")}


def stage():
    w = bpy.data.worlds.new("review")
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs[0].default_value, bg.inputs[1].default_value = (.50, .53, .57, 1), .60
    SC.world = w
    bpy.ops.mesh.primitive_plane_add(size=60)
    floor = bpy.context.object
    m = bpy.data.materials.new("review_floor")
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.30, .315, .335, 1)
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .9
    floor.data.materials.append(m)
    lamps = []
    for at, size, power, color in (((-2.4, -3.4, 3.2), 1.8, 210, (1, .96, .90)), ((3.4, -2.4, 1.8), 2.4, 95, (.88, .93, 1)), ((1.6, 3.2, 3.0), 1.4, 200, (1, 1, 1)), ((-2.6, 2.4, 2.4), 1.2, 110, (.92, .96, 1))):
        d = bpy.data.lights.new("review", "AREA")
        d.size, d.energy, d.color = size, power, color
        o = bpy.data.objects.new("review", d)
        o.location = at
        o.rotation_euler = (Vector((0, 0, 1.1)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        SC.collection.objects.link(o)
        lamps.append(o)
    cam = bpy.data.objects.new("review_cam", bpy.data.cameras.new("review_cam"))
    cam.data.clip_start = .02
    SC.collection.objects.link(cam)
    SC.camera = cam
    return cam, floor


CAM, FLOOR = stage()


def shot(path, at, look, lens, size):
    CAM.location, CAM.data.lens = at, lens
    CAM.rotation_euler = (Vector(look) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    SC.render.resolution_x, SC.render.resolution_y = size
    SC.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


def final(name):
    return os.path.join(OUT, name)


def tmp(i):
    return os.path.join(TMP, f"{i}.png")


def pose(clip, frame, face=None):
    clips.show(RIG, HEAD, clip)
    SC.frame_set(frame)
    if face is not None:
        KEYS.animation_data.action = None
        for k in KEYS.key_blocks[1:]:
            k.value = face.get(k.name, 0)
        bpy.context.view_layer.update()


def setting(**kw):
    for k, v in {**START, **kw}.items():
        RIG[k] = v
    RIG.update_tag()
    bpy.context.view_layer.update()


BODY = {"front": (0, -7.0, 1.15), "side": (-7.0, 0, 1.1), "back": (0, 7.0, 1.15), "three_quarter": (-3.9, -5.8, 1.35)}
FACE, FACEQ, EYES = (0, -1.45, 1.665), (-.86, -1.17, 1.69), (0, -.03, 1.655)
TALL = (760, 1300)


def body():
    pose("idle", 1)
    ps = [shot(final(f"0{i}_{n}.png"), at, (0, 0, .90), 118, TALL) for i, (n, at) in enumerate(BODY.items(), 1)]
    studio.sheet(ps, final("00_overview.png"), 4)


def face():
    for name, at, f in (("05_face.png", FACE, {}), ("06_face_three_quarter.png", FACEQ, {}), ("07_blink.png", FACE, {"eyeBlinkLeft": 1, "eyeBlinkRight": 1})):
        pose("idle", 1, f)
        shot(final(name), at, EYES, 118, (1000, 1100))


def faces(name, items, cols):
    ps = []
    for i, f in enumerate(items):
        pose("idle", 1, f)
        ps.append(shot(tmp(f"{name}{i}"), (-.38, -1.38, 1.65), (0, -.03, 1.645), 128, (520, 560)))
    studio.sheet(ps, final(name), cols)


def talk():
    faces("08_talking_sheet.png", [{"viseme_" + v: 1} for v in ("rest", "A", "E", "I", "O", "U", "MBP", "FV", "L")], 3)


def mood():
    two = lambda n, v=1: {n + "Left": v, n + "Right": v}
    faces("09_expressions_sheet.png", [two("mouthSmile"), two("mouthFrown"), {"browInnerUp": 1, **two("browOuterUp")}, two("browDown"), {"jawOpen": 1}, {"eyeBlinkLeft": 1, **two("mouthSmile", .6)}], 3)


def hands():
    ps = []
    pose("idle", 1)
    h = RIG.matrix_world @ RIG.pose.bones["LeftMiddleProximal"].matrix.translation
    ps.append(shot(tmp("h0"), h + Vector((.75, -.55, .25)), h, 118, (800, 800)))
    ps.append(shot(tmp("h1"), h + Vector((.10, -.95, .10)), h, 118, (800, 800)))
    pose("wave", 40)
    h = RIG.matrix_world @ RIG.pose.bones["RightMiddleProximal"].matrix.translation
    ps.append(shot(tmp("h2"), h + Vector((0, -.95, 0)), h, 100, (800, 800)))
    ps.append(shot(tmp("h3"), h + Vector((-.35, .88, .1)), h, 100, (800, 800)))
    studio.sheet(ps, final("10_hands.png"), 4)


def strip(name, clip, frames, at, cols):
    ps = []
    for i, f in enumerate(frames):
        pose(clip, f)
        ps.append(shot(tmp(f"{name}{i}"), at, (0, 0, .90), 105, (480, 760)))
    studio.sheet(ps, final(name), cols)


def walk():
    strip("11_walk_sheet.png", "walk", range(1, 33, 4), (-7.0, -1.2, 1.1), 8)


def run():
    strip("12_run_sheet.png", "run", (1, 4, 6, 9, 11, 14, 16, 19), (-7.0, -1.2, 1.1), 8)


def moves():
    ps = []
    for i, (c, f) in enumerate((("wave", 26), ("wave", 40), ("talk", 46), ("talk", 80), ("stand_up", 1), ("stand_up", 24), ("stand_up", 38), ("stand_up", 66))):
        pose(c, f)
        ps.append(shot(tmp(f"m{i}"), BODY["three_quarter"], (0, .1, .92), 100, (480, 760)))
    studio.sheet(ps, final("13_wave_talk_stand_sheet.png"), 8)


def sit():
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, .36, clips.CHAIR / 2 - .012))
    box = bpy.context.object
    box.scale = (.52, .46, clips.CHAIR - .024)
    box.data.materials.append(FLOOR.data.materials[0])
    pose("stand_up", 1)
    shot(final("14_sitting.png"), (-4.0, -5.0, 1.5), (0, .05, .68), 105, (1000, 1100))
    bpy.data.objects.remove(box)


def driver():
    setting(outfit=1, gloves=1, helmet=1)
    pose("idle", 1)
    ps = [shot(tmp(f"d{i}"), at, (0, 0, .92), 118, TALL) for i, at in enumerate((BODY["front"], BODY["three_quarter"], BODY["back"]))]
    setting(outfit=1, gloves=1)
    ps.append(shot(tmp("d3"), BODY["three_quarter"], (0, 0, .90), 118, TALL))
    studio.sheet(ps, final("15_racing_outfit.png"), 4)
    setting()


def colors():
    ps = []
    looks = ({"skin_color": (.17, .075, .040), "hair_color": (.008, .006, .005), "shirt_color": (.55, .50, .40), "trouser_color": (.035, .05, .09)},
             {"skin_color": (.36, .175, .095), "hair_color": (.012, .008, .006), "shirt_color": (.42, .06, .04), "trouser_color": (.10, .085, .065)},
             {"skin_color": (.62, .36, .25), "hair_color": (.24, .115, .040), "shirt_color": (.05, .17, .08), "trouser_color": (.16, .14, .11)},
             {"skin_color": (.27, .125, .068), "hair_color": (.02, .012, .008), "outfit": 1, "gloves": 1, "suit_color": (.02, .07, .30)})
    for i, k in enumerate(looks):
        setting(**k)
        pose("idle", 1)
        ps.append(shot(tmp(f"c{i}"), BODY["three_quarter"], (0, 0, .90), 118, TALL))
    studio.sheet(ps, final("16_color_options.png"), 4)
    setting()


def coupe():
    with bpy.data.libraries.load(COUPE) as (src, dst):
        dst.objects = [n for n in src.objects if not n.startswith(("STUDIO", "LIGHT", "CTRL"))]
    door = ("DOOR", "GLASS_door", "HANDLE", "MIRROR", "TRIM_door", "SEAL_door", "INTERIOR_door", "INTERIOR_seatbelt")
    for o in dst.objects:
        SC.collection.objects.link(o)
        if o.name.startswith(door) and "_L" in o.name:
            o.hide_render = True
    RIG.location, k = clips.seat(RIG)
    RIG.scale = (k,) * 3
    pose("sit_drive", 1)
    shot(final("17_in_the_coupe.png"), (3.5, -1.25, 1.22), (.3, .03, .79), 88, (1500, 1000))
    ps = []
    for i, f in enumerate((31, 91)):
        pose("turn_wheel", f)
        ps.append(shot(tmp(f"w{i}"), (2.6, .55, 1.02), (.3, -.02, .80), 80, (900, 700)))
    studio.sheet(ps, final("18_turn_wheel.png"), 2)
    setting(outfit=1, gloves=1)
    pose("sit_drive", 1)
    shot(final("19_racing_driver_in_the_coupe.png"), (3.5, -1.25, 1.22), (.3, .03, .79), 88, (1500, 1000))
    setting()


os.makedirs(OUT, exist_ok=True)
for fn in (body, face, talk, mood, hands, walk, run, moves, sit, driver, colors, coupe):        # the coupe comes last, it changes the scene
    if want is None or fn.__name__ in want:
        fn()
        print("REVIEW", fn.__name__, flush=True)
