class_name Bot
extends CharacterBody3D
## A computer player in a match. The host thinks for it; the others only show what the host sends.
## It has the same names as Player for what guns and matches need: peer, health, take_hit(), hurt().

const FULL_HEALTH := 100
const RUN := 4.6
const WALK := 2.4
const TURN := 6.0                    # how fast it turns towards its goal
const SIGHT := 85.0
const SIDE_VIEW := 0.25              # cosine: it sees about 75 degrees to each side
const THINK_EVERY := 0.12
const FORGET := 5.0                  # seconds it still searches where it last saw somebody
const HEARING := 45.0
const WAYPOINT := 0.6                # metres at which a point of the path counts as passed
const FLASHED := 3.5                  # seconds a full flash blinds
const WIDE := 0.09                   # radians a shot that goes wide on purpose misses by
const NAMES: Array[String] = ["Kenji", "Rafi", "Hana", "Mitu", "Sora", "Jamal", "Yuki", "Nadia", "Taro", "Rumi", "Aiko", "Tuhin"]
const GUNS: Array[StringName] = [&"m416", &"akm", &"ump", &"aug", &"p90", &"bizon", &"shotgun", &"m416"]
## reaction in seconds, aim error in degrees, seconds until that error is gone, pause between bursts,
## and how many shots go wide on purpose when it has just found somebody
const LEVELS := {
	"Easy": {"reaction": 0.75, "error": 6.5, "settle": 2.6, "pause": 1.0, "miss": 3},
	"Normal": {"reaction": 0.45, "error": 4.2, "settle": 1.7, "pause": 0.6, "miss": 1},
	"Hard": {"reaction": 0.26, "error": 2.6, "settle": 1.0, "pause": 0.35, "miss": 0},
}

## Host only: a shot left the gun at somebody.
signal shot_at(target: Node3D)

static var all := {}                 # number (negative) -> Bot

var peer := -1
var health := FULL_HEALTH
var yaw := 0.0
var pitch := 0.0
var stance := &"ground"
var match_: BotMatch
var human: Node3D
var gun: GunData
var level := "Normal"                # one of LEVELS, set by the match that makes it

var _view: GunView
var _boxes: HitBoxes
var _agent: NavigationAgent3D
var _target: Node3D
var _seen_for := 0.0                 # seconds the target is in view
var _last_seen := Vector3.INF
var _forget := 0.0
var _think := randf() * THINK_EVERY
var _cooldown := 0.0
var _burst := 0
var _ammo := 30
var _reload := 0.0
var _strafe := 1.0
var _strafe_time := 0.0
var _miss := Vector2.ZERO
var _wide := 0                       # shots that still go wide
var _blind := 0.0
var _stuck := 0.0
var _track := RemoteTrack.new()


static func title(number: int) -> String:
	return NAMES[absi(number) % NAMES.size()]


func _ready() -> void:
	peer = name.to_int()
	all[peer] = self
	add_to_group("blindable")
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.VEHICLE
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.33
	shape.shape.height = 1.8
	shape.position.y = 0.9
	add_child(shape)
	human = load("res://characters/human.tscn").instantiate()
	human.top_level = true
	add_child(human)
	Footsteps.attach(self)
	var look: Dictionary = Human.random_look(peer)
	look.merge(match_.look_of(peer), true)
	human.set_look(look)
	_boxes = HitBoxes.attach(self)
	CharacterVoice.attach(self)
	gun = load("res://weapons/%s.tres" % _gun_id())
	_ammo = gun.magazine
	human.set_weapon(gun.kind, gun)
	_view = GunView.new()
	human.hand_socket().add_child(_view)
	_view.show_gun(gun.id, 0, &"iron")
	if multiplayer.is_server():
		_agent = NavigationAgent3D.new()
		_agent.path_desired_distance = WAYPOINT
		_agent.target_desired_distance = 1.2
		add_child(_agent)
	else:
		set_physics_process(false)
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Which gun it carries.
func _gun_id() -> StringName:
	return GUNS[absi(peer) % GUNS.size()]


func _exit_tree() -> void:
	all.erase(peer)


func eye() -> Vector3:
	return global_position + Vector3.UP * (1.1 if stance == &"crouch" else 1.6)


func place(at: Transform3D) -> void:
	global_position = at.origin
	yaw = at.basis.get_euler().y
	velocity = Vector3.ZERO
	health = FULL_HEALTH
	stance = &"ground"
	_ammo = gun.magazine
	_target = null
	_last_seen = Vector3.INF
	collision_layer = Layers.PLAYER
	_blind = 0.0
	_boxes.set_active(true)
	_track = RemoteTrack.new()
	reset_physics_interpolation()


# ---------------------------------------------------------------- shown on every PC
func _process(_delta: float) -> void:
	if not multiplayer.is_server():
		_track.sample(self)
	var at := get_global_transform_interpolated().origin if multiplayer.is_server() else global_position
	human.global_transform = Transform3D(Basis(Vector3.UP, yaw + PI), at)
	var local := velocity.rotated(Vector3.UP, -yaw)
	human.set_motion(stance, Vector2(local.x, -local.z))
	human.set_aim(pitch)


