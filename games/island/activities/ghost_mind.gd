class_name GhostMind
extends RefCounted
## The computer ghost, run by the host. It knows only what it saw or heard. It walks its rounds, stops to listen,
## looks into hiding places, hunts, loses its prey and goes back. The onryo of the school hunts by sight and torch
## light; the Nishi of the mansion hunts by sound, sees badly and calls people by name.

enum { PATROL, LOOK, STALK, HUSH, CHASE, SEARCH, LOSE }

const SEEN := 1
const CHASING := 2
const CRAWLING := 4
const LOOKING := 256                 # stands and turns her head
const SEARCHING := 512               # opens a hiding place

const HUSH_TIME := 1.8               # silence before a hunt
## Her own character. speed: patrol, stalk, chase. sight and low_sight: how far she sees a walker and a croucher ahead;
## torch: how far a lit torch gives somebody away; hearing: sounds that carry less far than this do not reach her;
## searches: hiding places she opens before she gives up, within `reach` of the clue.
const WAYS := {
	"onryo": {"speed": [1.25, 1.9, 3.5], "sight": 8.5, "low_sight": 4.0, "torch": 17.0, "hearing": 9.0, "searches": 1, "reach": 7.0},
	"nishi": {"speed": [1.45, 2.4, 3.8], "sight": 4.0, "low_sight": 2.0, "torch": 6.0, "hearing": 1.0, "searches": 3, "reach": 14.0},
}
const LOSE_AFTER := 4.5
const CALL_EVERY := Vector2(35.0, 55.0)
const LURE_TIME := 14.0
const LURE_REACH := 2.0
const FLOORS_MUFFLE := 1.8           # a metre of height counts so much for hearing
const GASP_REACH := 7.0              # so near, a gasp draws her straight to the hiding place
const SEARCH_AGAIN := 45.0           # the same one is left alone so long: nobody is camped
const SEARCH_TIME := 1.8
const CLUE_LASTS := 40.0
const NEAR_ROUNDS := 7               # her next place is one of so many of the nearest, so the rounds stay readable
const IDLE_SEARCH := 0.3             # chance on a quiet round that she opens a hiding place near by
const DOORWAY := 1.0
const STUCK_AFTER := 3.0
const GOT_AWAY := 0.6                # walking, she must come this far in that time
const LONELY := 60.0                 # so long with nobody near, and her rounds turn towards where somebody is
const COMPANY := 12.0

var night: HorrorNight
var at: Vector3
var yaw := 0.0
var flags := SEEN
var mood := PATROL
var target := 0                      # peer the ghost is after
var why := ""                        # what started the hunt, told to the one she catches
var pace := 1.0                      # what her weaknesses and the number of friends make of her speed
var faster := 0.0                    # against one friend: more after each catch

var _goal: Vector3
var _path := PackedVector3Array()
var _next := 0
var _repath := 0.0
var _wait: float                     # seconds in which she does nothing: the quiet start, the silence before a hunt
var _stand := 0.0                    # seconds she stands still but watches and listens
var _lost := 0.0
var _call_in := randf_range(CALL_EVERY.x, CALL_EVERY.y)
var _second := 0.0                   # seconds until the second call
var _lure := Vector3.INF
var _lure_left := 0.0
var _lured := 0
var _heard := {}                     # peer -> seconds since their last noise
var _crawl_left := 0.0
var _clue := Vector3.INF             # where she last saw or heard something
var _clue_age := 0.0
var _to_search: Array[int] = []      # hiding places still to look into
var _spot := -1                      # the one she walks to or opens
var _searched := {}                  # hiding place -> seconds it is left alone
var _rounds: Array[Vector3] = []     # the last patrol points, so that the rounds do not repeat
var _still := 0.0                    # seconds she has been walking without getting away from _from
var _from := Vector3.ZERO
var _alone := 0.0                    # seconds since somebody was near her


