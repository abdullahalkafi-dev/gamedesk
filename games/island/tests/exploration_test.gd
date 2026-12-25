extends SceneTree
## The relic search: every hiding place, finding, the puzzles, night, lookouts, saving, the shared house and a friend who joins late.
## godot --headless --path games/island -s tests/exploration_test.gd
## Starts a second copy of itself as the friend. The real save file is never written.

const SAVE := "user://exploration_test_save.json"
const REAL := "user://island_save.json"
const PORT := 24733

var _failed := 0
var _main: Node
var _search: Node3D
var _me: Node3D
var _spots: Script


func _initialize() -> void:
	_spots = load("res://activities/exploration/spots.gd")
	load("res://activities/exploration/exploration.gd").save_path = SAVE
	if "friend" in OS.get_cmdline_user_args():
		_friend.call_deferred()
	else:
		_run.call_deferred()


func _run() -> void:
	var real_before := FileAccess.get_modified_time(REAL) if FileAccess.file_exists(REAL) else 0
	DirAccess.remove_absolute(SAVE)
	await _places()
	await _start()
	_main.get_node("Island/Clock").running = false
	await _find()
	await _puzzles()
	await _night()
	await _lookouts()
	await _saving()
	await _house()
	await _join()
	DirAccess.remove_absolute(SAVE)
	_check((FileAccess.get_modified_time(REAL) if FileAccess.file_exists(REAL) else 0) == real_before, "the real save file was not touched")
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


## Every relic, prop, night stone and lookout stands on something, in open space, where a player can get to.
func _places() -> void:
	var island: Node3D = load("res://world/island.tscn").instantiate()
	root.add_child(island)
	for i in 8:
		await physics_frame
	var reach: RefCounted = load("res://tests/exploration_reach.gd").new(island.get_world_3d().direct_space_state, island.get_node("Terrain"))
	var ids: Array = load("res://activities/relics/relics.gd").ITEMS.keys()
	var spots: Dictionary = _spots.SPOTS
	_check(spots.size() == 42 and ids.all(func(id: String) -> bool: return spots.has(id)), "all 42 relics have a hiding place")
	var trails: Array = []
	for trail: Array in _spots.TRAILS:
		trails.append_array(trail)
	_check(trails.size() == 42 and ids.all(func(id: String) -> bool: return trails.count(id) == 1), "every relic is on one trail of clues")
	_check(spots.values().filter(func(s: Dictionary) -> bool: return s.has("puzzle") or s.has("night") or s.has("needs")).size() >= 10, "at least 10 are behind a puzzle")
	var bad: PackedStringArray = []
	for id: String in spots:
		var at: Vector3 = spots[id].at
		var floor_y: float = reach.floor_below(at + Vector3.UP * 0.3, 2.0)
		if absf(floor_y - at.y) > 0.08 and absf(island.get_node("Terrain").height_at(at.x, at.z) - at.y) > 0.08:
			bad.append("%s floats (%.2f over %.2f)" % [id, at.y, floor_y])
		elif not reach.room_for(at):
			bad.append(id + " is inside something")
		elif not reach.reachable(at):
			bad.append(id + " cannot be reached")
	_check(bad.is_empty(), "every hiding place is valid and reachable %s" % ", ".join(bad))
	bad.clear()
	var things: Array = _spots.NIGHT_STONES.duplicate()
	for puzzle: Dictionary in _spots.PUZZLES.values():
		things.append_array(puzzle.at)
	for spot: Dictionary in _spots.LOOKOUTS.values():
		if not spot.has("tower"):
			things.append(spot.at)
	for at: Vector3 in things:
		var floor_y: float = reach.floor_below(at + Vector3.UP * 2.5, 6.0)
		if absf(island.get_node("Terrain").height_at(at.x, at.z) - at.y) > 0.5 and floor_y < at.y - 0.3:
			bad.append("%s floats" % at)
		elif not reach.reachable(at):
			bad.append("%s cannot be reached" % at)
	_check(bad.is_empty(), "every prop and lookout is reachable %s" % ", ".join(bad))
	island.free()


