extends Object
## The small things of the raid: their models, and the board at the gate.

const Mats := preload("res://zones/camp/mats.gd")


static func board() -> Node3D:
	var root := Node3D.new()
	var wood := _paint(Color(0.30, 0.20, 0.11), 0.85)
	for x: float in [-0.75, 0.75]:
		_box(root, Vector3(0.1, 2.3, 0.1), Vector3(x, -0.15, 0), wood)
	_box(root, Vector3(1.6, 1.0, 0.05), Vector3(0, 0.35, 0), _paint(Color(0.16, 0.20, 0.10), 0.8))
	_box(root, Vector3(1.75, 0.07, 0.22), Vector3(0, 0.9, 0), wood)
	_words(root, "CAMP RAID", Vector3(0, 0.62, 0.031), 96, Color(0.95, 0.82, 0.42))
	_words(root, "Raid with friends\nor raiders against guards", Vector3(0, 0.25, 0.031), 48, Color(0.92, 0.91, 0.84))
	return root


## A model made by `art/camp_raid_things.py`: it stands on its own surface, `rise` metres from the node.
static func thing(id: String, rise := 0.0) -> Node3D:
	var model: Node3D = load("res://zones/camp/models/thing_%s.glb" % id).instantiate()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		Mats.apply(mesh.mesh)
		mesh.visibility_range_end = 90.0
	model.position.y = rise
	return model


## The files or a secret, with a warm glow so that it is found in a dim room.
static func secret() -> Node3D:
	var root := thing("files")
	var light := OmniLight3D.new()
	light.position.y = 0.45
	light.light_color = Color(1.0, 0.75, 0.3)
	light.light_energy = 0.3
	light.omni_range = 1.4
	light.distance_fade_enabled = true
	light.distance_fade_begin = 25.0
	root.add_child(light)
	return root


static func _paint(color: Color, rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	return material


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material, tilt := 0.0, turn := 0.0) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.rotation = Vector3(tilt, turn, 0)
	node.visibility_range_end = 90.0
	parent.add_child(node)


static func _words(parent: Node3D, text: String, at: Vector3, points: int, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = points
	label.pixel_size = 0.0019
	label.modulate = color
	label.outline_size = 0
	label.position = at
	label.visibility_range_end = 60.0
	parent.add_child(label)
