class_name Rickshaw
extends Vehicle
## A slow three-wheeled passenger cycle with a driven rear axle.

const HUBS := [Vector3(0, 0.35, 1.12), Vector3(0.66, 0.35, -0.76), Vector3(-0.66, 0.35, -0.76)]
const WHEEL_RADIUS := 0.35
const MAX_LOCK := 0.55
const PUSH := 520.0

var _model: Node3D
var _front: Node3D
var _crank: Node3D
var _wheels: Array[Node3D] = []
var _pedals: Array[Node3D] = []
var _wheel_angle := 0.0
var _pedal_angle := 0.0
var _steer := 0.0
var _max_speed := 5.0


func _build() -> void:
	var spec: Dictionary = VehicleList.ALL[kind]
	mass = spec.mass
	_max_speed = spec.max_speed
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.30, -0.35)
	angular_damp = 1.4
	linear_damp = 0.2
	_model = load(spec.model).instantiate()
	add_child(_model)
	_front = _model.find_child("STEER", true, false)
	_crank = _model.find_child("CRANK", true, false)
	for name_: String in ["FRONT", "LEFT", "RIGHT"]:
		_wheels.append(_model.find_child(name_, true, false))
	for name_: String in ["PEDAL_L", "PEDAL_R"]:
		_pedals.append(_model.find_child(name_, true, false))
	for node: Node3D in _wheels + _pedals + [_front, _crank]:
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	add_lantern(_front, _front.to_local(to_global(Vector3(0, 0.78, 1.25))))

	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.14, 0.48, 1.28)
	collision.shape = box
	collision.position = Vector3(0, 0.58, -0.67)
	add_child(collision)
	var frame := CollisionShape3D.new()
	var frame_box := BoxShape3D.new()
	frame_box.size = Vector3(0.18, 0.48, 1.3)
	frame.shape = frame_box
	frame.position = Vector3(0, 0.65, 0.40)
	add_child(frame)

	for i in HUBS.size():
		var wheel := VehicleWheel3D.new()
		wheel.position = HUBS[i] + Vector3.UP * 0.065
		wheel.wheel_radius = WHEEL_RADIUS
		wheel.wheel_rest_length = 0.12
		wheel.suspension_travel = 0.13
		wheel.suspension_stiffness = 45.0
		wheel.suspension_max_force = 4000.0
		wheel.damping_compression = 3.6
		wheel.damping_relaxation = 4.6
		wheel.wheel_friction_slip = 1.5
		wheel.wheel_roll_influence = 0.05
		wheel.use_as_steering = i == 0
		wheel.use_as_traction = i != 0
		add_child(wheel)

	add_seat(Vector3(0, 0.76, 0.18), Vector3(0.86, 0.65, 0.18), 1.04, Vector3(0, 1.21, 0.1))
	seats[0].lean = 0.6
	for side: float in [-1.0, 1.0]:
		add_seat(Vector3(side * 0.28, 0.51, -0.91), Vector3(side * 0.86, 0.55, -0.40), 0.99, Vector3(side * 0.28, 1.04, -0.9))


func _simulate(delta: float) -> void:
	submerged = Water.height_at(global_position.x, global_position.z) - global_position.y > 0.9
	_water_time = _water_time + delta if submerged else 0.0
	if _water_time >= RESET_TIME:
		place(parking_place)
		_water_time = 0.0
	steering = move_toward(steering, steer_input * MAX_LOCK, delta * 2.4)
	var ahead := linear_velocity.dot(global_basis.z)
	var limit := _max_speed if throttle >= 0.0 else 1.5
	var push := clampf((limit - ahead * signf(throttle)) * 1.6, 0.0, 1.0)
	engine_force = throttle * PUSH * push * 0.5 if not submerged else 0.0
	brake = 18.0 if handbrake else 5.0 if throttle == 0.0 else 0.0
	apply_central_force(-linear_velocity * 28.0)


func _process(delta: float) -> void:
	super._process(delta)
	if _parked() and speed == 0.0 and _steer == steer_input * MAX_LOCK:
		return
	_steer = move_toward(_steer, steer_input * MAX_LOCK, delta * 2.4)
	_front.rotation.y = _steer
	_wheel_angle = fposmod(_wheel_angle + speed * delta / WHEEL_RADIUS, TAU)
	for wheel in _wheels:
		wheel.rotation.x = _wheel_angle
	if absf(throttle) > 0.05:
		_pedal_angle = fposmod(_pedal_angle + speed * delta / 0.72, TAU)
	_crank.rotation.x = _pedal_angle
	for pedal in _pedals:
		pedal.rotation.x = -_pedal_angle


func _visual() -> Node3D:
	return _model


func steer_amount() -> float:
	return clampf(_steer / MAX_LOCK, -1.0, 1.0)


func limb_targets(place_: VehicleSeat) -> Dictionary:
	if place_.index != 0:
		return {}
	return {
		"LeftHand": Transform3D(Basis.IDENTITY, place_.to_local(_front.to_global(Vector3(0.35, 0.3, -0.18)))),
		"RightHand": Transform3D(Basis.IDENTITY, place_.to_local(_front.to_global(Vector3(-0.35, 0.3, -0.18)))),
		"LeftFoot": Transform3D(Basis.IDENTITY, place_.to_local(_pedals[0].global_position) + Vector3(0, 0.1, -0.05)),
		"RightFoot": Transform3D(Basis.IDENTITY, place_.to_local(_pedals[1].global_position) + Vector3(0, 0.1, -0.05))
	}


func exit_width() -> float:
	return 1.4
