class_name Car
extends VehicleBody3D
## Drives an exported vehicle. The model faces +Z, its left is +X.

const PAINTS: Array[Color] = [Color(0.29, 0.009, 0.013), Color(0.018, 0.14, 0.095), Color(0.012, 0.06, 0.30),
	Color(0.75, 0.28, 0.01), Color(0.62, 0.62, 0.60), Color(0.012, 0.012, 0.014)]
const DOOR_ANGLE := deg_to_rad(62.0)

var kind := "coupe"               # an entry of vehicles.gd
var spec := {}
var throttle := 0.0              # -1..1, negative brakes, then reverses
var steer_input := 0.0           # -1..1, positive is left
var handbrake := false
var player_control := true
var wheels := {}
var model: Node3D
var speed := 0.0                 # m/s, positive is forward
var gear := "N"
var doors := {"L": 0.0, "R": 0.0}
const CAR_LAYER := 2                                # render layer of the car meshes
var lights_on := false
var paint_index := 0
var _node := {}
var _spin := {}
var _materials := {}
var _lamps: Array[SpotLight3D] = []
var _braking := false
var _kit := true
var _wing := false
var driver: Driver
var _aims := []
var _stretch := []


func _ready() -> void:
	spec = Vehicles.ALL[kind]
	mass = spec.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = spec.center
	angular_damp = 0.25
	can_sleep = false
	model = load(spec.model).instantiate()
	add_child(model)
	for n: String in ["STEER_FL", "STEER_FR", "HUB_FL", "HUB_FR", "HUB_RL", "HUB_RR", "HINGE_door_L", "HINGE_door_R", "CABIN_steering_spin"] + spec.kit[0] + spec.kit[1] + spec.wing:
		_node[n] = model.find_child(n, true, false)
		assert(_node[n] != null, "missing part " + n)
	for n: String in ["AXLE_F", "AXLE_R", "STEER_RL", "STEER_RR"]:                # only on live-axle vehicles
		var part := model.find_child(n, true, false)
		if part:
			_node[n] = part
	for n: String in _node:                       # these are moved every drawn frame
		_node[n].physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_node["door_home"] = {"L": _node["HINGE_door_L"].position, "R": _node["HINGE_door_R"].position}
	_node["cabin_home"] = _node["CABIN_steering_spin"].transform
	_find_rods()
	driver = Driver.new()
	driver.car = self
	add_child(driver)
	_collect_materials(model)
	set_paint(spec.paint)
	set_kit(true)
	set_wing(false)
	for part: Array in spec.boxes:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part[1]
		shape.shape = box
		shape.position = part[0]
		add_child(shape)
	for key: String in spec.wheels:
		var w := VehicleWheel3D.new()
		var hub: Vector3 = spec.wheels[key]
		var front := key.begins_with("F")
		w.wheel_radius = hub.y
		w.wheel_rest_length = spec.rest
		w.suspension_travel = spec.travel
		w.suspension_stiffness = spec.stiffness
		w.suspension_max_force = spec.spring_max
		w.damping_compression = spec.damping[0]
		w.damping_relaxation = spec.damping[1]
		w.wheel_friction_slip = spec.grip[0 if front else 1]
		w.wheel_roll_influence = 0.05
		w.use_as_steering = front
		w.use_as_traction = not front or spec.all_wheel_drive
		# mounted so the hub ends up at its modelled height once the springs settle
		w.position = hub + Vector3.UP * (spec.rest - spec.settle)
		add_child(w)
		wheels[key] = w
		_spin[key] = 0.0
	for s: float in [1.0, -1.0]:
		var lamp := SpotLight3D.new()
		lamp.position = spec.lamps * Vector3(s, 1, 1)      # a little above the lens, so the road is lit well
		lamp.rotation = Vector3(deg_to_rad(spec.lamp_tilt), PI, 0)
		lamp.spot_range = 95
		lamp.spot_angle = 30
		lamp.spot_angle_attenuation = 1.6
		lamp.spot_attenuation = 0.9
		lamp.light_energy = 105.0
		lamp.light_color = Color(1, 0.92, 0.78)
		lamp.shadow_enabled = true
		lamp.shadow_caster_mask = 0xFFFFFFFF ^ CAR_LAYER    # the bodywork must not block its own beam
		lamp.light_cull_mask = 0xFFFFF ^ CAR_LAYER
		lamp.visible = false
		add_child(lamp)
		_lamps.append(lamp)


