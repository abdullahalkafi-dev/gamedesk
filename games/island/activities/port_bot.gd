class_name PortBot
extends Bot
## A computer player of the port arena: it falls back behind cover when it is hit or reloads,
## throws a grenade after somebody who hid, and gives up a way that leads nowhere.

const COVER_REACH := 20.0
const COVER_TIME := 3.5
const HURT := 70                     # health below which a hit sends it to cover
const STUCK := 1.2
const NADE_RANGE := Vector2(9.0, 26.0)
const NADE_WAIT := 14.0
const NADE_CHANCE := 0.2             # each time it thinks and may throw

var _cover := Vector3.INF
var _cover_left := 0.0
var _nades := 1
var _nade_wait := randf() * NADE_WAIT


func place(at: Transform3D) -> void:
	super.place(at)
	_cover_left = 0.0
	_nades = 1


func hurt(damage: int, by: int, part: StringName) -> void:
	super.hurt(damage, by, part)
	var attacker := Activity.person_of(by)
	if attacker and health < HURT and _cover_left <= 0.0:
		_fall_back(attacker.global_position)


func _fall_back(from: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var best := COVER_REACH
	_cover = Vector3.INF
	for point: Vector3 in (match_ as PortMatch).cover_points():
		var away := global_position.distance_to(point)
		if away < best and not space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.6, point + Vector3.UP, Layers.WORLD)).is_empty():
			best = away
			_cover = point
	if _cover != Vector3.INF:
		_cover_left = COVER_TIME


func _choose_way() -> void:
	_nade_wait -= THINK_EVERY
	if _stuck > STUCK:
		_stuck = 0.0
		_cover_left = 0.0
		_forget = 0.0
		_agent.target_position = match_.roam_point(self)
	elif _cover_left > 0.0:
		_agent.target_position = _cover
	elif _target and _reload > 0.0:
		_fall_back(_target.global_position)
	else:
		super._choose_way()
		if _target == null and _forget > 0.0:
			_throw_after()


## On the way to cover it runs there, also while it still sees an enemy.
func _walk(delta: float) -> Vector3:
	_cover_left -= delta
	if _cover_left <= 0.0 or _agent.is_navigation_finished():
		return super._walk(delta)
	var seen := _target
	_target = null
	var wish := super._walk(delta)
	_target = seen
	return wish


func _throw_after() -> void:
	if _nades <= 0 or _nade_wait > 0.0 or _last_seen == Vector3.INF or randf() > NADE_CHANCE:
		return
	var to := _last_seen - eye()
	var away := Vector2(to.x, to.z).length()
	if away < NADE_RANGE.x or away > NADE_RANGE.y:
		return
	for id: int in match_.members:
		var friend := Activity.person_of(id)
		if friend and match_.team_of(id) == match_.team_of(peer) and friend.global_position.distance_to(_last_seen) < Grenade.FRAG_RADIUS:
			return
	var time := clampf(away / 15.0, 0.8, 1.7)
	var speed := to / time - get_gravity() * time * 0.5
	var from := eye() + Vector3.UP * 0.1
	if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + speed * 0.2, Layers.WORLD)).is_empty():
		return
	_nades -= 1
	_nade_wait = NADE_WAIT
	(match_ as PortMatch).bot_grenade(peer, from, speed)
