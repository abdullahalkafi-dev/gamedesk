class_name Car
extends Vehicle
## Drives an exported vehicle. The model faces +Z, its left is +X.

const PAINTS: Array[Color] = [Color(0.29, 0.009, 0.013), Color(0.018, 0.14, 0.095), Color(0.012, 0.06, 0.30),
	Color(0.75, 0.28, 0.01), Color(0.62, 0.62, 0.60), Color(0.012, 0.012, 0.014), Color(0.07, 0.09, 0.04),
	Color(0.62, 0.02, 0.015), Color(0.83, 0.58, 0.01), Color(0.09, 0.36, 0.62), Color(0.8, 0.79, 0.74), Color(0.23, 0.035, 0.34), Color(0.0, 0.33, 0.3), Color(0.0, 0.2, 0.05)]
const DOOR_ANGLE := deg_to_rad(62.0)
const DRIFT_SPEED := 7.0                            # m/s from which the handbrake slides the tail round a bend
const DRIFT_TURN := 1.5                             # radians a second a held drift turns
const ROLL_HOLD := 16.0
const BOOST_PUSH := 0.8                             # of the engine's own force, added while boosting
const BOOST_LASTS := 2.5                            # seconds a full meter gives
const BOOST_FILLS := 9.0

var spec := {}
var wheels := {}
var model: Node3D
var gear := "N"
var doors := {"L": 0.0, "R": 0.0}
const TYRE_HALF := 0.1                              # half the width of a tyre
const CAR_LAYER := 2                                # render layer of the car meshes
const DUST_SPEED := 6.0                             # m/s from which wheels raise dust on earth
const DUST_HEARD := 90.0                            # metres within which dust is worked out
var paint_index := 0
var nitro := 1.0                       # what is left in the boost meter
var _marks: DriftMarks
var _node := {}
var _spin := {}
var _materials := {}
var _lamps: Array[SpotLight3D] = []
var _braking := false
var _kit := true
var _wing := false
var _aims := []
var _stretch := []
var _remote_heights := {}
var _dust: Array[CPUParticles3D] = []
var _dust_wait := 0.0
var _still := 0.0                      # seconds it has stood empty, dry and shut


func _build() -> void:
	spec = VehicleList.ALL[kind]
	mass = spec.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = spec.center
	angular_damp = 0.25
	can_sleep = true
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

	_collect_materials(model)
	_add_seats()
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
		_add_bump_stop(hub)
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
		lamp.shadow_enabled = false
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 60.0
		lamp.distance_fade_length = 20.0
		lamp.shadow_caster_mask = 0xFFFFFFFF ^ CAR_LAYER    # the bodywork must not block its own beam
		lamp.light_cull_mask = 0xFFFFF ^ CAR_LAYER
		lamp.visible = false
		add_child(lamp)
		_lamps.append(lamp)


## The driver's hips come first. Most vehicles list every seat; the older ones have a pair in front.
func _add_seats() -> void:
	var size: float = spec.driver.scale
	if spec.has("seats"):
		for hips: Vector3 in spec.seats:
			var side := 1.0 if hips.x >= 0.0 else -1.0
			add_seat(hips - Vector3.UP * 0.42, Vector3(side * (exit_width() - 0.4), hips.y, hips.z), spec.eye, hips, size)
		return
	var hips: Vector3 = spec.driver.hips
	var seat_at := hips - Vector3.UP * 0.42
	add_seat(seat_at, Vector3(exit_width() - 0.4, hips.y, hips.z), 0.79, hips, size)
	add_seat(seat_at * Vector3(-1, 1, 1), Vector3(-exit_width() + 0.4, hips.y, hips.z), 0.79, hips * Vector3(-1, 1, 1), size)
	if kind == "truck":
		for x: float in [0.62, -0.62]:
			add_seat(Vector3(x, 1.9, -1.8), Vector3(signf(x) * 1.7, 1.5, -1.8), 1.0, Vector3(x, 2.3, -1.8))
	elif kind == "army_truck":                    # the two benches under the canvas
		for z: float in [-1.0, -2.3]:
			for x: float in [0.82, -0.82]:
				add_seat(Vector3(x, 1.32, z), Vector3(signf(x) * 1.75, 1.0, z), 1.0, Vector3(x, 1.74, z))


