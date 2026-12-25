"""Quick pictures while working: blender -b human_01.blend --python look.py -- out_dir view[,view] [prop=value,...] [clip:frame]"""
import sys, os, bpy, math
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, r"c:\Users\kafik\Videos\Blander\lib")
a = sys.argv[sys.argv.index("--") + 1:]
out, views = a[0], a[1].split(",")
rig = bpy.data.objects["RIG_human_01"]
sc = bpy.context.scene
head = bpy.data.objects["BODY_head"]
for kv in (a[2].split(",") if len(a) > 2 and a[2] != "-" else []):
    k, v = kv.split("=")
    if k in rig: rig[k] = type(rig[k])(float(v))
    else: head.data.shape_keys.key_blocks[k].value = float(v)
rig.hide_render = True
def stage():
    sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 32
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.36, .39, .43, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .55
    bpy.ops.mesh.primitive_plane_add(size=30); f = bpy.context.object; m = bpy.data.materials.new("f"); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.20, .21, .225, 1); f.data.materials.append(m); f.name = "FLOOR"
    for loc, s, e, c in (((-2.6, -3.2, 3.4), 1.6, 230, (1, .95, .88)), ((3.4, -2.0, 1.6), 2.2, 85, (.86, .92, 1)), ((1.4, 3.4, 3.0), 1.4, 230, (1, 1, 1)), ((-2.5, 2.5, 2.2), 1.2, 90, (.9, .95, 1))):
        l = bpy.data.lights.new("a", "AREA"); l.size, l.energy, l.color = s, e, c
        o = bpy.data.objects.new("a", l); o.location = loc; o.rotation_euler = (Vector((0, 0, 1.0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(o)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_start = .01
    return cam
cam = stage()
V = {"front": ((0, -5.2, 1.25), (0, 0, .90), 78, (620, 1000)), "back": ((0, 5.2, 1.25), (0, 0, .90), 78, (620, 1000)), "side": ((-5.2, 0, 1.1), (0, 0, .90), 78, (620, 1000)),
     "q": ((-3.0, -4.3, 1.4), (0, 0, .90), 78, (620, 1000)), "face": ((0, -1.05, 1.67), (0, 0, 1.655), 85, (800, 900)), "faceq": ((-.72, -.78, 1.69), (0, 0, 1.655), 85, (800, 900)),
     "hands": ((.95, -1.1, 1.25), (.62, 0, 1.0), 85, (900, 900)), "feet": ((-.8, -1.1, .5), (0, -.05, .1), 60, (900, 700)), "neck": ((-.25, -.9, 1.75), (0, 0, 1.47), 60, (900, 700)), "neckb": ((.4, 1.0, 1.75), (0, 0, 1.47), 60, (900, 700)), "hem": ((-.5, -1.2, .9), (0, 0, .92), 50, (900, 700)),
     "car": ((3.3, -1.0, 1.25), (.3, .0, .80), 85, (1000, 700)), "cars": ((3.6, .02, .85), (.3, .02, .78), 95, (1000, 700)), "carf": ((.95, -1.35, 1.6), (.32, .05, .8), 50, (1000, 700)),
     "seat": ((-2.6, -1.9, 1.3), (0, -.35, .75), 50, (900, 900)), "seats": ((-3.4, -.3, .9), (0, -.35, .72), 50, (900, 800))}
if os.environ.get("REBUILD"):
    import clips
    clips.build(rig, {"head": head}, print)
if os.environ.get("CAR"):
    import clips
    with bpy.data.libraries.load(r"c:\Users\kafik\Videos\Blander\cars\01_retro_coupe\retro_coupe.blend") as (src, dst):
        dst.objects = [n for n in src.objects if not n.startswith(("STUDIO", "LIGHT"))]
    for o in dst.objects:
        if not o.name.startswith("CTRL"): sc.collection.objects.link(o)
        if "_L" in o.name and (o.name.startswith(("DOOR", "GLASS_door", "GLASS_quarter", "HANDLE", "MIRROR", "TRIM_door", "SEAL_door", "INTERIOR_door", "INTERIOR_seatbelt"))): o.hide_render = True
    rig.location, k = clips.seat(rig); rig.scale = (k,) * 3
frames = [None]
if len(a) > 3:
    clip, fr = a[3].split(":")
    import clips; clips.show(rig, head, clip); frames = [int(k) for k in fr.split("-")]
if len(frames) > 1: sc.render.resolution_percentage = 55
os.makedirs(out, exist_ok=True); ps = []
for i, v in enumerate(views):
    l, t, lens, size = V[v]
    cam.location = l; cam.rotation_euler = (Vector(t) - Vector(l)).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = lens
    for fr in frames:
        if fr is not None: sc.frame_set(fr)
        sc.render.resolution_x, sc.render.resolution_y = size; sc.render.filepath = f"{out}/{i}_{v}_{fr or 0:03d}.png"; bpy.ops.render.render(write_still=True); ps.append(sc.render.filepath)
import studio
if len({V[v][3] for v in views}) == 1: studio.sheet(ps, out + "/sheet.png", len(frames) if len(frames) > 1 else min(3, len(ps)))

if os.environ.get("CAR"):
    from mathutils.bvhtree import BVHTree
    dg = bpy.context.evaluated_depsgraph_get()
    pts = lambda n: [bpy.data.objects[n].evaluated_get(dg).matrix_world @ v.co for v in bpy.data.objects[n].evaluated_get(dg).data.vertices]
    top = max(pts("HAIR_short"), key=lambda v: v.z)
    b = bpy.data.objects["BODY"]; mw = b.matrix_world
    gap = [(b.evaluated_get(dg).ray_cast(mw.inverted() @ v, Vector((0, 0, 1)))) for v in (top,)][0]
    print("FIT crown", [round(x, 3) for x in top], "roof above it", round((mw @ gap[1]).z, 3) if gap[0] else None)
    c, u = clips.COUPE_WHEEL, clips.WHEEL_UP; n_ = Vector((1, 0, 0)).cross(u)
    def ring(v):
        r = v - c; h = r.dot(n_); p = r - n_ * h
        return math.hypot(h, p.length - clips.COUPE_RIM) - clips.COUPE_RIM_THICK / 2
    print("FIT trousers to rim mm", round(min(map(ring, pts("OUTFIT_trousers"))) * 1000), " hands to rim mm", round(min(map(ring, pts("BODY_arms"))) * 1000), " shoe front y", round(min(v.y for v in pts("OUTFIT_shoes")), 3), " lowest shoe z", round(min(v.z for v in pts("OUTFIT_shoes")), 3))
    back = max(pts("OUTFIT_shirt"), key=lambda v: v.y); print("FIT rearmost back", [round(x, 3) for x in back])
