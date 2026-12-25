extends SceneTree
## Whole nights by code, from the board to the results: 1, 2, 4 and 6 friends, all three modes, both ways out, hiding,
## breath, catches, spirits, freeing, dawn, leaving and coming late. Then a long haunt that watches the ghost: she
## must not get stuck, walk through shut doors, stand in doorways, camp a hiding place or know what she cannot.
##
## godot --headless --path games/island -s tests/horror_nights.gd -- house=school part=house   (also friend, haunt)
## Three copies over the local network, side by side; the friends act from their own copies:
## godot --headless --path games/island -s tests/horror_nights.gd -- part=host     (and part=first, part=second)

const COUNTS: Array[int] = [1, 2, 4, 6]
const HAUNT := 300.0                 # seconds of her walking about
const PORT := 24633
const PATROL := 0                    # GhostMind moods
const HUSH := 3
const CHASE := 4
const SEARCH := 5

var _failed := 0
var _main: Node
var _net: Node
var _house: Node3D
var _night: Node3D
var _all: Dictionary
var _me: Node3D
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(5)
	_rng.seed = 5
	var args := {"house": "school", "part": "house"}
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if args.part in ["host", "first", "second"]:
		await _three_copies(args.part)
		_finish()
		return
	Engine.physics_ticks_per_second = 240          # the same steps of 1/60 s, four times as fast
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 8
	_main = load("res://core/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	root.get_node("Controls").without_mouse = true
	_net = root.get_node("Net")
	_all = load("res://player/player.gd").all
	_net.play_alone()
	_me = load("res://player/player.gd").mine
	await _seconds(0.5)
	_house = _main.get_node("Island/Places").find_child(args.house.capitalize(), false, false)
	_night = _house.get_node("Night")
	await _everything_in_reach()
	match args.part:
		"house":
			for count in COUNTS:
				await _house_night(count, count % 4 == 0)
			await _leaving_and_coming_late()
		"friend":
			for count: int in [1, 2, 4, 6]:
				await _friend_night(count, false)
				await _friend_night(count, true)
		"haunt":
			await _haunt()
	_finish()


func _finish() -> void:
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


# ---------------------------------------------------------------- three copies over the local network
func _three_copies(role: String) -> void:
	_main = load("res://core/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	root.get_node("Controls").without_mouse = true
	_net = root.get_node("Net")
	_net.port = PORT
	_all = load("res://player/player.gd").all
	_house = _main.get_node("Island/Places").find_child("Mansion", false, false)
	_night = _house.get_node("Night")
	var lan := "127.0.0.1"
	for address: String in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10."):
			lan = address
			break
	if role == "host":
		_check(_net.host() == OK, "hosting on %s" % lan)
	else:
		if role == "second":
			await create_timer(3.0).timeout
		_net.join(lan)
	_check(await _until(func() -> bool: return load("res://player/player.gd").mine != null and _net.people.size() == 3, 60.0), "three copies are in the game")
	_me = load("res://player/player.gd").mine
	await _seconds(1.0)
	await _first_net_night(role)
	await _second_net_night(role)
	await _seconds(2.0 if role == "host" else 0.0)


func _until(done: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not done.call():
		if Time.get_ticks_msec() > end:
			return false
		await physics_frame
	return true


func _press(pad: String) -> void:
	_me.teleport(_night.global_transform * Vector3(0, 0.1, 1.4))
	await create_timer(1.5).timeout              # real time: the host must hear where I stand now
	_night.get_node(pad).use()


## Stands by a thing on this copy, waits until the host knows it, and uses it.
func _use_own(thing: String) -> void:
	await _beside(_me.peer, _night.get_node(thing))
	await create_timer(2.0).timeout              # real time: the host must hear where I stand now
	_night.get_node(thing).use()


func _mine() -> Dictionary:
	return _night.members.get(_me.peer, {})


func _who(what: String, value: Variant) -> Array:
	return _night.members.keys().filter(func(id: int) -> bool: return _night.members[id][what] == value)


## The house hunts three: one takes iron nails, one hides, the first is caught and called back.
func _first_net_night(role: String) -> void:
	await _press("Pad_hunt")
	_check(await _until(func() -> bool: return _night.members.size() == 3, 20.0), "all three joined")
	if role == "host":
		_night.left = 0.05
	_check(await _until(func() -> bool: return _night.phase == &"running" and _night.board.items.size() == 5, 20.0), "the night runs here")
	if role == "host":
		_quiet()
	_check(await _until(func() -> bool: return _night.ghost_at != Vector3.ZERO, 10.0), "sees where she is")
	match role:
		"first":
			await _use_own("Salt0")
			_check(await _until(func() -> bool: return _mine().salt == 1 and not _night.board.salt[0].there, 10.0), "took iron nails from my own copy")
			_check(await _until(func() -> bool: return _mine().state == "spirit", 40.0), "she caught me: a spirit")
			_check(await _until(func() -> bool: return _mine().state == "free", 40.0), "a friend called me back")
		"second":
			await _use_own("Hide0")
			_check(await _until(func() -> bool: return _mine().state == "hidden", 10.0), "hid from my own copy")
			_night.gasp()
			_check(await _until(func() -> bool: return _mine().gasped, 10.0), "my gasp reached the host")
			await _seconds(1.0)
			_night.get_node("Hide0").use()
			_check(await _until(func() -> bool: return _mine().state == "free", 10.0), "came out")
			_check(await _until(func() -> bool: return not _who("state", "spirit").is_empty(), 40.0), "sees a friend as a spirit")
			await _use_own("Altar")
			_check(await _until(func() -> bool: return _who("state", "spirit").is_empty(), 20.0), "incense brought them back")
		"host":
			_check(await _until(func() -> bool: return not _who("gasped", true).is_empty(), 20.0), "a friend gasps in hiding")
			_check(await _until(func() -> bool: return not _who("salt", 1).is_empty(), 20.0), "a friend took iron nails")
			var caught: int = _who("salt", 1)[0]
			_check(await _until(func() -> bool: return _who("state", "hidden").is_empty(), 20.0), "nobody left hidden")
			_night.catch(caught)
			_check(await _until(func() -> bool: return _night.members[caught].freed and _night.members[caught].state == "free", 40.0), "freed by the other friend")
			await _seconds(2.0)
			_night.left = 0.05
	_check(await _until(func() -> bool: return _night.phase == &"results" and _night.board.winner == "ghost", 60.0), "dawn: results here too")
	if role == "host":
		await _seconds(1.0)
		_night.left = 0.05
	_check(await _until(func() -> bool: return _night.phase == &"open" and _night.members.is_empty(), 30.0), "back to the board")


## The first friend asks to be the ghost and catches with their own hand.
func _second_net_night(role: String) -> void:
	await _seconds(1.0 if role == "first" else 3.0)
	await _press("Pad_ghost" if role == "first" else "Pad_hunt")
	_check(await _until(func() -> bool: return _night.members.size() == 3, 20.0), "all three joined again")
	if role == "host":
		_night.left = 0.05
	_check(await _until(func() -> bool: return _night.phase == &"running" and _night.ghost_player() > 0, 20.0), "a friend is the ghost")
	if role == "host":
		_night._go(&"running", _night.left - 26.0)
	if role == "first":
		_check(_night.is_ghost(_me.peer), "it is the one who asked")
		_check(await _until(func() -> bool: return _night.blind_left() == 0.0, 20.0), "can see after the wait")
		await _seconds(1.0)
		var victim: int = _night.seekers().filter(func(id: int) -> bool: return id != 1)[0]
		var at: Vector3 = _all[victim].global_position
		var map: RID = _night.get_world_3d().navigation_map
		for turn in 8:
			var beside := NavigationServer3D.map_get_closest_point(map, at + Vector3(1.0, 0, 0).rotated(Vector3.UP, turn * TAU / 8.0))
			if _night.sees(beside, at):
				_me.teleport(beside + Vector3.UP * 0.05, _yaw_to(beside, at))
				break
		await _seconds(0.8)
		_button(true)
		await _seconds(1.5)
		_button(false)
	elif role == "second":
		_me.teleport(_house.patrols()[2].global_position + Vector3.UP * 0.05)
	_check(await _until(func() -> bool: return _night.members.values().any(func(m: Dictionary) -> bool: return m.role == "seeker" and (m.state == "spirit" or m.day > 1)), 40.0), "the friend's hand caught somebody")
	if role == "host":
		await _seconds(2.0)
		_night.left = 0.05
	_check(await _until(func() -> bool: return _night.phase == &"results", 30.0), "the second night ends")
	if role == "host":
		await _seconds(1.0)
		_night.left = 0.05
	_check(await _until(func() -> bool: return _night.phase == &"open", 30.0), "and the board is free")


func _button(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	Input.parse_input_event(event)


# ---------------------------------------------------------------- the house itself
## Every place a thing can lie has floor beside it that can be walked to.
func _everything_in_reach() -> void:
	await _seconds(0.5)
	var map: RID = _night.get_world_3d().navigation_map
	var start: Vector3 = _house.starts()[0].global_position
	var bad := []
	var places: Array = _house.items() + _house.hides() + _house.patrols() + _house.ghost_spawns() + _house.exits() + [_house.altar()]
	for marker: Marker3D in places:
		var at := marker.global_position
		var near := NavigationServer3D.map_get_closest_point(map, at)
		var way := NavigationServer3D.map_get_path(map, start, near, true)
		if way.is_empty() or way[-1].distance_to(near) > 0.6 or Vector2(near.x - at.x, near.z - at.z).length() > 1.6 or absf(near.y - at.y) > 1.2:
			bad.append(String(marker.name))
	_check(bad.is_empty(), "all %d places can be walked to %s" % [places.size(), bad])


# ---------------------------------------------------------------- joining
func _join(count: int, pad: String, level := "normal") -> Array:
	for id: int in _net.people.keys():
		if id != 1:
			_net.people.erase(id)
	for id in range(2, count + 1):
		_net.people[id] = {"name": "Friend %d" % id, "look": {}}
	_net.people_changed.emit()
	await _seconds(0.3)
	while _night.board.level != level:
		_night.get_node("Pad_level").used.emit(1)
		await _seconds(0.1)
	_me.teleport(_night.global_transform * Vector3(0, 0.1, 1.4))
	await _seconds(0.1)
	for id in range(1, count + 1):
		_night.get_node(pad).used.emit(id)
	await _seconds(0.2)
	var ids: Array = range(1, count + 1)
	_check(_night.phase == &"countdown" and _night.members.size() == count, "%d joined at the board" % count)
	_night.left = 0.05
	await _seconds(0.5)
	_check(_night.phase == &"running", "the night runs")
	return ids


func _end() -> void:
	if _night.phase == &"running":
		_night.left = 0.05
		await _seconds(0.3)
	if _night.phase == &"results":
		_night.left = 0.05
	await _seconds(0.4)
	_check(_night.phase == &"open" and _night.members.is_empty(), "back to the board")
	_check(_house.doors().all(func(d: Node) -> bool: return d.enabled), "every door is free again")


func _quiet() -> void:
	if _night._mind:
		_night._mind._wait = 1e9
		_night._mind._call_in = 1e9


# ---------------------------------------------------------------- doing things as somebody
func _go(id: int, at: Vector3) -> void:
	if _all[id] == _me:
		_me.teleport(at + Vector3.UP * 0.05)
	else:
		_all[id].global_position = at + Vector3.UP * 0.05


func _beside(id: int, thing: Node3D) -> void:
	var at := thing.global_position
	var near := NavigationServer3D.map_get_closest_point(_night.get_world_3d().navigation_map, at + Vector3.DOWN * 0.6)
	if near.distance_to(at) > 3.0:
		_check(false, "%s is out of reach at %s" % [thing.name, _house.to_local(at).snapped(Vector3.ONE * 0.1)])
		near = at + Vector3(0.5, -0.5, 0)
	_go(id, near)
	await _seconds(0.05)


func _get_tool(id: int, tool: String, depth := 0) -> bool:
	if _night.members[id].tool == tool:
		return true
	var state: Dictionary = _night.board.tools[tool]
	if depth > 4:
		return false
	if state.by > 0:                          # a friend hands it on by dropping it
		_go(state.by, _house.altar().global_position + Vector3(1.0, -0.5, 0))
		await _seconds(0.05)
		_night._drop(state.by, _all[state.by].global_position)
		_night.share()
	if not await _open_way(id, state.box, _night.board.tools[tool].at, depth):
		return false
	await _beside(id, _night.get_node("Tool_" + tool))
	_night.take_tool(id, tool)
	await _seconds(0.05)
	return _night.members[id].tool == tool


## Opens the room and the chest that keep a place.
func _open_way(id: int, box: int, at: Vector3, depth: int) -> bool:
	for i in _night.board.doors.size():
		var lock: Dictionary = _night.board.doors[i]
		if lock.open or not _behind(lock.path, at):
			continue
		if not await _get_tool(id, lock.tool, depth + 1):
			return false
		await _beside(id, _night.get_node("Lock%d" % i))
		_night.open_lock(id, i)
		await _seconds(0.05)
	if box >= 0 and not _night.board.boxes[box].open:
		var lock: String = _night.board.boxes[box].lock
		if lock != "" and not await _get_tool(id, lock, depth + 1):
			return false
		await _beside(id, _night.get_node("Box%d" % box))
		_night.open_box(id, box)
		await _seconds(0.05)
	return box < 0 or _night.board.boxes[box].open


func _behind(door: String, at: Vector3) -> bool:
	for room: Dictionary in _house.rooms():
		if room.door == door:
			return _house.items().any(func(m: Marker3D) -> bool:
				return String(m.name) in room.behind and Vector2(at.x - m.global_position.x, at.z - m.global_position.z).length() < 0.3 and absf(at.y - m.global_position.y) < 1.0)
	return false


func _seekers() -> Array:
	return _night.seekers(["free"])


## The friends bring all five things home, taking turns.
func _front_way() -> bool:
	for i in 5:
		var team := _seekers()
		if team.is_empty():
			return false
		var id: int = team[i % team.size()]
		if _night.board.items[i].by > 0:
			id = _night.board.items[i].by
		elif _night.board.items[i].by == 0:
			if not await _open_way(id, _night.board.items[i].box, _night.board.items[i].at, 0):
				_check(false, "thing %d can be freed" % i)
				return false
			await _beside(id, _night.get_node("Item%d" % i))
			_night.take_item(id, i)
			await _seconds(0.05)
		if _night.board.items[i].by == id:
			await _beside(id, _night.get_node("Altar"))
			_night.use_altar(id)
			await _seconds(0.05)
	return _night.board.exit_open


func _back_way() -> bool:
	for tool: String in ["fuse", "pliers", "key"]:
		var id: int = _seekers().pick_random()
		if not await _get_tool(id, tool):
			return false
		await _beside(id, _night.get_node("Back_" + tool))
		_night.open_back(id, tool)
		await _seconds(0.05)
	return _night.board.back_open


# ---------------------------------------------------------------- nights with the computer ghost
func _house_night(count: int, back: bool) -> void:
	print("--- the house hunts, %d friends" % count)
	var level: String = ["normal", "calm", "nightmare"][count % 3]
	var ids := await _join(count, "Pad_hunt", level)
	_quiet()
	var lives: int = {1: 2, 2: 1}.get(count, 0)
	lives = maxi(lives + {"calm": 1, "normal": 0, "nightmare": -1}[level], 0)
	_check(_night.board.mode == "house" and ids.all(func(id: int) -> bool: return _night.members[id].lives == lives),
			"%s: %d extra chances each" % [level, lives])
	await _hide_and_breathe(ids[0])
	if count > 1:
		await _caught_and_freed(ids[count - 1], ids[0])
	var open: bool = await _back_way() if back else await _front_way()
	_check(open, "the %s way opens" % ("back" if back else "front"))
	var out: Vector3 = _night.board.back.at if back else _house.exits()[0].global_position
	for id: int in _night.seekers(["free", "hidden"]):
		_go(id, out)
		await _seconds(0.1)
	await _seconds(0.3)
	_check(_night.phase == &"results" and _night.board.winner == "seekers", "they walk out and win")
	await _end()


## Hides, keeps the breath, then fails it: the first is safe, the second is found.
func _hide_and_breathe(id: int) -> void:
	var mind: RefCounted = _night._mind
	await _beside(id, _night.get_node("Hide0"))
	_night.use_hide(id, 0)
	await _seconds(0.3)
	_check(_night.state_of(id) == "hidden", "hides")
	if id == 1:
		var found := false
		for turn: float in [0.0, 1.6, 3.1, 4.7]:          # whichever way one looks
			_me.yaw = turn
			await _seconds(0.3)
			found = _me.nearest != null and _me.nearest.name == "Hide0"
			if not found:
				break
		_check(found, "F comes out whichever way one looks")
	var front: Vector3 = _night.front_of(0)
	if id == 1:
		_night.use_hide(id, 0)
		await _seconds(0.3)
		_check(_me.view.first_person, "out of hiding, the night stays in first person")
		_night.use_hide(id, 0)
		await _seconds(0.3)
	mind.at = front
	mind._goal = front
	mind._wait = 0.0
	mind._call_in = 1e9
	_night._weak.rest = 0.0
	mind._to_search = [0] as Array[int]
	mind._next_search()
	await _seconds(3.0)
	_check(_night.state_of(id) == "hidden", "she opens the door and does not see a quiet hider")
	_check(mind._searched.get(0, 0.0) > 30.0, "and will not come back to that one soon")
	var again: Array = mind._places_near(front, 3)
	_check(0 not in again, "it is not searched twice in a row")
	mind._wait = 1e9
	var lives: int = _night.members[id].lives
	if id == 1:
		_night.gasp()
	else:
		_night._give_away(id, 4.0)
	await _seconds(0.2)
	mind.at = front
	mind._goal = front
	mind._wait = 0.0
	await _seconds(0.8)
	_check(_night.state_of(id) != "hidden" and (_night.members[id].lives == lives - 1 or _night.state_of(id) == "spirit"), "a gasp gives them away: caught")
	_check(_house.starts().all(func(s: Marker3D) -> bool: return s.global_position.distance_to(mind.at) > 10.0), "after a catch she is far from the start")
	mind._wait = 1e9
	if _night.state_of(id) == "spirit":
		var other: Array = _seekers()
		if not other.is_empty():
			await _beside(other[0], _night.get_node("Altar"))
			_night.use_altar(other[0])
			await _seconds(0.1)
	await _seconds(2.6)


func _caught_and_freed(victim: int, friend: int) -> void:
	for n in 4:
		if _night.state_of(victim) != "free":
			break
		var at: Vector3 = _house.patrols()[n].global_position
		_go(victim, at)
		await _seconds(0.1)
		var item := -1
		for i in 5:
			if _night.board.items[i].by == 0:
				_night.board.items[i].by = victim
				item = i
				break
		_night.catch(victim)
		await _seconds(0.1)
		if item >= 0:
			var lies: Vector3 = _night.board.items[item].at
			var floor_at := NavigationServer3D.map_get_closest_point(_night.get_world_3d().navigation_map, lies)
			_check(_night.board.items[item].by == 0 and floor_at.distance_to(lies) < 1.0, "what they carried lies on the floor in reach")
			_night.board.items[item].box = -1
	_check(_night.state_of(victim) == "spirit", "no chances left: a spirit")
	_go(friend, _night.get_node("Altar").global_position + Vector3(0.8, -0.6, 0))
	await _seconds(0.1)
	var before: int = _night.carried_by(friend)
	if before > 0:
		_night.use_altar(friend)
	_night.use_altar(friend)
	await _seconds(0.1)
	_check(_night.state_of(victim) == "free" or _night.members[victim].freed, "a friend calls them back with incense")


func _leaving_and_coming_late() -> void:
	print("--- leaving and coming late")
	var ids := await _join(4, "Pad_hunt")
	_quiet()
	_night.get_node("Pad_hunt").used.emit(5)
	_net.people[5] = {"name": "Late", "look": {}}
	_net.people_changed.emit()
	await _seconds(0.2)
	_night.get_node("Pad_hunt").used.emit(5)
	await _seconds(0.2)
	_check(not _night.members.has(5), "a late friend cannot slip into a running night")
	_night.board.items[0].box = -1
	_night.board.items[0].by = 4
	await _leave(4)
	_check(not _night.members.has(4) and _night.board.items[0].by == 0, "who leaves drops what they carried")
	await _leave(3)
	await _leave(2)
	_check(_night.phase == &"running", "the night goes on for the one who is left")
	_night.left = 0.05
	await _seconds(0.3)
	_check(_night.phase == &"results" and _night.board.winner == "ghost", "dawn: the ghost wins")
	await _end()
	await _sit_down()
	_night.ask_leave()
	await _seconds(0.5)
	_check(_night.can_quit and not _night.members.has(1) and _night.phase == &"running" \
			and _me.global_position.distance_to(_night.global_position) < 6.0, "giving up from the menu puts me at the gate")
	_check(_me.motion.pace == 1.0 and not _me.view.first_person and _me.view.camera.environment == null and _me.human.visible, "with the day and myself back")
	await _leave(2)
	await _seconds(0.3)
	_check(_night.phase == &"open" and _house.doors().all(func(d: Node) -> bool: return d.enabled), "everybody left: the board and the doors are free")


## A night may start for somebody who sits on a bench: they are stood up before they are moved.
func _sit_down() -> void:
	var benches := root.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n.has_method("camera_view") and n.has_method("leave"))
	if benches.is_empty():
		_check(false, "found a bench to sit on")
	else:
		var bench: Node3D = benches[0]
		_me.teleport(bench.global_position + Vector3(0.5, -0.3, 0))
		await _seconds(0.3)
		bench.use()
		await _seconds(0.5)
		_check(_me.seat == bench, "sits on a bench")
	await _join(2, "Pad_hunt")
	await _seconds(0.5)
	_check(_me.seat == null and _house.starts().any(func(s: Marker3D) -> bool: return s.global_position.distance_to(_me.global_position) < 1.5), "and is moved to the start from there")
	_quiet()


func _leave(id: int) -> void:
	_night.quit_member(id)
	if id != 1:
		_net.people.erase(id)
		_net.people_changed.emit()
	await _seconds(0.2)


# ---------------------------------------------------------------- nights with a friend as the ghost
func _friend_night(count: int, volunteer: bool) -> void:
	print("--- %s, %d friends" % ["a friend volunteers" if volunteer else "one of you is the ghost", count])
	var ids := await _join(count, "Pad_ghost" if volunteer else "Pad_friend")
	if count == 1:
		_check(_night.board.mode == "house" and _night._mind != null, "alone, the house hunts instead")
		_quiet()
		await _end()
		return
	var ghost: int = _night.ghost_player()
	_check(_night.board.mode == "friend" and ghost > 0 and _night._mind == null and _night.seekers().size() == count - 1, "one is the ghost")
	if volunteer:
		_check(ghost == ids[count - 1], "the last who asked for it is the ghost")
	var team := _seekers()
	await _beside(team[0], _night.get_node("Hide1"))
	_night.use_hide(team[0], 1)
	await _seconds(0.1)
	_go(ghost, _night.front_of(1))
	_all[ghost].yaw = _yaw_to(_night.front_of(1), _house.hides()[1].global_position)
	await _seconds(0.1)
	_check(_night._victim(_all[ghost]) == 0, "the ghost's hand does not feel a quiet hider")
	_night._give_away(team[0], 4.0)
	await _seconds(0.1)
	_check(_night._victim(_all[ghost]) == team[0], "but it finds one who gasped")
	_night.use_hide(team[0], 1)
	await _seconds(0.1)
	_check(_night.state_of(team[0]) == "free", "comes out")
	_go(ghost, _house.ghost_spawns()[0].global_position)
	var open: bool = await _back_way() if count == 4 else await _front_way()
	_check(open, "a way opens against a friend")
	var out: Vector3 = _night.board.back.at if count == 4 else _house.exits()[0].global_position
	if count == 6:                             # the other end: she takes them all
		for id: int in _night.seekers():
			for n in 8:
				if _night.state_of(id) == "free":
					_night.catch(id)
					await _seconds(0.05)
		_check(_night.board.winner == "ghost", "all caught: the ghost wins")
	else:
		for id: int in _night.seekers():
			_go(id, out)
			await _seconds(0.1)
		_check(_night.board.winner == "seekers", "the friends get out")
	await _end()


# ---------------------------------------------------------------- the haunt
## One friend who cannot be caught wanders the house, hides now and then and makes noise, while she does what she does.
func _haunt() -> void:
	print("--- the haunt")
	await _join(2, "Pad_hunt")
	var mind: RefCounted = _night._mind
	mind._wait = 0.0
	_night._moments._times.assign([20.0, 60.0])
	var map: RID = _night.get_world_3d().navigation_map
	var age := 0.0
	var move_in := 0.0
	var window := 0.0
	var from: Vector3 = mind.at
	var stuck := 0
	var through := 0
	var doorway := 0.0
	var worst_doorway := 0.0
	var unreasoned := 0
	var last_mood := PATROL
	var moods := {}
	var opened := {}                       # hiding place -> when she last looked
	var camped := 0
	var walked := 0.0
	var last: Vector3 = mind.at
	var told := []
	_night.told.connect(func(text: String, _s: float) -> void: told.append(text))
	while age < HAUNT:
		await physics_frame
		var delta := 1.0 / 60.0
		age += delta
		for id: int in [1, 2]:             # catches happen, and they go on
			_night.members[id].lives = 99
		move_in -= delta
		if move_in <= 0.0:
			move_in = _rng.randf_range(8.0, 20.0)
			for id: int in [1, 2]:
				if _night.state_of(id) == "hidden":
					_night.come_out(id)
			var spot: Vector3 = _house.patrols()[_rng.randi() % _house.patrols().size()].global_position
			_go(1, NavigationServer3D.map_get_closest_point(map, spot))
			_go(2, NavigationServer3D.map_get_closest_point(map, spot + Vector3(1.0, 0, 0)))
			if _rng.randf() < 0.35:
				_night.use_hide(2, _rng.randi() % _house.hides().size())
			if _rng.randf() < 0.6:
				_night.noise(_all[1].global_position, 17.0, 1)
		moods[mind.mood] = moods.get(mind.mood, 0.0) + delta
		if mind.mood == HUSH and last_mood != HUSH:
			# A hunt needs a reason: she sees the target, or has just heard it.
			var seen: bool = mind.notices(mind.target)
			var heard: bool = mind._heard.get(mind.target, 99.0) < 0.5
			unreasoned += int(not seen and not heard)
		last_mood = mind.mood
		for spot: int in mind._searched:
			if mind._searched[spot] > 44.9:
				camped += int(age - opened.get(spot, -100.0) < 44.0 and age - opened.get(spot, -100.0) > 1.0)
				opened[spot] = age
		for door: Node3D in _house.doors():
			var middle: Vector3 = _night.door_middle(door)
			if door.state == 0 and Vector2(middle.x - mind.at.x, middle.z - mind.at.z).length() < 0.25 and absf(middle.y - mind.at.y) < 1.5:
				through += 1
		if mind._in_doorway() and mind.at.distance_to(last) < 0.005:
			doorway += delta
			worst_doorway = maxf(worst_doorway, doorway)
		else:
			doorway = 0.0
		walked += mind.at.distance_to(last) if mind.at.distance_to(last) < 1.0 else 0.0
		last = mind.at
		window += delta
		if window >= 12.0:
			stuck += int(mind.at.distance_to(from) < 0.3 and walked < 1.0)
			window = 0.0
			walked = 0.0
			from = mind.at
	print("    moods (s): ", moods.keys().map(func(m: int) -> String: return "%s %d" % [["patrol", "look", "stalk", "hush", "chase", "search", "lose"][m], moods[m]]))
	_check(stuck == 0, "never stuck (%d still quarters of a minute)" % stuck)
	_check(through == 0, "never through a shut door (%d frames)" % through)
	_check(worst_doorway < 2.0, "never stands in a doorway (%.1f s at most)" % worst_doorway)
	_check(unreasoned == 0, "every hunt has a reason (%d without)" % unreasoned)
	_check(camped == 0, "no hiding place is camped (%d)" % camped)
	_check(moods.get(PATROL, 0.0) > 60.0 and moods.has(SEARCH) and moods.has(CHASE), "she walks, searches and hunts")
	_check(_night._moments.planned.is_empty(), "both frights of the night happened")
	await _end()


# ---------------------------------------------------------------- helpers
func _yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


func _seconds(s: float) -> void:
	for i in ceili(s * 60.0):
		await physics_frame
	for i in 2:                                  # the screen must have caught up too
		await process_frame


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)