func _add_dust() -> void:
	var at: Vector3 = spec.dust[0]
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var soft := GradientTexture2D.new()
	soft.gradient = fade
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_texture = soft
	material.albedo_color = Color(0.62, 0.53, 0.4)
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * float(spec.dust[1])
	puff.material = material
	var out := Gradient.new()
	out.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	for side: float in [1.0, -1.0]:
		var dust := CPUParticles3D.new()
		dust.mesh = puff
		dust.position = at * Vector3(side, 1, 1)
		dust.amount = 24
		dust.lifetime = 1.1
		dust.local_coords = false
		dust.emitting = false
		dust.direction = Vector3(0, 0.5, -1)
		dust.spread = 30.0
		dust.gravity = Vector3(0, 0.6, 0)
		dust.initial_velocity_min = 0.5
		dust.initial_velocity_max = 2.0
		dust.scale_amount_min = 0.6
		dust.scale_amount_max = 1.7
		dust.color_ramp = out
		dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dust)
		_dust.append(dust)


## Dust comes off earth and grass, not off asphalt or bridges.
func _update_dust(delta: float, camera: Camera3D) -> void:
	_dust_wait -= delta
	if _dust_wait > 0.0:
		return
	_dust_wait = 0.2
	var on := absf(speed) > DUST_SPEED and not submerged and camera and camera.global_position.distance_to(global_position) < DUST_HEARD
	if on:
		var from := global_position + Vector3.UP
		var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.0, Layers.WORLD, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		on = not hit.is_empty() and hit.collider.get_parent() == Terrain.current
	if on and _dust.is_empty():          # made when first needed: most cars stand all evening
		_add_dust()
	for dust in _dust:
		dust.emitting = on


## The wheels are only rays: with the springs pressed together they would sink into the road after a hard landing.
## A ball inside each wheel touches the ground just before the tyre would leave its arch.
func _add_bump_stop(hub: Vector3) -> void:
	var ball := SphereShape3D.new()
	ball.radius = hub.y - spec.up
	var shape := CollisionShape3D.new()
	shape.name = "BumpStop"
	shape.shape = ball
	shape.position = hub - Vector3(signf(hub.x) * maxf(ball.radius - TYRE_HALF, 0.0), 0, 0)
	add_child(shape, true)


func _find_rods() -> void:
	## Shocks, links and shafts: each half points at the other end, the middle part stretches.
	for n in model.find_children("AIM_*", "Node3D", true, false):
		var extra: Dictionary = n.get_meta("extras", {})
		if extra.has("aim_at"):
			var target := model.find_child(extra.aim_at, true, false)
			if target:
				_aims.append([n, target, n.basis])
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
		n.lod_bias = 0.55
		for i in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(i)
			if m:
				if not _materials.has(m.resource_name):
					_materials[m.resource_name] = m.duplicate()
				n.set_surface_override_material(i, _materials[m.resource_name])
		if n.get_aabb().get_longest_axis_size() < 0.45:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if 'CABIN' in String(n.name) or 'PEDAL' in String(n.name):
			n.visibility_range_end = 45.0
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_collect_materials(c)


func _visual() -> Node3D:
	return model


func _look() -> String:
	return "%s %s %s" % [kind, _kit, _wing]


func _may_doze() -> bool:
	return super._may_doze() and doors.L + doors.R == 0.0


func _show_parked(on: bool) -> void:
	if on:
		for dust in _dust:
			dust.queue_free()
		_dust.clear()
		if _marks:
			_marks.remove()
			_marks = null
		_glow("LAMP_RED", 0.12)
	super._show_parked(on)


func _dress(body: MeshInstance3D) -> void:
	body.set_instance_shader_parameter("paint", PAINTS[paint_index].linear_to_srgb())


func set_paint(i: int) -> void:
	wake()
	paint_index = posmod(i, PAINTS.size())
	_materials["PAINT"].albedo_color = PAINTS[paint_index].linear_to_srgb()
	if _far_body:
		_dress(_near_body)
		_dress(_far_body)