func _init(for_night: HorrorNight) -> void:
	night = for_night
	at = night.house.ghost_spawns().filter(func(s: Marker3D) -> bool: return not night.shut_off(s.global_position)).pick_random().global_position
	_goal = at
	_wait = night.level().grace


func kind() -> String:
	return night.house.ghost_kind


func way() -> Dictionary:
	return WAYS[kind()]


func step(delta: float) -> void:
	_age(delta)
	if kind() == "nishi":
		_calls(delta)
	flags = SEEN
	if _wait > 0.0 or pace == 0.0:
		_wait -= delta
		return
	if night.ghost_weak() and night.holy_distance(_goal) < HorrorRules.HOLY_LEAVE:
		_leave_holy_ground()
	_watch_for_people(delta)
	_think(delta)
	_walk(delta)
	_touch()
	if mood == CHASE or mood == HUSH:
		flags |= CHASING
	elif mood == SEARCH and _stand > 0.0:
		flags |= SEARCHING
	elif mood == LOOK or mood == LOSE:
		flags |= LOOKING


func _age(delta: float) -> void:
	for peer: int in _heard:
		_heard[peer] += delta
	for spot: int in _searched:
		_searched[spot] -= delta
	_crawl_left -= delta
	_clue_age += delta
	var near := night.seekers().any(func(id: int) -> bool: return _ears(Player.all[id].global_position) < COMPANY)
	_alone = 0.0 if near else _alone + delta


# ---------------------------------------------------------------- hearing and seeing
## Floors and ceilings swallow sound, and stairs are a longer way than a floor.
func _ears(where: Vector3) -> float:
	var off := where - at
	return Vector3(off.x, off.y * FLOORS_MUFFLE, off.z).length()


func hear(where: Vector3, strength: float, by: int) -> void:
	var reach: float = strength * night.level().hearing
	if _wait > 0.0 or strength < way().hearing or _ears(where) > reach:
		return
	var again: bool = by > 0 and _heard.get(by, 99.0) < 3.0
	if by > 0:
		_heard[by] = 0.0
	_clue = where
	_clue_age = 0.0
	if mood == CHASE or mood == HUSH:
		# Only the Nishi follows the ear in a hunt; the onryo keeps to what she sees.
		if kind() == "nishi" and by == target:
			_goal = where
			_lost = 0.0
	elif kind() == "nishi" and by > 0 and again and _ears(where) < 12.0:
		_hunt(by, where, "She heard you. Walk crouched when she is near.")
	else:
		# The onryo places a sound only roughly.
		var rough := 1.5 if kind() == "onryo" else 0.0
		_go_to(where + Vector3(randf_range(-rough, rough), 0.0, randf_range(-rough, rough)), STALK)


func _nearest(peers: Array) -> int:
	var best := 0
	var distance := INF
	for peer: int in peers:
		var d: float = Player.all[peer].global_position.distance_to(at)
		if d < distance:
			distance = d
			best = peer
	return best


func notices(peer: int) -> bool:
	var player: Player = Player.all[peer]
	var off := player.global_position - at
	var distance := off.length()
	if absf(off.y) > 2.5:
		return false
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, yaw).dot(off.normalized()) > 0.3
	var reach: float = way().low_sight if player.stance == &"crouch" else way().sight
	# A torch shows even to the side, but only near by when she looks the other way.
	var lit: bool = night.torches.get(peer, false) and distance < way().torch * (1.0 if ahead else 0.4)
	return (lit or (ahead and distance < reach) or distance < 1.6) and night.sees(at, player.global_position)


func _watch_for_people(delta: float) -> void:
	var seen := night.seekers(["free"]).filter(notices)
	if mood == CHASE:
		if target in seen:
			_clue = Player.all[target].global_position
			_clue_age = 0.0
			_goal = _clue
			_lost = 0.0
		else:
			_lost += delta
	elif mood != HUSH and not seen.is_empty():
		var peer := _nearest(seen)
		_hunt(peer, Player.all[peer].global_position, "She saw your torch." if night.torches.get(peer, false) else "She saw you.")


