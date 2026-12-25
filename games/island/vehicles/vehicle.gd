class_name Vehicle
extends VehicleBody3D
## Shared seats, driver authority, controls and network motion for island vehicles.

const SEND_INTERVAL := 1.0 / 20.0
const PLAYBACK_DELAY := 0.12
const EXIT_SPEED := 15.0 / 3.6
const BOARD_REACH := 3.4
const RESET_TIME := 20.0
const RIGHT_TIME := 3.0
const REST_INTERVAL := 1.0             # seconds between packets of a vehicle nobody drives and that lies still
const STILL_MOVE := 0.03               # metres and radians it may sway and still count as lying still
const STILL_TURN := 0.02
const ENGINES := {"coupe": "engine", "truck": "engine_truck", "army_truck": "engine_truck", "motor_boat": "engine_motor_boat", "rickshaw": "engine_rickshaw"}   # a nouka has oars
const CRASH_CHANGE := 5.0              # metres a second lost within CRASH_WITHIN
const CRASH_WITHIN := 0.1

var kind := "coupe"
var seats: Array[VehicleSeat] = []
var parking_place := Transform3D.IDENTITY
var throttle := 0.0
var steer_input := 0.0
var handbrake := false
var lights_on := false
var speed := 0.0
var submerged := false
var held := false                      # no throttle: a race has not started
var boost := 1.0                       # engine strength, to help those behind in a race
var pilot := Callable()                # drives without a player: returns (throttle, steering, handbrake)

var _owners: Array[int] = []
var _revision := 0
var _send_wait := 0.0
var _samples: Array[Array] = []
var _upside_time := 0.0
var _water_time := 0.0
var _needs_seats := true
var _exit_points: Dictionary = {}
var _sound: Dictionary = {}
var _once: AudioStreamPlayer3D
var _heard_owners: Array[int] = []
var _heard_velocity := Vector3.ZERO
var _heard_wait := 0.0
var _rang := false
var _horn_down := false
var _observed_velocity := Vector3.ZERO
var _observed_spin := Vector3.ZERO
var _idle_send := 0.0
var _sent := Transform3D.IDENTITY


func _ready() -> void:
	collision_layer = Layers.VEHICLE
	collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PLAYER
	add_to_group("shared_state")
	add_to_group("vehicles")
	parking_place = global_transform
	multiplayer.peer_disconnected.connect(eject)
	Net.people_changed.connect(_people_changed)
	Net.closed.connect(_forget)
	_build()
	_limit_parts()
	_add_audio()
	_needs_seats = true


func _build() -> void:
	pass


## A part is no longer drawn once it is only a few pixels: parked vehicles far away cost hundreds of draws.
func _limit_parts() -> void:
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if part.visibility_range_end == 0.0:
			var size := (part.global_transform.basis.get_scale() * part.get_aabb().size).abs()
			part.visibility_range_end = clampf(maxf(size.x, maxf(size.y, size.z)) * 200.0, 60.0, 600.0)


func add_seat(at: Vector3, boarding: Vector3, eye_height: float, hips: Vector3, size := 1.0) -> void:
	var place := VehicleSeat.new()
	place.name = "Seat%d" % seats.size()
	place.vehicle = self
	place.index = seats.size()
	place.position = at
	place.entry = boarding
	place.eye.y = eye_height
	place.hips = hips
	place.size = size
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.38
	shape.shape = ball
	shape.position = boarding - at
	place.add_child(shape)
	add_child(place)
	seats.append(place)
	_owners.append(0)


func driver_id() -> int:
	return _owners[0] if not _owners.is_empty() and _owners[0] != 0 else 1


func camera_view(seated: VehicleSeat) -> Dictionary:
	var rendered := get_global_transform_interpolated()
	var eye := seated.get_global_transform_interpolated() * seated.eye
	return {"center": rendered.origin, "distance": 6.0, "height": 1.6,
		"speed": speed, "eye": eye, "yaw": atan2(-rendered.basis.z.x, -rendered.basis.z.z)}


## Places for the hands and feet of whoever sits there, in the seat's space.
func limb_targets(_place: VehicleSeat) -> Dictionary:
	return {}


## How far the driver's wheel or bar is turned, -1 right to 1 left.
func steer_amount() -> float:
	return 0.0


func ask_board(index: int) -> void:
	_board.rpc_id(1, index)


func ask_exit() -> void:
	_exit.rpc_id(1)


## Host only: seats a player as driver from anywhere, for a race grid.
func put_driver(peer: int) -> void:
	_owners[0] = peer
	_share_seats()


## Host only: sets the vehicle down somewhere else.
func put_back(at: Transform3D) -> void:
	_reset.rpc_id(driver_id(), at)


