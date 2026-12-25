extends Node3D
## A small range to try everything alone: targets at 10 to 100 m, a wall of every surface,
## explosive barrels and the 60 second challenge.

const WALLS: Array[Array] = [
	[&"metal", "corrugated_iron_02", Vector3(-9, 0, -6)], [&"concrete", "concrete_wall_007", Vector3(-9, 0, -11)],
	[&"wood", "brown_mud_02", Vector3(-9, 0, -16)], [&"earth", "brown_mud_dry", Vector3(-9, 0, -21)],
]
const DISTANCES: Array[float] = [10.0, 25.0, 50.0, 100.0]
const BARRELS: Array[Vector3] = [Vector3(8, 0, -14), Vector3(9.6, 0, -15), Vector3(11, 0, -13.5), Vector3(12.4, 0, -15.2)]

var walker: CharacterBody3D
var challenge: ShootingRange


func _ready() -> void:
	add_child(load("res://world/daylight.tscn").instantiate())
	var ground := _box("Ground", Vector3(120, 1, 240), Vector3(0, -0.5, -90), &"earth", "sparse_grass", 0.25)
	var soil: ORMMaterial3D = (ground.get_child(0) as MeshInstance3D).material_override
	soil.orm_texture = null  # the packed roughness is made for wet weather; dry ground is matt
	soil.roughness = 1.0
	soil.metallic = 0.0
	_box("Backstop", Vector3(40, 6, 1), Vector3(0, 3, -112), &"concrete", "concrete_floor_worn_001", 0.3)
	for wall in WALLS:
		var wood: bool = wall[0] == &"wood"
		var body := _box("Wall_%s" % wall[0], Vector3(0.4, 2.6, 4), wall[2] + Vector3(0, 1.3, 0), wall[0], wall[1], 0.5)
		if wood:
			(body.get_child(0) as MeshInstance3D).material_override.albedo_color = Color(1.5, 1.15, 0.75)
	_water(Vector3(8, 0.02, -6))
	for i in DISTANCES.size():
		var target: RangeTarget = load("res://weapons/target.tscn").instantiate()
		target.position = Vector3(-4.5 + i * 0.9 if i < 2 else (i - 2) * 2.0 - 1.0, 0, -DISTANCES[i])
		target.name = "Target%d" % int(DISTANCES[i])
		add_child(target)
		_sign("%d m" % int(DISTANCES[i]), target.position + Vector3(0, 1.75, 0))
	for i in BARRELS.size():
		var barrel: Node3D = load("res://weapons/explosive_barrel.tscn").instantiate()
		barrel.position = BARRELS[i]
		barrel.name = "Barrel%d" % i
		add_child(barrel)
	# The challenge has its own lane to the right.
	challenge = ShootingRange.new()
	challenge.position = Vector3(26, 0, 2)
	add_child(challenge)
	_sign("Shooting challenge", challenge.position + Vector3(1.4, 2.4, -6))
	walker = load("res://weapons/walker.gd").new()
	walker.name = "Walker"
	walker.position = Vector3(0, 0.05, 2)
	add_child(walker)
	_help()


func _box(node_name: String, size: Vector3, at: Vector3, surface: StringName, texture: String, scale_uv: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = at
	body.collision_layer = Layers.WORLD
	body.set_meta("surface", surface)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material := ORMMaterial3D.new()
	material.albedo_texture = load("res://textures/%s_diffuse.jpg" % texture)
	material.normal_enabled = true
	material.normal_texture = load("res://textures/%s_nor_gl.jpg" % texture)
	material.orm_texture = load("res://textures/%s_arm.jpg" % texture)
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * scale_uv
	mesh.material_override = material
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	add_child(body)
	return body


func _water(at: Vector3) -> void:
	var body := _box("Water", Vector3(4, 0.04, 4), at, &"water", "coast_sand_01", 0.5)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.05, 0.14, 0.17)
	material.roughness = 0.05
	material.metallic = 0.3
	(body.get_child(0) as MeshInstance3D).material_override = material


func _sign(text: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.004
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.position = at
	add_child(label)


func _help() -> void:
	var label := Label.new()
	var keys := {"1-0": "guns", "T": "sight", "N": "finish", "R": "reload", "I": "inspect", "X": "holster",
		"G": "throw (hold)", "H": "grenade kind", "F": "use", "Shift": "run, hold breath"}
	var lines: Array = keys.keys().map(func(k: String) -> String: return "%s  %s" % [k, keys[k]])
	label.text = "\n".join(lines)
	label.position = Vector2(20, 20)
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	walker.hud.add_child(label)
