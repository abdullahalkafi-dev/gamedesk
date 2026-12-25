class_name Helicopter
extends Vehicle
## A light transport helicopter: the pilot's PC flies it, the host keeps the seats and the damage.

const TOP_SPEED := 45.0
const BACK_SPEED := 15.0
const SIDE_SPEED := 12.0
const CLIMB := 9.0
const FULL_PUSH := 9.0                 # most acceleration along the ground, m/s2
const TURN_RATE := 1.2                 # radians a second
const CEILING := 250.0
const EDGE := 1120.0                   # farther out over the sea than this it turns back
const SPIN_UP := 4.0                   # seconds from a still rotor to lift
const SPIN_DOWN := 9.0
const FLARE_TIME := 3.0                # seconds of slow descent left in a free rotor
const CUSHION := 5.0                   # metres of ground effect
const SMOKING := 55.0                  # condition below which it smokes
const FAILING := 30.0                  # condition at which the engine stops
const SOFT_IMPACT := 5.5               # m/s of sudden change that does no harm
const IMPACT_DAMAGE := 6.0
const SKID_SPEED := 14.0               # faster along the ground than this is a bad landing
const RETURN_AFTER := 60.0
const JUMP_HEIGHT := 2.5               # above this, getting out is a jump
const CHUTE_HEIGHT := 8.0
const HURT := 40                       # what a wreck costs the people inside; it never kills
const FLOAT_TIME := 8.0
const ROTOR_HUB := Vector3(0, 3.28, -0.2)
const ROTOR_REACH := 4.9
const HIPS: Array[Vector3] = [Vector3(-0.46, 1.27, 0.93), Vector3(0.46, 1.27, 0.93),
	Vector3(-0.62, 1.27, -0.98), Vector3(0.0, 1.27, -0.98), Vector3(0.62, 1.27, -0.98)]
const ENTRIES: Array[Vector3] = [Vector3(-1.5, 1.2, 0.95), Vector3(1.5, 1.2, 0.95),
	Vector3(-1.5, 1.2, -0.3), Vector3(1.5, 1.2, -0.95), Vector3(1.5, 1.2, -0.05)]
const BOXES := [[Vector3(0, 1.55, 0.25), Vector3(2.05, 1.75, 4.0)], [Vector3(0, 1.3, 2.45), Vector3(1.3, 0.9, 0.7)],
	[Vector3(0, 1.95, -4.0), Vector3(0.45, 0.45, 4.4)], [Vector3(0, 2.3, -6.3), Vector3(0.2, 2.0, 0.8)],
	[Vector3(-1.12, 0.09, 0.3), Vector3(0.16, 0.18, 3.6)], [Vector3(1.12, 0.09, 0.3), Vector3(0.16, 0.18, 3.6)]]

var rotor := 0.0                       # 0 still to 1 at full speed
var condition := 100.0                 # the host's count: 0 is a wreck
var doors_open := true
var stick := Vector2.ZERO              # x left, y forward: what the pilot asks for
var effects: HelicopterEffects
var airborne := false

var _flare := FLARE_TIME
var _last_velocity := Vector3.ZERO
var _impact_wait := 0.0
var _strike_wait := 0.0
var _float_time := 0.0
var _wreck_time := 0.0
var _hud: HelicopterHud
var _visual_idle := 0.0


func _init() -> void:
	kind = "heli"


func _build() -> void:
	add_to_group("helicopters")
	mass = VehicleList.ALL[kind].mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 1.3, 0)
	continuous_cd = true
	angular_damp = 0.8
	set_meta("surface", &"metal")
	for part: Array in BOXES:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part[1]
		shape.shape = box
		shape.position = part[0]
		add_child(shape)
	for i in HIPS.size():
		add_seat(HIPS[i] - Vector3.UP * 0.42, ENTRIES[i], 1.06, HIPS[i], 0.92)
	seats[0].own_prompt = "Fly"
	seats[0].prompt = "Fly"
	effects = HelicopterEffects.new()
	effects.name = "Effects"
	effects.helicopter = self
	add_child(effects)


