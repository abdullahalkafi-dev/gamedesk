extends Interactable
## A thing on the island that reacts to F. Gives it something to aim at and short ways to build its look.

const Synth := preload("res://life/synth.gd")

const WOOD := Color(0.32, 0.2, 0.11)
const DARK := Color(0.12, 0.09, 0.07)
const RED := Color(0.55, 0.08, 0.06)
const BAMBOO := Color(0.55, 0.47, 0.24)
const PAPER := Color(0.92, 0.86, 0.72)

static var _paints := {}


## A ball that F reaches for.
func reach(at: Vector3, radius := 0.45) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = radius
	shape.position = at
	add_child(shape)


static func paint(colour: Color, glow := 0.0) -> StandardMaterial3D:
	var key := [colour, glow]
	if not _paints.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = colour
		material.roughness = 0.75
		if glow > 0.0:
			material.emission_enabled = true
			material.emission = colour
			material.emission_energy_multiplier = glow
		_paints[key] = material
	return _paints[key]


static func part(on: Node3D, mesh: Mesh, at: Vector3, colour: Color, turn := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint(colour)
	node.position = at
	node.rotation = turn
	node.visibility_range_end = 120.0
	on.add_child(node)
	return node


static func box(on: Node3D, size: Vector3, at: Vector3, colour: Color, turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(on, mesh, at, colour, turn)


static func rod(on: Node3D, radius: float, length: float, at: Vector3, colour: Color, turn := Vector3.ZERO, top := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0.0 else top
	mesh.height = length
	mesh.radial_segments = 12
	mesh.rings = 0
	return part(on, mesh, at, colour, turn)


## Something people cannot walk through.
func solid(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", &"wood")
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	body.add_child(shape)
	add_child(body)
