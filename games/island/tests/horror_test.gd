extends SceneTree
## The horror night at both houses: locks and tools, both ways out, hiding, caught, lives, the ghost's weaknesses,
## a friend as ghost, and the night generator. The made-up friends have no PC, so messages meant for them print
## "unknown peer ID" errors. The parts run side by side, each about a minute:
##
## godot --headless --path games/island -s tests/horror_test.gd -- part=front      (also back, hide, ghost, weak, friend, review)
##   add house=school or house=mansion for one house only; without a part everything runs one after the other
## godot --headless --path games/island -s tests/horror_test.gd -- part=host       (then, within 60 s, beside it:)
## godot --headless --path games/island -s tests/horror_test.gd -- part=join       (a late joiner and a friend as ghost)
## godot --headless --path games/island -s tests/horror_test.gd -- part=server     (then, beside it:)
## godot --headless --path games/island -s tests/horror_test.gd -- part=guest      (a server without its own player)

const PORT := 24631
const SERVER_PORT := 24632
const PARTS: Array[String] = ["front", "back", "hide", "ghost", "weak", "friend", "review"]
const PATROL := 0                    # GhostMind moods
const CHASE := 4
const STILL := 8                     # GhostWeakness flags
const SLOWED := 16
const STUNNED := 32
const WEAK := 128

var _failed := 0
var _main: Node
var _net: Node
var _me: Node3D
var _all: Dictionary
var _house: Node3D
var _night: Node3D
var _rules: GDScript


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
	_rules = load("res://activities/horror_rules.gd")
	_all = load("res://player/player.gd").all
	var part := _arg(args, "part")
	match part:
		"host":
			await _as_host()
		"join":
			await _as_friend()
		"server":
			await _as_server()
		"guest":
			await _as_guest()
		_:
			await _alone(PARTS if part == "" else [part], _arg(args, "house"))
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _arg(args: PackedStringArray, key: String) -> String:
	for arg in args:
		if arg.begins_with(key + "="):
			return arg.get_slice("=", 1)
	return ""


# ---------------------------------------------------------------- one PC, with made-up friends
func _alone(parts: Array, only: String) -> void:
	_net.play_alone()
	for id in [2, 3]:
		_net.people[id] = {"name": "Friend %d" % id, "look": {}}
	_net.people_changed.emit()
	_me = load("res://player/player.gd").mine
	await _seconds(0.5)
	var run := {"front": _the_front_way, "back": _the_back_way, "hide": _hiding_and_lives, "ghost": _the_ghost,
			"weak": _weaknesses, "friend": _friend_as_ghost, "review": _review_faults}
	for id: String in ["school", "mansion"] if only == "" else [only]:
		_house = _main.get_node("Island/Places").find_child(id.capitalize(), false, false)
		_night = _house.get_node("Night")
		for part: String in parts:
			var began := Time.get_ticks_msec()
			print("--- ", id, " ", part)
			if part == "front":
				_two_hundred_nights()
			await run[part].call()
			print("--- took %d s" % ((Time.get_ticks_msec() - began) / 1000))


## Every night the generator makes can be solved, and no tool lies behind its own lock.
func _two_hundred_nights() -> void:
	var places: Array = _house.items().map(func(m: Marker3D) -> String: return String(m.name))
	var rng := RandomNumberGenerator.new()
	var bad := 0
	var locked_things := 0
	for n in 200:
		rng.seed = n
		var night: Dictionary = _rules.plan(places, _house.rooms(), _house.exits().size() - 1, rng)
		var tools: Array = _rules.reachable_tools(night)
		var used := {}
		for place: String in night.tools.values() + night.things + night.batteries + night.salt:
			used[place] = used.get(place, 0) + 1
		var ok: bool = tools.size() == 4 and night.locks.size() == 3 and night.things.size() == 5 \
				and night.things.all(func(p: String) -> bool: return _rules.can_reach(night, p, tools)) \
				and used.values().all(func(c: int) -> bool: return c == 1) and not used.has(null) and not used.has("")
		bad += int(not ok)
		locked_things += night.things.filter(func(p: String) -> bool: return not _rules.can_reach(night, p, [])).size()
	_check(bad == 0, "200 random nights can all be solved (%d cannot)" % bad)
	_check(locked_things > 100 and locked_things <= 400, "%.1f of 5 things lie behind a lock" % (locked_things / 200.0))