func state() -> Array:
	return [peer, global_position, Vector3(yaw, pitch, yaw), velocity, stance]


func receive(at: Vector3, turn: Vector3, speed: Vector3, pose: StringName) -> void:
	if health > 0:
		stance = pose
	_track.add(at, turn, speed)


## RemoteTrack writes this for players; a bot always faces where it looks.
var facing: float:
	set(_value):
		pass
	get:
		return yaw


func show_shot(points: PackedVector3Array) -> void:
	_view.play_shot(points)


func take_hit(damage: int, part: StringName, _direction := Vector3.ZERO) -> bool:
	if not Activity.may_hurt(multiplayer.get_unique_id(), peer):
		return false
	match_.ask_hit_bot(peer, damage, part)
	return health > 0 and damage >= health


## Host only.
func hurt(damage: int, by: int, part: StringName) -> void:
	if health <= 0 or not Activity.may_hurt(by, peer):
		return
	match_.set_bot_health(peer, maxi(health - clampi(damage, 0, 200), 0), by, part)
	var attacker := Activity.person_of(by)
	if attacker and _target == null:                       # it notices where the shot came from
		_last_seen = attacker.global_position
		_forget = FORGET


func show_health(value: int, by: int, part: StringName) -> void:
	var was := health
	health = value
	if value <= 0 and was > 0:
		stance = &"dead"
		velocity = Vector3.ZERO
		collision_layer = 0          # nobody bumps into the fallen
		_boxes.set_active(false)
		match_.on_death(peer, by, part)
	elif value > 0 and was <= 0:          # back again, on the PCs that did not place it
		stance = &"ground"
		collision_layer = Layers.PLAYER
		_boxes.set_active(true)
		_track = RemoteTrack.new()


# ---------------------------------------------------------------- thinking, on the host
func _physics_process(delta: float) -> void:
	if health <= 0 or match_.phase != &"running":
		velocity = Vector3.ZERO if is_on_floor() else velocity + get_gravity() * delta
		move_and_slide()
		return
	_think -= delta
	if _think <= 0.0:
		_think += THINK_EVERY
		_look_for_enemies()
		_choose_way()
	_forget -= delta
	_blind -= delta
	var wish := _walk(delta)
	velocity.x = move_toward(velocity.x, wish.x, 26.0 * delta)
	velocity.z = move_toward(velocity.z, wish.z, 26.0 * delta)
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
	_shoot(delta)


func _look_for_enemies() -> void:
	var best: Node3D = null
	var best_distance := SIGHT
	for id: int in match_.members:
		var other := Activity.person_of(id)
		if other == null or other.health <= 0 or not match_.allows_hit(peer, id):
			continue
		var way := other.global_position - global_position
		var distance := way.length()
		if distance >= best_distance:
			continue
		var in_front := Vector3.FORWARD.rotated(Vector3.UP, yaw).dot(way.normalized()) > SIDE_VIEW
		if (in_front or distance < 4.0 or other == _target) and _sees(other):
			best = other
			best_distance = distance
	if best != _target:
		_seen_for = 0.0
		_miss = Vector2.from_angle(randf() * TAU) * randf_range(0.6, 1.0)
		_wide = LEVELS[level].miss
		if best == null:
			_forget = FORGET
		else:
			CharacterVoice.remark(self, &"enemy")
	_target = best
	if best:
		_last_seen = best.global_position


func _sees(other: Node3D) -> bool:
	if _blind > 0.0:
		return false
	var to := other.global_position + Vector3.UP * (0.9 if other.stance in [&"crouch", &"prone"] else 1.35)
	if SmokeCloud.blocks(get_tree(), eye(), to):
		return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye(), to, Layers.WORLD | Layers.VEHICLE)).is_empty()


## A flash grenade went off: the closer and the more it looked at it, the longer it sees nothing.
func blind(at: Vector3) -> void:
	if not multiplayer.is_server() or health <= 0:
		return
	var away := at.distance_to(eye())
	if away > Grenade.FLASH_RANGE or not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.15, eye(), Layers.WORLD)).is_empty():
		return
	var facing_it := smoothstep(-0.2, 0.75, Vector3.FORWARD.rotated(Vector3.UP, yaw).dot(eye().direction_to(at)))
	_blind = maxf(_blind, FLASHED * clampf((Grenade.FLASH_RANGE - away) / (Grenade.FLASH_RANGE - 4.0), 0.0, 1.0) * lerpf(0.25, 1.0, facing_it))
	_target = null


## Shots are loud: bots far from a fight walk towards it.
func hear(at: Vector3) -> void:
	if _target == null and _forget <= 0.0 and at.distance_to(global_position) < HEARING and randf() < 0.3:
		_last_seen = at
		_forget = FORGET


func _choose_way() -> void:
	if _target:
		if global_position.distance_to(_target.global_position) > _fight_range():
			_agent.target_position = _target.global_position
	elif _forget > 0.0 and _last_seen != Vector3.INF:
		_agent.target_position = _last_seen
	elif _agent.is_navigation_finished() or _stuck > 1.5:
		_stuck = 0.0
		_agent.target_position = match_.roam_point(self)


