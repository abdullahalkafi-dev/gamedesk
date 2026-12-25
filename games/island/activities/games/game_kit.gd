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


## A painted board on two posts that players use with F. Its front faces +Z.
static func sign_board(parent: Node3D, words: String, prompt: String) -> Interactable:
	var thing := Interactable.new()
	thing.prompt = prompt
	parent.add_child(thing)
	for side: float in [-0.75, 0.75]:
		rod(thing, 0.055, 0.045, 1.95, wood(), Vector3(side, 0.975, 0))
	box(thing, Vector3(1.7, 0.8, 0.06), wood(Color(0.55, 0.4, 0.28)), Vector3(0, 1.45, 0))
	box(thing, Vector3(1.58, 0.68, 0.075), paint(Color(0.09, 0.16, 0.2)), Vector3(0, 1.45, 0))
	box(thing, Vector3(1.9, 0.07, 0.24), paint(Color(0.5, 0.13, 0.1)), Vector3(0, 1.95, 0))
	text(thing, words, 0.2, Vector3(0, 1.45, 0.05))
	text(thing, words, 0.2, Vector3(0, 1.45, -0.05)).rotation.y = PI
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(1.7, 1.9, 0.5)
	shape.shape = bounds
	shape.position.y = 0.95
	thing.add_child(shape)
	return thing


## The height of whatever stands at this spot: a floor, a deck or the ground.
static func floor_at(world: World3D, x: float, z: float, from := 30.0) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, -10.0, z), Layers.WORLD)
	var hit := world.direct_space_state.intersect_ray(ray)
	return hit.position.y if hit else Terrain.current.height_at(x, z)


## One short sound at a place in the world.
static func sound(parent: Node3D, file: String, at: Vector3, loudness := -6.0, pitch := 1.0) -> void:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = load("res://audio/%s.ogg" % file)
	voice.bus = &"Effects"
	voice.volume_db = loudness
	voice.pitch_scale = pitch
	voice.unit_size = 6.0
	voice.max_distance = 60.0
	voice.autoplay = true
	voice.finished.connect(voice.queue_free)
	parent.add_child(voice)
	voice.global_position = at