func _start() -> void:
	_main = load("res://core/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	root.get_node("Controls").without_mouse = true
	root.get_node("Net").play_alone()
	await _seconds(0.5)
	_search = _main.get_node("Island/Exploration")
	_me = _main.get_node("Players/1")


func _find() -> void:
	_check(_search.found.is_empty() and _search.available("daruma"), "a new game: nothing found")
	_check(_search.known_circles().size() == 1, "at first only the bazaar is on the map")
	_me.teleport(Vector3(0, 8, 0))
	_search.get_node("Relic_daruma/Use").use()
	await process_frame
	await process_frame
	_check(not _search.found.has("daruma"), "too far away to take it")
	await _take("daruma", true)
	_check(_search.found.get("daruma") == "Player" and not _search.available("daruma"), "F takes a relic and remembers who found it")
	var hud: Node = _main.get_node("Hud")
	_check(hud._stack.size() == 1 and hud._stack[0].get_meta("screen") == "journal", "the find opens in the hand")
	hud._pop()
	_check(load("res://activities/exploration/spots.gd").clue_known("tea_bowl", _search.found), "it tells the next clue")


func _puzzles() -> void:
	_check(not _search.available("bell"), "the shrine bell is hidden")
	await _ring("bells", [0, 1, 2])
	_check(not _search.solved.has("bells"), "a wrong order does nothing")
	await _ring("bells", [1, 2, 0])
	_check(_search.solved.has("bells") and _search.available("bell"), "gold, green, red brings the bell")
	await _ring("pots", [0, 2, 1])
	_check(_search.available("kolshi"), "the pots bring the kolshi")
	for i in 3:
		for k: int in _spots.PUZZLES.lamps.answer[i]:
			await _use("lamps_%d" % i)
	_check(_search.available("tea_bowl"), "the three lamps bring the tea bowl")
	await _ring("gongs", [0])
	_search._progress.gongs[0] -= 30.0
	await _ring("gongs", [1])
	_check(not _search.solved.has("gongs"), "gongs too far apart in time do nothing")
	await _ring("gongs", [0])
	_check(_search.available("dhol"), "both gongs bring the drum")
	for puzzle: String in ["scope_shrine", "scope_bangla"]:
		for k: int in _spots.PUZZLES[puzzle].answer[0]:
			await _use(puzzle + "_0")
	_check(_search.available("compass") and _search.available("music_box"), "the spyglasses show two relics")
	for id: String in ["bell", "conch", "boat"]:
		await _take(id)
		_check(_search.found.has(id), "%s taken (%s)" % [id, "from the bed of the water" if id != "bell" else "after its puzzle"])
	await _take("chest")
	_check(not _search.found.has("chest"), "the chest is locked")
	await _take("key")
	await _take("chest")
	_check(_search.found.has("chest"), "the key opens the chest")


func _night() -> void:
	var daylight: Node = _main.get_node("Island/Daylight")
	await _seconds(0.6)
	_check(not _search.available("kitsune_mask") and not _search.get_node("Relic_kitsune_mask").visible, "the fox mask is not there by day")
	await _use("night_2")
	await _seconds(0.6)
	_check(daylight.night > 0.5 and _search.available("kitsune_mask") and _search.get_node("Relic_kitsune_mask").visible, "waiting brings the night and the mask")
	await _take("kitsune_mask")
	_check(_search.found.has("kitsune_mask"), "found in the dark")
	await _use("night_2")
	_check(daylight.night < 0.5, "waiting again brings the morning")


func _lookouts() -> void:
	var props: Script = load("res://activities/exploration/props.gd")
	for id: String in _spots.LOOKOUTS:
		if _spots.LOOKOUTS[id].has("tower"):
			var top: Vector3 = props.lookout_top(id)
			_me.teleport(Vector3(top.x, _main.get_node("Island/Terrain").height_at(top.x, top.z + 16.0) + 0.3, top.z + 16.0), 0.0)
			await _seconds(0.5)
			Input.action_press("forward")
			for i in 40:                          # a busy PC needs longer
				await _seconds(0.25)
				if _search.seen.has(id):
					break
			Input.action_release("forward")
			_check(_search.seen.has(id), "walked up the %s (feet %.1f, top %.1f)" % [_spots.LOOKOUTS[id].name, _me.global_position.y, top.y])
		else:
			_me.teleport(props.lookout_top(id) + Vector3.UP * 0.3)
			await _seconds(0.8)
			_check(_search.seen.has(id), "standing on the %s clears the map" % _spots.LOOKOUTS[id].name)
	_check(_search.known_circles().size() == 1 + _spots.LOOKOUTS.size(), "every lookout adds its circle")


func _saving() -> void:
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	_check(saved.found.size() == _search.found.size() and saved.solved.has("bells") and saved.seen.size() == _spots.LOOKOUTS.size(), "the host saves finds, puzzles and lookouts")
	var count: int = _search.found.size()
	var net := root.get_node("Net")
	net.leave()
	await _seconds(0.3)
	_check(_search.found.is_empty(), "leaving forgets")
	net.play_alone()
	await _seconds(0.3)
	_me = _main.get_node("Players/1")
	_check(_search.found.size() == count and _search.solved.has("pots") and _search.rewards == ["colour_indigo"], "the next game loads them, with the reward")


func _house() -> void:
	var shelves := _main.get_node("Island/Places/Home/Shelves")
	await _take("fan")
	var ids: Array = load("res://activities/relics/relics.gd").ITEMS.keys()
	var filled := shelves.get_children().filter(func(s: Node) -> bool: return s.has_node("Relic"))
	_check(filled.size() == _search.found.size() and shelves.get_node("Shelf_%d" % (ids.find("fan") + 1)).has_node("Relic"), "every find stands on its own shelf")


## A second program joins after the finds were made, sees them, sees a new one and takes one itself.
func _join() -> void:
	var net := root.get_node("Net")
	net.leave()
	var server := ENetMultiplayerPeer.new()
	_check(server.create_server(PORT, 4) == OK, "hosting for a friend")
	root.multiplayer.multiplayer_peer = server
	net.people = {1: net.me}
	net.people_changed.emit()
	net.joined.emit()
	await _seconds(0.3)
	var report := ProjectSettings.globalize_path("user://exploration_friend.txt")
	DirAccess.remove_absolute(report)
	var friend := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "tests/exploration_test.gd", "--", "friend"])
	for i in 80:
		if net.people.size() == 2:
			break
		await _seconds(0.5)
	_check(net.people.size() == 2, "the friend joined")
	await _seconds(2.0)
	_me = _main.get_node("Players/1")
	await _take("maneki_neko")
	for i in 60:
		if FileAccess.file_exists(report) and _search.found.has("betel_box"):
			break
		await _seconds(0.5)
	var lines := FileAccess.get_file_as_string(report).split("\n")
	_check(lines[0] == "late ok", "a late joiner gets the finds, puzzles and lookouts")
	_check(lines.size() > 1 and lines[1] == "new ok", "and new finds as they happen")
	_check(_search.found.get("betel_box") == "Friend", "the host accepts the friend's find")
	if OS.is_process_running(friend):
		OS.kill(friend)
	DirAccess.remove_absolute(report)
	net.leave()