func _the_front_way() -> void:
	await _join_at("Pad_help")
	_check(_night._hud._help_page.visible, "the board explains the game")
	await _press_thing("Pad_help")
	await _press_thing("Pad_help")
	_check(not _night._hud._help_page.visible, "and closes the page again")
	await _start_night()
	_check(_night.board.items.size() == 5 and _night.board.batteries.size() == 3 and _night.board.salt.size() == 4 and _night.board.tools.size() == 4, "5 things, 3 batteries, 4 handfuls, 4 tools")
	_check(_night.board.doors.size() + _night.board.boxes.filter(func(b: Dictionary) -> bool: return b.lock != "").size() == 3, "three locks")
	_check(_at_a_start() and _night.members[1].lives == 2, "alone: at a start, with 3 chances")
	_check(_me.view.first_person and _me.view.camera.environment != null and _night._mood.ghost != null, "dark, in first person, with a ghost")
	_night._mind._wait = 1e9

	await _press(KEY_L)
	_check(_night.torch_on and _night.torches.get(1, false), "the torch goes on")
	var before: float = _night.battery
	await _seconds(2.0)
	_check(_night.battery < before - 0.01, "the battery drains")
	_night.battery = 0.001
	await _seconds(0.3)
	_check(not _night.torch_on, "an empty torch goes out")
	_check(await _reach(_night.get_node("Battery0")), "a battery can be picked up")
	_night.get_node("Battery0").use()
	await _seconds(0.2)
	_check(_night.battery == 1.0 and not _night.board.batteries[0].there, "a new battery fills the torch")

	var door_locks: Array = _night.board.doors
	if not door_locks.is_empty():
		var lock: Node3D = _night.get_node("Lock0")
		_check(await _reach(lock), "a shut door can be tried")
		lock.use()
		await _seconds(0.2)
		_check(not _night.board.doors[0].open and not _house.get_node(door_locks[0].path).enabled, "without the tool it stays shut")
	await _open_all_locks()
	_check(_night.board.doors.all(func(d: Dictionary) -> bool: return d.open), "every door is opened with its tool")

	# One tool in the hands: the other stays behind, and it can be dropped.
	await _get_tool("crowbar")
	await _get_tool("key")
	_check(_night.members[1].tool == "key" and _night.board.tools.crowbar.by == 0, "one tool in the hands")
	await _press(KEY_R)
	_check(_night.members[1].tool == "" and _night.board.tools.key.by == 0, "R drops it")

	for i in 5:
		var item: Node3D = _night.get_node("Item%d" % i)
		var box: int = _night.board.items[i].box
		if box >= 0 and not _night.board.boxes[box].open:
			await _open_box(box)
		var found: bool = await _reach(item)
		_check(found, "thing %d (%s) can be reached at %s" % [i, _night.board.items[i].id, _house.to_local(item.global_position).snapped(Vector3.ONE * 0.1)])
		if found:
			item.use()
		else:
			_night.take_item(1, i)
		await _seconds(0.15)
		_check(_night.board.items[i].by == 1, "thing %d is carried" % i)
	var altar: Node3D = _night.get_node("Altar")
	_check(await _reach(altar), "the altar can be used")
	altar.use()
	await _seconds(0.2)
	_check(_night.on_altar() == 5 and _night.board.exit_open, "five things home open the front way")
	_me.teleport(_house.exits()[0].global_position + Vector3.UP * 0.1)
	await _seconds(0.5)
	_check(_night.phase == &"results" and _night.board.winner == "seekers", "walking out wins the night")
	_check(_night.board.score.values().any(func(s: Dictionary) -> bool: return s.escaped >= 1), "the evening's score counts it")
	await _to_open()
	_check(_night.phase == &"open" and _night.members.is_empty() and _me.global_position.distance_to(_night.global_position) < 5.0, "back at the gate")
	_check(_me.view.camera.environment == null and not _me.view.first_person and _night._mood.ghost == null, "the day comes back")


func _the_back_way() -> void:
	await _start_night()
	_night._mind._wait = 1e9
	await _open_all_locks()
	var exit_at: Vector3 = _night.board.back.at
	for tool: String in ["fuse", "pliers", "key"]:
		await _get_tool(tool)
		var part: Node3D = _night.get_node("Back_" + tool)
		var found: bool = await _reach(part)
		_check(found, "the %s part of the back gate can be reached" % tool)
		if found:
			part.use()
		else:
			_night.open_back(1, tool)
		await _seconds(0.2)
		_check(_night.board.back.done[tool], "the %s does its part" % tool)
	_check(_night.board.back_open and not _night.board.exit_open, "the back way is open without any lost thing")
	_me.teleport(exit_at + Vector3.UP * 0.1)
	await _seconds(0.5)
	_check(_night.phase == &"results" and _night.board.winner == "seekers", "the back way wins too")
	await _to_open()


