class_name PlayerView
extends Node3D
## The own player's camera: over the shoulder or first person, on foot, swimming and in vehicles.

const SENSITIVITY := 0.0021
const DISTANCE := 3.1
const AIM_DISTANCE := 1.35
const SHOULDER := 0.55

var first_person := false
var zoom := 1.0                        # set by scopes: 4 means four times closer
var kick := Vector2.ZERO               # recoil and shakes, added on top of where the player looks
var shake := 0.0

var _height := 1.65
var _distance := DISTANCE
var _aim := 0.0
var _lean := 0.0
var _bob := 0.0
var _ground := 0.0                     # smoothed height of the feet, so steps do not jolt the view

@onready var player: Player = get_parent()
@onready var camera: Camera3D = $Camera


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func set_active(on: bool) -> void:
	set_process(on)
	set_process_unhandled_input(on)
	camera.current = on


func snap() -> void:
	_height = player.eye_height()
	_distance = DISTANCE
	_ground = player.global_position.y


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Controls.active():
		var speed: float = SENSITIVITY * Settings.values.sensitivity * tan(deg_to_rad(camera.fov / 2)) / tan(deg_to_rad(Settings.values.fov / 2))
		player.yaw = wrapf(player.yaw - event.relative.x * speed, -PI, PI)
		player.pitch = clampf(player.pitch - event.relative.y * speed, -1.45, 1.4)
	elif event.is_action_pressed("view") and Controls.active():
		if not player.arms.drawn or player.seat:
			set_first_person(not first_person)


func set_first_person(on: bool) -> void:
	first_person = on
	player.human.set_first_person(on)


func _process(delta: float) -> void:
	var k := 1.0 - exp(-10.0 * delta)
	_height = lerpf(_height, player.eye_height(), k)
	_aim = lerpf(_aim, float(player.aiming), 1.0 - exp(-14.0 * delta))
	var lean := 0.0
	if player.aiming and Controls.active():
		lean = Input.get_axis("lean_left", "lean_right")
	_lean = lerpf(_lean, lean, k)
	kick = kick.lerp(Vector2.ZERO, 1.0 - exp(-7.0 * delta))
	shake = maxf(shake - delta * 1.8, 0.0)

	var rough: Vector2 = Vector2(sin(Time.get_ticks_msec() * 0.071), cos(Time.get_ticks_msec() * 0.053)) * shake * shake * 0.05 * Settings.values.shake
	var turn := Basis.from_euler(Vector3(clampf(player.pitch + kick.y + rough.y, -1.5, 1.5), player.yaw + kick.x + rough.x, -_lean * 0.17))
	var feet := player.get_global_transform_interpolated().origin
	_ground = lerpf(_ground, feet.y, 1.0 - exp(-22.0 * delta)) if absf(feet.y - _ground) < 0.6 else feet.y
	feet.y = _ground
	if player.seat:
		feet = player.seat.global_transform.origin
	if player.seat and player.seat.has_method("camera_view"):
		var place: Dictionary = player.seat.camera_view()
		turn = place.get("frame", Basis(Vector3.UP, place.get("yaw", 0.0))) * turn
		if first_person and place.has("eye"):
			camera.global_transform = Transform3D(turn, place.eye)
			camera.fov = Settings.values.fov
			camera.near = 0.03
			return
		elif not first_person:
			_follow_vehicle(place, turn, delta)
			return

	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_bob += delta * speed * 1.75
	var pivot := feet + Vector3.UP * _height
	if first_person:
		var sway := Vector3(cos(_bob) * 0.012, -absf(sin(_bob)) * 0.018, 0) * clampf(speed / 4.0, 0.0, 1.3) * (1.0 - _aim) * float(player.is_on_floor())
		camera.global_transform = Transform3D(turn, pivot + turn * (sway + Vector3(_lean * 0.38, 0, -0.06)))
	else:
		_distance = lerpf(_distance, lerpf(DISTANCE, AIM_DISTANCE, _aim), k)
		pivot.y += 0.12
		var over := turn.x * SHOULDER * lerpf(0.75, 1.0, _aim) * (-1.0 if _lean < -0.3 else 1.0)
		var shoulder := _push(pivot, pivot + over)
		camera.global_transform = Transform3D(turn, _push(shoulder, shoulder + turn.z * _distance))
	camera.near = 0.03 if first_person else 0.08
	if player.arms.drawn and not player.ghost:       # the gun sets the view angle, because of its sights
		return
	var target_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(Settings.values.fov / 2)) / zoom)) if zoom > 1.0 else lerpf(Settings.values.fov, Settings.values.fov * 0.78, _aim)
	target_fov += 5.0 * float(speed > 6.0 and zoom <= 1.0)
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-12.0 * delta))


## Moves the camera from a safe point towards the wanted one, and stops at walls.
func _push(from: Vector3, to: Vector3) -> Vector3:
	var ask := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.16
	ask.shape = ball
	ask.transform.origin = from
	ask.motion = to - from
	ask.collision_mask = Layers.WORLD
	var free := get_world_3d().direct_space_state.cast_motion(ask)
	return from.lerp(to, free[0]) if not free.is_empty() else to


## `place` is {"center": Vector3, "distance": float, "height": float, "speed": float}, given by the vehicle.
func _follow_vehicle(place: Dictionary, turn: Basis, delta: float) -> void:
	var pivot: Vector3 = place.center + Vector3.UP * place.height
	var at := _push(pivot, pivot + turn.z * place.distance)
	at.y = maxf(at.y, Terrain.current.height_at(at.x, at.z) + 0.4)
	camera.global_transform = Transform3D(turn, at)
	camera.fov = lerpf(camera.fov, Settings.values.fov - 8.0 + clampf(absf(place.speed), 0.0, 45.0) * 0.4, 1.0 - exp(-4.0 * delta))
