extends RefCounted
## What the guards share: where they stand, what they hear and see, the alarm, the cameras and repairs. Host only.

const Senses := preload("res://activities/camp/camp_senses.gd")
const BASE_GUARDS := {"Easy": 6, "Normal": 8, "Hard": 10}
const EXTRA_GUARDS := 2              # for each friend after the first
const MOST_GUARDS := 16
const ALARM_QUIET := 45.0            # seconds without a sighting until the alarm ends
const MAN_DOWN_SEEN := 20.0
const SHOUT := 30.0                  # guards this near a fighting friend join the search
const CAMERA_RANGE := 26.0
const CAMERA_CONE := 0.85            # cosine
const CAMERA_TIME := 2.2             # seconds in view until a camera is sure
const MARK_TIME := 5.0               # seconds a raider a camera found stays on the guards' screens
const POSTS: Array[String] = ["Post_gate_main", "Post_hq_door", "Post_tower_1", "Post_tower_3", "Post_gate_cove", "Post_tower_2",
	"Post_bunker_top", "Post_tower_4", "Post_hq_roof", "Post_platform"]

var raid: CampRaid
var marked := {}                     # raider -> [seconds it stays known, where the camera saw it]

var _quiet := 0.0
var _caller := 0
var _camera_seen := {}               # raider -> seconds in front of a camera
var _step := {}                      # raider -> seconds until the next footstep counts
var _found := {}                     # fallen guard -> true once a friend has seen the body
var _lamps: Array[Node] = []


func _init(raid_: CampRaid) -> void:
	raid = raid_


static func guard_count(level: String, friends: int) -> int:
	return mini(BASE_GUARDS[level] + EXTRA_GUARDS * maxi(friends - 1, 0), MOST_GUARDS)


func reset() -> void:
	_caller = 0
	_quiet = 0.0
	_camera_seen.clear()
	_found.clear()
	marked.clear()
	_lamps = raid.camp.find_children("*", "OmniLight3D", true, false)


## Posts and rounds take turns, so that both are manned whatever the number of guards.
func station_of(index: int) -> Dictionary:
	var camp := raid.camp
	var routes := camp.patrols()
	if index % 2 == 0 and index / 2 < routes.size():
		var round_: Array = routes[index / 2]
		return {"at": (round_[0] as Marker3D).global_transform, "route": round_}
	var post := index / 2 if index % 2 == 1 else index - routes.size()
	var marker := camp.get_node("Markers/" + POSTS[posmod(post, POSTS.size())]) as Marker3D
	return {"at": marker.global_transform, "route": []}


## Which of the bot guards it is, counted from 0.
func number_of(id: int) -> int:
	return maxi(raid.side_members(CampRaid.GUARDS).filter(func(other: int) -> bool: return other < 0).find(id), 0)


func station(guard: Guard) -> void:
	var place := station_of(number_of(guard.peer))
	guard.station(place.at, place.route)


func guards() -> Array:
	return raid.bots().filter(func(bot: Bot) -> bool: return bot is Guard and bot.health > 0)


func notice_rate(guard: Guard, id: int, distance: float, facing: float) -> float:
	var person := Activity.person_of(id)
	var night := _night()
	var under_lamp := false
	if raid.state.power and night > 0.2:
		for lamp: OmniLight3D in _lamps:
			if is_instance_valid(lamp) and lamp.light_color.g > 0.4 and lamp.global_position.distance_to(person.global_position) < lamp.omni_range * 0.7:
				under_lamp = true
				break
	var speed := Vector2(person.velocity.x, person.velocity.z).length()
	var disguised: bool = id in raid.state.disguised and guard.aware.get(id, 0.0) < 1.0
	return Senses.notice_rate(distance, Senses.light_at(night, under_lamp), person.stance, speed, disguised, facing, raid.alarmed())


func _night() -> float:
	var daylight := raid.get_tree().root.find_child("Daylight", true, false) as Daylight
	return daylight.night if daylight else 0.0


## `side` made it: guards take notice only of what raiders do, and of their friends' fighting.
func sound(at: Vector3, kind: String, side: int) -> void:
	for guard: Guard in guards():
		if guard.global_position.distance_to(at) > Senses.HEARD[kind]:
			continue
		if side == CampRaid.GUARDS:
			if guard.global_position.distance_to(at) > 1.0:
				guard.alert(at - guard.global_position.direction_to(at) * -4.0)
		elif kind in ["shot", "silenced", "explosion"]:
			guard.alert(at)
		else:
			guard.hear_noise(at)


