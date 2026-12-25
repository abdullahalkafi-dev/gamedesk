class_name Exploration
extends Node3D
## The relic search, always on. The host decides who found what and saves it; everybody shares the finds.

signal changed
signal found_new(id: String, peer: int)
signal unlocked(id: String)

const TAKE_REACH := 4.0
const LOOK_EVERY := 0.5
const LOOKOUT_REACH := 9.0
const SHELF_SIZE := 0.34
const MORNING := 8.0
const EVENING := 20.5

static var current: Exploration
static var save_path := "user://island_save.json"

var found := {}                 # relic id -> name of who found it
var solved := {}                # puzzle id -> true
var seen := {}                  # lookout id -> true
var rewards: Array[String] = []

var _relics := {}               # relic id -> HiddenRelic
var _progress := {}             # host: puzzle id -> what was done so far
var _wait := 0.0
var _daylight: Daylight


func _enter_tree() -> void:
	current = self
	add_to_group("shared_state")


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	_daylight = get_node_or_null("../Daylight")
	for id: String in ExplorationSpots.SPOTS:
		var relic := HiddenRelic.new()
		relic.setup(id)
		add_child(relic)
		relic.interactable.used.connect(_take.bind(id))
		_relics[id] = relic
	ExplorationProps.build(self)
	Net.joined.connect(_load)
	Net.closed.connect(func(_reason: String) -> void: _clear())
	if Net.online():
		_load()
	_show_state.call_deferred()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = LOOK_EVERY
	var dark := is_dark()
	for id: String in _relics:
		if ExplorationSpots.SPOTS[id].get("night", false):
			_relics[id].set_shown(dark and not found.has(id))
	if Net.online() and Net.is_host():
		_watch_lookouts()


func is_dark() -> bool:
	return _daylight != null and _daylight.night > 0.5


## Whether the relic can be seen and taken now.
func available(id: String) -> bool:
	var spot: Dictionary = ExplorationSpots.SPOTS[id]
	if found.has(id) or (spot.has("night") and not is_dark()):
		return false
	var puzzle: String = spot.get("puzzle", "")
	return puzzle == "" or puzzle == "dive" or solved.has(puzzle)


## Host only: a player picks a relic up.
func _take(peer: int, id: String) -> void:
	if not multiplayer.is_server():
		return
	var player: Player = Player.all.get(peer)
	if not available(id) or player == null or player.global_position.distance_to(ExplorationSpots.SPOTS[id].at) > TAKE_REACH:
		return
	var needs: String = ExplorationSpots.SPOTS[id].get("needs", "")
	if needs != "" and not found.has(needs):
		_tell.rpc_id(peer, "It will not open. Something else must be found first.")
		return
	found[id] = Net.people.get(peer, {}).get("name", "Player")
	_save()
	_share_state()
	_announce.rpc(id, peer)


@rpc("authority", "call_local", "reliable")
func _announce(id: String, peer: int) -> void:
	Hud.say("%s found: %s" % [found.get(id, "Somebody"), Relics.ITEMS[id].name])
	ExplorationSounds.play(self, ExplorationSounds.stream("relic_found"), ExplorationSpots.SPOTS[id].at)
	found_new.emit(id, peer)
	if peer == Net.my_id() and Hud.current:
		Hud.current.open_relic(id)


@rpc("authority", "call_local", "reliable")
func _tell(text: String) -> void:
	Hud.say(text)


# ---------------------------------------------------------------- puzzles (host decides)
## A prop of an "order" or "both" puzzle was used.
func prop_used(puzzle: String, index: int) -> void:
	if not multiplayer.is_server() or solved.has(puzzle):
		return
	var rule: Dictionary = ExplorationSpots.PUZZLES[puzzle]
	if rule.kind == "order":
		var done: int = _progress.get(puzzle, 0)
		if index == rule.answer[done]:
			done += 1
		else:
			done = 1 if index == rule.answer[0] else 0
		_progress[puzzle] = done
		if done == rule.answer.size():
			_solve(puzzle)
	elif rule.kind == "both":
		var times: Dictionary = _progress.get_or_add(puzzle, {})
		var now := Time.get_ticks_msec() / 1000.0
		times[index] = now
		if times.size() == rule.at.size() and times.values().all(func(t: float) -> bool: return now - t <= rule.seconds):
			_solve(puzzle)