func _friend() -> void:
	load("res://activities/exploration/exploration.gd").save_path = "user://exploration_friend_save.json"
	_main = load("res://core/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	root.get_node("Controls").without_mouse = true
	var net := root.get_node("Net")
	net.me = {"name": "Friend", "look": {}}
	net.join("127.0.0.1:%d" % PORT)
	_search = _main.get_node("Island/Exploration")
	for i in 60:
		await _seconds(0.5)
		if _search.found.size() > 3 and _main.has_node("Players/%d" % net.my_id()):
			break
	var lines: PackedStringArray = ["late ok" if _search.found.has("daruma") and _search.solved.has("bells") and _search.seen.has("shrine") else "late missing"]
	for i in 40:
		if _search.found.has("maneki_neko"):
			break
		await _seconds(0.5)
	lines.append("new ok" if _search.found.has("maneki_neko") else "new missing")
	var file := FileAccess.open("user://exploration_friend.txt", FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()
	_me = _main.get_node("Players/%d" % net.my_id())
	for i in 10:                              # the host needs a moment to hear where we stand
		await _take("betel_box")
		await _seconds(1.0)
		if _search.found.has("betel_box"):
			break
	quit()


## Stands at a relic and takes it, again while the other side has not heard where we are.
func _take(id: String, keep_view := false) -> void:
	var at: Vector3 = _spots.SPOTS[id].at
	_me.teleport(at + Vector3(0.5, 0.1, 0.5))
	await _seconds(0.3)
	_me.teleport(at + Vector3(0.5, 0.1, 0.5))
	await _use("Relic_%s/Use" % id)
	var hud: Node = _main.get_node("Hud")
	if not keep_view and not hud._stack.is_empty():
		hud._pop()


func _ring(puzzle: String, order: Array) -> void:
	for i: int in order:
		await _use("%s_%d" % [puzzle, i])


func _use(path: String) -> void:
	var thing: Node3D = _search.get_node(path)
	_me.teleport(thing.global_position + Vector3(0.5, 0.0, 0.5))       # the host refuses hands from far away
	await process_frame
	thing.use()
	await process_frame
	await process_frame


func _seconds(time: float) -> void:
	await create_timer(time).timeout


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1
