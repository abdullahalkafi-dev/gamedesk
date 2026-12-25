"""Look at the character in Blender, with buttons for clothes and movements.

    blender human_01.blend --python view.py

Nothing is saved to the file.
"""
import sys

import bpy
from mathutils import Vector

CLIPS = (("idle", "Stand"), ("walk", "Walk"), ("run", "Run"), ("talk", "Talk"), ("wave", "Wave"),
         ("sit_drive", "Sit and drive"), ("turn_wheel", "Turn the wheel"), ("stand_up", "Stand up"))
OUTFITS = (("Shirt and trousers", 0, 0, 0), ("Racing suit", 1, 1, 0), ("Racing suit and helmet", 1, 1, 1))


def rig_and_head():
    return bpy.data.objects["RIG_human_01"], bpy.data.objects["BODY_head"]


def viewport():
    for window in bpy.context.window_manager.windows:
        for area in window.screen.areas:
            if area.type == "VIEW_3D":
                return window, area, next(r for r in area.regions if r.type == "WINDOW")


def look(target, distance):
    window, area, region = viewport()
    view = area.spaces.active.region_3d
    view.view_perspective = "PERSP"
    view.view_location = target
    view.view_distance = distance


def play(clip):
    rig, head = rig_and_head()
    action = bpy.data.actions[clip]
    for block in (rig, head.data.shape_keys):
        block.animation_data.action = action
        block.animation_data.action_slot = next(s for s in action.slots if s.target_id_type == block.id_type)
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, int(action.frame_end)
    scene.frame_set(1)
    window, area, region = viewport()
    if not window.screen.is_animation_playing:
        with bpy.context.temp_override(window=window, area=area, region=region):
            bpy.ops.screen.animation_play()


class HUMAN_OT_clip(bpy.types.Operator):
    bl_idname = "human.clip"
    bl_label = "Play this movement"
    clip: bpy.props.StringProperty()

    def execute(self, context):
        play(self.clip)
        return {"FINISHED"}


class HUMAN_OT_outfit(bpy.types.Operator):
    bl_idname = "human.outfit"
    bl_label = "Wear this"
    index: bpy.props.IntProperty()

    def execute(self, context):
        rig, _ = rig_and_head()
        _, rig["outfit"], rig["gloves"], rig["helmet"] = OUTFITS[self.index]
        rig.update_tag()
        context.view_layer.update()
        return {"FINISHED"}


class HUMAN_OT_look(bpy.types.Operator):
    bl_idname = "human.look"
    bl_label = "Move the view"
    face: bpy.props.BoolProperty()

    def execute(self, context):
        rig, _ = rig_and_head()
        if self.face:
            look(rig.matrix_world @ rig.pose.bones["Head"].head + Vector((0, 0, .09)), .85)
        else:
            look(Vector((0, 0, .92)), 3.6)
        return {"FINISHED"}


class HUMAN_PT_panel(bpy.types.Panel):
    bl_label = "Human"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "Human"

    def draw(self, context):
        column = self.layout.column()
        column.label(text="Movement")
        for clip, label in CLIPS:
            column.operator("human.clip", text=label).clip = clip
        column.separator()
        column.label(text="Clothes")
        for i, outfit in enumerate(OUTFITS):
            column.operator("human.outfit", text=outfit[0]).index = i
        column.separator()
        column.label(text="View")
        column.operator("human.look", text="Whole body").face = False
        column.operator("human.look", text="Face").face = True


def setup():
    window, area, region = viewport()
    space = area.spaces.active
    space.shading.type = "MATERIAL"
    space.overlay.show_overlays = False
    space.show_region_ui = True
    with bpy.context.temp_override(window=window, area=area, region=region):
        bpy.ops.view3d.view_axis(type="FRONT")
    look(Vector((0, 0, .92)), 3.6)
    bpy.context.view_layer.objects.active = rig_and_head()[0]
    bpy.ops.human.outfit(index=0)
    play("idle")
    bpy.app.timers.register(finish, first_interval=1.5)


def finish():
    window, area, region = viewport()
    for r in area.regions:
        if r.type == "UI":
            try:
                r.active_panel_category = "Human"
            except (AttributeError, TypeError):
                pass
    area.tag_redraw()
    if "--" in sys.argv:                                        # optional: a picture of this window, for checking
        with bpy.context.temp_override(window=window):
            bpy.ops.screen.screenshot(filepath=sys.argv[sys.argv.index("--") + 1])


for cls in (HUMAN_OT_clip, HUMAN_OT_outfit, HUMAN_OT_look, HUMAN_PT_panel):
    bpy.utils.register_class(cls)
bpy.app.timers.register(setup, first_interval=1.0)
