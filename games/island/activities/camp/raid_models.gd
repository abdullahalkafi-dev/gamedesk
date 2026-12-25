extends Object
## The small things of the raid, built from boxes: board, computer, medkit, uniform, secret and noise maker.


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


static func computer() -> Node3D:
	var root := Node3D.new()
	var metal := _paint(Color(0.12, 0.14, 0.10), 0.5)
	for x: float in [-0.34, 0.34]:
		for z: float in [-0.22, 0.22]:
			_box(root, Vector3(0.05, 0.74, 0.05), Vector3(x, -0.53, z), metal)
	_box(root, Vector3(0.82, 0.04, 0.56), Vector3(0, -0.14, 0), _paint(Color(0.27, 0.19, 0.11), 0.8))
	_box(root, Vector3(0.42, 0.03, 0.28), Vector3(0, -0.105, 0.06), metal)
	_box(root, Vector3(0.42, 0.28, 0.025), Vector3(0, 0.04, -0.09), metal, -0.2)
	_box(root, Vector3(0.37, 0.23, 0.004), Vector3(0, 0.042, -0.075), _glow(Color(0.02, 0.16, 0.10), 1.0), -0.2)
	var lines := _glow(Color(0.2, 0.95, 0.55), 1.2)
	for wall: Array in [[0.28, 0.006, 0.0, 0.12], [0.28, 0.006, 0.0, -0.03], [0.006, 0.156, -0.14, 0.045], [0.006, 0.156, 0.14, 0.045],
			[0.05, 0.03, -0.07, 0.075], [0.06, 0.035, 0.05, 0.02], [0.03, 0.03, 0.09, 0.085], [0.014, 0.014, -0.03, 0.015]]:
		var up: float = wall[3]
		_box(root, Vector3(wall[0], wall[1], 0.002), Vector3(wall[2], up, -0.073 - (up - 0.042) * 0.2), lines, -0.2)
	return root


static func medkit() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.42, 0.26, 0.16), Vector3(0, -0.22, 0), _paint(Color(0.04, 0.36, 0.17), 0.45))
	var white := _glow(Color(0.92, 0.95, 0.92), 0.35)
	_box(root, Vector3(0.16, 0.05, 0.17), Vector3(0, -0.22, 0), white)
	_box(root, Vector3(0.05, 0.16, 0.17), Vector3(0, -0.22, 0), white)
	_box(root, Vector3(0.14, 0.035, 0.04), Vector3(0, -0.07, 0), _paint(Color(0.05, 0.05, 0.05), 0.6))
	return root


static func uniform() -> Node3D:
	var root := Node3D.new()
	var cloth := _paint(Color(0.20, 0.26, 0.11), 0.95)
	for i in 3:
		_box(root, Vector3(0.46 - i * 0.03, 0.07, 0.34), Vector3(0.008 * i, -0.36 + i * 0.075, 0), cloth, 0.0, 0.1 * (i - 1))
	_box(root, Vector3(0.2, 0.09, 0.2), Vector3(0.02, -0.11, 0), _paint(Color(0.55, 0.46, 0.24), 0.9))
	_box(root, Vector3(0.18, 0.02, 0.09), Vector3(0.02, -0.145, 0.13), _paint(Color(0.55, 0.46, 0.24), 0.9))
	_box(root, Vector3(0.47, 0.022, 0.05), Vector3(0.012, -0.172, 0.05), _paint(Color(0.05, 0.04, 0.03), 0.6), 0.0, 0.1)
	var leather := _paint(Color(0.04, 0.03, 0.025), 0.45)
	for x: float in [0.32, 0.46]:
		_box(root, Vector3(0.11, 0.2, 0.13), Vector3(x, -0.3, -0.03), leather)
		_box(root, Vector3(0.11, 0.08, 0.27), Vector3(x, -0.36, 0.04), leather)
	return root


static func secret() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.38, 0.09, 0.28), Vector3(0, 0.05, 0), _paint(Color(0.10, 0.09, 0.08), 0.35))
	var brass := _glow(Color(1.0, 0.72, 0.2), 0.9)
	for x: float in [-0.11, 0.11]:
		_box(root, Vector3(0.05, 0.035, 0.012), Vector3(x, 0.07, 0.142), brass)
	_box(root, Vector3(0.14, 0.006, 0.1), Vector3(0, 0.099, 0), _paint(Color(0.55, 0.05, 0.04), 0.6))
	var light := OmniLight3D.new()
	light.position.y = 0.35
	light.light_color = Color(1.0, 0.75, 0.3)
	light.light_energy = 0.35
	light.omni_range = 1.4
	light.distance_fade_enabled = true
	light.distance_fade_begin = 25.0
	root.add_child(light)
	return root


static func noise_maker() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.14, 0.1, 0.14), Vector3(0, 0.05, 0), _paint(Color(0.08, 0.08, 0.09), 0.4))
	_box(root, Vector3(0.035, 0.035, 0.035), Vector3(0, 0.115, 0), _glow(Color(1.0, 0.15, 0.1), 3.0))
	return root


static func _paint(color: Color, rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	return material


static func _glow(color: Color, strength: float) -> StandardMaterial3D:
	var material := _paint(color, 0.5)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = strength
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
