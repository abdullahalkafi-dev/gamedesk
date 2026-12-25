extends SceneTree
## The horror night at both houses: join, five things, exit, hiding, caught, freed, results, the three kinds of night.
## The made-up friends have no PC, so messages meant for them print "unknown peer ID" errors.
##
## godot --headless --path games/island -s tests/horror_test.gd                     (alone with made-up friends)
## godot --headless --path games/island -s tests/horror_test.gd -- host             (then, within 60 s, in a second window:)
## godot --headless --path games/island -s tests/horror_test.gd -- join             (a late joiner and a friend as ghost)

const PORT := 24631
const PATROL := 0                    # GhostMind moods and flags
const CHASE := 4
const CHASING := 2
const STILL := 8

var _failed := 0
var _main: Node
var _net: Node
var _me: Node3D
var _all: Dictionary
var _house: Node3D
var _night: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(11)
	var args := OS.get_cmdline_user_args()
	_main = load("res://core/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	root.get_node("Controls").without_mouse = true
	_net = root.get_node("Net")
	_all = load("res://player/player.gd").all
	if args.has("host"):
		await _as_host()
	elif args.has("join"):
		await _as_friend()
	else:
		await _alone()
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


# ---------------------------------------------------------------- one PC, with made-up friends
func _alone() -> void:
	_net.play_alone()
	for id in [2, 3]:
		_net.people[id] = {"name": "Friend %d" % id, "look": {}}
	_net.people_changed.emit()
	_me = load("res://player/player.gd").mine
	await _seconds(0.5)
	for id: String in ["school", "mansion"]:
		print("--- ", id)
		_house = _main.get_node("Island/Places").find_child(id.capitalize(), false, false)
		_night = _house.get_node("Night")
		await _a_full_night()
		await _hiding_and_caught()
		await _the_ghost()
		await _friend_as_ghost()


func _a_full_night() -> void:
	await _join_at("Pad_hunt")
	_check(_night.phase == &"countdown" and _night.members.has(1), "the board starts a countdown")
	_night.left = 0.05
	await _seconds(0.6)
	_check(_night.phase == &"running" and _night.board.items.size() == 5 and _night.board.batteries.size() == 3, "the night runs with 5 things and 3 batteries")
	_check(_at_a_start(), "the player stands at a start")
	_check(_me.view.first_person and _me.view.camera.environment != null and _night.get_child_count() > 0, "dark, in first person")
	_check(_night._mood.ghost != null and not _main.get_node("Island/Daylight").sun.visible, "the ghost is there and the sun is off")
	_night._mind._wait = 1e9

	await _press(KEY_L)
	_check(_night.torch_on and _night.torches.get(1, false), "the torch goes on")
	var before: float = _night.battery
	await _seconds(2.0)
	_check(_night.battery < before - 0.01, "the battery drains")
	_night.battery = 0.001
	await _seconds(0.3)
	_check(not _night.torch_on, "an empty torch goes out")
	var battery: Node3D = _night.get_node("Battery0")
	_check(await _reach(battery), "a battery can be picked up")
	battery.use()
	await _seconds(0.2)
	_check(_night.battery == 1.0 and not _night.board.batteries[0].there, "a new battery fills the torch")

	for i in 5:
		var item: Node3D = _night.get_node("Item%d" % i)
		var found: bool = await _reach(item)
		_check(found, "thing %d (%s) can be reached at %s" % [i, _night.board.items[i].id, _house.to_local(item.global_position).snapped(Vector3.ONE * 0.1)])
		if found:
			item.use()
		else:
			_night._on_item(1, i)
		await _seconds(0.1)
		_check(_night.board.items[i].by == 1, "thing %d is carried" % i)
	var altar: Node3D = _night.get_node("Altar")
	_check(await _reach(altar), "the altar can be used")
	altar.use()
	await _seconds(0.2)
	_check(_night.on_altar() == 5 and _night.board.exit_open, "five things home open the way out")
	_check(not _night.board.items.any(func(t: Dictionary) -> bool: return t.by != -1), "they lie on the altar")

	_me.teleport(_house.exits()[0].global_position + Vector3.UP * 0.1)
	await _seconds(0.5)
	_check(_night.phase == &"results" and _night.board.winner == "seekers", "walking out wins the night")
	_night.left = 0.05
	await _seconds(0.6)
	_check(_night.phase == &"open" and _night.members.is_empty() and _me.global_position.distance_to(_night.global_position) < 5.0, "back at the gate")
	_check(_me.view.camera.environment == null and not _me.view.first_person and _night._mood.ghost == null, "the day comes back")


func _hiding_and_caught() -> void:
	await _join_at("Pad_hunt")
	_night._on_pad(2, "Pad_hunt")
	_night.left = 0.05
	await _seconds(0.6)
	_check(_night.members.size() == 2 and _night.phase == &"running", "two friends play")
	var mind: RefCounted = _night._mind
	mind._wait = 1e9
	_all[2].global_position = _house.starts()[1].global_position

	var hide: Node3D = _night.get_node("Hide0")
	_check(await _reach(hide), "a hiding place can be used")
	hide.use()
	await _seconds(0.3)
	_check(_night.state_of(1) == "hidden" and not _me.motion.is_physics_processing() and _me.stance == &"crouch", "hidden, and held still")
	mind._wait = 0.0
	mind.at = _house.hides()[0].global_position + Vector3(0.8, 0, 0)
	mind._goal = mind.at
	await _seconds(0.5)
	_check(_night.state_of(1) == "hidden", "the ghost does not see into a hiding place")
	_check(_night.ghost_at.distance_to(_me.global_position) < 3.0 and _night._mood._loops.heartbeat.playing, "the ghost is close and the heart beats")
	mind._wait = 1e9
	hide.use()
	await _seconds(0.5)
	_check(_night.state_of(1) == "free" and _me.motion.is_physics_processing(), "came out again")
	_check(_me.global_position.distance_to(_house.hides()[0].global_position) < 2.5, "comes out beside the hiding place")

	await _reach(hide)
	hide.use()
	await _seconds(0.2)
	_night.gasp()
	await _seconds(0.2)
	_check(_night.gave_away(1), "a gasp gives the hider away")
	mind._wait = 0.0
	mind.at = _house.hides()[0].global_position + Vector3(0.8, 0, 0)
	mind._goal = mind.at
	await _seconds(1.0)
	_check(_night.state_of(1) == "spirit" and _me.motion.is_physics_processing(), "caught in the hiding place")
	mind._wait = 1e9
	await _seconds(1.2)
	_check(_night._mood._face == null, "the scare is over after a second")

	var altar: Node3D = _night.get_node("Altar")
	_all[2].global_position = altar.global_position + Vector3(0.8, -0.3, 0)
	_night._on_altar(2)
	await _seconds(0.3)
	_check(_night.state_of(1) == "free" and _night.members[1].freed, "incense brings a friend back")

	# The one who is caught while carrying drops the thing.
	_me.teleport(_night.get_node("Item0").global_position)
	await _seconds(0.2)
	_night._on_item(1, 0)
	var here: Vector3 = _me.global_position
	_night.catch(1)
	await _seconds(0.2)
	_check(_night.board.items[0].by == 0 and _night.board.items[0].at.distance_to(here) < 1.0, "a caught friend drops what they carry")
	_night._on_altar(2)
	await _seconds(0.2)
	_check(_night.state_of(1) == "spirit", "only once for each friend")
	await _press(KEY_L)
	_check(not _night._mood._flickers.is_empty(), "a spirit makes lamps stutter")
	_night.catch(2)
	await _seconds(0.3)
	_check(_night.phase == &"results" and _night.board.winner == "ghost", "everybody caught: the ghost wins")
	await _to_open()


func _the_ghost() -> void:
	await _join_at("Pad_hunt")
	_night.left = 0.05
	await _seconds(0.6)
	var mind: RefCounted = _night._mind
	_check(mind._wait > 20.0, "the ghost waits at the start")
	var spot: Vector3 = _house.patrols()[0].global_position
	mind.at = spot
	mind._goal = spot
	mind._wait = 0.0
	mind._call_in = 1e9
	_me.teleport(_house.starts()[0].global_position)
	var from: Vector3 = mind.at
	await _seconds(10.0)
	_check(mind.at.distance_to(from) > 3.0, "it walks (%.1f m in 10 s)" % mind.at.distance_to(from))
	var far: int = 0
	for point: Marker3D in _house.patrols():
		var route := NavigationServer3D.map_get_path(_night.get_world_3d().navigation_map, _house.ghost_spawns()[0].global_position, point.global_position, true)
		far += int(route.is_empty() or route[-1].distance_to(point.global_position) > 1.5)
	_check(far == 0, "every patrol point has a way (%d without)" % far)

	# A clear line: the player 6 m from the ghost on a straight piece of a route.
	var pair := _clear_line(6.0)
	_check(not pair.is_empty(), "found a clear line of sight")
	_me.teleport(pair[1], _yaw_to(pair[1], pair[0]))
	_me.pitch = -0.05
	mind.at = pair[0]
	mind._goal = pair[0]
	mind.yaw = _yaw_to(pair[0], pair[1])
	if _house.ghost_kind == "onryo":
		await _press(KEY_L)
		mind._wait = 0.0
		mind.mood = PATROL
		await _seconds(1.5)
		_check(mind.flags & STILL != 0 and mind.at.distance_to(pair[0]) < 0.3, "the onryo stands still while the torch is on her")
		var chased := false
		for i in 900:
			await physics_frame
			chased = chased or mind.mood == CHASE
			if _night.state_of(1) == "spirit":
				break
		_check(chased and _night.state_of(1) == "spirit", "then she comes and catches")
	else:
		mind._wait = 0.0
		mind.hear(_me.global_position, 17.0, 1)
		_check(mind.mood != CHASE, "one noise is only looked at")
		mind.hear(_me.global_position, 17.0, 1)
		var chased := false
		for i in 900:
			await physics_frame
			chased = chased or mind.mood == CHASE
			if _night.state_of(1) == "spirit":
				break
		_check(chased and _night.state_of(1) == "spirit", "two noises close by start a hunt that catches")
	await _seconds(0.3)
	await _to_open()

	if _house.ghost_kind == "nishi":
		await _join_at("Pad_hunt")
		_night.left = 0.05
		await _seconds(0.6)
		mind = _night._mind
		mind._wait = 1e9
		var heard := []
		_night.told.connect(func(text: String, _s: float) -> void: heard.append(text))
		_me.teleport(_house.patrols()[3].global_position)
		mind.lure(1)
		await _seconds(2.2)
		_check(heard.size() >= 2 and "calls" in heard[0], "she calls the name twice")
		_check(_night.state_of(1) == "free", "the call does no harm")
		_me.teleport(mind._lure)
		mind._wait = 0.0
		await _seconds(0.3)
		_check(_night.state_of(1) == "spirit", "who walks to the voice finds her")
		await _to_open()

	await _join_at("Pad_hunt")
	_night.left = 0.05
	await _seconds(0.4)
	_night._mind._wait = 1e9
	_night.left = 0.05
	await _seconds(0.4)
	_check(_night.phase == &"results" and _night.board.winner == "ghost", "out of time: the ghost wins")
	await _to_open()


func _friend_as_ghost() -> void:
	await _join_at("Pad_friend")
	_night._on_pad(2, "Pad_friend")
	_night._on_pad(3, "Pad_friend")
	_night.left = 0.05
	await _seconds(0.6)
	_check(_night.board.mode == "friend" and _night.ghost_player() > 0 and _night._mind == null, "one of the friends is the ghost")
	await _to_open()

	await _join_at("Pad_ghost")
	_night._on_pad(2, "Pad_hunt")
	_night.left = 0.05
	await _seconds(0.6)
	_check(_night.ghost_player() == 1, "who asks to be the ghost is the ghost")
	_check(_me.motion.pace < 1.0 and _me.view.camera.environment.ambient_light_energy > 0.5, "the ghost is slower and sees in the dark")
	var victim: Node3D = _all[2]
	var pair := _clear_line(1.4)
	_me.teleport(pair[0], _yaw_to(pair[0], pair[1]))
	victim.global_position = pair[1]
	var rings := []
	_night.ring_heard.connect(func(at: Vector3, _s: float) -> void: rings.append(at))
	_night.noise(pair[1], 12.0, 2)
	_check(rings.size() == 1, "the ghost sees sounds as rings")
	await _press(KEY_G)
	_check(_night.members[1].unseen and _me.motion.pace == 1.0 and _night.pauses.unseen > 15.0, "unseen for a while")
	_night._grab()
	_night._grab.rpc_id(1)
	await _seconds(0.1)
	_check(_night.state_of(2) == "free", "cannot catch while unseen")
	await _seconds(6.3)
	_check(not _night.members[1].unseen, "seen again")
	var door: Node3D = _house.doors()[0]
	_me.teleport(door.global_position + Vector3(0, -1.0, 1.0))
	await _press(KEY_1)
	_check(not door.enabled and door.state == 0, "a door slams and is held")
	_night._held[_night.nearest_door(_me.global_position, 12.0)] = 0.05
	await _seconds(0.3)
	_check(door.enabled, "and lets go again")
	await _press(KEY_2)
	_check(_night.pauses.call > 25.0, "the ghost can call a name")
	_me.teleport(pair[0], _yaw_to(pair[0], pair[1]))
	victim.global_position = pair[1]
	await _seconds(0.2)
	_night._grab.rpc_id(1)
	await _seconds(0.3)
	_check(_night.phase == &"results" and _night.board.winner == "ghost", "a click catches the last one")
	await _to_open()


# ---------------------------------------------------------------- two copies: the host
func _as_host() -> void:
	var peer := ENetMultiplayerPeer.new()
	peer.create_server(PORT, 8)
	root.multiplayer.multiplayer_peer = peer
	_net.people = {1: _net.me}
	_net.people_changed.emit()
	_net.joined.emit()
	_me = load("res://player/player.gd").mine
	_house = _main.get_node("Island/Places").find_child("School", false, false)
	_night = _house.get_node("Night")
	await _seconds(0.5)
	await _join_at("Pad_hunt")
	_night.left = 0.05
	await _seconds(0.6)
	_night._mind._wait = 1e9
	_night._on_item(1, 0)
	_me.teleport(_night.get_node("Item0").global_position)
	await _seconds(0.3)
	_night._on_item(1, 0)
	_night.shut_door(_house.doors()[0])
	_night._held[_house.doors()[0]] = 600.0
	_check(await _until(func() -> bool: return _net.people.size() == 2, 90.0), "a friend joined in the middle of the night")
	await _seconds(8.0)
	_night._finish("seekers")
	await _to_open()

	var friend: int = _net.people.keys().filter(func(id: int) -> bool: return id != 1)[0]
	_check(await _until(func() -> bool: return _night.members.has(friend), 30.0), "the friend joins the next night")
	await _join_at("Pad_friend")
	_night.left = 0.05
	await _seconds(1.0)
	_check(_night.ghost_player() == friend, "the friend is the ghost")
	var pair := _clear_line(1.4)
	_me.teleport(pair[1])
	_check(await _until(func() -> bool: return _night.members.has(friend) and _night.members[friend].unseen, 20.0), "the friend goes unseen")
	_check(await _until(func() -> bool: return not _house.doors().all(func(d: Node) -> bool: return d.enabled), 20.0), "the friend slams a door")
	_check(await _until(func() -> bool: return _night.phase == &"results", 40.0), "the friend catches me")
	_check(_night.board.winner == "ghost" and _night.state_of(1) == "spirit", "the ghost wins")
	await _until(func() -> bool: return _night.phase == &"open", 25.0)
	await _until(func() -> bool: return _net.people.size() == 1, 30.0)


# ---------------------------------------------------------------- two copies: the friend
func _as_friend() -> void:
	_net.join("127.0.0.1:%d" % PORT)
	_check(await _until(func() -> bool: return load("res://player/player.gd").mine != null, 30.0), "connected")
	_me = load("res://player/player.gd").mine
	_house = _main.get_node("Island/Places").find_child("School", false, false)
	_night = _house.get_node("Night")
	await _seconds(1.5)
	_check(_night.phase == &"running" and _night.left > 600.0 and _night.left < 900.0, "sees the night that runs (%.0f s left)" % _night.left)
	_check(_night.board.items.size() == 5 and _night.board.items[0].by == 1, "knows who carries what")
	_check(not _night.get_node("Item0").visible and _night.get_node("Item1").visible, "sees only the things that lie there")
	_check(not _house.doors()[0].enabled, "the held door is held here too")
	_check(not _night.members.has(_me.peer) and _me.view.camera.environment == null, "who is not playing keeps the day")
	_check(await _until(func() -> bool: return _night._mood.ghost != null and _night.ghost_at != Vector3.ZERO, 5.0), "sees where the ghost is")

	_check(await _until(func() -> bool: return _night.phase == &"open", 40.0), "the night ends here too")
	_check(_house.doors()[0].enabled, "the door is free again")
	await _join_at("Pad_ghost")
	_check(await _until(func() -> bool: return _night.phase == &"running", 30.0), "the next night starts")
	await _seconds(1.5)
	_check(_night.is_ghost(_me.peer) and _me.motion.pace < 1.0, "I am the ghost")
	var rings := []
	_night.ring_heard.connect(func(at: Vector3, _s: float) -> void: rings.append(at))
	_night.use_power("unseen")
	await _seconds(2.0)
	_night.use_power("door")
	await _seconds(1.0)
	_night.use_power("call")
	await _seconds(6.0)
	var host: Node3D = _all[1]
	_check(_night.state_of(1) == "free" and host.global_position.distance_to(_house.global_position) < 60.0, "sees the other in the house")
	var beside := Vector3.ZERO
	for turn in 8:                       # not on the far side of a wall
		var offset := Vector3(0.9, 0.0, 0.0).rotated(Vector3.UP, turn * TAU / 8.0)
		if _night.sees(host.global_position + offset, host.global_position):
			beside = host.global_position + offset
	_me.teleport(beside + Vector3.UP * 0.05)
	await _seconds(1.0)
	_night._grab.rpc_id(1)
	_check(await _until(func() -> bool: return _night.phase == &"results", 10.0), "caught: the night is over")
	await _until(func() -> bool: return _night.phase == &"open", 25.0)
	_check(_me.view.camera.environment == null and _me.motion.pace == 1.0, "back to normal")


# ---------------------------------------------------------------- helpers
func _join_at(pad: String) -> void:
	var board: Node3D = _night.get_node(pad)
	_check(await _reach(board), "%s can be used" % pad)
	board.use()
	await _seconds(0.3)


func _to_open() -> void:
	if _night.phase == &"running":
		_night._finish("ghost")
		await _seconds(0.2)
	if _night.phase != &"open":
		_night.left = 0.05
	await _seconds(0.6)


## Stands near a thing, looks at it and says whether F would use it.
func _reach(thing: Node3D) -> bool:
	var map: RID = _night.get_world_3d().navigation_map
	var target := thing.global_position
	for turn in 9:
		var offset := Vector3.ZERO if turn == 8 else Vector3(0.9, 0, 0).rotated(Vector3.UP, turn * TAU / 8.0)
		var stand := NavigationServer3D.map_get_closest_point(map, target + Vector3.DOWN * 0.6 + offset)
		if thing.name.begins_with("Pad"):
			stand = _night.to_global(Vector3(thing.position.x, 0.05, 1.3))
		if Vector2(stand.x - target.x, stand.z - target.z).length() > 2.0 or absf(stand.y - target.y) > 2.0:
			continue
		_me.teleport(stand + Vector3.UP * 0.05, _yaw_to(stand, target))
		var eye := stand + Vector3.UP * 1.65
		_me.pitch = atan2(target.y - eye.y, maxf(Vector2(target.x - eye.x, target.z - eye.z).length(), 0.1))
		await _seconds(0.35)
		if _me.nearest == thing:
			return true
	return false


## Two points on the floor `apart` metres from each other with nothing between them.
func _clear_line(apart: float) -> Array:
	var map: RID = _night.get_world_3d().navigation_map
	for marker: Marker3D in _house.patrols():
		var a := NavigationServer3D.map_get_closest_point(map, marker.global_position)
		for turn in 16:
			var want := a + Vector3(apart, 0, 0).rotated(Vector3.UP, turn * TAU / 16.0)
			var b := NavigationServer3D.map_get_closest_point(map, want)
			if Vector2(b.x - want.x, b.z - want.z).length() < 0.3 and absf(b.y - a.y) < 0.4 and _night.sees(a, b) and _night.sees(b, a):
				return [a + Vector3.DOWN * 0.2, b]
	return []


func _yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


func _press(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		Input.parse_input_event(e)
		await _seconds(0.1)


func _until(done: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not done.call():
		if Time.get_ticks_msec() > end:
			return false
		await physics_frame
	return true


func _seconds(s: float) -> void:
	for i in ceili(s * Engine.physics_ticks_per_second):
		await physics_frame


func _at_a_start() -> bool:
	return _house.starts().any(func(s: Marker3D) -> bool: return s.global_position.distance_to(_me.global_position) < 1.0)


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)
