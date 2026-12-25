"""Controls, clips, saving and game files. Called by build.py."""
import os
import bpy
import clips

HERE = os.path.dirname(os.path.abspath(__file__))


def drive(target, path, index, ob, prop, expr="v"):
    fc = target.driver_add(path, index) if index is not None else target.driver_add(path)
    d = fc.driver
    v = d.variables.new()
    v.name, v.targets[0].id, v.targets[0].data_path = "v", ob, prop
    d.expression = expr


def controls(rig, parts, colors, mats):
    ui = {"outfit": (0, 0, 1, "0 = shirt and trousers, 1 = racing suit"), "gloves": (0, 0, 1, "Racing gloves"), "helmet": (0, 0, 1, "Racing helmet (hides the hair)"),
          "base_body": (0, 0, 1, "Show the plain body under the clothes, for fitting new clothes")}
    for k, (d, lo, hi, text) in ui.items():
        rig[k] = d
        rig.id_properties_ui(k).update(min=lo, max=hi, description=text)
    for k, c in colors.items():
        rig[k] = c
        rig.id_properties_ui(k).update(subtype="COLOR", min=0.0, max=1.0, description=k.replace("_", " "))
    for m in mats.values():
        p = m.get("color_control")
        if p:
            nt = m.node_tree
            sock = nt.nodes["COLOR"].inputs[6] if "COLOR" in nt.nodes else nt.nodes["Principled BSDF"].inputs["Base Color"]
            for i in range(3):
                drive(sock, "default_value", i, rig, f'["{p}"][{i}]')
    hide = {"shirt": ("outfit", "v > 0"), "trousers": ("outfit", "v > 0"), "suit": ("outfit", "v < 1"), "gloves": ("gloves", "v < 1"),
            "helmet": ("helmet", "v < 1"), "hair": ("helmet", "v > 0"), "base": ("base_body", "v < 1")}
    if "arms" in parts and "suit" in parts:                     # suit and gloves together cover the bare arms completely
        for path in ("hide_viewport", "hide_render"):
            drive(parts["arms"], path, None, rig, '["outfit"]', "v > 0 and g > 0")
            fc = next(f for f in parts["arms"].animation_data.drivers if f.data_path == path)
            v = fc.driver.variables.new()
            v.name, v.targets[0].id, v.targets[0].data_path = "g", rig, '["gloves"]'
    for part, (prop, expr) in hide.items():
        if part in parts:
            for path in ("hide_viewport", "hide_render"):
                drive(parts[part], path, None, rig, f'["{prop}"]', expr)


def run(rig, parts, coll, colors, mats, args, log):
    controls(rig, parts, colors, mats)
    clips.build(rig, parts, log)
    bpy.context.view_layer.update()
    out = os.path.join(HERE, "human_01.blend")
    bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
    log("saved", out)
    if "quick" not in args or "glb" in args:
        export(rig, parts, coll, log)


GAME_FILES = {  # file: (parts, control settings)
    "human_01.glb": (("head", "hair", "arms", "shirt", "trousers", "shoes"), {}),
    "human_01_driver.glb": (("head", "suit", "gloves", "shoes", "helmet"), {"outfit": 1, "gloves": 1, "helmet": 1}),
    "human_01_all_parts.glb": (("head", "hair", "arms", "shirt", "trousers", "shoes", "suit", "gloves", "helmet", "base"), {}),
}


def export(rig, parts, coll, log):
    """Game files: metres, +Y up, the character looks along +Z (the same as the cars)."""
    for ob in parts.values():                                 # a hidden object is not written, so switch the hiding off here
        for path in ("hide_viewport", "hide_render"):
            ob.driver_remove(path)
            setattr(ob, path, False)
    os.makedirs(os.path.join(HERE, "game"), exist_ok=True)
    for name, (which, _) in GAME_FILES.items():
        which = [k for k in which if k in parts]
        bpy.ops.object.select_all(action="DESELECT")
        for ob in [rig] + [parts[k] for k in which]:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = rig
        path = os.path.join(HERE, "game", name)
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=False, export_animations=True,
                                  export_animation_mode="ACTIONS", export_force_sampling=True, export_frame_range=False, export_optimize_animation_size=True,
                                  export_anim_slide_to_zero=True, export_skins=True, export_def_bones=True, export_influence_nb=4, export_morph=True, export_morph_normal=True,
                                  export_morph_tangent=False, export_vertex_color="MATERIAL", export_extras=False, export_cameras=False, export_lights=False)
        tris = sum(len(p.vertices) - 2 for k in which for p in parts[k].data.polygons)
        log(f"game file {name}: {tris} triangles, {os.path.getsize(path) / 1e6:.1f} MB")