## A guard fell: a friend near it who already knows of trouble says so.
func fell(victim: int) -> void:
	var fallen := Activity.person_of(victim)
	for guard: Guard in guards():
		if fallen and guard.mood != Guard.Mood.CALM and guard.global_position.distance_to(fallen.global_position) < MAN_DOWN_SEEN:
			CharacterVoice.say(guard, &"guard_man_down")
			return


func think(delta: float) -> void:
	for id: int in marked.keys():
		marked[id][0] -= delta
		if marked[id][0] <= 0.0:
			marked.erase(id)
	for id: int in raid.side_members(CampRaid.RAIDERS):
		_hear_steps(id, delta)
	_watch_cameras(delta)
	_find_bodies()
	if raid.state.alarm:
		_quiet += delta
		if _quiet > ALARM_QUIET:
			raid.state.alarm = false
			raid.say("The alarm ends")
			raid.share_state()
	if _caller != 0 and not (Bot.all.has(_caller) and Bot.all[_caller].health > 0 and Bot.all[_caller].caller):
		_caller = 0
	_give_duties()


func _hear_steps(id: int, delta: float) -> void:
	var person := Activity.person_of(id)
	_step[id] = _step.get(id, 0.0) - delta
	if person == null or person.health <= 0 or _step[id] > 0.0:
		return
	var kind := Senses.step_sound(person.stance, Vector2(person.velocity.x, person.velocity.z).length())
	if kind:
		_step[id] = 0.5
		sound(person.global_position, kind, CampRaid.RAIDERS)


## A guard who comes upon a fallen friend searches there and raises the alarm.
func _find_bodies() -> void:
	for body: Bot in raid.bots():
		if not body is Guard or body.health > 0:
			_found.erase(body.peer)
			continue
		if _found.has(body.peer):
			continue
		for guard: Guard in guards():
			if guard.mood != Guard.Mood.FIGHTING and guard.finds(body):
				_found[body.peer] = true
				_quiet = 0.0
				CharacterVoice.say(guard, &"guard_man_down")
				guard.alert(body.global_position)
				_call_alarm(guard)
				break


## The alarm has been switched off: nobody runs for it any more.
func stand_down() -> void:
	for guard: Guard in guards():
		guard.caller = false
	_caller = 0


## A guard is sure of a raider: the friends near it are told, and somebody runs to the alarm.
func seen(guard: Guard, person: Node3D) -> void:
	_quiet = 0.0
	for other: Guard in guards():
		if other != guard and other.mood < Guard.Mood.SEARCHING and other.global_position.distance_to(guard.global_position) < SHOUT:
			other.alert(person.global_position)
	_call_alarm(guard)


func _call_alarm(finder: Guard) -> void:
	if not raid.state.armed or raid.state.alarm or _caller != 0:
		return
	var best: Guard = null
	for guard: Guard in guards():
		if not guard.is_fixed() and (best == null or guard == finder or (best != finder and guard.global_position.distance_to(finder.global_position) < best.global_position.distance_to(finder.global_position))):
			best = guard
	if best == null:
		return
	best.call_point = alarm_point(best.global_position)
	best.caller = true
	CharacterVoice.say(best, &"guard_radio", true)
	_caller = best.peer
	raid.say("A guard is running to the alarm!", CampRaid.RAIDERS, "radio_talk")


## The foot of the siren that is the shortest walk away.
func alarm_point(from: Vector3) -> Vector3:
	var best := from
	var best_length := INF
	for siren: Node in raid.camp.find_children("Siren_*", "", false, false):
		var at := (siren as Node3D).global_position
		at.y = raid.global_position.y + 0.1
		var length := walk_length(from, at)
		if length < best_length:
			best_length = length
			best = at
	return best


## Metres on foot, or INF when there is no way to within reach of the place.
func walk_length(from: Vector3, to: Vector3) -> float:
	var path := NavigationServer3D.map_get_path(raid.get_world_3d().navigation_map, from, to, true)
	if path.is_empty() or path[-1].distance_to(to) > Guard.CALL_REACH:
		return INF
	var length := 0.0
	for i in path.size() - 1:
		length += path[i].distance_to(path[i + 1])
	return length