@rpc("any_peer", "call_local", "reliable")
func _board(index: int) -> void:
	if not multiplayer.is_server() or index < 0 or index >= seats.size():
		return
	var id := multiplayer.get_remote_sender_id()
	var player: Player = Player.all.get(id)
	if not is_instance_valid(player) or player.health <= 0 or player.seat or _owners[index] != 0:
		return
	if player.global_position.distance_to(to_global(seats[index].entry)) > BOARD_REACH or current_velocity().length() > EXIT_SPEED:
		return
	if index == 0 and _upside_time >= RIGHT_TIME:
		_right_vehicle()
		return
	_owners[index] = id
	_share_seats()


@rpc("any_peer", "call_local", "reliable")
func _exit() -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var index := _owners.find(id)
	if index < 0:
		return
	if _upside_time >= RIGHT_TIME and index == 0:
		_right_vehicle()
		return
	if current_velocity().length() > EXIT_SPEED:
		return
	var point := _free_exit(seats[index])
	if point == Vector3.INF:
		return
	_exit_points = {id: point}
	_owners[index] = 0
	_share_seats()
	_exit_points.clear()


func _free_exit(place: VehicleSeat) -> Vector3:
	var space := get_world_3d().direct_space_state
	var side := signf(place.entry.x)
	if side == 0:
		side = 1.0
	for offset: Vector3 in [Vector3(side, 0, 0), Vector3(-side, 0, 0), Vector3(side, 0, 2), Vector3(-side, 0, -2), Vector3(0, 0, -4)]:
		var at := to_global(Vector3(offset.x * exit_width(), 0, offset.z))
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 5, at - Vector3.UP * 5, Layers.WORLD | Layers.VEHICLE, [get_rid()])
		var hit := space.intersect_ray(ray)
		at.y = maxf(float(hit.position.y) if hit else -2.0, Water.LEVEL - 1.35) + 0.08
		var query := PhysicsShapeQueryParameters3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.35
		capsule.height = 1.8
		query.shape = capsule
		query.transform.origin = at + Vector3.UP * 0.9
		query.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PLAYER
		if space.intersect_shape(query, 1).is_empty():
			return at
	return Vector3.INF


func exit_width() -> float:
	return 2.0


func _seat_changed(_index: int) -> void:
	pass


## This PC moves the vehicle from now on: whatever the last one was in the middle of is finished here.
func _took_over() -> void:
	pass


func _share_seats() -> void:
	_revision += 1
	_set_seats.rpc(_owners, _revision, global_transform, current_velocity(), _current_spin(), _exit_points, _moving_parts())


func send_state_to(peer: int) -> void:
	_set_seats.rpc_id(peer, _owners, _revision, global_transform, current_velocity(), _current_spin(), {}, _moving_parts())