func _find_rods() -> void:
	## Shocks, links and shafts: each half points at the other end, the middle part stretches.
	for n in model.find_children("AIM_*", "Node3D", true, false):
		var extra: Dictionary = n.get_meta("extras", {})
		if extra.has("aim_at"):
			_aims.append([n, model.find_child(extra.aim_at, true, false), n.basis])
	for n in model.find_children("STRETCH_*", "Node3D", true, false):
		var extra: Dictionary = n.get_meta("extras", {})
		var id := String(n.name).trim_prefix("STRETCH_")
		var a := model.find_child("PIN_" + id + "_top", true, false)
		var b := model.find_child("PIN_" + id + "_low", true, false)
		if a and b and extra.has("rest_length_m"):
			_stretch.append([n, a, b, float(extra.rest_length_m), float(extra.get("fixed_ends_m", 0.0))])
	for r in _aims + _stretch:
		r[0].physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _move_rods() -> void:
	for r: Array in _aims:
		var n: Node3D = r[0]
		var parent: Transform3D = n.get_parent().global_transform
		var want: Vector3 = (parent.affine_inverse() * r[1].global_position - n.position).normalized()
		var rest: Basis = r[2]
		n.basis = Basis(Quaternion(rest.y.normalized(), want)) * rest
	for r: Array in _stretch:
		var l: float = r[1].global_position.distance_to(r[2].global_position)
		r[0].scale.y = (l - r[4]) / (r[3] - r[4])


func _collect_materials(n: Node) -> void:
	if n is MeshInstance3D:
		n.layers = CAR_LAYER
		for i in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(i)
			if m:
				_materials[m.resource_name] = m
	for c in n.get_children():
		_collect_materials(c)


func set_paint(i: int) -> void:
	paint_index = i % PAINTS.size()
	_materials["PAINT"].albedo_color = PAINTS[paint_index].linear_to_srgb()


func set_kit(on: bool) -> void:
	_kit = on
	for n: String in spec.kit[0]:
		_node[n].visible = on
	for n: String in spec.kit[1]:
		_node[n].visible = not on


func set_wing(on: bool) -> void:
	_wing = on and spec.wing.size() > 0
	for n: String in spec.wing:
		_node[n].visible = on


func has_kit() -> bool:
	return _kit


func has_wing() -> bool:
	return _wing


func set_lights(on: bool) -> void:
	lights_on = on
	for l in _lamps:
		l.visible = on
	_glow("LAMP_WHITE", 6.0 if on else 0.1)
	if spec.bar != "":
		_glow(spec.bar, 5.0 if on else 0.05)


func toggle_door(which: String) -> void:
	if absf(speed) > 1.0:
		return
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(set_door.bind(which), doors[which], 0.0 if doors[which] > 0.5 else 1.0, 0.9)


func set_door(amount: float, which: String) -> void:
	doors[which] = amount
	var s := 1.0 if which == "L" else -1.0
	var hinge: Node3D = _node["HINGE_door_" + which]
	hinge.rotation = Vector3(0, -s * DOOR_ANGLE * amount, 0)
	hinge.position = _node["door_home"][which] + Vector3(s * 0.034 * minf(1.0, amount * 7.0), 0, 0)


func place(t: Transform3D) -> void:
	global_transform = t
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	steering = 0.0
	reset_physics_interpolation()


func _glow(name_: String, energy: float) -> void:
	var m: BaseMaterial3D = _materials.get(name_)
	if m:
		m.emission_enabled = true
		m.emission_energy_multiplier = energy