func _hiding_and_lives() -> void:
	await _join_at("Pad_hunt")
	_night._on_pad(2, "Pad_hunt")
	_night.left = 0.05
	await _seconds(0.6)
	_check(_night.members.size() == 2 and _night.members[1].lives == 1, "two friends: one more chance each")
	var mind: RefCounted = _night._mind
	mind._wait = 1e9
	_all[2].global_position = _house.starts()[1].global_position

	var hide: Node3D = _night.get_node("Hide0")
	_check(await _reach(hide), "a hiding place can be used")
	hide.use()
	await _seconds(0.3)
	_check(_night.state_of(1) == "hidden" and not _me.motion.is_physics_processing() and _me.stance == &"crouch", "hidden, and held still")
	await _ghost_at_hide()
	_check(_night.state_of(1) == "hidden", "the ghost does not see into a hiding place")
	_check(_night._mood._loops.heart.playing and _night._mood._loops.scared_breath.playing, "the heart beats and the breath shakes")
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
	await _ghost_at_hide()
	_check(_night.state_of(1) == "free" and _night.members[1].lives == 0 and _at_a_start(), "the first catch: awake at the start again")
	_check(not _night.ghost_can_catch(), "she must rest after a catch")
	mind._wait = 1e9
	await _seconds(1.2)
	_check(_night._mood._face == null, "the scare is over after a second")

	_night.board.items[0].box = -1
	_me.teleport(_night.board.items[0].at + Vector3(0.6, 0, 0))
	await _seconds(0.2)
	_night.take_item(1, 0)
	var here: Vector3 = _me.global_position
	_night.catch(1)
	await _seconds(0.2)
	_check(_night.state_of(1) == "spirit" and _night.board.items[0].by == 0 and _night.board.items[0].at.distance_to(here) < 1.0, "the second catch: a spirit, and the thing lies there")
	var altar: Node3D = _night.get_node("Altar")
	_all[2].global_position = altar.global_position + Vector3(0.8, -0.3, 0)
	_night.use_altar(2)
	await _seconds(0.3)
	_check(_night.state_of(1) == "free" and _night.members[1].freed, "incense brings a friend back")
	_night.catch(1)
	await _seconds(0.2)
	_night.use_altar(2)
	await _seconds(0.2)
	_check(_night.state_of(1) == "spirit", "only once for each friend")
	await _press(KEY_L)
	_check(not _night._mood._flickers.is_empty(), "a spirit makes lamps stutter")
	_night.members[2].lives = 0
	_night.catch(2)
	await _seconds(0.3)
	_check(_night.phase == &"results" and _night.board.winner == "ghost", "everybody caught: the ghost wins")
	await _to_open()


func _ghost_at_hide() -> void:
	var mind: RefCounted = _night._mind
	_night._weak.rest = 0.0
	mind._wait = 0.0
	mind.at = _house.hides()[0].global_position + Vector3(0.8, 0, 0)
	mind._goal = mind.at
	await _seconds(0.8)


func _the_ghost() -> void:
	await _start_night()
	var mind: RefCounted = _night._mind
	_check(mind._wait > 20.0, "the ghost waits at the start")
	var spot: Vector3 = _house.patrols()[0].global_position
	mind.at = spot
	mind._goal = spot
	mind._wait = 0.0
	mind._call_in = 1e9
	_me.teleport(_house.starts()[0].global_position)
	var last: Vector3 = mind.at
	var way := 0.0        # she may stop to listen or turn back, so the way counts, not the place
	for i in 100:
		await _seconds(0.1)
		way += last.distance_to(mind.at)
		last = mind.at
	_check(way > 3.0, "it walks (%.1f m in 10 s)" % way)
	var far: int = 0
	for point: Marker3D in _house.patrols():
		var route := NavigationServer3D.map_get_path(_night.get_world_3d().navigation_map, _house.ghost_spawns()[0].global_position, point.global_position, true)
		far += int(route.is_empty() or route[-1].distance_to(point.global_position) > 1.5)
	_check(far == 0, "every patrol point has a way (%d without)" % far)

	var pair := _clear_line(6.0)
	_check(not pair.is_empty(), "found a clear line of sight")
	_me.teleport(pair[1], _yaw_to(pair[1], pair[0]))
	mind.at = pair[0]
	mind._goal = pair[0]
	mind.yaw = _yaw_to(pair[0], pair[1])
	mind._wait = 0.0
	mind.mood = PATROL
	if _house.ghost_kind != "onryo":
		mind.hear(_me.global_position, 17.0, 1)
		_check(mind.mood != CHASE, "one noise is only looked at")
		mind.hear(_me.global_position, 17.0, 1)
	var chased := false
	for i in 1800:
		await physics_frame
		chased = chased or mind.mood == CHASE
		if _night.members[1].lives < 2:
			break
	_check(chased and _night.members[1].lives == 1, "a hunt that catches")
	_check(mind.faster > 0.0, "alone, she gets faster")
	await _to_open()

	if _house.ghost_kind == "nishi":
		await _start_night()
		mind = _night._mind
		mind._wait = 1e9
		var heard := []
		_night.told.connect(func(text: String, _s: float) -> void: heard.append(text))
		_me.teleport(_house.patrols()[3].global_position)
		mind.lure(1)
		await _seconds(2.2)
		_check(heard.size() >= 2 and "calls" in heard[0], "she calls the name twice")
		_check(_night.members[1].lives == 2, "the call does no harm")
		_me.teleport(mind._lure)
		mind._wait = 0.0
		await _seconds(0.3)
		_check(_night.members[1].lives == 1, "who walks to the voice finds her")
		await _to_open()

	await _start_night()
	_night._mind._wait = 1e9
	_night.left = 0.05
	await _seconds(0.4)
	_check(_night.phase == &"results" and _night.board.winner == "ghost", "out of time: the ghost wins")
	await _to_open()