func set_kit(on: bool) -> void:
	wake()
	if on != _kit:
		_drop_bodies()
	_kit = on
	for n: String in spec.kit[0]:
		_node[n].visible = on
	for n: String in spec.kit[1]:
		_node[n].visible = not on


func set_wing(on: bool) -> void:
	wake()
	if (on and spec.wing.size() > 0) != _wing:
		_drop_bodies()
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
	wake()
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(set_door.bind(which), doors[which], 0.0 if doors[which] > 0.5 else 1.0, 0.9)


func set_door(amount: float, which: String) -> void:
	doors[which] = amount
	var s := 1.0 if which == "L" else -1.0
	var hinge: Node3D = _node["HINGE_door_" + which]
	hinge.rotation = Vector3(0, -s * DOOR_ANGLE * amount, 0)
	hinge.position = _node["door_home"][which] + Vector3(s * 0.034 * minf(1.0, amount * 7.0), 0, 0)


func _glow(name_: String, energy: float) -> void:
	var m: BaseMaterial3D = _materials.get(name_)
	if m and (not m.emission_enabled or m.emission_energy_multiplier != energy):
		m.emission_enabled = true
		m.emission_energy_multiplier = energy


func _simulate(delta: float) -> void:
	submerged = Water.height_at(global_position.x, global_position.z) - global_position.y > 0.9
	_water_time = _water_time + delta if submerged else 0.0
	if _water_time >= RESET_TIME:
		place(parking_place)
		_water_time = 0.0
	if submerged:
		throttle = 0.0
		apply_central_force(-linear_velocity * mass * 1.2)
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
			push = throttle * boost * minf(spec.force, spec.power / maxf(v, 1.0))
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
	# a handbrake in a bend slides the tail without stopping the car, and the steering holds the slide
	var drifting := sliding()
	for key: String in ["RL", "RR"]:
		wheels[key].wheel_friction_slip = spec.slide_grip if handbrake else spec.grip[1]
		wheels[key].brake = spec.handbrake * (0.12 if drifting else 1.0) if handbrake else brake
	if drifting:
		apply_torque(Vector3.UP * (steer_input * DRIFT_TURN - angular_velocity.y) * mass * 2.2)
	_boost(delta)
	_keep_upright()
	_braking = stop > 0.05 or handbrake

	# air drag, rolling drag and a little downforce
	apply_central_force(-linear_velocity * linear_velocity.length() * spec.drag - linear_velocity * spec.roll_drag)
	apply_central_force(-global_basis.y * v * v * spec.press)
	gear = _gear_name(v)


func sliding() -> bool:
	return handbrake and absf(speed) > DRIFT_SPEED and absf(steer_input) > 0.1


func _boost(delta: float) -> void:
	var on := nitro > 0.0 and throttle > 0.0 and engine_force > 0.0 and Player.mine and _is_own(Player.mine.seat) and Input.is_action_pressed("sprint")
	if on:
		apply_central_force(global_basis.z * spec.force * BOOST_PUSH)
		nitro = maxf(nitro - delta / BOOST_LASTS, 0.0)
	else:
		nitro = minf(nitro + delta / BOOST_FILLS, 1.0)


## In the air the car turns its wheels down again, so that a jump ends on them. On the ground it is held
## against leaning over, so that a hard turn or a drift does not roll it.
func _keep_upright() -> void:
	if global_basis.y.y < 0.0:
		return
	if wheels.values().any(func(w: VehicleWheel3D) -> bool: return w.is_in_contact()):
		apply_torque(-global_basis.z * (global_basis.x.y * ROLL_HOLD + angular_velocity.dot(global_basis.z) * 3.0) * mass)
	else:
		apply_torque((global_basis.y.cross(Vector3.UP) * 5.0 - angular_velocity * Vector3(1.5, 0.2, 1.5)) * mass)


