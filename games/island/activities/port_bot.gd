class_name PortBot
extends Bot
## A computer player of the port arena. It moves from cover to cover, hides to reload or when it is hit,
## crouches and peeks over the barriers, comes round the side, tells its team what it saw and throws
## a grenade after somebody who hid.

const HOP := Vector2(5.0, 18.0)      # how far the next piece of cover may be on the way somewhere
const COVER_REACH := 16.0            # how far it runs for cover under fire
const CLOSE := 9.0                   # nearer than this there is no time for cover
const HURT := 70                     # health below which a hit sends it to cover
const DUCK := Vector2(0.6, 1.5)      # seconds down behind cover
const PEEK := Vector2(1.0, 2.2)      # seconds up over it
const PEEKS := 3                     # peeks before it moves on
const AHEAD := 1.6                   # seconds without getting anywhere before it gives up a way
const NADE_RANGE := Vector2(9.0, 26.0)
const NADE_WAIT := 14.0
const NADE_CHANCE := 0.2             # each time it thinks and may throw

var _spot := Vector3.INF             # the piece of cover it goes to or sits behind
var _old_spot := Vector3.INF
var _threat := Vector3.INF
var _goal := Vector3.INF             # where the hops lead
var _peeks := 0
var _clock := 0.0                    # until it ducks or comes up again
var _progress := 0.0                 # seconds since it last got somewhere
var _mark := Vector3.ZERO
var _nades := 1
var _nade_wait := randf() * NADE_WAIT


func place(at: Transform3D) -> void:
	super.place(at)
	_spot = Vector3.INF
	_old_spot = Vector3.INF
	_goal = Vector3.INF
	_nades = 1
	_progress = 0.0


func holds(point: Vector3) -> bool:
	return _spot != Vector3.INF and _spot.distance_to(point) < 1.5


## It has heard from its team where somebody is.
func told(at: Vector3) -> void:
	if _target == null and _forget <= 0.0:
		_last_seen = at
		_forget = FORGET


func hurt(damage: int, by: int, part: StringName) -> void:
	super.hurt(damage, by, part)
	var attacker := Activity.person_of(by)
	if health > 0 and attacker and (health < HURT or randf() < 0.3) and not _hidden_at(_spot, attacker.global_position):
		_take_cover(attacker.global_position)


func _choose_way() -> void:
	_nade_wait -= THINK_EVERY
	if _progress > AHEAD:
		_progress = 0.0
		_old_spot = _spot
		_spot = Vector3.INF
		_goal = match_.roam_point(self)
		_agent.target_position = _goal
		return
	if _target:
		if _threat == Vector3.INF or _threat.distance_to(_target.global_position) > 6.0:
			(match_ as PortMatch).call_out(self, _target.global_position)
		_threat = _target.global_position
		var far := global_position.distance_to(_threat) > CLOSE
		if far and _spot == Vector3.INF and (_reload > 0.0 or health < HURT or level != "Easy"):
			_take_cover(_threat)
	elif _forget > 0.0 and _last_seen != Vector3.INF:
		_threat = _last_seen
		_throw_after()
	if _spot != Vector3.INF:
		_agent.target_position = _spot
	elif _target:
		if global_position.distance_to(_threat) > (12.0 if gun.sound_set == &"shotgun" else 38.0):
			_agent.target_position = _threat
	else:
		_advance()


## The way to where somebody was, or to a place to look, one piece of cover after another.
func _advance() -> void:
	if _forget > 0.0 and _last_seen != Vector3.INF:
		_goal = _last_seen
	elif _goal == Vector3.INF or global_position.distance_to(_goal) < 3.0:
		_goal = match_.roam_point(self)
	var hop := _next_hop()
	if hop == Vector3.INF:
		_agent.target_position = _goal
	else:
		_take(hop, 1)


