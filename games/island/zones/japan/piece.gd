extends Node3D
## One model of the kit with everything it needs in the game: materials, walls to bump into, doors and lamps.
## With `copies` the same model is drawn many times at once, for fences, lanterns and the like.

const Mats := preload("res://zones/japan/mats.gd")
const Door := preload("res://zones/japan/door.gd")
const Lamp := preload("res://zones/japan/lamp.gd")
const Bell := preload("res://zones/japan/bell.gd")
const INSIDE_RANGE := 65.0
const ROOM_LAMP := Vector2(3.2, 1.35)     # energy and reach, times what the model asks for
const STREET_LAMP := Vector2(1.8, 1.35)
const WOODEN := ["bridge", "cabin", "dojo", "farmhouse", "machiya_bath", "machiya_tea", "manor", "minka_a", "minka_b", "stage", "teahouse"]

@export var model := "japan/minka_a"
@export var copies: Array[Transform3D] = []
## Small things are not drawn beyond this distance; 0 means always.
@export var see_range := 0.0


func _ready() -> void:
	var path := "res://zones/%s/models/%s" % [model.get_slice("/", 0), model.get_slice("/", 1)]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	_show(load(path + ".glb").instantiate())
	_solid(data.boxes)
	var doors: Array = data.doors
	for i in doors.size():
		_door(doors[i], "Door%d" % i)
	for spec: Dictionary in data.lamps:
		_lamp(spec)
	for i in data.uses.size():
		_use(data.uses[i], "Use%d" % i)


func _show(source: Node) -> void:
	for found: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		Mats.apply(found.mesh)
		var inside := found.name.begins_with("inner")
		var node: GeometryInstance3D
		if copies.is_empty():
			node = MeshInstance3D.new()
			node.mesh = found.mesh
		else:
			node = MultiMeshInstance3D.new()
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = found.mesh
			multi.instance_count = copies.size()
			for i in copies.size():
				multi.set_instance_transform(i, copies[i])
			node.multimesh = multi
		node.name = found.name
		node.visibility_range_end = INSIDE_RANGE if inside else see_range
		add_child(node)
	source.free()


func _solid(boxes: Array) -> void:
	if boxes.is_empty():
		return
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	if model.get_slice("/", 1) in WOODEN:
		body.set_meta("surface", &"wood")
	for place in (copies if not copies.is_empty() else [Transform3D.IDENTITY]):
		for box: Array in boxes:
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = Vector3(box[3][0], box[3][1], box[3][2])
			var basis := Basis(Vector3(box[0][0], box[1][0], box[2][0]), Vector3(box[0][1], box[1][1], box[2][1]), Vector3(box[0][2], box[1][2], box[2][2]))
			shape.transform = place * Transform3D(basis, Vector3(box[0][3], box[1][3], box[2][3]))
			body.add_child(shape)
	add_child(body)


func _door(spec: Dictionary, id: String) -> void:
	var door := Door.new()
	door.name = id
	door.position = _vector(spec.pos)
	door.rotation_degrees.y = spec.yaw
	door.swing = spec.kind == "swing"
	door.direction = spec.slide
	var source: Node = load("res://zones/japan/models/door_%s.glb" % spec.panel).instantiate()
	door.mesh = source.find_children("*", "MeshInstance3D", true, false)[0].mesh
	Mats.apply(door.mesh)
	source.free()
	add_child(door)


func _lamp(spec: Dictionary) -> void:
	var lamp: OmniLight3D = Lamp.new() if spec.night else OmniLight3D.new()
	lamp.position = _vector(spec.pos)
	lamp.light_color = Color(1.0, 0.64, 0.32)
	var boost := STREET_LAMP if spec.night else ROOM_LAMP
	lamp.omni_range = spec.range * boost.y
	lamp.omni_attenuation = 1.4
	if spec.night:
		lamp.power = spec.energy * boost.x
		lamp.light_energy = 0.0
	else:
		lamp.light_energy = spec.energy * boost.x
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 30.0
	lamp.distance_fade_length = 12.0
	add_child(lamp)


func _use(spec: Dictionary, id: String) -> void:
	var thing: Interactable = Bell.new() if spec.kind == "bell" else Interactable.new()
	thing.name = id
	thing.prompt = spec.prompt
	thing.position = _vector(spec.pos)
	thing.rotation_degrees.y = spec.yaw
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = _vector(spec.size)
	thing.add_child(shape)
	add_child(thing)


func _vector(list: Array) -> Vector3:
	return Vector3(list[0], list[1], list[2])
