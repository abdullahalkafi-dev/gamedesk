class_name Vehicle
extends VehicleBody3D
## Shared seats, driver authority, controls and network motion for island vehicles.

const SEND_INTERVAL := 1.0 / 20.0
const PLAYBACK_DELAY := 0.12
const EXIT_SPEED := 15.0 / 3.6
const BOARD_REACH := 3.4
const BODY_REACH := 2.6                 # or this near to the body itself, on any side
const EXIT_SEARCH := 8.0               # metres looked round for a place when every door is blocked
const RESET_TIME := 20.0
const RIGHT_TIME := 2.0
const REST_INTERVAL := 1.0             # seconds between packets of a vehicle nobody drives and that lies still
const STILL_MOVE := 0.03               # metres and radians it may sway and still count as lying still
const STILL_TURN := 0.02
const ENGINES := {"coupe": "engine", "truck": "engine_truck", "army_truck": "engine_truck", "motor_boat": "engine_motor_boat", "rickshaw": "engine_rickshaw",
	"cng": "engine_motor_boat", "kei": "engine", "jeep": "engine_truck", "sedan": "engine"}   # a nouka has oars
const CRASH_CHANGE := 5.0              # metres a second lost within CRASH_WITHIN
const CRASH_WITHIN := 0.1
const BUMP := 0.8                      # up or down change in m/s within CRASH_WITHIN that shakes the view
const LOST_AFTER := 240.0              # seconds an empty vehicle stays away from its place with nobody near
const LOST_NEAR := 120.0
const LOST_MOVED := 6.0
const FALLEN := -30.0                  # below this it left the island and comes back at once
const CATCH_UP := 0.03                  # share of the playback clock's error made up each step
const CLOCK_DRIFT := 0.0005            # seconds a packet, so that a changed connection is learnt again
const DARK := 0.5                      # how far into the night a driver gets the lamps on
const ROOF_OUT := 3.0                  # where somebody comes out when every side is blocked
const DOZE_AFTER := 1.5                # seconds parked and still before it stops costing anything
const PARKED_SEEN := 350.0             # metres a vehicle is drawn at all
const FAR_FROM := 60.0                 # metres from which it is the one plain mesh, parked or not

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
var reserved_for: int = 0              # the only one who may take the wheel, 0 for anybody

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
var _clock_offset := INF               # from the driver's clock to this one, on the fastest way
var _play_time := 0.0
var _lost_time := 0.0
var _side: VehicleSide
var _flipped := false
var _lantern: Array[Node3D] = []
var _daylight: Daylight
var _quiet := false
var _dozing := false
var _still_parked := 0.0
var _near_body: MeshInstance3D
var _far_body: MeshInstance3D


func _ready() -> void:
	collision_layer = Layers.VEHICLE
	collision_mask = Layers.WORLD | Layers.VEHICLE     # people are pushed aside by it, never the other way
	add_to_group("shared_state")
	add_to_group("vehicles")
	parking_place = global_transform
	multiplayer.peer_disconnected.connect(release_peer)
	Net.people_changed.connect(_people_changed)
	Net.closed.connect(_forget)
	_build()
	_limit_parts()
	_add_audio()
	_add_side()
	_needs_seats = true


func _build() -> void:
	pass


## A part is no longer drawn once it is only a few pixels: parked vehicles far away cost hundreds of draws.
func _limit_parts() -> void:
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if part.visibility_range_end == 0.0:
			var size := (part.global_transform.basis.get_scale() * part.get_aabb().size).abs()
			part.visibility_range_end = clampf(maxf(size.x, maxf(size.y, size.z)) * 200.0, 60.0, 600.0)


## One box round all the collision shapes, to use from any side.
func _add_side() -> void:
	var box := AABB()
	for shape: Node in get_children():
		if shape is CollisionShape3D:
			var part: AABB = shape.transform * shape.shape.get_debug_mesh().get_aabb()
			box = part if box.size == Vector3.ZERO else box.merge(part)
	if box.size == Vector3.ZERO or seats.is_empty():
		return
	_side = VehicleSide.new()
	_side.name = "Side"
	_side.vehicle = self
	_side.box = box
	add_child(_side)
	for seated in seats:
		seated.collision_layer = 0
	_name_side()


## The seat F would give the own player: the wheel if it may be had, else the nearest other one, or -1.
func free_seat() -> int:
	if _owners[0] == 0 and (reserved_for == 0 or reserved_for == Net.my_id()):
		return 0
	var best := -1
	var near := INF
	for i in range(1, _owners.size()):
		var d := Player.mine.global_position.distance_to(to_global(seats[i].entry))
		if _owners[i] == 0 and d < near:
			best = i
			near = d
	return best