## The nearest cover that brings it closer. Every third bot takes the side, to come round the flank.
func _next_hop() -> Vector3:
	var left := global_position.distance_to(_goal)
	var side := Vector3.ZERO
	if posmod(peer, 3) == 0 and left > 15.0:
		side = (_goal - global_position).cross(Vector3.UP).normalized() * (12.0 if posmod(peer, 2) == 0 else -12.0)
	var best := Vector3.INF
	var best_value := INF
	for point: Vector3 in (match_ as PortMatch).cover_points():
		var away := global_position.distance_to(point)
		if away < HOP.x or away > HOP.y or point.distance_to(_goal) > left - 3.0 or point.distance_to(_old_spot) < 3.0:
			continue
		var value := away * 0.5 + point.distance_to(_goal + side) + randf() * 6.0
		if value < best_value and not (match_ as PortMatch).taken(self, point):
			best_value = value
			best = point
	return best


## Cover that hides it from there while it crouches, preferably one it can shoot over.
func _take_cover(from: Vector3) -> void:
	var best := Vector3.INF
	var best_value := INF
	for point: Vector3 in (match_ as PortMatch).cover_points():
		var away := global_position.distance_to(point)
		if away > COVER_REACH or not _hidden_at(point, from) or (match_ as PortMatch).taken(self, point):
			continue
		var value := away + (8.0 if _blocked(from + Vector3.UP * 1.6, point + Vector3.UP * 1.6) else 0.0)
		if value < best_value:
			best_value = value
			best = point
	if best != Vector3.INF:
		_threat = from
		_take(best, PEEKS)
		_agent.target_position = best


func _take(point: Vector3, peeks: int) -> void:
	_spot = point
	_peeks = peeks
	_clock = randf_range(DUCK.x, DUCK.y)


func _hidden_at(point: Vector3, from: Vector3) -> bool:
	return point != Vector3.INF and _blocked(from + Vector3.UP * 1.6, point + Vector3.UP * 1.0)


func _blocked(from: Vector3, to: Vector3) -> bool:
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)).is_empty()


func _walk(delta: float) -> Vector3:
	var there := _spot != Vector3.INF and Vector2(global_position.x - _spot.x, global_position.z - _spot.z).length() < 1.3
	if there:
		return _sit(delta)
	stance = &"ground"
	if _target and _spot == Vector3.INF:
		_progress = 0.0
		return super._walk(delta)
	var goal := _agent.get_next_path_position() - global_position
	goal.y = 0.0
	if _agent.is_navigation_finished() or goal.length() < 0.15:
		# The way ends short of the spot, for example behind a box: it is not for this bot.
		_progress += delta
		return Vector3.ZERO
	var way := goal.normalized()
	if global_position.distance_to(_mark) > 1.0:
		_mark = global_position
		_progress = 0.0
	else:
		_progress += delta
		if _progress > 0.5 and is_on_floor():
			velocity.y = 4.6
	if _target == null:
		_turn_to(global_position + way, delta)
	return way * RUN


## Behind cover: down for a moment, up to shoot, and after a few times on to the next.
func _sit(delta: float) -> Vector3:
	_progress = 0.0
	_clock -= delta
	var down := stance == &"crouch"
	if _clock <= 0.0:
		down = not down
		_clock = randf_range(DUCK.x, DUCK.y) if down else randf_range(PEEK.x, PEEK.y)
		_peeks -= int(down)
	elif _peeks > 0 and stance == &"ground" and _reload > 0.0:
		down = true
	if _peeks <= 0 and _reload <= 0.0:
		_old_spot = _spot
		_spot = Vector3.INF
		stance = &"ground"
		return Vector3.ZERO
	stance = &"crouch" if down or _reload > 0.0 else &"ground"
	if _target == null and _threat != Vector3.INF:
		_turn_to(_threat, delta)
	return Vector3.ZERO


func _turn_to(at: Vector3, delta: float) -> void:
	var to := at - global_position
	yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1.0 - exp(-TURN * delta))
	pitch = lerpf(pitch, 0.0, 1.0 - exp(-TURN * delta))


func _throw_after() -> void:
	if _nades <= 0 or _nade_wait > 0.0 or randf() > NADE_CHANCE:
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
	if _blocked(from, from + speed * 0.2):
		return
	_nades -= 1
	_nade_wait = NADE_WAIT
	CharacterVoice.remark(self, &"grenade")
	(match_ as PortMatch).bot_grenade(peer, from, speed)