func pilot_id() -> int:
	return _owners[0]


func riders() -> int:
	return _owners.size() - _owners.count(0)


## Metres between the skids and the ground, a roof or the sea below.
func height_above_ground() -> float:
	var from := global_position + Vector3.UP * 0.6
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 400.0, Layers.WORLD, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var floor_ := maxf(float(hit.position.y) if hit else Terrain.current.height_at(from.x, from.z), Water.LEVEL)
	return maxf(global_position.y - floor_, 0.0)


func camera_view(seated: VehicleSeat) -> Dictionary:
	var result := super.camera_view(seated)
	result.distance = 12.0
	result.height = 4.4
	var rendered := get_global_transform_interpolated().basis
	var level := Basis(Vector3.UP, result.yaw)
	result.frame = level
	if Player.mine and Player.mine.view.first_person:
		result.frame = level.slerp(rendered.orthonormalized() * Basis(Vector3.UP, PI), 0.65)
	return result


func exit_width() -> float:
	return 2.1


func steer_amount() -> float:
	return stick.x


func limb_targets(place_: VehicleSeat) -> Dictionary:
	if place_.index != 0:
		var hips := place_.hips - place_.position
		var result := {}
		for side: float in [1.0, -1.0]:
			result["LeftFoot" if side > 0 else "RightFoot"] = Transform3D(Basis.IDENTITY, hips + Vector3(side * 0.11, -0.39, 0.45))
		return result
	var grips := {"LeftHand": effects.grip("COLLECTIVE"), "RightHand": effects.grip("STICK"),
		"LeftFoot": Vector3(-0.35, 0.98, 1.63), "RightFoot": Vector3(-0.57, 0.98, 1.63)}
	for end: String in grips:
		grips[end] = Transform3D(Basis.IDENTITY, grips[end] - place_.position)
	return grips


func ask_exit() -> void:
	_leave_seat.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _board(index: int) -> void:
	if multiplayer.is_server() and condition > 0.0 and _may_fly(multiplayer.get_remote_sender_id()):
		super._board(index)


## Running activities keep their people on the ground, unless one says it may be flown in.
func _may_fly(id: int) -> bool:
	var activity := Activity.of(id)
	return activity == null or activity.phase == &"open" or activity.allows_flying


## Host: out of the door, or out into the air.
@rpc("any_peer", "call_local", "reliable")
func _leave_seat() -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var index := _owners.find(id)
	if index < 0:
		return
	if _upside_time >= RIGHT_TIME and index == 0:
		_right_vehicle()
		return
	var height := height_above_ground()
	if height < JUMP_HEIGHT:
		var point := _free_exit(seats[index])
		if point != Vector3.INF and current_velocity().length() <= EXIT_SPEED:
			_release({id: point})
		return
	var velocity_ := current_velocity()
	_release({id: _door_point(index)})
	_fell.rpc(id, velocity_, height > CHUTE_HEIGHT)


func _door_point(index: int) -> Vector3:
	var at := to_global(Vector3(signf(seats[index].entry.x) * 2.0, -0.2, seats[index].position.z))
	at.y = maxf(at.y, Terrain.current.height_at(at.x, at.z) + 0.1)
	return at


## Host: empties the seats of the people in `exits` and puts them there.
func _release(exits: Dictionary) -> void:
	for id: int in exits:
		_owners[_owners.find(id)] = 0
	_exit_points = exits
	_share_seats()
	_exit_points = {}


@rpc("any_peer", "call_local", "reliable")
func _fell(id: int, velocity_: Vector3, chute: bool) -> void:
	var player: Player = Player.all.get(id)
	if multiplayer.get_remote_sender_id() == 1 and chute and is_instance_valid(player):
		Parachute.open(player, velocity_)


