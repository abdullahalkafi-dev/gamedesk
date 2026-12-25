class_name Player
extends CharacterBody3D
## One person on the island. The owner's PC moves it; the others show it a moment later, smoothly.
## The host decides about health. The body never turns: `yaw` is where the player looks, `facing` where the model points.

signal health_changed(value: int)
signal died(by: int)
signal stance_changed(stance: StringName)

const SEND_RATE := 30.0
const FULL_HEALTH := 100
const REACH := 2.3
const IN_VIEW := 0.35                  # how far from the middle of the view F still finds something
const NEARER := 0.02                   # what one metre closer is worth against being in the middle
const GHOST_LOOK := preload("res://player/ghost.tres")
const STANCES: Array[StringName] = [&"ground", &"crouch", &"prone", &"air", &"swim", &"sit", &"drive", &"dead"]
const PACKET := 31                     # bytes of one movement packet
const STILL_EVERY := 0.25              # seconds between packets of somebody who does not move

static var mine: Player
static var all := {}                   # peer id -> Player

var peer := 1
var yaw := 0.0
var pitch := 0.0
var facing := 0.0
var stance := &"ground": set = set_stance   # ground, crouch, prone, air, swim, sit, drive, dead
var health := FULL_HEALTH
var seat: Node3D                       # the seat or vehicle place the player sits on
var aiming := false
var talking := 0.0                     # voice level 0-1
var nearest: Interactable:             # what F would use now
	get:
		return nearest if is_instance_valid(nearest) and nearest.enabled and nearest.offered else null
var hit_boxes: HitBoxes
var ghost := false                     # flies through walls and cannot be hurt
var outfit: Dictionary = {}            # clothes of an activity, laid over the own look

var _send_wait := 0.0
var _look_wait := 0.0
var _last_sent := PackedByteArray()
var _still := 0.0
var _track := RemoteTrack.new()

@onready var shape: CollisionShape3D = $Shape
@onready var motion: PlayerMotion = $Motion
@onready var view: PlayerView = $View
@onready var human: Node3D = $Human
@onready var arms: PlayerArms = $Arms
@onready var unstuck: Unstuck = $Unstuck
@onready var tag: Label3D = $Human/Tag


func _enter_tree() -> void:
	peer = name.to_int()
	set_multiplayer_authority(peer)
	all[peer] = self
	if is_mine():
		mine = self


func _exit_tree() -> void:
	all.erase(peer)
	if mine == self:
		mine = null


func _ready() -> void:
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.VEHICLE
	add_to_group("shared_state")
	shape.shape = shape.shape.duplicate()
	human.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	motion.set_physics_process(is_mine())
	view.set_active(is_mine())
	tag.visible = not is_mine()
	if not is_mine():
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hit_boxes = HitBoxes.attach(self)
	Footsteps.attach(self)
	CharacterVoice.attach(self)
	apply_info()


func is_mine() -> bool:
	return peer == multiplayer.get_unique_id()


## Name and look, after they changed.
func apply_info() -> void:
	var info: Dictionary = Net.people.get(peer, Net.me)
	tag.text = info.name
	_apply_look()


## Clothes of an activity, on every PC; {} takes them off.
func wear(clothes: Dictionary) -> void:
	outfit = clothes.duplicate(true)
	_apply_look()


func _apply_look() -> void:
	var info: Dictionary = Net.people.get(peer, Net.me)
	var look := Human.random_look(peer)
	look["hat"] = ""
	look.merge(info.look, true)
	look.merge(outfit, true)
	human.set_look(look)


func set_stance(value: StringName) -> void:
	if stance != value:
		stance = value
		stance_changed.emit(value)


func eye_height() -> float:
	return {&"crouch": 1.15, &"prone": 0.38, &"swim": 1.62, &"sit": 1.15, &"dead": 0.4}.get(stance, 1.65)


func teleport(at: Vector3, look_yaw := yaw) -> void:
	global_position = at
	velocity = Vector3.ZERO
	yaw = look_yaw
	facing = look_yaw
	reset_physics_interpolation()
	view.snap()
	unstuck.forget()


# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	if is_mine():
		_send(delta)
		_look_around(delta)
	else:
		tag.visible = Activity.knows_place(peer)
		if not seat:
			_track.sample(self)
	if seat:
		global_position = seat.global_position
		velocity = Vector3.ZERO
	var turn_speed := 14.0
	if stance in [&"ground", &"air", &"crouch", &"prone", &"swim"]:
		var flat := Vector2(velocity.x, velocity.z)
		var target := yaw
		if not aiming and not view.first_person and flat.length() > 0.4:   # in third person the body turns to where it walks
			target = atan2(-flat.x, -flat.y)
			turn_speed = 9.0
		elif not aiming and not view.first_person:
			target = facing
		facing = lerp_angle(facing, target, 1.0 - exp(-turn_speed * delta))
	_show_human()


func _show_human() -> void:
	if seat:
		seat.pose(human)
	else:
		var at := get_global_transform_interpolated().origin if is_mine() else global_position
		human.global_transform = Transform3D(Basis(Vector3.UP, facing + PI), at)     # the model looks along +Z
	var local := velocity.rotated(Vector3.UP, -facing)
	human.set_motion(stance, Vector2(local.x, -local.z))
	human.set_aim(pitch if aiming or view.first_person else 0.0)
	human.set_talking(talking)


func _look_around(delta: float) -> void:
	_look_wait -= delta
	if _look_wait > 0.0:
		return
	_look_wait = 0.1
	nearest = null
	if stance == &"dead" or seat or ghost:
		return
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = SphereShape3D.new()
	ask.shape.radius = REACH
	ask.transform.origin = global_position + Vector3.UP
	ask.collision_mask = Layers.INTERACT
	ask.collide_with_areas = true
	ask.collide_with_bodies = false
	var forward := -view.camera.global_basis.z
	var from := view.camera.global_position
	var eye := global_position + Vector3.UP * eye_height()
	var best := -INF
	for hit in get_world_3d().direct_space_state.intersect_shape(ask, 16):
		var thing := hit.collider as Interactable
		if thing and thing.enabled and thing.offered:
			var point := thing.aim_point(from, forward)
			var middle := forward.dot(from.direction_to(point))
			# middle of the view first, then the nearest; a big thing around a small one loses by its own centre
			var score := middle + forward.dot(from.direction_to(thing.centre())) - eye.distance_to(point) * NEARER
			if middle > IN_VIEW and score > best and thing.in_sight(eye, point):
				best = score
				nearest = thing


func _unhandled_input(event: InputEvent) -> void:
	if is_mine() and event.is_action_pressed("use") and Controls.active():
		if seat and seat.has_method("leave"):
			seat.leave()
		elif nearest:
			nearest.use()


## With a gun in first person only the shadow of the own body is drawn; the arms belong to the gun.
func show_body(on: bool) -> void:
	for mesh: GeometryInstance3D in human.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## A ghost looks like mist, flies and touches nothing.
func set_ghost(on: bool) -> void:
	if ghost == on:
		return
	if on and is_mine() and seat and seat.has_method("leave"):
		seat.leave()
	ghost = on
	collision_layer = 0 if on else Layers.PLAYER
	hit_boxes.set_active(not on and health > 0)
	for mesh: GeometryInstance3D in human.find_children("*", "GeometryInstance3D", true, false):
		mesh.material_override = GHOST_LOOK if on else null
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if is_mine() and not on:
		stance = &"ground"
		teleport(global_position)


## Host only: clears the seat without finding an exit or moving the player there.
func release_seat() -> void:
	if not multiplayer.is_server():
		return
	if seat is VehicleSeat:
		seat.vehicle.release_peer(peer)
	elif seat is SitSpot:
		seat.release_peer(peer)


func set_vehicle_seat(place: Node3D, driving := false) -> void:
	var old := seat
	seat = place
	shape.set_deferred("disabled", seat != null)
	collision_layer = 0 if seat or ghost else Layers.PLAYER
	if seat:
		global_position = seat.global_position
		stance = &"drive" if driving else &"sit"
		yaw = 0.0
		pitch = -0.12
		nearest = null
	else:
		if is_instance_valid(old):
			yaw += atan2(-old.global_basis.z.x, -old.global_basis.z.z)
		facing = yaw
		stance = &"ground" if health > 0 else &"dead"
		_track = RemoteTrack.new()
		SeatRig.release(human)
	if arms.drawn:
		view.set_first_person(true)
	view.snap()
	reset_physics_interpolation()


