class_name GrenadeThrower
extends Node3D
## Grenades of the player, as a child of the camera: hold to see the flight, let go to throw.

signal thrown(kind: StringName, from: Vector3, velocity: Vector3)

const SPEED := 17.0
const LIFT := 2.6
const STEP := 0.06
const POINTS := 40
const START := Vector3(0.25, -0.05, -0.45)

@export var carried := {&"frag": 2, &"smoke": 1, &"flash": 2}

var kind: StringName = &"frag"
var counts := {}
var holding := false
var _arc: MultiMeshInstance3D

@onready var camera: Camera3D = get_parent()


func _ready() -> void:
	refill()
	_arc = _make_arc()
	add_child(_arc)


func refill() -> void:
	counts = carried.duplicate()


func next_kind() -> void:
	kind = Grenade.KINDS[(Grenade.KINDS.find(kind) + 1) % Grenade.KINDS.size()]


## `held` is the throw key; `inherit` the player's own velocity.
func update(held: bool, inherit := Vector3.ZERO) -> void:
	var can: bool = counts[kind] > 0
	if held and can:
		holding = true
		_show_arc(_velocity(inherit))
		return
	if holding and not held and can:
		counts[kind] -= 1
		var from := _start()
		var velocity := _velocity(inherit)
		var grenade := Grenade.throw(get_tree().current_scene, kind, from, velocity)
		grenade.damaged.connect(func(_target: Object, killed: bool) -> void: get_tree().call_group("gun_hud", "hit_marker", &"body", killed))
		Effects.of(self).sound("pin", null, -6.0)
		Effects.of(self).sound("throw", null, -4.0)
		thrown.emit(kind, from, velocity)
	holding = false
	_arc.visible = false


## Moved in front of a wall when the player stands close to one.
func _start() -> Vector3:
	var from := camera.global_transform * START
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, from, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position + hit.normal * 0.08 if hit else from


func _velocity(inherit: Vector3) -> Vector3:
	return -camera.global_basis.z * SPEED + Vector3.UP * LIFT + inherit


func _show_arc(velocity: Vector3) -> void:
	var gravity: Vector3 = ProjectSettings.get_setting("physics/3d/default_gravity_vector") * ProjectSettings.get_setting("physics/3d/default_gravity")
	var space := get_world_3d().direct_space_state
	var at := _start()
	var count := 0
	while count < POINTS:
		velocity += gravity * STEP
		var next := at + velocity * STEP
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, next, Layers.WORLD))
		at = hit.position if hit else next
		var size := 3.5 if hit else 1.0
		_arc.multimesh.set_instance_transform(count, Transform3D(Basis().scaled(Vector3.ONE * size), at))
		count += 1
		if hit:
			break
	_arc.multimesh.visible_instance_count = count
	_arc.visible = true


func _make_arc() -> MultiMeshInstance3D:
	var dot := SphereMesh.new()
	dot.radius = 0.025
	dot.height = 0.05
	dot.radial_segments = 8
	dot.rings = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1, 1, 1, 0.75)
	dot.material = material
	var arc := MultiMeshInstance3D.new()
	arc.multimesh = MultiMesh.new()
	arc.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	arc.multimesh.mesh = dot
	arc.multimesh.instance_count = POINTS
	arc.top_level = true
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arc.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	arc.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	arc.visible = false
	return arc