func _show_slide() -> void:
	var on := sliding() and not submerged
	if on and not _marks and not _dust.is_empty():
		_marks = DriftMarks.new()
		add_child(_marks)
		_marks.add_smoke(self, spec.dust[0], _dust[0].mesh)
	if not _marks:
		return
	var at := []
	if on:
		for key: String in ["RL", "RR"]:
			var hub: Vector3 = spec.wheels[key]
			at.append(to_global(Vector3(hub.x, 0.0, hub.z)))
	_marks.slide(at)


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
	super._process(delta)
	var camera := get_viewport().get_camera_3d()
	_update_dust(delta, camera)
	_show_slide()
	if camera and camera.global_position.distance_to(global_position) > 150.0:
		return
	_glow("LAMP_RED", 5.0 if _braking else (1.4 if lights_on else 0.12))
	var parked: bool = (sleeping or freeze) and _owners.max() == 0 and absf(speed) < 0.05 and not submerged and doors.L + doors.R == 0.0
	_still = _still + delta if parked else 0.0
	if _still > 1.0:
		return                                     # wheels, rods and steering are where they were left
	for key: String in wheels:
		_spin[key] = wrapf(_spin[key] + (wheels[key].get_rpm() / 60.0 * TAU if is_multiplayer_authority() else speed / float(spec.wheels[key].y)) * delta, -PI, PI)
		_node["HUB_" + key].rotation = Vector3(_spin[key], 0, 0)
		if _node.has("STEER_" + key):
			_node["STEER_" + key].rotation = Vector3(0, (wheels[key].steering if is_multiplayer_authority() else steering * (1.0 if key.begins_with("F") else -spec.rear_steer)), 0)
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


func _wheel_height(key: String) -> float:
	# the physics server moves the wheel node with the suspension
	var hub: Vector3 = spec.wheels[key]
	return clampf(wheels[key].position.y, hub.y - spec.down, hub.y + spec.up) if is_multiplayer_authority() else _remote_heights.get(key, hub.y)


func exit_width() -> float:
	return spec.get("exit", 1.45 if kind == "coupe" else 2.2)


func camera_view(place_: VehicleSeat) -> Dictionary:
	var result := super.camera_view(place_)
	result.distance = spec.view.back
	result.height = spec.view.high
	return result


func limb_targets(place_: VehicleSeat) -> Dictionary:
	if place_.index == 0:
		return {} if kind == "coupe" else DriverPose.targets(self, place_)   # the driving clip was made in the coupe
	if kind != "coupe":
		return {}
	var result := {}                               # the coupe's passenger keeps the feet above the low floor
	for side: String in ["Left", "Right"]:
		var across := 0.1 if side == "Left" else -0.1
		result[side + "Foot"] = Transform3D(Basis.IDENTITY, place_.hips - place_.position + Vector3(across, -0.14, 0.5))
	return result


func steer_amount() -> float:
	return clampf(steering * spec.wheel_turn / (PI / 3.0), -1.0, 1.0)


func _seat_changed(index: int) -> void:
	super._seat_changed(index)
	if index < 2:
		var which := "L" if seats[index].entry.x > 0.0 else "R"
		set_door(1.0, which)
		_close_door(which, 0.25)


## A door that was swinging on the last driver's PC would else stay open, and the car would not drive.
func _took_over() -> void:
	for which: String in doors:
		if doors[which] > 0.0:
			_close_door(which, 0.05)


func _close_door(which: String, after: float) -> void:
	var tween := create_tween()
	tween.tween_interval(after)
	tween.tween_method(set_door.bind(which), doors[which], 0.0, 0.55)


func _moving_parts() -> Dictionary:
	var parts := super._moving_parts()
	parts.merge({"steering": steering, "doors": doors.duplicate(), "braking": _braking,
		"paint": paint_index, "kit": _kit, "wing": _wing, "submerged": submerged, "water_time": _water_time, "heights": {}})
	for key: String in wheels:
		parts.heights[key] = _wheel_height(key)
	return parts


func _apply_parts(parts: Dictionary) -> void:
	super._apply_parts(parts)
	steering = parts.steering
	_braking = parts.braking
	submerged = parts.submerged
	_water_time = parts.water_time
	_remote_heights = parts.heights
	for which: String in doors:
		if doors[which] != parts.doors[which]:
			set_door(parts.doors[which], which)
	if paint_index != parts.paint:
		set_paint(parts.paint)
	if _kit != parts.kit:
		set_kit(parts.kit)
	if _wing != parts.wing:
		set_wing(parts.wing)
