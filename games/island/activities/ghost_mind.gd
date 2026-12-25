class_name GhostMind
extends RefCounted
## The computer ghost, run by the host. The onryo of the school hunts by sight and torch light; the Nishi of the
## mansion hunts by sound and calls people by name.

enum { PATROL, LOOK, STALK, HUSH, CHASE }

const SEEN := 1
const CHASING := 2
const CRAWLING := 4

const GRACE := 25.0                  # quiet time at the start of a night
const HUSH_TIME := 1.8               # silence before a hunt
const SPEED := {"onryo": [1.25, 1.9, 3.5], "nishi": [1.5, 2.6, 3.9]}   # patrol, stalk, chase
const TORCH_SIGHT := 17.0
const SIGHT := 8.5
const LOW_SIGHT := 4.0
const LOSE_AFTER := 4.5
const CALL_EVERY := Vector2(35.0, 55.0)
const LURE_TIME := 14.0
const LURE_REACH := 2.0

var night: HorrorNight
var at: Vector3
var yaw := 0.0
var flags := SEEN
var mood := PATROL
var target := 0                      # peer the ghost is after
var pace := 1.0                      # what her weaknesses and the number of friends make of her speed
var faster := 0.0                    # against one friend: more after each catch

var _goal: Vector3
var _path := PackedVector3Array()
var _next := 0
var _repath := 0.0
var _wait := GRACE                   # seconds before it moves
var _lost := 0.0
var _call_in := randf_range(CALL_EVERY.x, CALL_EVERY.y)
var _second := 0.0                   # seconds until the second call
var _lure := Vector3.INF
var _lure_left := 0.0
var _lured := 0
var _heard := {}                     # peer -> seconds since their last noise
var _crawl_left := 0.0
var _slam_done := false


func _init(for_night: HorrorNight) -> void:
	night = for_night
	at = night.house.ghost_spawns().pick_random().global_position
	_goal = at


func kind() -> String:
	return night.house.ghost_kind


func step(delta: float) -> void:
	for peer: int in _heard:
		_heard[peer] += delta
	_crawl_left -= delta
	if kind() == "nishi":
		_calls(delta)
	if _wait > 0.0 or pace == 0.0:
		_wait -= delta
		flags = SEEN
		return
	if night.ghost_weak() and night.holy_distance(_goal) < HorrorRules.HOLY_LEAVE:
		_leave_holy_ground()
	if kind() == "onryo":
		_watch_for_people(delta)
	_think(delta)
	_walk(delta)
	_touch()


func hear(where: Vector3, strength: float, by: int) -> void:
	if kind() != "nishi":
		# The onryo only turns towards loud things.
		if mood == PATROL and strength > 12.0 and at.distance_to(where) < strength:
			_go_to(where, STALK)
		return
	if at.distance_to(where) > strength or _wait > 0.0:
		return
	var again: bool = by > 0 and _heard.get(by, 99.0) < 3.0
	if by > 0:
		_heard[by] = 0.0
	if mood in [CHASE, HUSH]:
		if by == target or by == 0:
			_goal = where
			_lost = 0.0
	elif by > 0 and again and at.distance_to(where) < 12.0:
		_hunt(by, where)
	else:
		_go_to(where, STALK)


func someone_hid(where: Vector3) -> void:
	if mood in [PATROL, LOOK] and randf() < 0.6:
		_go_to(where, STALK)


func _go_to(where: Vector3, how: int) -> void:
	_goal = where
	mood = how
	_repath = 0.0


func _hunt(peer: int, where: Vector3) -> void:
	target = peer
	_goal = where
	mood = HUSH
	_wait = HUSH_TIME
	_lost = 0.0
	night.hush(HUSH_TIME)
	night.flicker(at)


## Salt: she forgets what she was after.
func calm() -> void:
	mood = PATROL
	target = 0
	_goal = at
	_path = PackedVector3Array()
	_lure_left = 0.0