func _weaknesses() -> void:
	await _join_at("Pad_hunt")
	_night._on_pad(2, "Pad_hunt")
	_night.left = 0.05
	await _seconds(0.6)
	var mind: RefCounted = _night._mind
	mind._wait = 1e9
	mind._call_in = 1e9
	var pair := _clear_line(3.0)
	mind.at = pair[0]
	mind.yaw = _yaw_to(pair[0], pair[1])
	_me.teleport(pair[1], _yaw_to(pair[1], pair[0]))
	_me.pitch = -0.1
	_all[2].global_position = pair[1] + Vector3(0.1, 0, 0.1)
	_all[2].yaw = _yaw_to(pair[1], pair[0])
	_all[2].pitch = -0.1
	await _press(KEY_L)
	await _seconds(0.3)
	_check(_night.ghost_flags & SLOWED != 0 and is_equal_approx(_night.ghost_pace, 0.5), "one torch slows her")
	_check(_night.focusing, "and drains the battery fast")
	_night.torches[2] = true
	await _seconds(0.3)
	_check(_night.ghost_flags & STILL != 0 and _night.ghost_pace == 0.0 and not _night.ghost_can_catch(), "two torches stop her")
	await _seconds(3.2)
	_check(_night.ghost_flags & (STILL | SLOWED) == 0 and _night.ghost_pace > 0.9, "after 3 s the light does nothing for a while")
	await _press(KEY_L)
	_night.torches[2] = false

	_check(await _reach(_night.get_node("Salt0")), "salt or nails can be picked up")
	_night.get_node("Salt0").use()
	await _seconds(0.2)
	_me.teleport(_night.board.salt[1].at + Vector3(0.6, 0, 0))
	await _seconds(0.2)
	_night.take_salt(1, 1)
	_check(_night.members[1].salt == 2, "two handfuls can be carried")
	mind.at = pair[0]
	mind.mood = CHASE
	_night.ghost_at = pair[0]
	_night.ghost_flags = 1
	_me.teleport(pair[1], _yaw_to(pair[1], pair[0]))
	await _seconds(0.1)
	_night._throw.rpc_id(1)
	await _seconds(0.2)
	_check(_night.ghost_flags & STUNNED != 0 and mind.mood != CHASE and _night.members[1].salt == 1, "thrown at her: stunned, and the hunt is over")
	var door: Node3D = _house.doors().filter(func(d: Node) -> bool: return d.enabled)[0]
	mind.at = door.global_position + Vector3(30, 0, 0)
	await _seconds(0.1)
	var front: Vector3 = door.global_position + door.global_basis.z * 1.2
	_me.teleport(front, _yaw_to(front, door.global_position))
	await _seconds(0.1)
	_night._throw.rpc_id(1)
	await _seconds(0.2)
	_check(_night.board.wards.size() == 1 and _night.warded(_night.board.wards[0]) and _night.members[1].salt == 0, "thrown at a doorway: she cannot pass")

	_check(await _reach(_night.get_node("Bell")), "the prayer bell can be rung")
	mind.at = _house.patrols()[0].global_position
	_night.get_node("Bell").use()
	await _seconds(0.3)
	var spawns: Array = _house.ghost_spawns()
	_check(spawns.any(func(s: Marker3D) -> bool: return s.global_position.distance_to(mind.at) < 0.5) and not _night.ghost_can_catch(), "it throws her back to her start to rest")
	mind.at = _house.patrols()[0].global_position
	_night.get_node("Bell").use()
	await _seconds(0.2)
	_check(mind.at.distance_to(_house.patrols()[0].global_position) < 0.5, "only once in 90 s")

	_night._weak.rest = 0.0
	_night._weak.stun = 0.0
	mind.at = _house.altar().global_position
	mind._wait = 1e9
	await _seconds(12.6)
	_check(_night.ghost_flags & WEAK != 0 and not _night.ghost_can_catch(), "too long at the altar makes her weak")
	for spot: Marker3D in _house.patrols():
		if _night.holy_distance(spot.global_position) > 16.0:
			mind.at = spot.global_position
			break
	await _seconds(0.3)
	_check(_night.ghost_flags & WEAK == 0 and _night.ghost_can_catch(), "away from holy ground she is strong again")
	await _to_open()


