class_name School
extends HauntedHouse
## The old wooden village school, home of the onryo. Its few own materials are given to the models here.

## Beside the gate, facing the road, clear of the dead tree that grows nearer the gate.
const GATE := Vector3(2.2, 0.0, 15.5)
## name: [colour, roughness, metal]
const PLAIN := {
	"chalkboard": [Color(0.035, 0.085, 0.065), 0.7, 0.0], "chalk": [Color(0.62, 0.63, 0.6), 1.0, 0.0],
	"old_paper": [Color(0.55, 0.49, 0.34), 0.95, 0.0], "specimen": [Color(0.56, 0.42, 0.31), 0.6, 0.0],
	"anat_pink": [Color(0.55, 0.25, 0.24), 0.45, 0.0], "anat_red": [Color(0.27, 0.035, 0.03), 0.4, 0.0],
	"anat_blue": [Color(0.07, 0.13, 0.32), 0.45, 0.0], "ivory": [Color(0.66, 0.60, 0.46), 0.55, 0.0],
	"piano_black": [Color(0.012, 0.011, 0.012), 0.16, 0.0], "web": [Color(0.55, 0.56, 0.58, 0.45), 1.0, 0.0],
	"glass_dirty": [Color(0.40, 0.47, 0.42, 0.20), 0.08, 0.2],
}

## Materials of the model with moonlight, curtains and writing.
const OVERLAY := {
	"shaft": preload("res://zones/mansion/materials/shaft.tres"), "curtain": preload("res://zones/mansion/materials/curtain.tres"),
	"writing": preload("res://zones/school/writing.tres"), "signs": preload("res://zones/school/signs.tres"),
	"board": preload("res://zones/school/board.tres"),
}

static var _materials := {}


func _ready() -> void:
	super()
	for piece in [$House, $Hall, $Yard]:
		for mesh: Node in piece.get_children():
			if mesh is MeshInstance3D:
				_dress(mesh.mesh)
	for mesh: MeshInstance3D in $Fx.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.visibility_range_end = 70.0
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, OVERLAY[mesh.mesh.surface_get_material(i).resource_name])
	for body: Node in $House.find_children("*", "StaticBody3D", false, false) + $Hall.find_children("*", "StaticBody3D", false, false):
		body.set_meta("surface", &"wood")
	# Nobody is home: paper screens do not glow here. The door models are shared, so only these copies change.
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i)
			if material and material.resource_name == "paper":
				mesh.set_surface_override_material(i, _material("old_paper"))
	for door: Interactable in doors():
		door.state_changed.connect(func(_state: int, instant: bool) -> void:
			if not instant:
				play_at(&"things/shoji", door.global_position, -4.0)
				creak.emit(door.global_position))
	open_for_play(Transform3D(Basis(Vector3.UP, PI / 2), GATE))


func _dress(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var id: String = mesh.surface_get_material(i).resource_name
		if PLAIN.has(id):
			mesh.surface_set_material(i, _material(id))


static func _material(id: String) -> StandardMaterial3D:
	if not _materials.has(id):
		var material := StandardMaterial3D.new()
		material.resource_name = id
		material.albedo_color = PLAIN[id][0]
		material.roughness = PLAIN[id][1]
		material.metallic = PLAIN[id][2]
		if material.albedo_color.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[id] = material
	return _materials[id]