## The prayer bell: she is thrown back, and knows where the ringer stood.
func rung(back_to: Vector3, ringer_at: Vector3) -> void:
	calm()
	at = back_to
	_go_to(ringer_at, STALK)


## Two torches held her; now they cannot, and she goes for whoever is nearest.
func break_free() -> void:
	var near := _nearest(night.seekers(["free"]))
	if near > 0 and mood != CHASE:
		_hunt(near, Player.all[near].global_position)


func _leave_holy_ground() -> void:
	var points := night.house.patrols()
	var far: Marker3D = points[0]
	for point: Marker3D in points:
		if night.holy_distance(point.global_position) > night.holy_distance(far.global_position):
			far = point
	_go_to(far.global_position, PATROL)


func _nearest(peers: Array) -> int:
	var best := 0
	var distance := INF
	for peer: int in peers:
		var d: float = Player.all[peer].global_position.distance_to(at)
		if d < distance:
			distance = d
			best = peer
	return best


func _notices(peer: int) -> bool:
	var player: Player = Player.all[peer]
	var way := player.global_position - at
	var distance := way.length()
	if absf(way.y) > 2.5:
		return false
	var lit: bool = night.torches.get(peer, false) and distance < TORCH_SIGHT
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, yaw).dot(way.normalized()) > 0.3
	var reach := LOW_SIGHT if player.stance == &"crouch" else SIGHT
	return (lit or (ahead and distance < reach) or distance < 2.0) and night.sees(at, player.global_position)


func _watch_for_people(delta: float) -> void:
	var seen := night.seekers(["free"]).filter(_notices)
	if mood == CHASE:
		if target in seen:
			_goal = Player.all[target].global_position
			_lost = 0.0
		else:
			_lost += delta
	elif mood != HUSH and not seen.is_empty():
		var peer := _nearest(seen)
		_hunt(peer, Player.all[peer].global_position)


func _think(delta: float) -> void:
	_repath -= delta
	match mood:
		HUSH:
			mood = CHASE
		CHASE:
			if kind() == "nishi":
				_lost += delta
				if night.state_of(target) == "free" and Player.all[target].global_position.distance_to(at) < 3.0:
					_goal = Player.all[target].global_position
					_lost = 0.0
			if night.state_of(target) != "free" or _lost > LOSE_AFTER:
				_go_to(_goal, STALK)
		STALK:
			if _arrived():
				mood = LOOK
				_wait = randf_range(2.0, 3.5)
		LOOK:
			mood = PATROL
			_next_round()
		PATROL:
			if _arrived():
				mood = LOOK
				_wait = randf_range(1.0, 3.0)


func _arrived() -> bool:
	return Vector2(at.x - _goal.x, at.z - _goal.z).length() < 0.7


## A new place to walk to: a patrol point, sometimes a hiding place with somebody in it, nearer to the living.
func _next_round() -> void:
	var hidden := night.seekers(["hidden"])
	if not hidden.is_empty() and randf() < 0.35:
		_go_to(night.house.hides()[night.members[hidden.pick_random()].spot].global_position, STALK)
		return
	var points := night.house.patrols()
	points.shuffle()
	var free := night.seekers()
	var best: Vector3 = points[0].global_position
	if not free.is_empty() and randf() < 0.6:
		var prey: Vector3 = Player.all[free.pick_random()].global_position
		for point: Marker3D in points.slice(0, 8):
			if point.global_position.distance_to(prey) < best.distance_to(prey):
				best = point.global_position
	_go_to(best, PATROL)
	if kind() == "onryo" and randf() < 0.25:
		_crawl_left = 9.0
	if not _slam_done and not free.is_empty() and randf() < 0.12:
		var prey: Player = Player.all[free.pick_random()]
		var door := night.nearest_door(prey.global_position, 6.0)
		if door and door.global_position.distance_to(at) < 25.0:
			_slam_done = true
			night.shut_door(door)


