"""The camp's army truck as a vehicle one can drive: the cargo truck of the yard with wheels, doors and a
steering wheel as parts that move, under the names `vehicles/car.gd` looks for.

blender -b --factory-startup -P art/camp_truck.py
"""
import json
import math
import pathlib
import sys

import bpy
from mathutils import Vector

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from camp_lib import Camp                                           # noqa: E402
from camp_things import use_rects                                   # noqa: E402
from camp_outdoor import wheel                                      # noqa: E402
import camp_vehicles                                                # noqa: E402

ZONE = HERE.parent / "zones/camp"
HUBS = {"FL": (1.04, 0.56, 2.35), "FR": (-1.04, 0.56, 2.35), "RL": (1.04, 0.56, -2.3), "RR": (-1.04, 0.56, -2.3)}
HINGE = (1.17, 1.2, 1.9)                 # the left door's front edge
STEERING = (0.5, 1.93, 1.66)
## name the model gives -> (name the game sees, colour, roughness, metal)
MATERIALS = {
    "paint_olive": ("PAINT", (0.07, 0.09, 0.04), 0.65, 0.1), "canvas": ("CANVAS", (0.12, 0.12, 0.065), 1.0, 0.0),
    "metal_dark": ("STEEL", (0.035, 0.04, 0.035), 0.55, 0.5), "black": ("BLACK", (0.012, 0.012, 0.012), 0.7, 0.0),
    "rubber": ("TYRE", (0.015, 0.015, 0.014), 0.92, 0.0), "glass": ("GLASS", (0.02, 0.035, 0.04), 0.05, 0.6),
    "planks": ("BED_LINER", (0.12, 0.075, 0.04), 0.85, 0.0), "rust": ("RUST", (0.11, 0.05, 0.028), 0.8, 0.4),
    "paint_red": ("LAMP_RED", (0.35, 0.01, 0.005), 0.3, 0.0), "lamp_glow": ("LAMP_WHITE", (0.8, 0.77, 0.66), 0.2, 0.0),
    "signs": ("PLATE", (0.55, 0.55, 0.5), 0.6, 0.0), "steel": ("CHROME", (0.3, 0.31, 0.32), 0.3, 0.9),
}

materials = {}


def material(name):
    game, colour, rough, metal = MATERIALS[name]
    if game not in materials:
        made = materials[game] = bpy.data.materials.new(game)
        made.use_nodes = True
        made.use_backface_culling = True             # the cab is a shell: from inside one looks out through it
        shader = made.node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value = (*colour, 1.0)
        shader.inputs["Roughness"].default_value = rough
        shader.inputs["Metallic"].default_value = metal
    return materials[game]


def blender(p):
    return Vector((p[0], -p[2], p[1]))


def node(name, pivot=(0, 0, 0), parent=None, model=None):
    """An object at `pivot` (game coordinates) holding the geometry of `model`."""
    data = None
    if model:
        verts, faces, slots, mats, smooths = [], [], [], [], []
        for (_, mat), (v, f, _, s) in model.parts.items():
            start = len(verts)
            verts.extend(blender(p - Vector(pivot)) for p in v)
            faces.extend(tuple(i + start for i in face) for face in f)
            smooths.extend(s)
            slots.extend([len(mats)] * len(f))
            mats.append(material(mat))
        data = bpy.data.meshes.new(name)
        data.from_pydata(verts, [], faces)
        for mat in mats:
            data.materials.append(mat)
        data.polygons.foreach_set("material_index", slots)
        data.polygons.foreach_set("use_smooth", smooths)
        data.update()
    made = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(made)
    made.location = blender(Vector(pivot) - Vector(parent.pivot if parent else (0, 0, 0)))
    made.pivot = pivot
    if parent:
        made.parent = parent
    return made


def body():
    m = Camp("truck_body")
    camp_vehicles.truck(m, (2.35, -2.3), wheels=False)
    for x in (-0.82, 0.82):
        with m.at((x, 1.3, 3.47), 0, 90):
            m.cyl((0, 0, 0), 0.13, 0.08, "metal_dark", 14)
            m.cyl((0, 0.081, 0), 0.105, 0.012, "lamp_glow", 14)
    # seats in the cab and the dashboard
    for x in (-0.5, 0.5):
        m.box((x, 1.72, 1.0), (0.55, 0.14, 0.5), "black", 0.04)
        m.box((x, 2.1, 0.82), (0.55, 0.65, 0.12), "black", 0.04)
    m.box((0, 1.9, 1.9), (2.1, 0.2, 0.18), "black", 0.03)
    return m


def door(s):
    m = Camp("truck_door")
    x = s * 1.175
    m.box((x, 1.6, 1.42), (0.035, 0.8, 0.95), "paint_olive", 0.012)
    m.box((x + s * 0.025, 1.82, 1.08), (0.03, 0.04, 0.16), "metal_dark", 0.006)
    m.sign((x + s * 0.02, 1.55, 1.45), 0.34, 0.22, camp_vehicles.RECTS["number"], 90 * s, board=False)
    return m


def tyre():
    m = Camp("truck_wheel")
    wheel(m, (0, 0, 0), 0.56, 0.38, "rubber", "paint_olive")
    return m


def steering():
    m = Camp("truck_steering")
    ring = [(math.cos(a) * 0.21, 0.0, math.sin(a) * 0.21) for a in (math.tau * k / 20 for k in range(21))]
    m.tube(ring, 0.018, "black", 8, False)
    for a in (0, 2.1, 4.2):
        m.tube([(0, -0.02, 0), (math.cos(a) * 0.2, 0, math.sin(a) * 0.2)], 0.012, "black", 6)
    return m


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.types.Object.pivot = bpy.props.FloatVectorProperty(size=3)
use_rects(json.loads((ZONE / "tex/signs.json").read_text()))
camp_vehicles.RECTS.update(json.loads((ZONE / "tex/signs.json").read_text()))
node("BODY_static", model=body())
rubber = tyre()
for key, hub in HUBS.items():
    if key.startswith("F"):
        turn = node("STEER_" + key, hub)
        spin = node("HUB_" + key, hub, turn)
    else:
        spin = node("HUB_" + key, hub)
    node("MESH_HUB_" + key, hub, spin, type("Shifted", (), {"parts": {
        k: [[p + Vector(hub) for p in v], f, u, s] for k, (v, f, u, s) in rubber.parts.items()}})())
for key, s in (("L", 1), ("R", -1)):
    pivot = (HINGE[0] * s, HINGE[1], HINGE[2])
    node("MESH_HINGE_door_" + key, pivot, node("HINGE_door_" + key, pivot), door(s))
axis = node("CABIN_steering_axis", STEERING)
axis.rotation_euler = (math.radians(55), 0, 0)        # the column leans towards the driver
spin = node("CABIN_steering_spin", STEERING, axis)
spin.location = (0, 0, 0)
wheel_model = steering()
mesh = node("MESH_CABIN_steering_spin", (0, 0, 0), model=wheel_model)
mesh.parent = spin
mesh.location = (0, 0, 0)
out = ZONE / "models/army_truck.glb"
bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", export_yup=True)
print("MODEL army_truck:", sum(len(p.vertices) - 2 for o in bpy.data.objects if o.data for p in o.data.polygons), "triangles")
