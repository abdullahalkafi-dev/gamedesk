"""Build the two wooden hulls, deck details and the woven shelter."""
import math
from pathlib import Path
import bpy

OUT = Path(__file__).resolve().parents[1] / "vehicles" / "models"


def material(name, rgb, roughness=0.8):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Roughness"].default_value = roughness
    return m


def mesh(name, vertices, faces, mat, uvs=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    uv = data.uv_layers.new()
    colors = data.color_attributes.new(name="Colour", type="FLOAT_COLOR", domain="CORNER")
    for poly in data.polygons:
        for loop in poly.loop_indices:
            index = data.loops[loop].vertex_index
            p = vertices[index]
            uv.data[loop].uv = uvs[index] if uvs else (p[0] + p[2], p[1] + p[2])
            colors.data[loop].color = (0.86, 0.05, 0, 1)
    return obj


def box(name, center, size, mat, bevel=0.018):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new("Rounded edges", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod = obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    return obj


def rod(name, points, radius, mat):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 2
    path = curve.splines.new("POLY")
    path.points.add(len(points)-1)
    for item, p in zip(path.points, points):
        item.co = (*p, 1)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    curve.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    obj.select_set(False)
    return obj


def hull_point(t, angle, length, beam, motor):
    shape = max(0.035, math.cos(t * math.pi / 2)) ** (0.68 if motor else 0.9)
    if motor and t < 0:
        shape = max(shape, 0.7)
    rise = 0.35 * abs(t) ** 4
    return (beam * shape * math.sin(angle), -t * length / 2,
            -0.39 + 0.98 * (1 - math.cos(angle)) + rise)


def build(motor):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for unused in list(bpy.data.materials):
        if unused.users == 0:
            bpy.data.materials.remove(unused)
    wood = material("Wood", (0.25, 0.10, 0.035))
    trim = material("Trim", (0.06, 0.26, 0.23))
    paint = material("Paint", (0.65, 0.12, 0.055))
    cream = material("Cream", (0.78, 0.65, 0.33))
    mat = material("Mat", (0.53, 0.36, 0.13))
    black = material("Iron", (0.035, 0.04, 0.04))
    length, beam = (5.7, 1.05) if motor else (6.8, 1.02)
    ts = [-1 + i / 16 for i in range(33)]
    angles = [-math.pi/2 + i * math.pi/12 for i in range(13)]
    for side in [-1, 1]:
        for i in range(6):
            a, b = side * angles[6 + i], side * angles[7 + i]
            verts = [hull_point(t, q, length, beam, motor) for t in ts for q in (a, b)]
            faces = [(2*j, 2*j+2, 2*j+3, 2*j+1) for j in range(32)]
            if side > 0:
                faces = [tuple(reversed(f)) for f in faces]
            uv = [(t*length/2, q*beam) for t in ts for q in (a,b)]
            plank = mesh("Curved plank", verts, faces, trim if i == 5 else (paint if i == 4 else wood), uv)
            solid = plank.modifiers.new("Plank thickness", "SOLIDIFY")
            solid.thickness = 0.045
            # A narrow seam and rolled sheer break up long flat surfaces.
            rod("Plank seam", [hull_point(t, b, length, beam, motor) for t in ts], 0.012, black if i < 5 else cream)
    for t in [-.78, -.58, -.38, -.18, .02, .22, .42, .62, .82]:
        pts = [hull_point(t, a, length, beam - 0.045, motor) for a in angles]
        rod("Bent rib", pts, .036, wood)
    # Deck is above the loaded water line, leaving the shaped gunwale visible.
    deck = [(hull_point(t,s*1.19,length,beam,motor)[0], -t*length/2,
             .23+.35*abs(t)**4) for t in ts for s in (-1,1)]
    mesh("Dry deck", deck, [(2*j, 2*j+2, 2*j+3, 2*j+1) for j in range(32)], wood)
    if motor:
        stern = [hull_point(-1, a, length, beam, True) for a in angles]
        mesh("Closed stern", stern, [tuple(range(len(stern)))], trim)
    for t in [-.63,-.32,0,.33,.63]:
        width = max(.4, 2*beam*math.cos(t*math.pi/2)**.9-.17)
        box("Bench", (0,-t*length/2,.46), (width,.34,.08), wood)
    for side in [-1,1]:
        # Painted bow eye on a raised curved plank.
        p = hull_point(.79, side*1.38, length, beam, motor)
        for name, radius, color in [("Bow eye",.13,cream),("Pupil",.065,black)]:
            bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=radius, location=(p[0]+side*.022,p[1],p[2]))
            obj=bpy.context.object
            obj.name=name
            obj.scale=(.19,1.25,.72)
            obj.data.materials.append(color)
    if motor:
        box("Console",(0,-.75,.72),(.6,.52,.53),cream)
        box("Wheel",(.0,-.43,1.02),(.33,.08,.33),black,.035)
        box("Outboard",(0,length/2-.04,.55),(.5,.42,.65),black,.08)
        box("Motor leg",(0,length/2+.09,.03),(.15,.18,.65),black)
    else:
        roof_y = [-.52+i*.14 for i in range(14)]
        arcs = [math.pi*i/20 for i in range(21)]
        verts=[(.89*math.cos(a),y,.79+.98*math.sin(a)) for y in roof_y for a in arcs]
        faces=[(i*21+j,(i+1)*21+j,(i+1)*21+j+1,i*21+j+1) for i in range(13) for j in range(20)]
        roof=mesh("Mat shelter",verts,faces,mat,[(y*3,a*2) for y in roof_y for a in arcs])
        mod=roof.modifiers.new("Mat thickness","SOLIDIFY")
        mod.thickness=.035
        for y in roof_y[::3]+[roof_y[-1]]:
            rod("Bamboo arch",[(.9*math.cos(a),y,.79+.99*math.sin(a)) for a in arcs],.027,wood)
            for s in [-1,1]:
                rod("Shelter post",[(s*.87,y,.51),(s*.89,y,.8)],.025,wood)
        for a in arcs[::2]:
            rod("Woven binding",[(.903*math.cos(a),y,.79+1.003*math.sin(a)) for y in roof_y],.012, cream)
        oar = rod("Oar shaft",[(.67,2.0,.88),(1.75,2.7,-.15)],.035,wood)
        blade = box("Oar blade",(1.85,2.76,-.24),(.19,.075,.52),wood)
        blade.rotation_euler=(0,-.8,0)
        # A named parent at the rowing pivot lets the whole oar move.
        pivot=bpy.data.objects.new("Oar",None)
        bpy.context.collection.objects.link(pivot)
        pivot.location=(.67,2,.88)
        for part in [oar,blade]:
            bpy.context.view_layer.update()
            world=part.matrix_world.copy()
            part.parent=pivot
            part.matrix_world=world
    # Keep the main hull and the close details in separate material batches.
    batches = {}
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH":
            continue
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        for mod in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        data = obj.data
        if not data.color_attributes:
            colors = data.color_attributes.new(name="Colour", type="FLOAT_COLOR", domain="CORNER")
            for color in colors.data:
                color.color = (0.86, 0.05, 0.0, 1.0)
        if not data.uv_layers:
            uv = data.uv_layers.new()
            for poly in data.polygons:
                for loop in poly.loop_indices:
                    p = data.vertices[data.loops[loop].vertex_index].co
                    uv.data[loop].uv = (p.x + p.z, p.y + p.z)
        if obj.parent:
            continue
        near = any(word in obj.name for word in ("rib", "seam", "binding", "Bench", "arch", "post"))
        key = (obj.data.materials[0].name, near)
        batches.setdefault(key, []).append(obj)
    for (name, near), objects in batches.items():
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()
        bpy.context.object.name = ("Near_" if near else "Hull_") + name
    bpy.ops.export_scene.gltf(filepath=str(OUT / ("motor_boat.glb" if motor else "nouka.glb")), export_format="GLB", export_apply=True)


for motor in (False, True):
    build(motor)