func _physics_process(delta: float) -> void:
	if player_control:
		throttle = Input.get_axis("brake", "gas")
		steer_input = Input.get_axis("right", "left")
		handbrake = Input.is_action_pressed("handbrake")
	speed = linear_velocity.dot(global_basis.z)
	var v := absf(speed)

	# less steering lock as speed rises, and a smooth hand on the wheel
	var lock := lerpf(deg_to_rad(spec.steer[0]), deg_to_rad(spec.steer[1]), clampf(v / 48.0, 0, 1) ** 0.55)
	steering = move_toward(steering, steer_input * lock, delta * lerpf(spec.steer_speed[0], spec.steer_speed[1], clampf(v / 45.0, 0, 1)))
	if spec.rear_steer > 0.0:                      # rear wheels help at low speed
		for key: String in ["RL", "RR"]:
			wheels[key].steering = -steering * spec.rear_steer * (1.0 - smoothstep(4.0, 16.0, v))

	var push := 0.0
	var stop := 0.0
	if throttle > 0.0:
		if speed < -0.8:
			stop = throttle
		else:
			push = throttle * minf(spec.force, spec.power / maxf(v, 1.0))
	elif throttle < 0.0:
		if speed > 0.8:
			stop = -throttle
		elif speed > -9.0:
			push = throttle * spec.force * 0.45
	if doors["L"] > 0.05 or doors["R"] > 0.05:
		push = 0.0                                # no driving with an open door
		stop = maxf(stop, 0.5)
	engine_force = push / (4.0 if spec.all_wheel_drive else 2.0)
	brake = stop * spec.brake + (spec.hold if throttle == 0.0 and v < 1.5 else 0.0)
	for key: String in ["RL", "RR"]:
		wheels[key].wheel_friction_slip = spec.slide_grip if handbrake else spec.grip[1]
		if handbrake:
			wheels[key].brake = spec.handbrake
	_braking = stop > 0.05 or handbrake

	# air drag, rolling drag and a little downforce
	apply_central_force(-linear_velocity * linear_velocity.length() * spec.drag - linear_velocity * spec.roll_drag)
	apply_central_force(-global_basis.y * v * v * spec.press)
	gear = _gear_name(v)


func _gear_name(v: float) -> String:
	if speed < -0.5:
		return "R"
	if v < 0.5:
		return "N"
	var kmh := v * 3.6
	for i in 5:
		if kmh < spec.gears[i]:
			return str(i + 1)
	return "6"


func _process(delta: float) -> void:
	for key: String in wheels:
		_spin[key] = wrapf(_spin[key] + wheels[key].get_rpm() / 60.0 * TAU * delta, -PI, PI)
		_node["HUB_" + key].rotation = Vector3(_spin[key], 0, 0)
		if _node.has("STEER_" + key):
			_node["STEER_" + key].rotation = Vector3(0, wheels[key].steering, 0)
	if _node.has("AXLE_F"):                        # both wheels of an axle move together
		for end: String in ["F", "R"]:
			var l := _wheel_height(end + "L")
			var r := _wheel_height(end + "R")
			var hub: Vector3 = spec.wheels[end + "L"]
			_node["AXLE_" + end].position.y = (l + r) / 2.0
			_node["AXLE_" + end].rotation.z = clampf(atan2(l - r, hub.x * 2.0), -deg_to_rad(8), deg_to_rad(8))
	else:
		for key: String in wheels:
			_node[("STEER_" if key.begins_with("F") else "HUB_") + key].position.y = _wheel_height(key)
	_node["CABIN_steering_spin"].transform = _node["cabin_home"] * Transform3D(Basis(Vector3.UP, steering * spec.wheel_turn), Vector3.ZERO)
	_move_rods()
	_glow("LAMP_RED", 5.0 if _braking else (1.4 if lights_on else 0.12))


func _wheel_height(key: String) -> float:
	# the physics server moves the wheel node with the suspension
	var hub: Vector3 = spec.wheels[key]
	return clampf(wheels[key].position.y, hub.y - spec.down, hub.y + spec.up)