func raise_alarm(guard: Guard) -> void:
	guard.caller = false
	_caller = 0
	if not raid.state.armed or raid.state.alarm:
		return
	raid.state.alarm = true
	raid.state.alarms += 1
	_quiet = 0.0
	raid.say("ALARM in the camp!")
	var where := guard.goal
	for other: Guard in guards():
		if not other.is_fixed() and where != Vector3.INF:
			other.alert(where + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)))
	raid.share_state()


func _watch_cameras(delta: float) -> void:
	if not raid.state.power or not raid.state.cameras:
		_camera_seen.clear()
		return
	var space := raid.get_world_3d().direct_space_state
	for id: int in raid.side_members(CampRaid.RAIDERS):
		var person := Activity.person_of(id)
		var in_view := false
		if person and person.health > 0 and not id in raid.state.disguised:
			var chest := person.global_position + Vector3.UP
			for camera: Node3D in raid.camp.cameras():
				var from: Vector3 = camera.head.global_position
				if from.distance_to(chest) < CAMERA_RANGE and camera.look_direction().dot(from.direction_to(chest)) > CAMERA_CONE:
					if space.intersect_ray(PhysicsRayQueryParameters3D.create(from.lerp(chest, 0.6 / from.distance_to(chest)), chest, Layers.WORLD)).is_empty():
						in_view = true
						break
		_camera_seen[id] = clampf(_camera_seen.get(id, 0.0) + (delta if in_view else -delta), 0.0, CAMERA_TIME)
		if _camera_seen[id] >= CAMERA_TIME:
			_camera_found(id, person)


func _camera_found(id: int, person: Node3D) -> void:
	_camera_seen[id] = 0.0
	marked[id] = [MARK_TIME, person.global_position]
	_quiet = 0.0
	raid.say("A camera has seen %s" % raid.name_of(id))
	var nearest: Guard = null
	for guard: Guard in guards():
		if not guard.is_fixed() and (nearest == null or guard.global_position.distance_to(person.global_position) < nearest.global_position.distance_to(person.global_position)):
			nearest = guard
	if nearest:
		nearest.alert(person.global_position)
		_call_alarm(nearest)


## In the secrets game a calm guard goes to repair what is broken.
func _give_duties() -> void:
	if raid.state.mode != &"secrets":
		return
	for job: Interactable in raid.camp.jobs():
		var broken: bool = not raid.state[raid.rules.PARTS[String(job.name)]]
		var spot := NavigationServer3D.map_get_closest_point(raid.get_world_3d().navigation_map, job.global_position + Vector3.DOWN)
		var on_it := guards().filter(func(g: Guard) -> bool: return g.duty == spot)
		if not broken:
			for guard: Guard in on_it:
				guard.duty = Vector3.INF
		elif on_it.is_empty():
			var free := guards().filter(func(g: Guard) -> bool: return g.mood == Guard.Mood.CALM and g.duty == Vector3.INF and not g.is_fixed())
			var best: Guard = null
			var best_length := INF
			for guard: Guard in free:
				var length := walk_length(guard.global_position, spot)
				if length < best_length:
					best_length = length
					best = guard
			if best:
				best.duty = spot


func work_on(guard: Guard) -> void:
	for job: Interactable in raid.camp.jobs():
		var near := Vector2(guard.global_position.x - job.global_position.x, guard.global_position.z - job.global_position.z).length()
		if near < 2.2 and guard.global_position.distance_to(guard.duty) < 2.0 and not raid.busy(guard.peer):
			raid.rules.use_job(String(job.name), guard.peer)


## Where the raiders are that the cameras showed to this guard.
func known_to(peer: int) -> Array:
	if raid.team_of(peer) != CampRaid.GUARDS:
		return []
	return marked.values().map(func(mark: Array) -> Vector3: return mark[1])


## What a raider's screen shows about guards who notice them: [[where the guard is, how sure it is]].
func sensing(peer: int) -> Array:
	if raid.team_of(peer) != CampRaid.RAIDERS:
		return []
	var found := []
	for guard: Guard in guards():
		var sure: float = guard.aware.get(peer, 0.0)
		if sure > 0.04:
			found.append([guard.eye(), sure])
	if _camera_seen.get(peer, 0.0) > 0.1:
		for camera: Node3D in raid.camp.cameras():
			if camera.head.global_position.distance_to(Activity.position_of(peer)) < CAMERA_RANGE:
				found.append([camera.head.global_position, _camera_seen[peer] / CAMERA_TIME])
				break
	return found