func _friend_as_ghost() -> void:
	await _join_at("Pad_friend")
	_night._on_pad(2, "Pad_friend")
	_night._on_pad(3, "Pad_friend")
	_night.left = 0.05
	await _seconds(0.6)
	var first: int = _night.ghost_player()
	var who: String = _night.members.get(first, {}).get("name", "")
	_check(_night.board.mode == "friend" and first > 0 and _night._mind == null, "one of the friends is the ghost")
	await _to_open()
	await _join_at("Pad_friend")
	_night._on_pad(2, "Pad_friend")
	_night._on_pad(3, "Pad_friend")
	_night.left = 0.05
	await _seconds(0.6)
	_check(_night.members[_night.ghost_player()].name != who, "the next night somebody else")
	await _to_open()

	await _join_at("Pad_ghost")
	_night._on_pad(2, "Pad_hunt")
	_night.left = 0.05
	await _seconds(0.6)
	_check(_night.ghost_player() == 1, "who asks to be the ghost is the ghost")
	_check(_night.blind_left() > 20.0 and _me.motion.pace == 0.0 and _night._hud._blind.visible, "blind and still at first")
	_check(not load("res://activities/activity.gd").knows_place(2), "no friend on the ghost's map")
	_night.left -= 26.0
	var lives: int = _night.members[2].lives
	_check(_night.board.length == _night._friend_rules()[3] * 60.0 and lives == _night._friend_rules()[4], "dawn and chances as the friend ghost's table says")
	await _seconds(0.3)
	_check(_me.motion.pace > 0.6 and _me.motion.pace < 0.8 and _me.view.camera.environment.ambient_light_energy > 0.5, "then slower than the friend, and sees in the dark")
	var victim: Node3D = _all[2]
	var pair := _clear_line(1.4)
	_me.teleport(pair[0], _yaw_to(pair[0], pair[1]))
	victim.global_position = pair[1]
	var rings := []
	_night.ring_heard.connect(func(at: Vector3, _s: float) -> void: rings.append(at))
	_night.noise(pair[1], 12.0, 2)
	_night.noise(pair[1], 1.6, 2)
	_check(rings.size() == 1, "noises show as rings, crouched steps do not")
	await _press(KEY_G)
	_check(_night.members[1].unseen and _night.pauses.unseen > 25.0, "unseen for a while, longer pause against one friend")
	_night._grab.rpc_id(1)
	await _seconds(0.1)
	_check(_night.members[2].lives == lives, "cannot catch while unseen")
	await _seconds(6.3)
	_check(not _night.members[1].unseen, "seen again")
	var door: Node3D = _house.doors().filter(func(d: Node) -> bool: return d.enabled)[0]
	_me.teleport(door.global_position + Vector3(0, -1.0, 1.0))
	await _press(KEY_1)
	_check(not door.enabled and door.state == 0, "a door slams and is held")
	_night._held[_night.nearest_door(_me.global_position, 12.0)] = 0.05
	await _seconds(0.3)
	_check(door.enabled, "and lets go again")
	await _press(KEY_2)
	_check(_night.pauses.call > 25.0, "the ghost can call a name")

	_me.teleport(pair[0], _yaw_to(pair[1], pair[0]))
	victim.global_position = pair[1]
	await _seconds(0.2)
	_button(true)
	await _seconds(0.2)
	_button(false)
	await _seconds(0.1)
	_check(_night.grab_wait > 1.0, "a grab at nothing costs time")
	await _seconds(2.0)
	_me.teleport(pair[0], _yaw_to(pair[0], pair[1]))
	await _seconds(0.2)
	_button(true)
	await _seconds(0.3)
	_check(_night.members[2].lives == lives and _night.grab > 0.1, "the hand takes a moment")
	await _seconds(0.6)
	_button(false)
	await _seconds(0.3)
	_check(_night.members[2].lives == lives - 1, "held long enough it catches")
	_all[2].global_position = _night.get_node("Bell").global_position + Vector3(0.8, -1.0, 0)
	_night.ring_bell(2)
	await _seconds(0.3)
	_check(_night.ringer == 2 and not _night.ghost_can_catch() and _me.motion.pace == 0.0, "the bell throws the friend ghost back too")
	_night.members[2].lives = 0
	_night.catch(2)
	await _seconds(0.3)
	_check(_night.phase == &"results" and _night.board.winner == "ghost", "the last one caught: the ghost wins")
	await _to_open()
	_check(_me.motion.pace == 1.0, "back to the usual pace")