# ---------------------------------------------------------------- network
func _send(delta: float) -> void:
	_send_wait -= delta
	_still -= delta
	if _send_wait > 0.0:
		return
	_send_wait = maxf(_send_wait + 1.0 / SEND_RATE, 0.0)
	if multiplayer.get_peers().is_empty():
		return
	var data := pack_motion()
	if data.slice(4) == _last_sent and _still > 0.0:
		return
	_last_sent = data.slice(4)
	_still = STILL_EVERY
	_receive.rpc(data)


## Time, place, the three angles, speed, stance, aiming and voice level in 31 bytes.
func pack_motion() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(PACKET)
	data.encode_u32(0, Time.get_ticks_msec())
	for i in 3:
		data.encode_float(4 + i * 4, global_position[i])
		data.encode_s16(22 + i * 2, clampi(roundi(velocity[i] * 100.0), -32767, 32767))
	for i in 3:
		data.encode_s16(16 + i * 2, roundi(wrapf([yaw, pitch, facing][i], -PI, PI) / PI * 32767.0))
	data[28] = maxi(STANCES.find(stance), 0)
	data[29] = int(aiming)
	data[30] = roundi(clampf(talking, 0.0, 1.0) * 255.0)
	return data


@rpc("authority", "call_remote", "unreliable_ordered")
func _receive(data: PackedByteArray) -> void:
	if data.size() != PACKET or data[28] >= STANCES.size():
		return
	var at := Vector3(data.decode_float(4), data.decode_float(8), data.decode_float(12))
	var turn := Vector3(data.decode_s16(16), data.decode_s16(18), data.decode_s16(20)) * PI / 32767.0
	var speed := Vector3(data.decode_s16(22), data.decode_s16(24), data.decode_s16(26)) / 100.0
	var stance_ := STANCES[data[28]]
	if not at.is_finite():
		return
	if not seat and stance_ not in [&"sit", &"drive"]:
		_track.add(at, turn, speed, data.decode_u32(0) * 0.001)
		stance = stance_ if health > 0 else &"dead"
	aiming = data[29] != 0
	talking = data[30] / 255.0


# ---------------------------------------------------------------- health, decided by the host
## Called by weapons, on the PC of whoever fired.
## Returns whether this should be deadly, so the shooter sees it at once.
func take_hit(damage: int, part: StringName, _direction := Vector3.ZERO) -> bool:
	if not Activity.may_hurt(multiplayer.get_unique_id(), peer):
		return false
	_ask_hit.rpc_id(1, damage, part)
	return health > 0 and damage >= health


@rpc("any_peer", "call_local", "reliable")
func _ask_hit(damage: int, part: StringName) -> void:
	hurt(damage, multiplayer.get_remote_sender_id(), part)


## Host only.
func hurt(damage: int, by: int, part: StringName) -> void:
	if health > 0 and Activity.may_hurt(by, peer):
		set_health(maxi(health - clampi(damage, 0, 200), 0), by, part)


func take_fall(speed: float) -> void:
	_ask_fall.rpc_id(1, int((speed - 12.0) * 9.0))


@rpc("authority", "call_local", "reliable")
func _ask_fall(damage: int) -> void:
	if multiplayer.is_server() and health > 0:
		_set_health.rpc(maxi(health - maxi(damage, 0), 1), 0)          # a fall hurts but never kills


## Host only.
func set_health(value: int, by := 0, part := &"") -> void:
	if value <= 0:
		release_seat()
	_set_health.rpc(value, by, part)


func send_state_to(to: int) -> void:
	if health != FULL_HEALTH:
		_set_health.rpc_id(to, health, 0)


@rpc("any_peer", "call_local", "reliable")
func _set_health(value: int, by: int, part := &"") -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	var was := health
	health = value
	health_changed.emit(value)
	hit_boxes.set_active(value > 0 and not ghost)
	if value < was and is_mine() and by != 0 and arms.hud:
		arms.hud.damage_from(global_position.direction_to(Activity.position_of(by)))
	if value <= 0 and was > 0:
		died.emit(by)
		var activity := Activity.of(peer)
		if activity:
			activity.on_death(peer, by, part)
	if health <= 0:
		stance = &"dead"
	elif stance == &"dead":
		stance = &"ground"