## She saw somebody go into a hiding place.
func saw_hide(spot: int) -> void:
	_to_search = [spot]
	_next_search()


# ---------------------------------------------------------------- what she does
func _go_to(where: Vector3, how: int) -> void:
	_goal = where
	mood = how
	_stand = 0.0
	_repath = 0.0


func _hunt(peer: int, where: Vector3, because: String) -> void:
	target = peer
	why = because
	_goal = where
	mood = HUSH
	_stand = 0.0
	_wait = HUSH_TIME
	_lost = 0.0
	night.hush(HUSH_TIME)
	night.flicker(at)


func _look(seconds: float, how := LOOK) -> void:
	mood = how
	_stand = seconds


## Salt: she forgets what she was after.
func calm() -> void:
	mood = PATROL
	target = 0
	why = ""
	_goal = at
	_path = PackedVector3Array()
	_lure_left = 0.0
	_stand = 0.0
	_to_search.clear()
	_clue = Vector3.INF


## The prayer bell: she is thrown back, and knows where the ringer stood.
func rung(back_to: Vector3, ringer_at: Vector3) -> void:
	calm()
	at = back_to
	_clue = ringer_at
	_clue_age = 0.0
	_go_to(ringer_at, STALK)


## After a catch she is gone from there, so that the caught one has a fair chance.
func withdraw(to: Vector3) -> void:
	calm()
	at = to
	_goal = to


## Two torches held her; now they cannot, and she goes for whoever is nearest.
func break_free() -> void:
	var near := _nearest(night.seekers(["free"]))
	if near > 0 and mood != CHASE:
		_hunt(near, Player.all[near].global_position, "The light held her, and then she came for you.")


func _leave_holy_ground() -> void:
	var points := night.house.patrols()
	var far: Marker3D = points[0]
	for point: Marker3D in points:
		if night.holy_distance(point.global_position) > night.holy_distance(far.global_position):
			far = point
	_go_to(far.global_position, PATROL)


func _think(delta: float) -> void:
	_repath -= delta
	_stand -= delta
	match mood:
		HUSH:
			mood = CHASE
		CHASE:
			if kind() == "nishi":
				_lost += delta
				if night.state_of(target) == "free" and Player.all[target].global_position.distance_to(at) < 3.0 \
						and night.sees(at, Player.all[target].global_position):
					_goal = Player.all[target].global_position
					_lost = 0.0
			if night.state_of(target) != "free" or _lost > night.level().lose:
				_look(1.2, LOSE)
				night.lost_sight(at)
		LOSE:
			if _stand <= 0.0:
				_go_to(_goal, STALK)
		STALK:
			if _arrived():
				if _fresh_clue():
					_to_search = _places_near(_goal, way().searches)
				_look(randf_range(2.0, 3.5))
		LOOK:
			if _stand <= 0.0:
				_next_search()
		SEARCH:
			_search()
		PATROL:
			if _arrived():
				if randf() < IDLE_SEARCH:
					_to_search = _places_near(at, 1)
				_look(randf_range(1.0, 3.0))


func _arrived() -> bool:
	return Vector2(at.x - _goal.x, at.z - _goal.z).length() < 0.7


## Hiding places near a clue, whoever may be in them.
func _places_near(where: Vector3, most: int) -> Array[int]:
	var found: Array[int] = []
	var hides := night.house.hides()
	for i in hides.size():
		var spot := hides[i].global_position
		if _searched.get(i, 0.0) <= 0.0 and not night.shut_off(spot) and absf(spot.y - where.y) < 1.5 and spot.distance_to(where) < way().reach:
			found.append(i)
	found.shuffle()
	return found.slice(0, most)


func _next_search() -> void:
	if _to_search.is_empty():
		_next_round()
		return
	_spot = _to_search.pop_back()
	_go_to(night.front_of(_spot), SEARCH)
	_stand = 0.0


