class_name Helipad
extends Node3D
## A round landing pad with a painted H and low lights that come on at night.

const RADIUS := 5.6
const CONCRETE := Color(0.42, 0.42, 0.4)
const PAINT := Color(0.86, 0.84, 0.76)
const EDGE := Color(0.08, 0.36, 0.38)


func _ready() -> void:
	add_to_group("helipads")
	_disc(RADIUS + 0.35, 0.03, EDGE)
	_disc(RADIUS, 0.05, CONCRETE)
	_disc(RADIUS * 0.72, 0.06, PAINT)
	_disc(RADIUS * 0.66, 0.07, CONCRETE)
	for part: Array in [[Vector2(-1.1, 0), Vector2(0.5, 3.6)], [Vector2(1.1, 0), Vector2(0.5, 3.6)], [Vector2.ZERO, Vector2(1.8, 0.5)]]:
		var box := BoxMesh.new()
		box.size = Vector3(part[1].x, 0.02, part[1].y)
		_add(box, Vector3(part[0].x, 0.075, part[0].y), _paint(PAINT))
	var glow := _paint(Color(0.3, 0.9, 0.75))
	glow.emission_enabled = true
	glow.emission = glow.albedo_color
	glow.emission_energy_multiplier = 1.6
	for i in 12:
		var lamp := SphereMesh.new()
		lamp.radius = 0.07
		lamp.height = 0.14
		_add(lamp, Vector3(cos(i * TAU / 12.0), 0.0, sin(i * TAU / 12.0)) * (RADIUS + 0.15) + Vector3.UP * 0.07, glow)


func _disc(radius: float, top: float, colour: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.5
	mesh.radial_segments = 48
	mesh.rings = 0
	_add(mesh, Vector3.UP * (top - 0.25), _paint(colour))


func _paint(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.9
	return material


func _add(mesh: PrimitiveMesh, at: Vector3, material: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.visibility_range_end = 900.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