func _name_side() -> void:
	if not _side:
		return
	if _flipped:
		_side.prompt = "Turn it back over"
	elif _owners[0] == 0 and reserved_for == 0:
		_side.prompt = "Drive"
	elif _owners.count(0) > (1 if _owners[0] == 0 else 0):
		_side.prompt = "Get in"
	else:
		_side.prompt = "All seats are taken" if reserved_for == 0 else "Kept for a racer"


func empty() -> bool:
	return _owners.count(0) == _owners.size()


## The size of the space it needs.
func room() -> Vector3:
	return FreeSpot.CAR


## Everything of its own that a search for free room has to overlook.
func own_rids() -> Array[RID]:
	var all: Array[RID] = [get_rid()]
	for seated in seats:
		all.append(seated.get_rid())
	return all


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


## Whether the own player sits in this vehicle.
func aboard() -> bool:
	return Player.mine != null and _is_own(Player.mine.seat)


## A player may also sit on a bench, which is no seat of any vehicle.
func _is_own(place: Node) -> bool:
	return place is VehicleSeat and place.vehicle == self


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
	var player: Player = Player.all.get(peer)
	if not multiplayer.is_server() or _owners.is_empty() or not player or player.health <= 0 or not _driver_allowed(peer):
		return
	player.release_seat()
	if driver_taken():
		release_peer(_owners[0])
	_owners[0] = peer
	_share_seats()


func _driver_allowed(peer: int) -> bool:
	return reserved_for == 0 or reserved_for == peer


## Host only: releases ownership without the normal exit placement.
func release_peer(peer: int) -> void:
	if not multiplayer.is_server() or peer == 0 or not _owners.has(peer):
		return
	for index in _owners.size():
		if _owners[index] == peer:
			_owners[index] = 0
	_exit_points.erase(peer)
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
	if index == 0 and not _driver_allowed(id):
		return
	if current_velocity().length() > EXIT_SPEED or not _within_reach(player.global_position + Vector3.UP * 0.9, index):
		return
	if _upside_time >= RIGHT_TIME and (index == 0 or _owners.count(0) == _owners.size()):
		_right_vehicle()
		return
	_owners[index] = id
	_share_seats()


func _within_reach(body: Vector3, index: int) -> bool:
	if body.distance_to(to_global(seats[index].entry) + Vector3.UP * 0.9) <= BOARD_REACH:
		return true
	if not _side:
		return false
	var local := to_local(body)
	return local.distance_to(local.clamp(_side.box.position, _side.box.end)) <= BODY_REACH


@rpc("any_peer", "call_local", "reliable")
func _exit() -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var index := _owners.find(id)
	if index < 0:
		return
	if current_velocity().length() > EXIT_SPEED:
		return
	var point := _free_exit(seats[index])
	_exit_points = {id: point}
	_owners[index] = 0
	_share_seats()
	_exit_points.clear()


## A free place to stand, never none: beside the doors, behind, in front, on the roof, then anywhere open
## near by, and at last the road. Dry ground is tried before water.
func _free_exit(place: VehicleSeat) -> Vector3:
	var side := signf(place.entry.x)
	if side == 0:
		side = 1.0
	var offsets: Array[Vector3] = [Vector3(side, 0, 0), Vector3(-side, 0, 0), Vector3(side, 0, 1.6), Vector3(-side, 0, -1.6),
		Vector3(side, 0, -1.6), Vector3(-side, 0, 1.6), Vector3(0, 0, -2.4), Vector3(0, 0, 2.4)]
	var space := get_world_3d().direct_space_state
	var top := global_position + Vector3.UP * ROOF_OUT
	for dry: bool in [true, false]:
		for offset in offsets:
			var at := to_global(Vector3(offset.x * exit_width(), 0, offset.z * exit_width() * 0.9))
			var down := PhysicsRayQueryParameters3D.create(Vector3(at.x, global_position.y + 2.2, at.z),
				Vector3(at.x, global_position.y - 6.0, at.z), Layers.WORLD | Layers.VEHICLE, [get_rid()])
			var hit := space.intersect_ray(down)
			var floor_ := float(hit.position.y) if hit else Terrain.current.height_at(at.x, at.z)
			if dry and floor_ < Water.LEVEL - 0.45:
				continue
			at.y = maxf(floor_, Water.LEVEL - 1.35) + 0.08
			var through := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.1, at + Vector3.UP * 1.1, Layers.WORLD)
			if not space.intersect_ray(through) and _room_at(at):
				return at
		if dry and _room_at(top) and space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, top + Vector3.UP, Layers.WORLD)).is_empty():
			return top
	var near := FreeSpot.ground(get_world_3d(), global_position, FreeSpot.PERSON, 3.0, EXIT_SEARCH, own_rids())
	if near != FreeSpot.NONE:
		return near
	var road := FreeSpot.road(get_world_3d(), global_position, FreeSpot.PERSON, global_basis.z, own_rids())
	return road.origin if road.origin != FreeSpot.NONE else top


