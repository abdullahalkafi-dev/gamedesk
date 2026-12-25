class_name GameKit
## Simple meshes for the things of the small games: boards, posts, stands and marks.

static var _materials := {}


static func paint(color: Color, rough := 0.8, glow := 0.0) -> StandardMaterial3D:
	var id := "%s %s %s" % [color, rough, glow]
	if not _materials.has(id):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = rough
		if glow > 0.0:
			material.emission_enabled = true
			material.emission = color
			material.emission_energy_multiplier = glow
		if color.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_materials[id] = material
	return _materials[id]


static func wood(tint := Color(0.75, 0.6, 0.45)) -> StandardMaterial3D:
	var id := "wood %s" % tint
	if not _materials.has(id):
		var material := StandardMaterial3D.new()
		material.albedo_texture = load("res://textures/bd_bamboo_diffuse.jpg")
		material.normal_enabled = true
		material.normal_texture = load("res://textures/bd_bamboo_nor_gl.jpg")
		material.albedo_color = tint
		material.uv1_triplanar = true
		material.roughness = 0.7
		_materials[id] = material
	return _materials[id]


static func add(parent: Node3D, mesh: Mesh, material: Material, at := Vector3.ZERO, turn := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.rotation = turn
	node.visibility_range_end = 160.0
	parent.add_child(node)
	return node


static func box(parent: Node3D, size: Vector3, material: Material, at := Vector3.ZERO, turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(parent, mesh, material, at, turn)


static func rod(parent: Node3D, bottom: float, top: float, length: float, material: Material, at := Vector3.ZERO, turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = length
	mesh.radial_segments = 10
	mesh.rings = 1
	return add(parent, mesh, material, at, turn)


static func ball(parent: Node3D, radius: float, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 7
	return add(parent, mesh, material, at)


## Text that reads from the front (+Z).
static func text(parent: Node3D, words: String, height: float, at: Vector3, color := Color.WHITE) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.pixel_size = height / 64.0
	label.font_size = 64
	label.outline_size = 10
	label.modulate = color
	label.position = at
	label.double_sided = false
	label.visibility_range_end = 90.0
	parent.add_child(label)
	return label


## A painted wooden board on two posts with bunting, that players use with F. Both faces show the words.
static func sign_board(parent: Node3D, words: String, prompt: String, colour := Color(0.1, 0.34, 0.42)) -> Interactable:
	var thing := Interactable.new()
	thing.prompt = prompt
	parent.add_child(thing)
	var cream := paint(Color(0.93, 0.86, 0.66), 0.6)
	for side: float in [-0.9, 0.9]:
		rod(thing, 0.065, 0.05, 2.3, wood(), Vector3(side, 1.15, 0))
		ball(thing, 0.075, paint(Color(0.75, 0.16, 0.1), 0.4), Vector3(side, 2.34, 0))
	box(thing, Vector3(1.74, 0.86, 0.06), wood(Color(0.5, 0.34, 0.22)), Vector3(0, 1.4, 0))
	box(thing, Vector3(1.6, 0.72, 0.075), cream, Vector3(0, 1.4, 0))
	box(thing, Vector3(1.52, 0.64, 0.085), paint(colour, 0.6), Vector3(0, 1.4, 0))
	for face: float in [1.0, -1.0]:
		var label := text(thing, words.replace(" ", "\n") if words.length() > 9 else words, 0.17 if words.length() > 9 else 0.23, Vector3(0, 1.4, 0.05 * face), Color(1.0, 0.93, 0.7))
		label.rotation.y = 0.0 if face > 0.0 else PI
		label.outline_modulate = Color(0.28, 0.08, 0.05)
		label.outline_size = 22
		label.line_spacing = -8.0
		for x: float in [-0.66, 0.66]:
			box(thing, Vector3(0.09, 0.09, 0.012), cream, Vector3(x, 1.4, 0.046 * face), Vector3(0, 0, PI / 4.0))
	bunting(thing, Vector3(-0.9, 2.25, 0), Vector3(0.9, 2.25, 0), 9)
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(1.9, 2.0, 0.5)
	shape.shape = bounds
	shape.position.y = 1.0
	thing.add_child(shape)
	return thing


## A sagging string of little coloured flags.
static func bunting(parent: Node3D, from: Vector3, to: Vector3, flags: int) -> void:
	const COLOURS := [Color(0.8, 0.12, 0.08), Color(0.95, 0.68, 0.05), Color(0.07, 0.45, 0.22), Color(0.08, 0.3, 0.72), Color(0.95, 0.93, 0.85)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := (to - from) / flags
	var sag := func(t: float) -> Vector3: return from.lerp(to, t) + Vector3.DOWN * sin(PI * t) * from.distance_to(to) * 0.07
	for i in flags:
		var a: Vector3 = sag.call((i + 0.15) / flags)
		var b: Vector3 = sag.call((i + 0.85) / flags)
		var tip := (a + b) / 2.0 + Vector3.DOWN * along.length() * 0.9
		for p: Vector3 in [a, b, tip]:
			tool.set_color(COLOURS[i % COLOURS.size()])
			tool.add_vertex(p)
		var head: Vector3 = sag.call(float(i) / flags)
		var tail: Vector3 = sag.call(float(i + 1) / flags)
		for p: Vector3 in [head, tail, tail + Vector3.DOWN * 0.012, head, tail + Vector3.DOWN * 0.012, head + Vector3.DOWN * 0.012]:
			tool.set_color(Color(0.2, 0.15, 0.1))
			tool.add_vertex(p)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.9
	add(parent, tool.commit(), material)


## A lamp that only burns at night; the game that owns it calls `light_lamps`.
static func lamp(parent: Node3D, at: Vector3, energy := 2.2, reach := 9.0) -> void:
	var colour := Color(1.0, 0.72, 0.38)
	ball(parent, 0.085, paint(Color(0.82, 0.76, 0.6), 0.15), at)
	rod(parent, 0.11, 0.02, 0.07, paint(Color(0.12, 0.1, 0.09), 0.5), at + Vector3.UP * 0.1)
	var light := OmniLight3D.new()
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	light.add_to_group("game_lamps")
	light.visible = false
	parent.add_child(light)
	ball(light, 0.095, paint(colour, 0.4, 0.8))


static func light_lamps(tree: SceneTree) -> void:
	var day: Array[Node] = tree.root.find_children("*", "Daylight", true, false)
	var dark: bool = not day.is_empty() and day[0].night > 0.3
	for light: Light3D in tree.get_nodes_in_group("game_lamps"):
		light.visible = dark


## The height of whatever stands at this spot: a floor, a deck or the ground.
static func floor_at(world: World3D, x: float, z: float, from := 30.0) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, -10.0, z), Layers.WORLD)
	var hit := world.direct_space_state.intersect_ray(ray)
	return hit.position.y if hit else Terrain.current.height_at(x, z)


## One short sound at a place in the world.
static func sound(parent: Node3D, file: String, at: Vector3, loudness := -6.0, pitch := 1.0) -> void:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = load("res://audio/%s" % (file if file.contains(".") else file + ".ogg"))
	voice.bus = &"Effects"
	voice.volume_db = loudness
	voice.pitch_scale = pitch
	voice.unit_size = 6.0
	voice.max_distance = 60.0
	voice.autoplay = true
	voice.finished.connect(voice.queue_free)
	parent.add_child(voice)
	voice.global_position = at
