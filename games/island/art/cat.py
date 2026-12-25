# Makes zones/life/cat.glb: a ginger cat asleep, curled up.
# blender -b --factory-startup --python art/cat.py
import math
import os

import bpy
from mathutils import Vector, noise

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "zones", "life", "cat.glb")
GINGER = (0.52, 0.22, 0.05)
STRIPE = (0.24, 0.08, 0.02)
CREAM = (0.78, 0.62, 0.42)
DARK = (0.03, 0.015, 0.01)
PINK = (0.6, 0.24, 0.2)


def ball(at, size, turn=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, location=at, rotation=turn)
    bpy.context.object.scale = size
    return bpy.context.object


def fuse(parts, voxel, name):
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    whole = bpy.context.object
    whole.name = name
    whole.data.remesh_voxel_size = voxel
    bpy.ops.object.voxel_remesh()
    smooth = whole.modifiers.new("smooth", "SMOOTH")
    smooth.iterations = 6
    smooth.factor = 0.6
    bpy.ops.object.modifier_apply(modifier="smooth")
    bpy.ops.object.shade_smooth()
    return whole


def paint(mesh, colour_at):
    colours = mesh.data.color_attributes.new("Col", "BYTE_COLOR", "POINT")
    for i, vertex in enumerate(mesh.data.vertices):
        colours.data[i].color = (*colour_at(vertex.co), 1.0)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def fur(co):
    around = math.atan2(co.y, co.x)
    stripes = math.sin(around * 16 + noise.noise(co * 18) * 3)
    colour = mix(GINGER, STRIPE, min(max((stripes - 0.45) * 2.5, 0.0), 0.85) * min(max((co.z - 0.05) * 20, 0.0), 1.0))
    muzzle = (co - Vector((0.125, -0.135, 0.062))).length
    colour = mix(colour, CREAM, min(max((0.052 - muzzle) * 60, 0.0), 1.0))
    return mix(colour, STRIPE, max(noise.noise(co * 60), 0.0) * 0.25)


def solid(colour):
    return lambda co: colour


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()

# the body is a ring lying down, the head rests at its open end, the tail wraps round in front of the nose
body = [ball((0.095 * math.cos(a), 0.095 * math.sin(a), 0.072), (0.082, 0.082, 0.07 - abs(a - 2.6) * 0.006))
        for a in [math.radians(d) for d in range(20, 281, 26)]]
body += [ball((-0.075, 0.04, 0.085), (0.1, 0.095, 0.082)),           # hips
         ball((0.11, -0.085, 0.085), (0.066, 0.064, 0.06)),          # head
         ball((0.128, -0.128, 0.064), (0.034, 0.03, 0.025)),         # muzzle
         ball((0.135, -0.04, 0.03), (0.05, 0.025, 0.022), (0, 0, 0.6))]  # paw
cat = fuse(body, 0.008, "cat")
paint(cat, fur)

tail = [ball((0.162 * math.cos(a), 0.162 * math.sin(a), 0.028), (0.034, 0.034, 0.027 - i * 0.0005))
        for i, a in enumerate(math.radians(d) for d in range(175, 335, 9))]
tail = fuse(tail, 0.007, "tail")
paint(tail, fur)

parts = [cat, tail]
for side, turn in ((-1, -0.3), (1, 0.45)):
    at = Vector((0.096 + side * 0.038, -0.075 + side * 0.012, 0.142))
    for colour, size, out in ((GINGER, 1.0, 0.0), (PINK, 0.6, 0.008)):
        bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.026 * size, depth=0.05 * size,
                                        location=at + Vector((out * 0.5, -out, -0.002 * out)), rotation=(0.15, turn, 0))
        ear = bpy.context.object
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        paint(ear, solid(colour))
        parts.append(ear)
    eye = ball((0.11 + side * 0.028 + 0.012, -0.146 + side * 0.008, 0.092), (0.016, 0.004, 0.0035), (0, side * 0.25, 0.25))
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    paint(eye, solid(DARK))
    parts.append(eye)
nose = ball((0.138, -0.156, 0.071), (0.008, 0.005, 0.006))
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
paint(nose, solid(PINK))
parts.append(nose)

look = bpy.data.materials.new("fur")
look.use_nodes = True
nodes = look.node_tree.nodes
colour = nodes.new("ShaderNodeVertexColor")
colour.layer_name = "Col"
shader = nodes["Principled BSDF"]
shader.inputs["Roughness"].default_value = 0.9
look.node_tree.links.new(colour.outputs["Color"], shader.inputs["Base Color"])
for part in parts:
    part.data.materials.clear()
    part.data.materials.append(look)
bpy.ops.object.select_all(action="SELECT")
bpy.context.view_layer.objects.active = cat
bpy.ops.object.join()
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True)
print("triangles", sum(len(p.vertices) - 2 for p in cat.data.polygons))