func _room_at(at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	query.shape = capsule
	query.transform.origin = at + Vector3.UP * 0.92
	query.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PLAYER
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func exit_width() -> float:
	return 2.0


## On the PC that drives, after somebody took or left a seat.
func _seat_changed(index: int) -> void:
	if index == 0:
		set_lights(_owners[0] != 0 and night() > DARK)


## 0 by day to 1 at night.
func night() -> float:
	if not _daylight:
		_daylight = get_tree().root.find_child("Daylight", true, false) as Daylight
	return _daylight.night if _daylight else 0.0


## This PC moves the vehicle from now on: whatever the last one was in the middle of is finished here.
func _took_over() -> void:
	pass


func _share_seats() -> void:
	_revision += 1
	_set_seats.rpc(_owners, _revision, global_transform, current_velocity(), _current_spin(), _exit_points, _moving_parts())


func send_state_to(peer: int) -> void:
	_set_seats.rpc_id(peer, _owners, _revision, global_transform, current_velocity(), _current_spin(), {}, _moving_parts())
	if _dozing:
		_rest.rpc_id(peer, _revision, global_transform, _moving_parts())


@rpc("any_peer", "call_local", "reliable")
func _set_seats(owners: Array, revision: int, at: Transform3D, velocity_: Vector3, spin: Vector3, exits: Dictionary, parts: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1 or revision < _revision:
		return
	wake()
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
		_clock_offset = INF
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
		if is_instance_valid(player) and _is_own(player.seat) and not _owners.has(player.peer):
			player.set_vehicle_seat(null)
			if exits.has(player.peer):
				_step_out(player, exits[player.peer])
	_needs_seats = true
	_name_side()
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
				release_peer(id)


## After leaving a game the vehicle is parked and empty again, ready for the next one.
func _forget(_reason: String) -> void:
	_owners.fill(0)
	_revision = 0
	_samples.clear()
	_clock_offset = INF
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


func _parked() -> bool:
	return (sleeping and not freeze and kind not in ["nouka", "motor_boat"] and not submerged
		and global_position.y > Water.LEVEL + 0.1 and global_basis.y.y >= 0.15
		and _owners.count(0) == _owners.size() and not pilot.is_valid() and not held
		and throttle == 0.0 and steer_input == 0.0 and not handbrake and not _horn_down)


## The model that stands still while the vehicle is parked, or null for one that never dozes.
func _visual() -> Node3D:
	return null


## What the joined parked mesh depends on.
func _look() -> String:
	return kind


## Parked and empty for good: a car nobody uses runs no script, is frozen and is one mesh. The springs may
## keep it creeping for ever, so it need not be asleep.
func _may_doze() -> bool:
	return (_visual() != null and multiplayer.is_server() and reserved_for == 0 and _heard_owners == _owners
		and _owners.count(0) == _owners.size() and not pilot.is_valid() and not held and not _horn_down and not _needs_seats
		and not submerged and global_position.y > Water.LEVEL + 0.1 and global_basis.y.y >= 0.9
		and linear_velocity.length_squared() < 0.04 and angular_velocity.length_squared() < 0.01
		and not ParkedMesh.of(_visual(), _look()).is_empty())


func dozing() -> bool:
	return _dozing


## The host says it has come to rest; everybody stops working on it until something happens.
@rpc("any_peer", "call_local", "reliable")
func _rest(revision: int, at: Transform3D, parts: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1 or revision != _revision or _visual() == null:
		return
	global_transform = at
	_samples.clear()
	_clock_offset = INF
	_observed_velocity = Vector3.ZERO
	_observed_spin = Vector3.ZERO
	_apply_parts(parts)
	_dozing = true
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	speed = 0.0
	for sound: AudioStreamPlayer3D in _sound.values():
		sound.stop()
	_show_parked(true)
	reset_physics_interpolation()
	set_process(false)
	set_physics_process(false)


func wake() -> void:
	_still_parked = 0.0
	if not _dozing:
		return
	_dozing = false
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = not is_multiplayer_authority()
	sleeping = false
	_show_parked(false)
	set_process(true)
	set_physics_process(true)


## Parked: the near mesh close by. Parked or not: the far mesh from FAR_FROM on, and no parts there.
func _show_parked(on: bool) -> void:
	if on:
		_add_bodies(true)
	if _near_body:
		_near_body.visible = on
		_far_body.visibility_range_begin = FAR_FROM
	_visual().visible = not on


## Makes the two joined meshes once they are worked out, or at once when `wait` is set.
func _add_bodies(wait := false) -> void:
	if _far_body:
		return
	var model := _visual()
	var made := ParkedMesh.of(model, _look(), wait)
	if made.is_empty():
		return
	_near_body = MeshInstance3D.new()
	_near_body.mesh = made.near
	_near_body.visibility_range_end = FAR_FROM
	_near_body.lod_bias = 0.35
	_near_body.visible = false
	_far_body = MeshInstance3D.new()
	_far_body.mesh = made.far
	_far_body.visibility_range_begin = FAR_FROM
	_far_body.visibility_range_end = PARKED_SEEN
	_far_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for body: MeshInstance3D in [_near_body, _far_body]:
		body.layers = Layers.RENDER_CAR
		_dress(body)
		add_child(body)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.visibility_range_end = minf(part.visibility_range_end if part.visibility_range_end > 0.0 else FAR_FROM, FAR_FROM)


## The joined meshes no longer match the fittings; they are made again when next needed.
func _drop_bodies() -> void:
	if _far_body:
		_near_body.queue_free()
		_far_body.queue_free()
		_near_body = null
		_far_body = null


## Gives a joined mesh this vehicle's own paint.
func _dress(_body: MeshInstance3D) -> void:
	pass


func _physics_process(delta: float) -> void:
	_still_parked = _still_parked + delta if _may_doze() else 0.0
	if _still_parked > DOZE_AFTER:
		_rest.rpc(_revision, global_transform, _moving_parts())
		return
	if (_parked() and not _needs_seats and not _flipped and _heard_velocity.length_squared() < 0.01
			and global_position.distance_to(parking_place.origin) < LOST_MOVED):
		speed = 0.0
		_lost_time = 0.0
		_send_motion(delta)
		return
	_hear_crash(delta)
	if _needs_seats:
		_attach_players()
	speed = current_velocity().dot(global_basis.z)
	_upside_time = _upside_time + delta if global_basis.y.y < 0.15 else 0.0
	if _flipped != (_upside_time >= RIGHT_TIME):
		_show_flipped(not _flipped)
	if multiplayer.is_server():
		find_lost(delta)
		if _upside_time >= RIGHT_TIME and _visual() != null and not empty() and current_velocity().length() < EXIT_SPEED:
			_upside_time = 0.0
			_right_vehicle()
	if not is_multiplayer_authority():
		if not freeze:
			freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			freeze = true
		_play_motion(delta)
		speed = current_velocity().dot(global_basis.z)
		return
	var driver: Player = Player.all.get(driver_id()) if driver_taken() else null
	var driving := is_instance_valid(driver) and driver.health > 0 and Controls.active()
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
	_send_motion(delta)


func _send_motion(delta: float) -> void:
	_idle_send = maxf(_idle_send - delta, 0.0)
	_send_wait -= delta
	if _send_wait <= 0.0:
		_send_wait += SEND_INTERVAL
		if not multiplayer.get_peers().is_empty() and (_has_moved() or _idle_send == 0.0):
			_idle_send = REST_INTERVAL
			_sent = global_transform
			_motion.rpc(_revision, Time.get_ticks_msec() * 0.001, global_transform, linear_velocity, angular_velocity, _moving_parts())


## Parked cars and boats on calm water would else fill the friends' connections.
func _has_moved() -> bool:
	return driver_taken() or global_position.distance_to(_sent.origin) > STILL_MOVE \
			or global_basis.get_rotation_quaternion().angle_to(_sent.basis.get_rotation_quaternion()) > STILL_TURN


func driver_taken() -> bool:
	return not _owners.is_empty() and _owners[0] != 0


func _simulate(_delta: float) -> void:
	pass


func _show_flipped(on: bool) -> void:
	_flipped = on
	for seated in seats:
		seated.prompt = "Turn it back over" if on else seated.own_prompt
	_name_side()


## Host: an empty vehicle that was left far away, or fell out of the world, goes back to its place.
## Parking also calls this for dozing ones.
func find_lost(delta: float) -> void:
	var fallen := global_position.y < FALLEN
	if _owners.count(0) != _owners.size() or not fallen and global_position.distance_to(parking_place.origin) < LOST_MOVED:
		_lost_time = 0.0
		return
	for player: Player in Player.all.values():
		if not fallen and player.global_position.distance_to(global_position) < LOST_NEAR:
			_lost_time = 0.0
			return
	_lost_time += delta
	if fallen or _lost_time >= LOST_AFTER:
		_lost_time = 0.0
		_return_home()


## Host only.
func _return_home() -> void:
	place(parking_place)
	_share_seats()


func set_lights(on: bool) -> void:
	if on:
		wake()
	lights_on = on
	for part in _lantern:
		part.visible = on


## A small lamp for the vehicles that have no headlamps of their own.
func add_lantern(on: Node3D, at: Vector3) -> void:
	var glass := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.045
	mesh.bottom_radius = 0.06
	mesh.height = 0.14
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.72, 0.36)
	glow.emission_enabled = true
	glow.emission = glow.albedo_color
	glow.emission_energy_multiplier = 5.0
	mesh.material = glow
	glass.mesh = mesh
	glass.position = at
	glass.visibility_range_end = 250.0
	on.add_child(glass)
	var light := OmniLight3D.new()
	light.position = at + Vector3.UP * 0.12
	light.light_color = glow.albedo_color
	light.light_energy = 2.5
	light.omni_range = 9.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 70.0
	on.add_child(light)
	for part: Node3D in [glass, light]:
		part.visible = false
		_lantern.append(part)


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
func _motion(revision: int, sent: float, at: Transform3D, velocity_: Vector3, spin: Vector3, parts: Dictionary) -> void:
	if revision != _revision or multiplayer.get_remote_sender_id() != driver_id():
		return
	wake()
	# played back by the driver's clock, so packets that come unevenly do not shake those who watch
	_clock_offset = minf(Time.get_ticks_msec() * 0.001 - sent, _clock_offset + CLOCK_DRIFT)
	_samples.append([sent + _clock_offset, at, velocity_, spin, parts])
	if _samples.size() > 12:
		_samples.pop_front()


## The playback clock runs with the physics steps: they come in bunches, the wall clock would stand still in one.
func _play_motion(delta: float) -> void:
	if _samples.is_empty():
		return
	var wanted := Time.get_ticks_msec() * 0.001 - PLAYBACK_DELAY
	_play_time = wanted if absf(wanted - _play_time) > 0.25 else lerpf(_play_time + delta, wanted, CATCH_UP)
	var t := _play_time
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
		if _owners[seated.index] != 0:
			_exit_points[_owners[seated.index]] = _free_exit(seated)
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
	wake()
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
	var jolt := absf(now.y - _heard_velocity.y)
	if jolt > BUMP and aboard():
		Player.mine.view.shake = maxf(Player.mine.view.shake, minf(jolt * 0.12, 0.5))
	_heard_velocity = now


## A rickshaw has a bell for a horn.
func _hear_bell() -> void:
	if kind == "rickshaw" and _horn_down and not _rang:
		play_once("things/rickshaw_bell", -4.0)
	_rang = _horn_down


func _process(delta: float) -> void:
	var quiet := _parked() and _heard_owners == _owners and not _horn_down
	if quiet and _quiet:
		return
	_quiet = quiet
	if not _far_body and _visual() != null:
		_add_bodies()
	_hear_bell()
	_hear_seats()
	var manned := not _owners.is_empty() and _owners[0] != 0 or pilot.is_valid()
	if kind == "rickshaw":
		_loop_sound("engine", manned and absf(speed) > 0.4, 0.8 + absf(speed) * 0.09, -10.0)
	else:
		_loop_sound("engine", manned and not submerged, float(VehicleList.ALL[kind].get("pitch", 0.75 if kind == "coupe" else 0.85)) + absf(speed) * 0.035 + absf(throttle) * 0.3, -12.0)
	_loop_sound("horn", _horn_down, 1.0, -5.0)
	_loop_sound("tyre", self is Car and (handbrake or absf(speed) > 7.0) and absf(speed) > 2.0, 0.9 + absf(speed) * 0.02, -18.0)
	_loop_sound("splash", (submerged or kind in ["nouka", "motor_boat"]) and absf(speed) > 0.7, 1.0, -15.0)


func _loop_sound(key: String, on: bool, pitch_: float, volume: float) -> void:
	var audio: AudioStreamPlayer3D = _sound.get(key)
	if not audio:
		return
	if on:
		var camera := get_viewport().get_camera_3d()
		on = not camera or camera.global_position.distance_to(global_position) < audio.max_distance
		audio.pitch_scale = pitch_
		audio.volume_db = volume
	if on and not audio.playing:
		audio.play()
	elif not on and audio.playing:
		audio.stop()
