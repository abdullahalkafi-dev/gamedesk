class_name GrenadeThrower
extends Node3D
## Grenades of the player, as a child of the camera: hold to see the flight, let go to throw.
## Pressing fire while holding pulls the spoon of a frag or flash grenade: the fuse burns in the hand.

signal thrown(kind: StringName, from: Vector3, velocity: Vector3, fuse: float)

const SPEED := 17.0
const LIFT := 2.6
const STEP := 0.06
const POINTS := 60
const ROLLING := 1.5                 # below this speed into a surface it rolls instead of bouncing
const HIT_KEEPS := 0.65              # share of the speed along a surface that survives a bounce
const ROLL_KEEPS := 0.96
const START := Vector3(0.25, -0.05, -0.45)

@export var carried := {&"frag": 2, &"smoke": 1, &"flash": 2, &"fire": 1}

var kind: StringName = &"frag"
var counts := {}
var holding := false
## Seconds the fuse has burned in the hand; below zero while the spoon is held.
var cooked := -1.0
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


## `held` is the throw key, `cook` the trigger, `inherit` the player's own velocity.
func update(held: bool, inherit := Vector3.ZERO, cook := false, delta := 0.0) -> void:
	var can: bool = counts[kind] > 0
	if held and can:
		holding = true
		if cook and cooked < 0.0 and kind in Grenade.COOKABLE:
			cooked = 0.0
			Effects.of(self).sound("pin", null, -2.0)
		elif cooked >= 0.0:
			cooked += delta
		if cooked < Grenade.FUSE[kind]:
			_show_arc(_velocity(inherit), Grenade.FUSE[kind] - maxf(cooked, 0.0))
			return
	if holding and can:
		_let_go(inherit)
	holding = false
	cooked = -1.0
	_arc.visible = false


## Seconds left on a fuse that burns in the hand, or -1.
func fuse_left() -> float:
	return Grenade.FUSE[kind] - cooked if cooked >= 0.0 else -1.0


func _let_go(inherit: Vector3) -> void:
	counts[kind] -= 1
	var from := _start()
	var velocity := _velocity(inherit)
	var fuse: float = maxf(Grenade.FUSE[kind] - maxf(cooked, 0.0), 0.0)
	var grenade := Grenade.throw(get_tree().current_scene, kind, from, velocity, true, fuse)
	grenade.damaged.connect(func(_target: Object, killed: bool) -> void: get_tree().call_group("gun_hud", "hit_marker", &"body", killed))
	if cooked < 0.0:
		Effects.of(self).sound("pin", null, -6.0)
	Effects.of(self).sound("throw", null, -4.0)
	thrown.emit(kind, from, velocity, fuse)


## Moved in front of a wall when the player stands close to one.
func _start() -> Vector3:
	var from := camera.global_transform * START
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, from, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position + hit.normal * 0.08 if hit else from


func _velocity(inherit: Vector3) -> Vector3:
	return -camera.global_basis.z * SPEED + Vector3.UP * LIFT + inherit


## The flight as far as the fuse lasts, bouncing off walls. The last dot is where it goes off.
func _show_arc(velocity: Vector3, time: float) -> void:
	var points := path(get_world_3d(), _start(), velocity, time, kind)
	var shown := mini(points.size(), POINTS)
	for i in shown:
		var last := i == shown - 1
		var at: Vector3 = points[points.size() - 1] if last else points[i]
		_arc.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * (3.5 if last else 1.0)), at))
	_arc.multimesh.visible_instance_count = shown
	_arc.visible = true


## A point for each STEP of the flight. A fire grenade ends at the first thing it hits.
static func path(world: World3D, from: Vector3, velocity: Vector3, time: float, grenade_kind: StringName) -> PackedVector3Array:
	var gravity: Vector3 = ProjectSettings.get_setting("physics/3d/default_gravity_vector") * ProjectSettings.get_setting("physics/3d/default_gravity")
	var space := world.direct_space_state
	var points := PackedVector3Array()
	var at := from
	for step in ceili(time / STEP):
		velocity += gravity * STEP
		var next := at + velocity * STEP
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, next, Layers.WORLD | Layers.VEHICLE))
		if hit:
			var normal: Vector3 = hit.normal
			var into := normal * velocity.dot(normal)
			if velocity.dot(normal) < -ROLLING:
				velocity = (velocity - into) * HIT_KEEPS - into * Grenade.BOUNCE
			else:
				velocity = (velocity - into) * ROLL_KEEPS
			next = hit.position + normal * Grenade.RADIUS
		at = next
		points.append(at)
		if hit and grenade_kind == &"fire" and step * STEP > Grenade.ARM_TIME:
			break
	return points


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