## Faults found by reading the rules: salt thrown twice, a host who leaves, the friend ghost's waiting times, an
## empty torch, the view before the night, what a catch says, and who won.
func _review_faults() -> void:
	_me.view.set_first_person(true)
	await _start_night()
	_night._mind._wait = 1e9
	_night._mind._call_in = 1e9
	var door: Node3D = _house.doors().filter(func(d: Node) -> bool: return d.enabled)[0]
	var middle: Vector3 = _night.door_middle(door)
	var front: Vector3 = middle + door.global_basis.z * 1.2 + Vector3.DOWN
	_night.members[1].salt = 2
	for n in 2:
		_me.teleport(front, _yaw_to(front, middle))
		await _seconds(0.2)
		_night._throw.rpc_id(1)
		await _seconds(0.2)
	_check(_night.board.wards.size() == 1 and _night.members[1].salt == 0, "two throws at one doorway make one line of salt")
	for at: Vector3 in _night._wards:
		_night._wards[at] = 0.05
	await _seconds(0.3)
	_check(_night.board.wards.is_empty(), "and it goes again")

	var told := []
	var listen := func(_title: String, why: String, then: String) -> void: told.append(why + " " + then)
	_night.died.connect(listen)
	for n in 2:
		_night._weak.rest = 0.0
		_night.catch(1)
		await _seconds(0.2)
	_night.died.disconnect(listen)
	_check(told.any(func(t: String) -> bool: return "2 lives left" in t) and told.any(func(t: String) -> bool: return "last life" in t), "a catch says rightly how many lives are left")

	_night._charge[1] = 0.0
	_night._ask_torch.rpc_id(1, true)
	await _seconds(0.3)
	_check(not _night.torches.get(1, false), "an empty torch stays dark whatever the screen asks")
	_night._finish("seekers")
	await _seconds(0.3)
	_check(_night.won(1), "who got out has won")
	await _to_open()
	_check(_me.view.first_person, "the view from before the night is given back")
	_me.view.set_first_person(false)

	await _start_night()
	_night.members[1].role = "ghost"
	_night.share()
	await _seconds(0.3)
	var things: Array = [_night.get_node("Box0"), _night.get_node("Altar"), _night.get_node("Bell")]
	_check(things.all(func(t: Node) -> bool: return t.enabled and not t.offered and t.collision_layer == 0),
			"the host as the ghost: chests and the altar are hidden from her and still open to the friends")
	_night.members[1].role = "seeker"
	_night.share()
	_check(_night.board.doors.size() > 0, "a night with locked rooms")
	_night._forget_all()
	await _seconds(0.3)
	_check(_house.doors().all(func(d: Node) -> bool: return d.enabled), "the host leaving unlocks every door")

	await _join_at("Pad_ghost")
	_night._on_pad(2, "Pad_hunt")
	_night.left = 0.05
	await _seconds(0.6)
	door = _house.doors().filter(func(d: Node) -> bool: return d.enabled)[0]
	_me.teleport(_night.door_middle(door) + Vector3(0, -1.0, 1.0))
	_night._power.rpc_id(1, "door")
	await _seconds(0.2)
	_check(_night._held.is_empty(), "no powers while blind")
	_night.left -= 26.0
	_night._power.rpc_id(1, "door")
	_night._power.rpc_id(1, "door")
	await _seconds(0.2)
	_check(_night._held.size() == 1 and _night._rested.door > 10.0, "a power asked for twice works once")
	var lives: int = _night.members[2].lives
	var pair := _clear_line(1.4)
	_me.teleport(pair[0], _yaw_to(pair[0], pair[1]))
	_all[2].global_position = pair[1]
	await _seconds(0.3)
	_night._grab.rpc_id(1)
	await _seconds(0.2)
	_check(_night.members[2].lives == lives and _night.state_of(2) != "spirit", "a grab without the held hand catches nobody")
	await _to_open()
	_check(not _night.won(1) or _night.board.winner == "", "nothing is won once the board is free")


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
	await _start_night()
	_night._mind._wait = 1e9
	_night.board.items[0].box = -1
	_me.teleport(_night.board.items[0].at + Vector3(0.6, 0, 0))
	await _seconds(0.3)
	_night.take_item(1, 0)
	_night.board.wards.append(_house.exits()[1].global_position)
	_night.share()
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
	_night._go(&"running", _night.left - 26.0)
	var lives: int = _night.members[1].lives
	var pair := _clear_line(1.4)
	_me.teleport(pair[1])
	_check(await _until(func() -> bool: return _night.members.has(friend) and _night.members[friend].unseen, 20.0), "the friend goes unseen")
	_check(await _until(func() -> bool: return _night.members[1].lives < lives, 40.0), "the friend's hand catches me")
	_night.members[1].lives = 0
	_night._weak.rest = 0.0
	_night.catch(1)
	_check(await _until(func() -> bool: return _night.phase == &"results", 10.0), "the night ends")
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
	_check(_night.board.items.size() == 5 and _night.board.items[0].by == 1 and _night.board.tools.size() == 4, "knows who carries what")
	_check(not _night.get_node("Item0").visible and _night.get_node("Item1").visible, "sees only the things that lie there")
	_check(_night.board.doors.all(func(d: Dictionary) -> bool: return not _house.get_node(d.path).enabled), "the locked doors are locked here too")
	_check(_night.get_node("Box0").visible and _night.board.wards.size() == 1, "sees the chests and the salt")
	_check(not _night.members.has(_me.peer) and _me.view.camera.environment == null, "who is not playing keeps the day")
	_check(await _until(func() -> bool: return _night._mood.ghost != null and _night.ghost_at != Vector3.ZERO, 5.0), "sees where the ghost is")

	_check(await _until(func() -> bool: return _night.phase == &"open", 40.0), "the night ends here too")
	_check(_house.doors().all(func(d: Node) -> bool: return d.enabled), "the doors are free again")
	await _join_at("Pad_ghost")
	_check(await _until(func() -> bool: return _night.phase == &"running", 30.0), "the next night starts")
	_check(await _until(func() -> bool: return _night.blind_left() == 0.0, 10.0), "can see after the wait")
	await _seconds(0.5)
	_check(_night.is_ghost(_me.peer) and _me.motion.pace > 0.0 and _me.motion.pace < 1.0, "I am the ghost")
	_night.use_power("unseen")
	await _seconds(9.0)
	var host: Node3D = _all[1]
	_check(_night.state_of(1) == "free" and host.global_position.distance_to(_house.global_position) < 60.0, "sees the other in the house")
	var beside := Vector3.ZERO
	for turn in 8:                       # not on the far side of a wall
		var offset := Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, turn * TAU / 8.0)
		if _night.sees(host.global_position + offset, host.global_position):
			beside = host.global_position + offset
	_me.teleport(beside + Vector3.UP * 0.05, _yaw_to(beside, host.global_position))
	await _seconds(1.0)
	_button(true)
	await _seconds(1.5)
	_button(false)
	_check(await _until(func() -> bool: return _night.phase == &"results", 15.0), "the night is over")
	await _until(func() -> bool: return _night.phase == &"open", 25.0)
	_check(_me.view.camera.environment == null and _me.motion.pace == 1.0, "back to normal")