@rpc("any_peer", "call_local", "reliable")
func _change_seat() -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var from := _owners.find(id)
	if from < 0:
		return
	for step in range(1, _owners.size()):
		var to := (from + step) % _owners.size()
		if _owners[to] == 0:
			_owners[from] = 0
			_owners[to] = id
			_share_seats()
			return


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("next_seat") and Controls.active() and aboard():
		_change_seat.rpc_id(1)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not is_multiplayer_authority():
		_last_velocity = current_velocity()
		airborne = height_above_ground() > 0.35
	if multiplayer.is_server() and (riders() > 0 or condition <= 0.0):
		_host_rules(delta)


func _host_rules(delta: float) -> void:
	for id in _owners.duplicate():
		if id != 0 and not _may_fly(id):
			var index := _owners.find(id)
			var at := _free_exit(seats[index]) if height_above_ground() < JUMP_HEIGHT else Vector3.INF
			if at == Vector3.INF:
				at = _door_point(index)
				at.y -= height_above_ground() - 0.3
			_release({id: at})
	if condition > 0.0:
		return
	_wreck_time += delta
	if _wreck_time >= RETURN_AFTER:
		_return_home()


func _return_home() -> void:
	_wreck_time = 0.0
	_condition.rpc(100.0)
	super._return_home()


func _simulate(delta: float) -> void:
	var driving := pilot_id() == multiplayer.get_unique_id() and Controls.active()
	var wish := Vector3.ZERO           # x left, y up, z forward
	if driving:
		wish = Vector3(Input.get_axis("lean_right", "lean_left"), Input.get_axis("crouch", "jump"), throttle)
		if Input.is_action_just_pressed("horn"):
			doors_open = not doors_open
	var turn := steer_input if driving else 0.0
	stick = stick.lerp(Vector2(turn, wish.z), 1.0 - exp(-8.0 * delta))
	var height := height_above_ground()
	airborne = height > 0.35
	var depth := Water.height_at(global_position.x, global_position.z) - global_position.y
	var wet := depth > 0.25 and Water.depth_at(global_position.x, global_position.z) > 0.8
	submerged = depth > 1.0 and wet
	var powered := condition > FAILING and not wet and (pilot_id() != 0 or airborne and riders() > 0)
	if powered:
		rotor = move_toward(rotor, 1.0, delta / SPIN_UP)
	elif airborne and condition > 0.0:
		rotor = move_toward(rotor, 0.8 if linear_velocity.y < -2.0 else 0.4, delta / 5.0)   # the air keeps it turning
	else:
		rotor = move_toward(rotor, 0.0, delta / (2.0 if wet else SPIN_DOWN))
	if not airborne:
		_flare = FLARE_TIME
	if rotor > 0.0 or airborne:
		sleeping = false
	if wet:
		_float(depth, delta)
	else:
		_float_time = 0.0
		if powered and rotor > 0.98 and (airborne or wish.y > 0.0):
			_fly(wish, turn, height, delta)
		elif not powered and airborne and condition > 0.0:
			_glide(wish, turn, height, delta)
		elif powered and airborne:
			apply_central_force(-get_gravity() * mass * rotor * rotor * 0.9)
	_feel_impacts(delta)


