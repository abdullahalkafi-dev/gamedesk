"""Shared mesh parts for the island's small vehicles."""
from pathlib import Path
from math import sin, cos, tau
import bpy
from mathutils import Vector
import bmesh

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "vehicles" / "models"


def material(name, rgb, roughness=.72, metal=0, image=None):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1)
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metal
    if image:
        tex = tree.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(ROOT / "textures" / image), check_existing=True)
        tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def mesh(name, verts, faces, mat, uv=None, ao=.91, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(mat)
    colors = data.color_attributes.new(name="Colour", type="FLOAT_COLOR", domain="CORNER")
    layer = data.uv_layers.new()
    for poly in data.polygons:
        poly.use_smooth = smooth
        for loop in poly.loop_indices:
            i = data.loops[loop].vertex_index
            p = verts[i]
            shade = ao(p) if callable(ao) else ao
            colors.data[loop].color = (shade, shade, shade, 1)
            layer.data[loop].uv = uv[i] if uv else (p[1] + .3*p[0], p[2] + p[0])
    return obj


def grid(name, rows, mat, uv=None, ao=.93, smooth=True, reverse=False):
    n = len(rows[0])
    faces = [(i*n+j, i*n+j+1, (i+1)*n+j+1, (i+1)*n+j)
             for i in range(len(rows)-1) for j in range(n-1)]
    return mesh(name, [v for row in rows for v in row],
                [f[::-1] for f in faces] if reverse else faces, mat, uv, ao, smooth)


def tube(name, points, radius, mat, sides=8, closed=False, ao=.92):
    points = [Vector(p) for p in points]
    vertices = []
    count = len(points)
    for i, p in enumerate(points):
        tangent = (points[(i+1)%count] - points[(i-1)%count] if closed else
                   points[min(i+1,count-1)] - points[max(i-1,0)]).normalized()
        ref = Vector((0,0,1)) if abs(tangent.z)<.85 else Vector((1,0,0))
        a = tangent.cross(ref).normalized()
        b = tangent.cross(a)
        for j in range(sides):
            q = tau*j/sides
            vertices.append(tuple(p + radius*(a*cos(q)+b*sin(q))))
    faces = [(i*sides+j, i*sides+(j+1)%sides, ((i+1)%count)*sides+(j+1)%sides, ((i+1)%count)*sides+j)
             for i in range(count if closed else count-1) for j in range(sides)]
    if not closed:
        faces += [tuple(range(sides))[::-1], tuple((count-1)*sides+j for j in range(sides))]
    return mesh(name, vertices, faces, mat, ao=ao, smooth=True)


def ring(name, center, major, minor, mat, axis="x", segments=40, sides=8):
    x,y,z = center
    pts = [(x, y+major*cos(tau*i/segments), z+major*sin(tau*i/segments)) if axis=="x"
           else (x+major*cos(tau*i/segments), y, z+major*sin(tau*i/segments)) if axis=="y"
           else (x+major*cos(tau*i/segments), y+major*sin(tau*i/segments), z)
           for i in range(segments)]
    return tube(name, pts, minor, mat, sides, True)


def box(name, center, size, mat, bevel=.012, ao=.92):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    if bevel:
        modifier = obj.modifiers.new("Soft edges", "BEVEL")
        modifier.width = bevel
        modifier.segments = 1
        obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    obj["shade"] = ao
    return obj


def ellipsoid(name, center, size, mat, segments=16, rings=8):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1, location=center)
    obj = bpy.context.object
    obj.name = name
    obj.scale = size
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def pivot(name, center, parts, parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = center
    bpy.context.view_layer.update()
    for part in parts:
        world = part.matrix_world.copy()
        part.parent = obj
        part.matrix_world = world
    if parent:
        world = obj.matrix_world.copy()
        obj.parent = parent
        obj.matrix_world = world
    return obj


def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for mat in list(bpy.data.materials):
        if not mat.users:
            bpy.data.materials.remove(mat)


def export(name):
    batches = {}
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH":
            continue
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        for mod in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        if not obj.data.color_attributes:
            colors = obj.data.color_attributes.new(name="Colour", type="FLOAT_COLOR", domain="CORNER")
            shade = obj.get("shade", .92)
            for color in colors.data:
                color.color = (shade, shade, shade, 1)
        key = (obj.parent, obj.data.materials[0].name)
        batches.setdefault(key, []).append(obj)
    for (parent, name_), objects in batches.items():
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()
        bpy.context.object.name = name_ + (" detail" if parent else " body")
    count = 0
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            count += len(obj.data.loop_triangles)
    print(name, count, "triangles", flush=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name+".glb")), export_format="GLB",
                             export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True)

