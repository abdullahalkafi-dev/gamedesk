class_name HorrorMoments
extends RefCounted
## The one or two scripted frights of a night, run by the host. Each night draws different ones; none of them hurts,
## shuts anybody in or stands in the way.

const KINDS: Array[String] = ["lamps", "knock", "steps", "glimpse", "slam", "music"]
const WHEN: Array[Vector2] = [Vector2(70.0, 200.0), Vector2(260.0, 520.0)]   # seconds into the night
const GLIMPSE := Vector2(7.0, 14.0)  # how far off she is seen
const RETRY := 5.0
const TRIES := 4                     # then another fright, one that works anywhere, takes its place
const ANYWHERE: Array[String] = ["lamps", "steps", "music"]

var night: HorrorNight
var planned: Array[String] = []      # what is still to come tonight
var _times: Array[float] = []
var _age := 0.0
var _failed := 0
var _last: Array[String] = []        # last night's, not to be repeated


func _init(for_night: HorrorNight) -> void:
	night = for_night


func plan() -> void:
	var kinds := KINDS.filter(func(k: String) -> bool: return k not in _last)
	kinds.shuffle()
	planned.assign(kinds.slice(0, WHEN.size()))
	_last.assign(planned)
	_times.assign(WHEN.map(func(span: Vector2) -> float: return randf_range(span.x, span.y)))
	_age = 0.0
	_failed = 0


## Host only. A moment waits until somebody is in a place where it works.
func step(delta: float) -> void:
	_age += delta
	if planned.is_empty() or _age < _times[0]:
		return
	var free := night.seekers(["free"]).filter(func(id: int) -> bool: return night.house.holds(Player.all[id].global_position))
	if not free.is_empty() and play(planned[0], free.pick_random()):
		planned.pop_front()
		_times.pop_front()
		_failed = 0
		return
	_times[0] += RETRY
	_failed += int(not free.is_empty())
	if _failed >= TRIES:
		var other := ANYWHERE.filter(func(k: String) -> bool: return k not in planned)
		planned[0] = other.pick_random()


## Returns whether it could be done where this person is.
func play(kind: String, peer: int) -> bool:
	var player: Player = Player.all[peer]
	var here := player.global_position
	var near_her := here.distance_to(night.ghost_at) < 15.0
	match kind:
		"lamps":
			night.hush(2.5)
			night.flicker(here)
		"knock":
			var door := night.nearest_door(here, 14.0)
			if door == null:
				return false
			night.knock(night.door_middle(door))
		"steps":
			night.sound_for(peer, &"steps_above", here + Vector3(0, 3.0, 0))
		"music":
			night.sound_for(peer, &"music_box", here + Vector3.BACK.rotated(Vector3.UP, player.yaw) * 6.0)
		"slam":
			var door := night.nearest_door(here, 9.0)
			if door == null or door.state == 0 or night.door_middle(door).distance_to(here) < 2.0:
				return false
			night.slam(door)
		"glimpse":
			var at := _sight_line(player)
			if near_her or at == Vector3.INF:
				return false
			night.glimpse(peer, at)
	return true


## A place far ahead of them that they can see.
func _sight_line(player: Player) -> Vector3:
	var map := player.get_world_3d().navigation_map
	for turn: float in [0.0, 0.25, -0.25, 0.5, -0.5]:
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, player.yaw + turn)
		var want := player.global_position + ahead * randf_range(GLIMPSE.x, GLIMPSE.y)
		var at := NavigationServer3D.map_get_closest_point(map, want)
		if at.distance_to(player.global_position) > GLIMPSE.x and absf(at.y - player.global_position.y) < 1.0 \
				and night.sees(player.global_position, at):
			return at
	return Vector3.INF