@rpc("any_peer", "call_local", "reliable")
func _set_seats(owners: Array, revision: int, at: Transform3D, velocity_: Vector3, spin: Vector3, exits: Dictionary, parts: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1 or revision < _revision:
		return
	var previous := get_multiplayer_authority()
	var next_owners: Array[int] = []
	next_owners.assign(owners)
	_owners = next_owners
	_revision = revision
	set_multiplayer_authority(driver_id(), false)
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = not is_multiplayer_authority()
	_observed_velocity = velocity_
	_observed_spin = spin
	if previous != driver_id() or (not is_multiplayer_authority() and _samples.is_empty()):
		_samples.clear()
		global_transform = at
		linear_velocity = velocity_
		angular_velocity = spin
		reset_physics_interpolation()
	sleeping = false
	if previous != driver_id() or not is_multiplayer_authority():
		_apply_parts(parts)
	if previous != driver_id() and is_multiplayer_authority():
		_took_over()
	for place in seats:
		if place.occupant != _owners[place.index] and is_multiplayer_authority():
			_seat_changed(place.index)
		place.occupant = _owners[place.index]
		place.enabled = place.occupant == 0
	for player: Player in Player.all.values():
		if is_instance_valid(player) and player.seat is VehicleSeat and player.seat in seats and not _owners.has(player.peer):
			player.set_vehicle_seat(null)
			if exits.has(player.peer):
				_step_out(player, exits[player.peer])
	_needs_seats = true
	_attach_players()


## A body moved out in one step counts as very fast to the physics, and would throw the vehicle.
func _step_out(player: Player, at: Vector3) -> void:
	add_collision_exception_with(player)
	player.teleport(at)
	get_tree().create_timer(0.2, true, true).timeout.connect(func() -> void:
		if is_instance_valid(player):
			remove_collision_exception_with(player))


func _attach_players() -> void:
	_needs_seats = false
	for place in seats:
		if place.occupant == 0:
			continue
		var player: Player = Player.all.get(place.occupant)
		if is_instance_valid(player):
			if player.seat != place:
				player.set_vehicle_seat(place, place.index == 0)
		else:
			_needs_seats = true


func _people_changed() -> void:
	_needs_seats = true
	if multiplayer.is_server():
		for id in _owners.duplicate():
			if id != 0 and not Net.people.has(id):
				eject(id)


## After leaving a game the vehicle is parked and empty again, ready for the next one.
func _forget(_reason: String) -> void:
	_owners.fill(0)
	_revision = 0
	_samples.clear()
	_observed_velocity = Vector3.ZERO
	_observed_spin = Vector3.ZERO
	set_multiplayer_authority(1, false)
	freeze = false
	for seated in seats:
		seated.occupant = 0
		seated.enabled = true
	set_lights(false)
	throttle = 0.0
	_horn_down = false
	place(parking_place)


## Host only: empties the seat of `id`, if it sits here.
func eject(id: int) -> void:
	if multiplayer.is_server() and id in _owners:
		_owners[_owners.find(id)] = 0
		_share_seats()


func _physics_process(delta: float) -> void:
	_hear_crash(delta)
	if _needs_seats:
		_attach_players()
	speed = current_velocity().dot(global_basis.z)
	_upside_time = _upside_time + delta if global_basis.y.y < 0.15 else 0.0
	if not is_multiplayer_authority():
		if not freeze:
			freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			freeze = true
		_play_motion()
		speed = current_velocity().dot(global_basis.z)
		return
	var driving := not _owners.is_empty() and _owners[0] != 0 and Controls.active()
	throttle = Input.get_axis("back", "forward") if driving else 0.0
	steer_input = Input.get_axis("right", "left") if driving else 0.0
	handbrake = driving and Input.is_action_pressed("handbrake")
	_horn_down = driving and Input.is_action_pressed("horn")
	if pilot.is_valid():
		var drive: Vector3 = pilot.call()
		throttle = drive.x
		steer_input = drive.y
		handbrake = drive.z > 0.0
		sleeping = false
	if held:
		throttle = 0.0
		handbrake = true
	if driving and Input.is_action_just_pressed("torch"):
		set_lights(not lights_on)
	if driving:
		sleeping = false
	if not sleeping or submerged or global_position.y < Water.LEVEL - 0.9:
		_simulate(delta)
	_idle_send = maxf(_idle_send - delta, 0.0)
	_send_wait -= delta
	if _send_wait <= 0.0:
		_send_wait += SEND_INTERVAL
		if not multiplayer.get_peers().is_empty() and (_has_moved() or _idle_send == 0.0):
			_idle_send = REST_INTERVAL
			_sent = global_transform
			_motion.rpc(_revision, global_transform, linear_velocity, angular_velocity, _moving_parts())


## Parked cars and boats on calm water would else fill the friends' connections.
func _has_moved() -> bool:
	return driver_taken() or global_position.distance_to(_sent.origin) > STILL_MOVE \
			or global_basis.get_rotation_quaternion().angle_to(_sent.basis.get_rotation_quaternion()) > STILL_TURN


func driver_taken() -> bool:
	return not _owners.is_empty() and _owners[0] != 0


func _simulate(_delta: float) -> void:
	pass


func set_lights(on: bool) -> void:
	lights_on = on


func _moving_parts() -> Dictionary:
	return {"throttle": throttle, "steer": steer_input, "brake": handbrake, "lights": lights_on, "horn": _horn_down}


func _apply_parts(parts: Dictionary) -> void:
	throttle = parts.throttle
	steer_input = parts.steer
	handbrake = parts.brake
	_horn_down = parts.horn
	if lights_on != parts.lights:
		set_lights(parts.lights)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _motion(revision: int, at: Transform3D, velocity_: Vector3, spin: Vector3, parts: Dictionary) -> void:
	if revision != _revision or multiplayer.get_remote_sender_id() != driver_id():
		return
	_samples.append([Time.get_ticks_msec() * 0.001, at, velocity_, spin, parts])
	if _samples.size() > 12:
		_samples.pop_front()


func _play_motion() -> void:
	if _samples.is_empty():
		return
	var t := Time.get_ticks_msec() * 0.001 - PLAYBACK_DELAY
	while _samples.size() > 2 and _samples[1][0] < t:
		_samples.pop_front()
	var a: Array = _samples[0]
	var b: Array = _samples[mini(1, _samples.size() - 1)]
	var fraction := clampf((t - float(a[0])) / maxf(float(b[0] - a[0]), 0.001), 0.0, 1.0)
	var start: Transform3D = a[1]
	var end: Transform3D = b[1]
	global_transform = start.interpolate_with(end, fraction) if start.origin.distance_to(end.origin) < 12.0 else end
	_observed_velocity = a[2].lerp(b[2], fraction)
	_observed_spin = a[3].lerp(b[3], fraction)
	_apply_parts(b[4])


func current_velocity() -> Vector3:
	return linear_velocity if is_multiplayer_authority() else _observed_velocity


func _current_spin() -> Vector3:
	return angular_velocity if is_multiplayer_authority() else _observed_spin


## Host only: everybody out and back to where it was parked.
func send_home() -> void:
	for seated in seats:                  # out beside it, or their bodies throw it when it is put back
		var point := _free_exit(seated) if _owners[seated.index] != 0 else Vector3.INF
		if point != Vector3.INF:
			_exit_points[_owners[seated.index]] = point
	_owners.fill(0)
	_share_seats()
	_exit_points.clear()
	_reset.rpc_id(1, parking_place)


func _right_vehicle() -> void:
	var at := global_transform
	at.basis = Basis(Vector3.UP, atan2(global_basis.z.x, global_basis.z.z))
	at.origin += Vector3.UP * 1.5
	_reset.rpc_id(driver_id(), at)


@rpc("any_peer", "call_local", "reliable")
func _reset(at: Transform3D) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	place(at)


func place(at: Transform3D) -> void:
	global_transform = at
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	steering = 0.0
	sleeping = false
	reset_physics_interpolation()


func _add_audio() -> void:
	var files := {"tyre": "tyre", "splash": "splash"}
	if kind != "rickshaw":
		files["horn"] = "horn"
	if ENGINES.has(kind):
		files["engine"] = ENGINES[kind]
	for key: String in files:
		var sound := _speaker()
		var stream: AudioStreamWAV = load("res://audio/vehicles/%s.wav" % files[key])
		stream = stream.duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		sound.stream = stream
		_sound[key] = sound
	_once = _speaker()
	_once.max_polyphony = 3


func _speaker() -> AudioStreamPlayer3D:
	var sound := AudioStreamPlayer3D.new()
	sound.bus = &"Effects"
	sound.max_distance = 85.0
	sound.unit_size = 4.0
	add_child(sound)
	return sound


func play_once(file: String, volume: float) -> void:
	_once.stream = load("res://audio/%s.ogg" % file)
	_once.volume_db = volume
	_once.play()


## Doors when somebody gets in or out, and the starter when the driver does.
func _hear_seats() -> void:
	if _owners == _heard_owners:
		return
	if not _heard_owners.is_empty():
		if self is Car:
			play_once("vehicles/door", -6.0)
		if (self is Car or kind == "motor_boat") and _heard_owners[0] == 0 and _owners[0] != 0:
			play_once("vehicles/start", -8.0)
	_heard_owners = _owners.duplicate()


func _hear_crash(delta: float) -> void:
	_heard_wait -= delta
	if _heard_wait > 0.0:
		return
	_heard_wait = CRASH_WITHIN
	var now := current_velocity()
	if _heard_velocity.length() - now.length() > CRASH_CHANGE:
		play_once("vehicles/crash_%d" % (randi() % 2), -2.0)
	_heard_velocity = now


## A rickshaw has a bell for a horn.
func _hear_bell() -> void:
	if kind == "rickshaw" and _horn_down and not _rang:
		play_once("things/rickshaw_bell", -4.0)
	_rang = _horn_down


func _process(delta: float) -> void:
	_hear_bell()
	_hear_seats()
	var manned := not _owners.is_empty() and _owners[0] != 0 or pilot.is_valid()
	if kind == "rickshaw":
		_loop_sound("engine", manned and absf(speed) > 0.4, 0.8 + absf(speed) * 0.09, -10.0)
	else:
		_loop_sound("engine", manned and not submerged, (0.75 if kind == "coupe" else 0.85) + absf(speed) * 0.035 + absf(throttle) * 0.3, -12.0)
	_loop_sound("horn", _horn_down, 1.0, -5.0)
	_loop_sound("tyre", self is Car and (handbrake or absf(speed) > 7.0) and absf(speed) > 2.0, 0.9 + absf(speed) * 0.02, -18.0)
	_loop_sound("splash", (submerged or kind in ["nouka", "motor_boat"]) and absf(speed) > 0.7, 1.0, -15.0)


func _loop_sound(key: String, on: bool, pitch_: float, volume: float) -> void:
	var audio: AudioStreamPlayer3D = _sound.get(key)
	if not audio:
		return
	var camera := get_viewport().get_camera_3d()
	on = on and (not camera or camera.global_position.distance_to(global_position) < audio.max_distance)
	audio.pitch_scale = pitch_
	audio.volume_db = volume
	if on and not audio.playing:
		audio.play()
	elif not on and audio.playing:
		audio.stop()