## Nearer than this it stays and fights; farther away it closes in.
func _fight_range() -> float:
	return 12.0 if gun.sound_set == &"shotgun" else 38.0


## The way to the next point of the path. The navigation mesh can lie well above the foot of a ramp: a bot
## standing under such a point has passed it, whatever the difference in height.
func _next_step() -> Vector3:
	var step := _agent.get_next_path_position() - global_position
	var rise := absf(step.y)
	step.y = 0.0
	_agent.path_desired_distance = WAYPOINT if step.length() > 0.2 else maxf(rise + 0.3, WAYPOINT)
	return step


func _walk(delta: float) -> Vector3:
	var goal := _next_step()
	var way := goal.normalized() if goal.length() > 0.15 and not _agent.is_navigation_finished() else Vector3.ZERO
	var speed := RUN
	if _target:
		var to := _target.global_position - global_position
		_strafe_time -= delta
		if _strafe_time <= 0.0:
			_strafe_time = randf_range(0.6, 1.6)
			_strafe = [-1.0, 0.0, 1.0].pick_random()
		var close := to.length() < _fight_range()
		if close:
			way = to.cross(Vector3.UP).normalized() * _strafe
			if test_move(global_transform, way * 0.5):
				_strafe = -_strafe
		speed = WALK
	else:
		if way != Vector3.ZERO:
			yaw = lerp_angle(yaw, atan2(-way.x, -way.z), 1.0 - exp(-TURN * delta))
			pitch = lerpf(pitch, 0.0, 1.0 - exp(-TURN * delta))
			var moving := Vector2(velocity.x, velocity.z).length()
			_stuck = _stuck + delta if moving < 0.6 else 0.0
			if _stuck > 0.5 and is_on_floor():
				velocity.y = 4.6                                # a small jump gets it over kerbs and boxes
	return way * speed


func _shoot(delta: float) -> void:
	_cooldown -= delta
	if _reload > 0.0:
		_reload -= delta
		if _reload <= 0.0:
			_ammo = gun.magazine
		return
	if _ammo <= 0 or (_target == null and _ammo < gun.magazine * 0.4):
		_reload = 2.4
		match_.show_bot_gesture(peer, &"reload")
		CharacterVoice.remark(self, &"reload")
		return
	# It looks again before every shot: it never fires at what a wall or smoke hides by now.
	if _target == null or not _sees(_target):
		return
	var skill: Dictionary = LEVELS[level]
	_seen_for += delta
	var chest := _target.global_position + Vector3.UP * (0.7 if _target.stance in [&"crouch", &"prone"] else 1.2)
	var to := chest - eye()
	yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1.0 - exp(-TURN * 1.8 * delta))
	pitch = lerpf(pitch, atan2(to.y, Vector2(to.x, to.z).length()), 1.0 - exp(-TURN * 1.8 * delta))
	if _seen_for < skill.reaction or _cooldown > 0.0:
		return
	if absf(angle_difference(yaw, atan2(-to.x, -to.z))) > 0.12:
		return
	if _burst <= 0:
		_burst = 1 if gun.action != &"auto" else randi_range(3, 7)
		_cooldown = skill.pause * randf_range(0.6, 1.4)
		return
	_burst -= 1
	_ammo -= 1
	_cooldown = 60.0 / gun.shots_per_minute
	var share := clampf(1.0 - (_seen_for - skill.reaction) / skill.settle, 0.12, 1.0)
	var way := to.normalized()
	if _wide > 0:
		_wide -= 1
		way = way.rotated(Vector3.UP, WIDE * (1.0 if _miss.x > 0.0 else -1.0))
	shot_at.emit(_target)
	_fire(way, deg_to_rad(skill.error * share))


func _fire(way: Vector3, error: float) -> void:
	var side := way.cross(Vector3.UP).normalized()
	var over := side.cross(way)
	var points := PackedVector3Array()
	var from := eye()
	var damage := {}
	for i in gun.pellets:
		var loose := Vector2.from_angle(randf() * TAU) * randf() * (error * 0.6 + deg_to_rad(gun.spread_aim))
		var off := _miss * error * 0.7 + loose
		var direction := (way + side * off.x + over * off.y).normalized()
		var ask := PhysicsRayQueryParameters3D.create(from, from + direction * 200.0, Gun.HIT_MASK, [get_rid(), _boxes.get_rid()])
		ask.collide_with_areas = true
		var hit := get_world_3d().direct_space_state.intersect_ray(ask)
		points.append(hit.position if hit else from + direction * 200.0)
		if hit and hit.collider is HitBoxes:
			var boxes: HitBoxes = hit.collider
			var part: StringName = boxes.shape_owner_get_owner(boxes.shape_find_owner(hit.shape)).get_meta("part")
			var key := [boxes.person, part]
			damage[key] = damage.get(key, 0.0) + gun.damage_at(from.distance_to(hit.position), part)
	match_.show_bot_shot(peer, points)
	for key: Array in damage:
		key[0].hurt(roundi(damage[key]), peer, key[1])