## Walks to the hiding place, stands before it and opens it.
func _search() -> void:
	if _stand > 0.0:
		if _stand - 0.1 <= 0.0:
			_searched[_spot] = SEARCH_AGAIN
			night.open_hide(_spot)
			_next_search()
		return
	if _arrived():
		var spot := night.house.hides()[_spot].global_position
		yaw = atan2(at.x - spot.x, at.z - spot.z)
		_stand = SEARCH_TIME
		night.rattle_hide(_spot)


func _fresh_clue() -> bool:
	return _clue != Vector3.INF and _clue_age < CLUE_LASTS


## A new place to walk to: near the last clue while it is fresh, else a part of the house she was not in just now.
func _next_round() -> void:
	var points := night.house.patrols().map(func(p: Marker3D) -> Vector3: return p.global_position) \
			.filter(func(p: Vector3) -> bool: return not night.shut_off(p))
	var fresh := points.filter(func(p: Vector3) -> bool: return p.distance_to(at) > 3.0 and p not in _rounds)
	if fresh.is_empty():
		fresh = points
	fresh.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _ears(a) < _ears(b))
	var best: Vector3 = fresh.slice(0, NEAR_ROUNDS).pick_random()
	if _fresh_clue() and randf() < 0.6:
		for point: Vector3 in fresh:
			if point.distance_to(_clue) < best.distance_to(_clue):
				best = point
	# A big house must not stay quiet for minutes. She only comes to that part of it: she still has to hear or see.
	var free := night.seekers(["free"])
	var lonely := _alone > LONELY and not free.is_empty()
	if lonely:
		var there: Vector3 = Player.all[free.pick_random()].global_position
		for point: Vector3 in points:
			if point.distance_to(there) < best.distance_to(there):
				best = point
	_rounds.append(best)
	if _rounds.size() > 6:
		_rounds.pop_front()
	_go_to(best, STALK if lonely else PATROL)         # then she does not dawdle either
	if kind() == "onryo" and randf() < 0.25:
		_crawl_left = 9.0


# ---------------------------------------------------------------- walking
func _walk(delta: float) -> void:
	if _wait > 0.0 or _stand > 0.0 or mood == HUSH:
		_still = 0.0
		return
	var speed: float = way().speed[2 if mood == CHASE else 1 if mood in [STALK, SEARCH] else 0] * pace
	if _repath <= 0.0:
		_find_way()
	var move := speed * delta
	if _next < _path.size() and _blocked(_path[_next], move):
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
	_stand_on_floor()
	_watch_for_snags(delta)
	if kind() == "onryo" and mood == PATROL and _crawl_left > 0.0:
		flags |= CRAWLING


func _find_way() -> void:
	_repath = 0.4
	var map := night.get_world_3d().navigation_map
	_path = NavigationServer3D.map_get_path(map, at, _goal, true)
	_next = 0
	if _path.is_empty() or _path[-1].distance_to(_goal) > 3.0:
		_goal = at                       # no way there: give it up
	elif Vector2(_path[-1].x - _goal.x, _path[-1].z - _goal.z).length() > 0.5:
		_goal = _path[-1]                # as near as the floor goes


## Salt across the way or a locked door turns her round. A shut door she opens, and it is heard.
func _blocked(to: Vector3, move: float) -> bool:
	var ahead := at.move_toward(to, maxf(move, 0.3))
	if not night.warded(at) and night.warded(ahead):
		calm()
		_look(1.5)
		return true
	for door: Interactable in night.house.doors():
		var middle := night.door_middle(door)
		var near := Vector2(middle.x - at.x, middle.z - at.z).length()
		if near > 1.2 or absf(middle.y - at.y) > 1.6 or door.state != 0 \
				or Vector2(middle.x - ahead.x, middle.z - ahead.z).length() >= near:
			continue
		if night.door_locked(door):
			if near < 0.7:       # no way through: she turns back at once rather than stand in the doorway
				calm()
				var back := at + Vector3(at.x - middle.x, 0.0, at.z - middle.z).normalized() * 1.5
				_goal = NavigationServer3D.map_get_closest_point(night.get_world_3d().navigation_map, back)
				return true
		else:
			night.open_as_ghost(door)
			_stand = 0.6
			return true
	return false