## Hovers by itself, leans into the way it goes, and keeps some drift.
func _fly(wish: Vector3, turn: float, height: float, delta: float) -> void:
	var ahead := Vector3(global_basis.z.x, 0, global_basis.z.z).normalized()
	var left := Vector3.UP.cross(ahead)
	var flat := Vector3(linear_velocity.x, 0, linear_velocity.z)
	var target := ahead * wish.z * (TOP_SPEED if wish.z > 0.0 else BACK_SPEED) + left * wish.x * SIDE_SPEED
	var push := (target - flat) * (0.55 if target != Vector3.ZERO else 0.4)
	push = push.limit_length(FULL_PUSH)
	var climb := wish.y * CLIMB
	if climb < 0.0:
		climb = wish.y * lerpf(3.5, CLIMB, clampf(height / 25.0, 0.0, 1.0))      # slower close to the ground
	climb = minf(climb, (CEILING - global_position.y) * 0.4)
	var lift := clampf((climb - linear_velocity.y) * 2.0, -9.0, 9.0)
	if linear_velocity.y < 0.0 and height < CUSHION:
		lift += (CUSHION - height) / CUSHION * 1.5
	var yaw_rate := turn * TURN_RATE * lerpf(1.0, 0.65, clampf(flat.length() / TOP_SPEED, 0.0, 1.0))
	var out := maxf(absf(global_position.x), absf(global_position.z)) - EDGE
	if out > 0.0:
		var home := -Vector3(global_position.x, 0, global_position.z).normalized()
		push += home * minf(out * 0.15, 14.0)
		yaw_rate += clampf(ahead.signed_angle_to(home, Vector3.UP), -0.5, 0.5) * clampf(out / 80.0, 0.0, 1.0)
	if airborne:
		var t := Time.get_ticks_msec() * 0.001
		var gust := clampf(height / 20.0, 0.15, 1.0) * 0.3
		push += Vector3(sin(t * 0.7) + 0.5 * sin(t * 2.1), 0, sin(t * 0.53 + 2.0) + 0.5 * sin(t * 1.7)) * gust
		lift += sin(t * 1.3 + 1.0) * gust * 0.6
	apply_central_force((push + Vector3.UP * lift - get_gravity()) * mass)
	var near := clampf((height - 0.2) / 2.0, 0.0, 1.0)
	var pitch := clampf(push.dot(ahead) * 0.022 + flat.dot(ahead) * 0.003, -0.26, 0.28)
	var roll := clampf(-push.dot(left) * 0.025 - yaw_rate * flat.dot(ahead) * 0.012, -0.5, 0.5)
	_lean_to(yaw_rate * float(airborne), pitch * near, roll * near, delta)


## No engine: the free rotor lets it down and there is one flare before the ground.
func _glide(wish: Vector3, turn: float, height: float, delta: float) -> void:
	var ahead := Vector3(global_basis.z.x, 0, global_basis.z.z).normalized()
	var flat := Vector3(linear_velocity.x, 0, linear_velocity.z)
	var sink := -9.0 if pilot_id() != 0 else -7.0
	if wish.y > 0.0 and _flare > 0.0:
		_flare -= delta
		sink = -2.0 if height < 20.0 else -6.0
	var push := (ahead * maxf(wish.z, 0.0) * 24.0 - flat) * 0.25
	var lift := clampf((sink - linear_velocity.y) * 1.6, -9.0, 9.0) * clampf(rotor * 2.0, 0.0, 1.0)
	apply_central_force((push + Vector3.UP * lift - get_gravity() * clampf(rotor * 2.0, 0.0, 1.0)) * mass)
	_lean_to(turn * TURN_RATE * 0.7, 0.08 * wish.z, -turn * 0.12, delta)


func _float(depth: float, delta: float) -> void:
	_float_time += delta
	var lift := 1.25 if _float_time < FLOAT_TIME else 0.55
	apply_central_force(-get_gravity() * mass * clampf(depth * 1.3, 0.0, lift))
	apply_central_force(-linear_velocity * mass * 1.6)
	angular_velocity *= 1.0 - 1.5 * delta
	if _float_time > FLOAT_TIME + 5.0 and condition > 0.0:
		_impact.rpc_id(1, 100.0)