func _walk(delta: float) -> void:
	var speed: float = SPEED[kind()][2 if mood == CHASE else 1 if mood == STALK else 0] * pace
	flags = SEEN | (CHASING if mood == CHASE else 0)
	if _wait > 0.0 or mood == HUSH:
		return
	if _repath <= 0.0:
		_repath = 0.4
		var map := night.get_world_3d().navigation_map
		_path = NavigationServer3D.map_get_path(map, at, _goal, true)
		_next = 0
		if _path.is_empty() or _path[-1].distance_to(_goal) > 3.0:
			_goal = at                  # no way there: give it up
	var move := speed * delta
	if _next < _path.size() and not night.warded(at) and night.warded(at.move_toward(_path[_next], maxf(move, 0.3))):
		calm()                          # salt across the way
		mood = LOOK
		_wait = 1.5
		return
	# Only the way over the ground counts: the mesh floats above the floor, and her feet stay on the floor.
	while _next < _path.size() and move > 0.0:
		var to := _path[_next] - at
		var length := Vector2(to.x, to.z).length()
		if length <= move:
			at = _path[_next]
			_next += 1
			move -= length
		else:
			at += to * (move / length)
			yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1.0 - exp(-8.0 * delta))
			move = 0.0
	_stand()
	if kind() == "onryo" and mood == PATROL and _crawl_left > 0.0:
		flags |= CRAWLING


## The navigation mesh floats a little above the floor.
func _stand() -> void:
	var ask := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 0.8, Layers.WORLD)
	var floor_hit := night.get_world_3d().direct_space_state.intersect_ray(ask)
	if floor_hit:
		at.y = floor_hit.position.y


func _touch() -> void:
	if not night.ghost_can_catch():
		return
	for peer: int in night.seekers():
		if night.state_of(peer) == "hidden" and not night.gave_away(peer):
			continue
		var way: Vector3 = Player.all[peer].global_position - at
		var reach := 2.4 if night.state_of(peer) == "hidden" else HorrorNight.CATCH_REACH
		if Vector2(way.x, way.z).length() < reach and absf(way.y) < 1.5 and (night.state_of(peer) == "hidden" or night.sees(at, Player.all[peer].global_position)):
			night.catch(peer)
			mood = LOOK
			return
		if night.state_of(peer) == "hidden" and way.length() < 7.0 and mood != CHASE:
			_go_to(Player.all[peer].global_position, STALK)


## The Nishi calls twice, which does no harm. Whoever walks to the voice finds her there.
func _calls(delta: float) -> void:
	if _lure_left > 0.0:
		_lure_left -= delta
		if night.ghost_can_catch() and night.state_of(_lured) == "free" and Player.all[_lured].global_position.distance_to(_lure) < LURE_REACH:
			_lure_left = 0.0
			at = _lure
			night.catch(_lured)
			mood = LOOK
			return
	if _second > 0.0:
		_second -= delta
		if _second <= 0.0 and night.state_of(_lured) == "free":
			night.call_name(_lured, _lure)
	_call_in -= delta
	if _call_in > 0.0 or mood == CHASE:
		return
	_call_in = randf_range(CALL_EVERY.x, CALL_EVERY.y)
	var free := night.seekers(["free"])
	if free.is_empty():
		return
	lure(free.pick_random())


## Calls this person from a place behind the way they walk.
func lure(peer: int) -> void:
	_lured = peer
	var player: Player = Player.all[peer]
	var moving := Vector3(player.velocity.x, 0, player.velocity.z)
	var way := -moving.normalized() if moving.length() > 0.4 else Vector3.FORWARD.rotated(Vector3.UP, player.yaw + PI)
	var map := night.get_world_3d().navigation_map
	_lure = NavigationServer3D.map_get_closest_point(map, player.global_position + way * 8.0)
	_lure_left = LURE_TIME
	_second = 1.8
	night.call_name(peer, _lure)