# ---------------------------------------------------------------- two copies: a server without its own player
func _as_server() -> void:
	_net.port = SERVER_PORT
	_check(_net.host(true) == OK and _net.people.is_empty(), "a server without a player")
	_house = _main.get_node("Island/Places").find_child("School", false, false)
	_night = _house.get_node("Night")
	_check(await _until(func() -> bool: return _night.phase == &"countdown", 90.0), "somebody joins a night on it")
	_check(load("res://player/player.gd").mine == null and _night.members.size() == 1, "only they play")
	var guest: int = _night.members.keys()[0]
	_night.left = 0.05
	await _seconds(1.0)
	_check(_night.phase == &"running" and _night.ghost_at != Vector3.ZERO, "the night runs and the ghost is there")
	var from: Vector3 = _night.ghost_at
	_night._weak.rest = 0.0
	_night._mind._wait = 0.0
	await _seconds(12.0)
	_check(_night.ghost_at.distance_to(from) > 2.0, "the ghost walks")
	_night.members[guest].lives = 0
	if _night.state_of(guest) != "spirit":
		_night.catch(guest)
	_check(await _until(func() -> bool: return _night.phase == &"results", 10.0), "the night ends")
	_check(_night.board.winner == "ghost", "the ghost wins")
	await _until(func() -> bool: return _net.people.is_empty(), 60.0)


func _as_guest() -> void:
	_net.join("127.0.0.1:%d" % SERVER_PORT)
	_check(await _until(func() -> bool: return load("res://player/player.gd").mine != null, 30.0), "connected")
	_me = load("res://player/player.gd").mine
	_house = _main.get_node("Island/Places").find_child("School", false, false)
	_night = _house.get_node("Night")
	await _seconds(1.0)
	await _join_at("Pad_hunt")
	_check(await _until(func() -> bool: return _night.phase == &"running", 30.0), "the night starts")
	_check(await _until(func() -> bool: return _night.ghost_at != Vector3.ZERO and _night._mood.ghost != null, 5.0), "sees where the ghost is")
	_check(_night.board.items.size() == 5 and _night._mood.active, "in the dark house with five things to find")
	_check(await _until(func() -> bool: return _night.phase == &"results", 40.0), "the night ends")
	await _until(func() -> bool: return _night.phase == &"open", 25.0)
	_check(_me.view.camera.environment == null, "back to normal")