## A lamp or spyglass was turned; `states` holds where each one points now.
func prop_turned(puzzle: String, states: Array) -> void:
	if multiplayer.is_server() and not solved.has(puzzle) and states == ExplorationSpots.PUZZLES[puzzle].answer:
		_solve(puzzle)


func _solve(puzzle: String) -> void:
	solved[puzzle] = true
	_save()
	_share_state()
	for id: String in ExplorationSpots.SPOTS:
		if ExplorationSpots.SPOTS[id].get("puzzle", "") == puzzle and not found.has(id):
			_revealed.rpc(id)


@rpc("authority", "call_local", "reliable")
func _revealed(id: String) -> void:
	Hud.say("Something appears…")
	ExplorationSounds.play(self, ExplorationSounds.stream("relic_found"), ExplorationSpots.SPOTS[id].at)


## Anybody may ask; the host moves the clock for everybody.
func wait_for_other_time() -> void:
	if not multiplayer.is_server() or _daylight == null:
		return
	var night := not is_dark()
	_daylight.hour = EVENING if night else MORNING
	var clock := get_node_or_null("../Clock")
	if clock:
		for peer in multiplayer.get_peers():
			clock.send_state_to(peer)
	_tell.rpc("Night falls on the island." if night else "Morning comes to the island.")


func _watch_lookouts() -> void:
	for id: String in ExplorationSpots.LOOKOUTS:
		if seen.has(id):
			continue
		var spot: Dictionary = ExplorationSpots.LOOKOUTS[id]
		var top: Vector3 = ExplorationProps.lookout_top(id)
		for player: Player in Player.all.values():
			var p := player.global_position
			if p.y > top.y - 1.0 and p.distance_to(top) < LOOKOUT_REACH and not player.ghost:
				seen[id] = true
				_save()
				_share_state()
				_tell.rpc("%s: the map is clearer now." % spot.name)
				break


## Circles of the map that are known: [centre, metres].
func known_circles() -> Array:
	var circles: Array = [[ExplorationSpots.HOME_REVEAL.at, ExplorationSpots.HOME_REVEAL.reveal]]
	for id: String in seen:
		var spot: Dictionary = ExplorationSpots.LOOKOUTS[id]
		circles.append([Vector2(spot.at.x, spot.at.z), spot.reveal])
	return circles


# ---------------------------------------------------------------- sharing and saving
func send_state_to(peer: int) -> void:
	_receive.rpc_id(peer, found, solved, seen)


func _share_state() -> void:
	_receive.rpc(found, solved, seen)


@rpc("authority", "call_local", "reliable")
func _receive(found_: Dictionary, solved_: Dictionary, seen_: Dictionary) -> void:
	found = found_
	solved = solved_
	seen = seen_
	_show_state()


func _show_state() -> void:
	for id: String in _relics:
		_relics[id].set_shown(available(id))
	_fill_shelves()
	for count: int in ExplorationSpots.REWARDS:
		var reward: String = ExplorationSpots.REWARDS[count]
		if found.size() >= count and reward not in rewards:
			rewards.append(reward)
			Settings.keep_reward(reward)
			unlocked.emit(reward)
	changed.emit()


## Every found relic stands on its shelf in the shared house: relic number n of the table on Shelf_n.
func _fill_shelves() -> void:
	var places := get_node_or_null("../Places")
	var shelves: Node = places.find_child("Shelves", true, false) if places else null
	if shelves == null:
		return
	var number := 0
	for id: String in Relics.ITEMS:
		number += 1
		var shelf := shelves.get_node_or_null("Shelf_%d" % number)
		if shelf == null:
			continue
		var old := shelf.get_node_or_null("Relic")
		if found.has(id) and old == null:
			var model := Relics.make(id)
			model.name = "Relic"
			shelf.add_child(model)
			model.scale = Vector3.ONE * minf(1.0, SHELF_SIZE / HiddenRelic.bounds(model).get_longest_axis_size())
		elif not found.has(id) and old:
			old.free()


func _clear() -> void:
	found = {}
	solved = {}
	seen = {}
	rewards.clear()
	_progress = {}
	_show_state()


func _load() -> void:
	if not Net.is_host():
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path)) if FileAccess.file_exists(save_path) else null
	if saved is Dictionary:
		found = saved.get("found", {})
		solved = saved.get("solved", {})
		seen = saved.get("seen", {})
	_show_state()


func _save() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"found": found, "solved": solved, "seen": seen}))