func _in_doorway() -> bool:
	return night.house.doors().any(func(door: Interactable) -> bool: return night.door_middle(door).distance_to(at) < DOORWAY)


## A way that gets nowhere is given up, also one that goes to and fro on a stair, and she never stops in a doorway.
func _watch_for_snags(delta: float) -> void:
	_still += delta
	if at.distance_to(_from) > GOT_AWAY:
		_from = at
		_still = 0.0
	if _still > STUCK_AFTER:
		_still = 0.0
		_to_search.clear()
		_next_round()
	elif _arrived() and mood != CHASE and _in_doorway():
		var on := at + Vector3.FORWARD.rotated(Vector3.UP, yaw) * 1.5
		_goal = NavigationServer3D.map_get_closest_point(night.get_world_3d().navigation_map, on)
		_repath = 0.0


## The navigation mesh floats a little above the floor.
func _stand_on_floor() -> void:
	var ask := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 0.8, Layers.WORLD)
	var floor_hit := night.get_world_3d().direct_space_state.intersect_ray(ask)
	if floor_hit:
		at.y = floor_hit.position.y


# ---------------------------------------------------------------- catching
func _touch() -> void:
	if not night.ghost_can_catch():
		return
	for peer: int in night.seekers():
		var player: Player = Player.all[peer]
		var hidden := night.state_of(peer) == "hidden"
		if hidden and not night.gave_away(peer):
			continue
		var from := night.front_of(night.members[peer].spot) if hidden else player.global_position
		var off := from - at
		var reach := 1.6 if hidden else HorrorNight.CATCH_REACH
		if Vector2(off.x, off.z).length() < reach and absf(off.y) < 1.5 and night.sees(at, from):
			night.catch(peer)
			return
		if hidden and off.length() < GASP_REACH and mood in [PATROL, LOOK, LOSE, STALK] and _goal.distance_to(from) > 1.0:
			_go_to(from, STALK)          # she heard the gasp and comes for it


## The Nishi calls twice, which does no harm. Whoever walks to the voice finds her there.
func _calls(delta: float) -> void:
	if _lure_left > 0.0:
		_lure_left -= delta
		if night.ghost_can_catch() and night.state_of(_lured) == "free" and Player.all[_lured].global_position.distance_to(_lure) < LURE_REACH \
				and night.sees(_lure, Player.all[_lured].global_position):
			_lure_left = 0.0
			at = _lure
			night.catch(_lured, "You walked to the voice that called you. It was her.")
			return
	if _second > 0.0:
		_second -= delta
		if _second <= 0.0 and night.state_of(_lured) == "free":
			night.call_name(_lured, _lure)
	_call_in -= delta
	if _call_in > 0.0 or mood == CHASE or _wait > 0.0:
		return
	_call_in = randf_range(CALL_EVERY.x, CALL_EVERY.y)
	var free := night.seekers(["free"])
	if not free.is_empty():
		lure(free.pick_random())


## Calls this person from a place behind the way they walk.
func lure(peer: int) -> void:
	_lured = peer
	var player: Player = Player.all[peer]
	var moving := Vector3(player.velocity.x, 0, player.velocity.z)
	var back := -moving.normalized() if moving.length() > 0.4 else Vector3.FORWARD.rotated(Vector3.UP, player.yaw + PI)
	var map := night.get_world_3d().navigation_map
	_lure = NavigationServer3D.map_get_closest_point(map, player.global_position + back * 8.0)
	_lure_left = LURE_TIME
	_second = 1.8
	night.call_name(peer, _lure)