func _lean_to(yaw_rate: float, pitch: float, roll: float, delta: float) -> void:
	var heading := atan2(global_basis.z.x, global_basis.z.z)
	var wanted := Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	var off := (wanted * global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	var spin := off.get_axis() * wrapf(off.get_angle(), -PI, PI) * 2.5 + Vector3.UP * yaw_rate
	angular_velocity = angular_velocity.lerp(spin, 1.0 - exp(-5.0 * delta))


## Sudden stops and rotor strikes are damage; the pilot's PC notices, the host counts.
func _feel_impacts(delta: float) -> void:
	_impact_wait -= delta
	_strike_wait -= delta
	var change := (linear_velocity - _last_velocity).length()
	var skid := airborne == false and Vector2(linear_velocity.x, linear_velocity.z).length() > SKID_SPEED
	_last_velocity = linear_velocity
	if _impact_wait <= 0.0 and condition > 0.0 and (change > SOFT_IMPACT or skid):
		_impact_wait = 0.6
		_impact.rpc_id(1, maxf(change - SOFT_IMPACT, 1.5 if skid else 0.0) * IMPACT_DAMAGE)
	if _strike_wait > 0.0 or rotor < 0.5 or condition <= 0.0:
		return
	_strike_wait = 0.08
	var hub := to_global(ROTOR_HUB)
	var space := get_world_3d().direct_space_state
	for i in 8:
		var out := global_basis * Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0))
		var ray := PhysicsRayQueryParameters3D.create(hub, hub + out * ROTOR_REACH, Layers.WORLD, [get_rid()])
		if space.intersect_ray(ray):
			_strike_wait = 0.8
			linear_velocity -= out * 3.0
			_impact.rpc_id(1, 14.0 * rotor)
			return


@rpc("any_peer", "call_local", "reliable")
func _impact(damage: float) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == driver_id() and condition > 0.0:
		_condition.rpc(maxf(condition - clampf(damage, 0.0, 100.0), 0.0))


@rpc("any_peer", "call_local", "reliable")
func _condition(value: float) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	var was := condition
	condition = value
	if value <= 0.0 and was > 0.0 and multiplayer.is_server():
		_break_up()


## Host: the people are hurt and thrown out; the wreck stays for a minute.
func _break_up() -> void:
	_wreck_time = 0.0
	var exits := {}
	var low := height_above_ground() < JUMP_HEIGHT
	for i in _owners.size():
		var player: Player = Player.all.get(_owners[i])
		if player:
			player.set_health(maxi(player.health - HURT, 1))
			var beside := _free_exit(seats[i]) if low else Vector3.INF
			exits[_owners[i]] = _door_point(i) if beside == Vector3.INF else beside
	var high := height_above_ground() > CHUTE_HEIGHT
	var velocity_ := current_velocity()
	_release(exits)
	for id: int in exits:
		_fell.rpc(id, velocity_, high)


func send_state_to(peer: int) -> void:
	_condition.rpc_id(peer, condition)
	super.send_state_to(peer)


func place(at: Transform3D) -> void:
	super.place(at)
	rotor = 0.0
	doors_open = true
	_last_velocity = Vector3.ZERO
	_impact_wait = 1.0
	_float_time = 0.0


func _moving_parts() -> Dictionary:
	var parts := super._moving_parts()
	parts.merge({"rotor": rotor, "stick": stick, "doors": doors_open, "submerged": submerged})
	return parts


func _apply_parts(parts: Dictionary) -> void:
	super._apply_parts(parts)
	rotor = parts.rotor
	stick = parts.stick
	doors_open = parts.doors
	submerged = parts.submerged


func _visual() -> Node3D:
	return effects.model if effects else null


func _look() -> String:
	return "%s %s" % [kind, doors_open]


func _may_doze() -> bool:
	return false                       # it has its own rest when idle


func _dress(body: MeshInstance3D) -> void:
	var paint: StandardMaterial3D = effects.paint()
	if paint:
		body.set_instance_shader_parameter("paint", paint.albedo_color)


func _process(delta: float) -> void:
	var idle := _parked() and rotor == 0.0 and stick.is_zero_approx() and condition >= 100.0 and not lights_on
	_visual_idle = _visual_idle + delta if idle else 0.0
	if _visual_idle < 1.0:
		effects.update(delta)
	# a parked one is the joined mesh; one in use shows its parts close by and the mesh from far off
	if (_visual_idle >= 1.0) != (_near_body != null and _near_body.visible):
		_show_parked(_visual_idle >= 1.0)
	elif not _far_body:
		_add_bodies()
	var riding := aboard()
	if riding and not _hud:
		_hud = HelicopterHud.new()
		_hud.helicopter = self
		add_child(_hud)
	elif not riding and _hud:
		_hud.queue_free()
		_hud = null