# ---------------------------------------------------------------- helpers
func _start_night() -> void:
	await _join_at("Pad_hunt")
	_night.left = 0.05
	await _seconds(0.6)


func _join_at(pad: String) -> void:
	_check(await _reach(_night.get_node(pad)), "%s can be used" % pad)
	await _seconds(0.5)          # the host must hear where one stands
	_night.get_node(pad).use()
	await _seconds(0.3)


func _press_thing(pad: String) -> void:
	_night.get_node(pad).use()
	await _seconds(0.2)


## Takes a tool, opening its chest first. Every locked door that stands in the way must be open already.
func _get_tool(tool: String) -> void:
	if _night.members[1].tool == tool:
		return
	var box: int = _night.board.tools[tool].box
	if box >= 0 and not _night.board.boxes[box].open:
		await _open_box(box)
	_me.teleport(_night.board.tools[tool].at + Vector3(0.6, 0.0, 0))
	await _seconds(0.2)
	_night.take_tool(1, tool)
	await _seconds(0.2)


func _open_box(box: int) -> void:
	var lock: String = _night.board.boxes[box].lock
	if lock != "":
		await _get_tool(lock)
	var thing: Node3D = _night.get_node("Box%d" % box)
	if await _reach(thing):
		thing.use()
	else:
		_check(false, "chest %d can be reached at %s" % [box, _house.to_local(thing.global_position).snapped(Vector3.ONE * 0.1)])
		_night.board.boxes[box].open = true
	await _seconds(0.2)


## Opens every locked door in an order that the tools allow.
func _open_all_locks() -> void:
	for turn in 4:
		for i in _night.board.doors.size():
			var lock: Dictionary = _night.board.doors[i]
			var tool: Dictionary = _night.board.tools[lock.tool]
			if lock.open or tool.by == 0 and _shut_off(tool.at):
				continue
			await _get_tool(lock.tool)
			var thing: Node3D = _night.get_node("Lock%d" % i)
			if await _reach(thing):
				thing.use()
			else:
				_night.open_lock(1, i)
			await _seconds(0.2)


## Whether a closed lock stands between the start and this place.
func _shut_off(at: Vector3) -> bool:
	for marker: Marker3D in _house.items():
		if Vector2(at.x - marker.global_position.x, at.z - marker.global_position.z).length() < 0.3 and absf(at.y - marker.global_position.y) < 1.0:
			return _house.rooms().any(func(room: Dictionary) -> bool:
				return String(marker.name) in room.behind and _night.board.doors.any(func(d: Dictionary) -> bool: return d.path == room.door and not d.open))
	return false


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
		var stand := NavigationServer3D.map_get_closest_point(map, target + Vector3.DOWN * 0.7 + offset)
		if thing.name.begins_with("Pad"):
			stand = _night.to_global(Vector3(thing.position.x, 0.05, 1.3))
		elif thing.name.begins_with("Back"):
			stand = target + thing.global_basis.z * 0.9 + Vector3.DOWN * 1.0
		if Vector2(stand.x - target.x, stand.z - target.z).length() > 2.0 or absf(stand.y - target.y) > 2.0:
			continue
		_me.teleport(stand + Vector3.UP * 0.05, _yaw_to(stand, target))
		var eye := stand + Vector3.UP * 1.65
		_me.pitch = atan2(target.y - eye.y, maxf(Vector2(target.x - eye.x, target.z - eye.z).length(), 0.1))
		var yaw := _yaw_to(stand, target)
		# Outdoors the camera looks over one shoulder, so a player turns a little until the right thing is asked for.
		for aside: float in [0.0, 0.2, -0.2, 0.4, -0.4]:
			_me.teleport(stand + Vector3.UP * 0.05, yaw + aside)
			await _seconds(0.35)
			if _me.nearest == thing:
				return true
	print("   ", thing.name, " at ", thing.global_position, ": player at ", _me.global_position, ", nearest ", _me.nearest.name if _me.nearest else &"nothing")
	return false


## Two points on the floor `apart` metres from each other with nothing between them, away from holy ground.
func _clear_line(apart: float) -> Array:
	var map: RID = _night.get_world_3d().navigation_map
	for marker: Marker3D in _house.patrols():
		var a := NavigationServer3D.map_get_closest_point(map, marker.global_position)
		if _night.holy_distance(a) < 12.0:
			continue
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


func _button(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	Input.parse_input_event(e)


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
	return _house.starts().any(func(s: Marker3D) -> bool: return s.global_position.distance_to(_me.global_position) < 1.2)


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)
