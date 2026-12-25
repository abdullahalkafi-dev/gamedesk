class_name HorrorNight
extends Activity
## The horror night at a haunted house. Seekers get out by bringing five lost things to the altar, or the back way with
## tools; a ghost, played by the computer or by a friend, hunts them. The host runs the rules (numbers: HorrorRules).

signal told(text: String, seconds: float)        # a short line on the own screen
signal ring_heard(at: Vector3, strength: float)  # for the friend who plays the ghost
signal died(title: String, why: String, then: String)   # the own player was caught

const LOST: Array[String] = ["music_box", "doll", "ghungroo", "photo", "diary", "key", "beads", "letter", "oil_lamp"]
const REACH := 3.4                   # host check: how near somebody must be to use something
const EXIT_REACH := 2.6
const CATCH_REACH := 1.15
const SEND_GHOST := 1.0 / 15.0
const STEP_EVERY := 0.45
const HINT := "Get out before dawn (%d minutes): bring 5 lost things to the altar, or open the back gate with tools.\nTorch: %s. Your torch, %s and the prayer bell hold her back."

static var _hinted := false

var house: HauntedHouse
## Everything about the night that all PCs must agree on.
var board := _empty_board()
var left := 0.0
var battery := 1.0                   # own torch, 0 to 1
var torch_on := false
var focusing := false                # own beam is on the ghost
var torches := {}                    # peer -> whether their torch is lit
var pauses := {"unseen": 0.0, "door": 0.0, "call": 0.0}
var ghost_at := Vector3.ZERO         # where the ghost is now, on every PC
var ghost_yaw := 0.0
var ghost_flags := 0                 # GhostMind.SEEN, CHASING, CRAWLING and the GhostWeakness flags
var ghost_pace := 1.0                # what her weaknesses leave of her speed
var grab := 0.0                      # friend ghost: how long the hand has been held out
var grab_wait := 0.0
var ringer := 0                      # friend ghost: who rang the bell
var ringer_left := 0.0

var _mind: GhostMind
var _mood: HorrorMood
var _hud: HorrorHud
var _things: HorrorThings
var _moments := HorrorMoments.new(self)
var _level := "normal"               # host: the difficulty chosen at the board
var _quiet_door := false             # a door the ghost moves is not heard by herself
var _level_label: Label3D
var _charge := {}                    # host: peer -> what is left in their torch, 0 to 1
var _rested := {}                    # host: power or "hand" -> seconds before the friend who is the ghost may again
var _reaching := -1.0                # host: how long the ghost's hand has been out, -1 when it is not
var _frozen := false                 # held still while the capture is shown
var _shut := {}                      # host: place -> whether a lock keeps it, until a lock is opened
var _weak := GhostWeakness.new()
var _state_flags := 0                # the weakness flags the host last sent
var _send := 0.0
var _step := {}                      # host: peer -> seconds until the next footstep counts
var _gasped := {}                    # host: peer -> seconds in which the ghost knows where they hide
var _held := {}                      # host: door -> seconds it stays shut
var _wards := {}                     # host: place of salt -> seconds left
var _bell := 0.0                     # host: seconds until the bell can ring again
var _cried := {}                     # host: peer -> seconds before their fear is heard again
var _been_ghost := []                # host: names of those who were the ghost this evening
var _seeker_count := 1
var _hidden_here := false
var _free_spot := Vector3.ZERO       # friend ghost: the last place that was not on salt


func _ready() -> void:
	title = "Horror night"
	can_quit = true
	_build_gate()
	_things = HorrorThings.new(self)
	_make_reachable()
	_mood = HorrorMood.new()
	_mood.night = self
	add_child(_mood)
	_hud = HorrorHud.new()
	_hud.night = self
	add_child(_hud)
	phase_changed.connect(_on_phase)
	members_changed.connect(_refresh)
	_refresh.call_deferred()             # before the first night, nothing of it may show
	house.creak.connect(func(at: Vector3) -> void:
		if multiplayer.is_server() and not _quiet_door:
			noise(at, 14.0))
	multiplayer.peer_disconnected.connect(func(peer: int) -> void:
		torches.erase(peer)
		if multiplayer.is_server():
			quit_member(peer))
	Net.closed.connect(func(_reason: String) -> void: _forget_all())


static func _empty_board() -> Dictionary:
	return {"mode": "house", "volunteer": 0, "winner": "", "reason": "", "seekers": 1, "items": [], "batteries": [], "salt": [], "tools": {},
			"boxes": [], "doors": [], "back": {}, "wards": [], "exit_open": false, "back_open": false, "score": {},
			"length": HorrorRules.LENGTH, "level": "normal"}


func level() -> Dictionary:
	return HorrorRules.LEVELS[board.level]


# ---------------------------------------------------------------- what is where
func is_ghost(peer: int) -> bool:
	return members.has(peer) and members[peer].role == "ghost"


func own_peer() -> int:
	return Player.mine.peer if Player.mine else 0


## Whether this PC's player looks for things in the running night.
func is_seeking() -> bool:
	var own := own_peer()
	return phase in [&"running", &"results"] and members.has(own) and members[own].role == "seeker"


func state_of(peer: int) -> String:
	return members[peer].state if members.has(peer) else ""


func seekers(states: Array = ["free", "hidden"]) -> Array:
	return members.keys().filter(func(id: int) -> bool: return members[id].role == "seeker" and members[id].state in states and Player.all.has(id))


func ghost_player() -> int:
	for id: int in members:
		if members[id].role == "ghost":
			return id
	return 0


func on_altar() -> int:
	return board.items.filter(func(item: Dictionary) -> bool: return item.by == -1).size()


func carried_by(peer: int) -> int:
	return board.items.filter(func(item: Dictionary) -> bool: return item.by == peer).size()


func holds(peer: int, tool: String) -> bool:
	return members.has(peer) and members[peer].tool == tool


## Seconds in which a friend who is the ghost still cannot see.
func blind_left() -> float:
	return maxf(left - (board.length - HorrorRules.BLIND), 0.0) if phase == &"running" and board.mode == "friend" else 0.0


func _build_gate() -> void:
	var wood := HorrorThings._material(Color(0.19, 0.11, 0.06), 0.85, 0.0)
	var paper := HorrorThings._material(Color(0.62, 0.54, 0.38), 0.95, 0.0)
	for x: float in [-2.35, 2.35]:
		_post(Vector3(x, 1.05, 0), Vector3(0.14, 2.1, 0.14), wood)
	_post(Vector3(0, 1.38, 0), Vector3(4.7, 1.25, 0.08), wood)
	HorrorThings._box(self, Vector3(0, 2.17, 0), Vector3(5.1, 0.09, 0.4), wood)
	_words(Vector3(0, 1.86, 0.06), "HORROR NIGHT\nget out before she gets you", 26)
	var choices := [["Pad_hunt", -1.84, "The house\nhunts you", "Play: the house hunts you"],
			["Pad_friend", -0.92, "One of you\nis the ghost", "Play: one of you is the ghost"],
			["Pad_ghost", 0.0, "I will be\nthe ghost", "Play: be the ghost"],
			["Pad_level", 0.92, "", "Change the difficulty"],
			["Pad_help", 1.84, "How to\nplay", "Read how to play"]]
	for choice: Array in choices:
		HorrorThings._box(self, Vector3(choice[1], 1.22, 0.05), Vector3(0.82, 0.8, 0.02), paper)
		var label := _words(Vector3(choice[1], 1.22, 0.075), choice[2], 24, Color(0.1, 0.05, 0.03))
		if choice[0] == "Pad_level":
			_level_label = label
			label.text = "Difficulty\n%s" % level().name
		var pad := thing(choice[0], choice[3], Vector3(0.85, 1.0, 0.5))
		pad.position = Vector3(choice[1], 1.2, 0.3)
		pad.enabled = true
		pad.used.connect(_on_pad.bind(String(choice[0])))
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.0, 0.5)
	light.light_color = Color(1.0, 0.66, 0.34)
	light.light_energy = 0.7
	light.omni_range = 3.5
	add_child(light)


## What cannot be used now must not be found at all: the player looks at only a few things near by, and every thing
## of the night lies at the board until it has its place.
func _make_reachable() -> void:
	for child in get_children():
		if child is Interactable:
			child.collision_layer = Layers.INTERACT if child.enabled and child.offered else 0


## A thing of the night that F uses. Its name must be the same on every PC.
func thing(id: String, prompt: String, size: Vector3) -> Interactable:
	var node := Interactable.new()
	node.name = id
	node.prompt = prompt
	node.enabled = false
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	node.add_child(shape)
	add_child(node)
	return node


func _post(at: Vector3, size: Vector3, material: Material) -> void:
	HorrorThings._box(self, at, size, material)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.position = at
	body.add_child(shape)
	add_child(body)


func _words(at: Vector3, text: String, size: int, tint := Color(0.95, 0.86, 0.66)) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.font_size = size
	label.pixel_size = 0.0036
	label.modulate = tint
	label.outline_size = 0
	label.shaded = false
	label.visibility_range_end = 25.0
	add_child(label)
	return label


# ---------------------------------------------------------------- joining, on the host
func _on_pad(peer: int, pad: String) -> void:
	if pad == "Pad_help":
		if peer == own_peer():
			_hud.help_pressed()
		return
	if not multiplayer.is_server() or not Player.all.has(peer):
		return
	if phase not in [&"open", &"countdown"]:
		say_to(peer, "A night is running. Wait here for the dawn.")
		return
	var other := Activity.of(peer)
	if other != null and other != self:
		return
	if pad == "Pad_level":
		var names := HorrorRules.LEVELS.keys()
		_level = names[(names.find(_level) + 1) % names.size()]
		board.level = _level
		share()
		return
	if phase == &"open":
		board.mode = "house" if pad == "Pad_hunt" else "friend"
		board.volunteer = 0
		board.winner = ""
	if pad == "Pad_ghost" and board.mode == "friend":
		board.volunteer = peer
	if not members.has(peer):
		members[peer] = {"name": Net.people[peer].name, "role": "seeker", "state": "free", "freed": false, "found": 0, "spot": -1,
				"unseen": false, "gasped": false, "tool": "", "salt": 0, "lives": 0, "day": 1}
	if phase == &"open":
		_go(&"countdown", HorrorRules.COUNTDOWN)
	share()


## Host only: somebody gives up or is gone. What they carried stays in the house and they are back at the gate.
func quit_member(peer: int) -> void:
	if not members.has(peer):
		return
	var was_ghost := is_ghost(peer)
	var at_gate := members.keys().find(peer)
	if phase == &"running":
		_drop(peer, Player.all[peer].global_position if Player.all.has(peer) else house.altar().global_position)
	members.erase(peer)
	torches.erase(peer)
	_gasped.erase(peer)
	if Player.all.has(peer) and Net.people.has(peer):
		Player.all[peer].set_health(Player.FULL_HEALTH)
		_move(peer, _gate_place(at_gate))
	if phase == &"running" and was_ghost:
		_finish("seekers", "The ghost left the game.")
	elif phase == &"running":
		_check_end()
	share()


# ---------------------------------------------------------------- phases
func _go(to: StringName, seconds: float) -> void:
	_phase.rpc(to, seconds)


@rpc("authority", "call_local", "reliable")
func _phase(to: StringName, seconds: float) -> void:
	left = seconds
	if phase != to:
		phase = to
		phase_changed.emit(to)


func share() -> void:
	_board.rpc(board, torches)
	super.share()


func send_state_to(peer: int) -> void:
	_board.rpc_id(peer, board, torches)
	super.send_state_to(peer)
	_phase.rpc_id(peer, phase, left)
	for door: Interactable in house.doors():
		if not door.enabled:
			_hold_door.rpc_id(peer, house.get_path_to(door), true)


@rpc("authority", "call_local", "reliable")
func _board(board_: Dictionary, torches_: Dictionary) -> void:
	board = board_.duplicate(true)
	torches = torches_.duplicate()
	_level_label.text = "Difficulty\n%s" % level().name


func _start() -> void:
	var ids := members.keys()
	if board.mode == "friend" and ids.size() > 1:
		members[_pick_ghost(ids)].role = "ghost"
	else:
		if board.mode == "friend":
			say_all("Only one of you: the house hunts.", 6.0)
		board.mode = "house"
	board.level = _level
	_seeker_count = ids.size() - int(board.mode == "friend")
	board.seekers = _seeker_count
	for id: int in ids:
		members[id].lives = _friend_rules()[4] if board.mode == "friend" else HorrorRules.extra_lives(_seeker_count, board.level)
	_lay_out()
	_step.clear()
	_gasped.clear()
	_cried.clear()
	_wards.clear()
	_weak = GhostWeakness.new()
	_moments.plan()
	_bell = 0.0
	_charge.clear()
	_rested.clear()
	_reaching = -1.0
	board.length = _friend_rules()[3] * 60.0 if board.mode == "friend" else HorrorRules.LENGTH
	_go(&"running", board.length)
	share()
	var starts := house.starts()
	var i := 0
	for id: int in members:
		if is_ghost(id):
			_move(id, _far_spawn().global_transform)
		else:
			_move(id, _facing_house(starts[i % starts.size()]))
			i += 1
	_mind = null if board.mode == "friend" else GhostMind.new(self)


## The volunteer, else somebody who was not the ghost yet this evening.
func _pick_ghost(ids: Array) -> int:
	var fresh := ids.filter(func(id: int) -> bool: return members[id].name not in _been_ghost)
	if fresh.is_empty():
		_been_ghost.clear()
		fresh = ids
	var ghost: int = board.volunteer if members.has(board.volunteer) else fresh.pick_random()
	_been_ghost.append(members[ghost].name)
	return ghost


func _far_spawn() -> Marker3D:
	var from: Vector3 = house.starts()[0].global_position
	var best: Marker3D
	for spawn: Marker3D in house.ghost_spawns():
		if not shut_off(spawn.global_position) and (best == null or spawn.global_position.distance_to(from) > best.global_position.distance_to(from)):
			best = spawn
	return best


## Whether a locked door stands between the start and this place tonight. She must not be shut in there, and what
## lies there is out of her reach too.
func shut_off(at: Vector3) -> bool:
	if not _shut.has(at):
		var map := get_world_3d().navigation_map
		var way := NavigationServer3D.map_get_path(map, house.starts()[0].global_position, NavigationServer3D.map_get_closest_point(map, at), true)
		var shut := false
		for lock: Dictionary in board.doors:
			if lock.open:
				continue
			var middle := door_middle(house.get_node(NodePath(lock.path)) as Interactable)
			for n in way.size() - 1:
				var near := Geometry3D.get_closest_point_to_segment(middle, way[n], way[n + 1])
				shut = shut or (Vector2(near.x - middle.x, near.z - middle.z).length() < 0.6 and absf(near.y - middle.y) < 1.5)
		_shut[at] = shut
	return _shut[at]


## A start, turned so that one looks at the house and not away into the night.
func _facing_house(start: Marker3D) -> Transform3D:
	var to := house.altar().global_position - start.global_position
	return Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z)), start.global_position)


## Host only: where everything lies tonight.
func _lay_out() -> void:
	var places := {}
	for marker: Marker3D in house.items():
		places[String(marker.name)] = marker
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var exits := house.exits()
	var night := HorrorRules.plan(places.keys(), house.rooms(), exits.size() - 1, rng)
	var at := func(place: String) -> Vector3: return places[place].global_position
	board.boxes = []
	var box_of := {}
	for place: String in night.boxes:
		box_of[place] = board.boxes.size()
		board.boxes.append({"at": at.call(place), "yaw": places[place].global_rotation.y, "drawer": rng.randf() < 0.4, "open": false, "lock": ""})
	for door: Interactable in house.doors():
		if door.state != 0:
			door.set_shared_state(0, true)
	board.doors = []
	for lock: Dictionary in night.locks:
		if lock.door == "":
			board.boxes[box_of[lock.places[0]]].lock = lock.tool
		else:
			board.doors.append({"path": lock.door, "tool": lock.tool, "open": false})
			_hold_door.rpc(NodePath(lock.door), true)
	var ids := LOST.duplicate()
	ids.shuffle()
	board.items = []
	for i in HorrorRules.WANTED:
		var place: String = night.things[i]
		board.items.append({"id": ids[i], "at": at.call(place) + Vector3.UP * _lift(box_of[place]), "by": 0, "box": box_of[place]})
	board.tools = {}
	for tool: String in night.tools:
		var place: String = night.tools[tool]
		board.tools[tool] = {"at": at.call(place) + Vector3.UP * _lift(box_of[place]), "by": 0, "box": box_of[place]}
	board.batteries = night.batteries.map(func(place: String) -> Dictionary: return {"at": at.call(place), "there": true})
	board.salt = night.salt.map(func(place: String) -> Dictionary: return {"at": at.call(place), "there": true})
	var exit: Marker3D = exits[1 + night.back % (exits.size() - 1)]
	var inward := house.starts()[0].global_position - exit.global_position
	board.back = {"exit": String(exit.name), "at": exit.global_position, "yaw": atan2(inward.x, inward.z), "done": {"fuse": false, "pliers": false, "key": false}}
	board.wards = []
	board.exit_open = false
	board.back_open = false
	board.winner = ""
	_shut.clear()


## How high a thing lies in a chest or a drawer.
func _lift(box: int) -> float:
	return 0.56 if board.boxes[box].drawer else 0.09


func _finish(winner: String, reason := "") -> void:
	board.winner = winner
	board.reason = reason
	_mind = null
	_unlock_all()
	_go(&"results", HorrorRules.RESULTS)
	share()


func _unlock_all() -> void:
	_release_doors(1e9)
	for lock: Dictionary in board.doors:
		if not lock.open:
			_hold_door.rpc(NodePath(lock.path), false)


func _on_phase(to: StringName) -> void:
	if to == &"running":
		battery = 1.0
		torch_on = false
		grab = 0.0
		grab_wait = 0.0
		ringer = 0
		ghost_flags = 0
		_state_flags = 0
		ghost_pace = 1.0
		pauses = {"unseen": 0.0, "door": 0.0, "call": 0.0}
		if not _hinted and members.has(own_peer()):
			_hinted = true
			told.emit(HINT % [roundi(board.length / 60.0), Controls.key_name("torch"), house.ward_name()], 9.0)
	if to != &"running" and members.has(own_peer()):
		_leave_hiding()
	_refresh()
	if not multiplayer.is_server() or to != &"open":
		return
	var i := 0
	for id: int in members:
		if Player.all.has(id):
			_move(id, _gate_place(i))
			i += 1
	_unlock_all()                        # everybody may have left in the middle
	_mind = null
	members.clear()
	torches.clear()
	var score: Dictionary = board.score
	board = _empty_board()
	board.score = score
	board.level = _level
	share()


func _gate_place(i: int) -> Transform3D:
	var at := global_transform * Vector3(-1.4 + (i % 4) * 0.95, 0.1, 1.8 + (i / 4) * 0.9)
	return Transform3D(Basis(Vector3.UP, global_rotation.y), at)


func _forget_all() -> void:
	for door: Interactable in house.doors():
		door.enabled = true            # no lock or slammed door may follow into the next game
	_held.clear()
	_wards.clear()
	_shut.clear()
	members = {}
	torches = {}
	phase = &"open"
	board = _empty_board()
	_been_ghost.clear()
	_mind = null
	_leave_hiding()
	_refresh()


## Host only: puts somebody somewhere, out of any car or off any bench first.
func _move(id: int, at: Transform3D) -> void:
	if Player.all.has(id):
		Player.all[id].release_seat()
	_place.rpc(id, at)


@rpc("authority", "call_local", "reliable")
func _place(id: int, at: Transform3D) -> void:
	if own_peer() == id:
		_leave_hiding()
		Player.mine.teleport(at.origin + Vector3.UP * 0.05, at.basis.get_euler().y)
		_free_spot = Player.mine.global_position


## Host only: everything goes quiet for a moment before a hunt.
func hush(seconds: float) -> void:
	_hushed.rpc(seconds)


@rpc("authority", "call_local", "reliable")
func _hushed(seconds: float) -> void:
	_mood.hush(seconds)


@rpc("authority", "call_local", "reliable")
func _say(text: String, seconds: float) -> void:
	told.emit(text, seconds)


func say_to(peer: int, text: String, seconds := 3.0) -> void:
	_say.rpc_id(peer, text, seconds)


func say_all(text: String, seconds := 3.0) -> void:
	for id: int in members:
		if Net.people.has(id):
			say_to(id, text, seconds)


# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	if phase == &"open":
		return
	left = maxf(left - delta, 0.0)
	for power: String in pauses:
		pauses[power] = maxf(pauses[power] - delta, 0.0)
	grab_wait = maxf(grab_wait - delta, 0.0)
	ringer_left = maxf(ringer_left - delta, 0.0)
	_own_torch(delta)
	_own_body()
	var friend := ghost_player()
	if friend > 0 and Player.all.has(friend):
		var player: Player = Player.all[friend]
		ghost_at = player.global_position
		ghost_yaw = player.facing
		ghost_flags = (0 if members[friend].unseen else GhostMind.SEEN) | _state_flags
		if friend == own_peer():
			_own_ghost(delta)
	if not multiplayer.is_server():
		return
	if members.is_empty():
		_go(&"open", 0.0)
		return
	if left > 0.0:
		return
	match phase:
		&"countdown":
			_start()
		&"running":
			_finish("ghost", "Dawn came and you were still inside.")
		&"results":
			_go(&"open", 0.0)


func _physics_process(delta: float) -> void:
	if phase != &"running" or not multiplayer.is_server():
		return
	_release_doors(delta)
	_drain(delta)
	for power: String in _rested:
		_rested[power] -= delta
	if _reaching >= 0.0:
		_reaching += delta
	_bell = maxf(_bell - delta, 0.0)
	for id: int in _gasped.keys():
		_gasped[id] -= delta
		if _gasped[id] <= 0.0:
			_gasped.erase(id)
			if members.has(id):
				members[id].gasped = false
				share()
	for at: Vector3 in _wards.keys():
		_wards[at] -= delta
		if _wards[at] <= 0.0:
			_wards.erase(at)
			board.wards.erase(at)
			share()
	for id: int in seekers(["free"]):
		_listen_to(id, delta)
		_check_exit(id)
	for id: int in seekers(["free", "hidden"]):
		_fear(id, delta)
	_moments.step(delta)
	if phase != &"running":
		return
	var safe_before := _weak.safe
	var weak_before := _weak.weak
	ghost_pace = _weak.step(delta, _beams(), holy_distance(ghost_at))
	if _weak.weak and not weak_before:
		_sound.rpc(&"ghost_weak", ghost_at + Vector3.UP * 1.4)
	if safe_before == 0.0 and _weak.safe > 0.0:          # two torches have frozen her
		_sound.rpc(&"ghost_stunned", ghost_at + Vector3.UP * 1.4)
	if _mind:
		_mind.pace = ghost_pace * HorrorRules.COMPUTER_PACE[clampi(_seeker_count, 1, 5)] * level().pace * (1.0 + _mind.faster)
		if safe_before == 0.0 and _weak.safe > 0.0:
			_mind.break_free()
		_mind.step(delta)
		if _mind == null:                # that step caught the last one
			return
		ghost_at = _mind.at
		ghost_yaw = _mind.yaw
		ghost_flags = _mind.flags | _weak.flags
	_send -= delta
	if _send <= 0.0:
		_send = SEND_GHOST
		_ghost.rpc(ghost_at, ghost_yaw, ghost_flags, _weak.flags, ghost_pace)


## Host only: somebody who is near her says so now and then, in their own voice.
func _fear(id: int, delta: float) -> void:
	_cried[id] = maxf(_cried.get(id, 0.0) - delta, 0.0)
	if _cried[id] > 0.0 or not ghost_flags & GhostMind.SEEN:
		return
	var player: Player = Player.all[id]
	var distance := player.global_position.distance_to(ghost_at)
	var what := &""
	if state_of(id) == "hidden":
		what = &"scared" if distance < 5.0 else &""
	elif distance < 10.0 and sees(player.global_position, ghost_at):
		what = &"run" if ghost_flags & GhostMind.CHASING else &"use_salt" if members[id].salt > 0 else &"she_here"
	if what != &"":
		_cried[id] = 15.0
		CharacterVoice.say(player, what)


func _check_exit(id: int) -> void:
	for exit: Marker3D in house.exits():
		var open: bool = board.exit_open if exit == house.exits()[0] else board.back_open and String(exit.name) == board.back.exit
		if open and exit.global_position.distance_to(Player.all[id].global_position) < EXIT_REACH:
			members[id].state = "out"
			_score(members[id].name, "escaped")
			say_all("%s got out" % members[id].name)
			_check_end()
			share()
			return


## Torches that shine in her face.
func _beams() -> int:
	var face := Vector3.FORWARD.rotated(Vector3.UP, ghost_yaw)
	var count := 0
	for id: int in seekers(["free"]):
		var player: Player = Player.all[id]
		if torches.get(id, false) and beam_on(player, ghost_at) and face.dot((player.global_position - ghost_at).normalized()) > 0.1:
			count += 1
	return count


func beam_on(player: Player, at: Vector3) -> bool:
	var way := at + Vector3.UP * 1.3 - (player.global_position + Vector3.UP * player.eye_height())
	var forward := Vector3.FORWARD.rotated(Vector3.RIGHT, player.pitch).rotated(Vector3.UP, player.yaw)
	return way.length() < HorrorRules.BEAM_REACH and forward.dot(way.normalized()) > HorrorRules.BEAM_AIM and sees(player.global_position, at)


func holy_places() -> Array[Marker3D]:
	var result: Array[Marker3D] = house.exits()
	result.append(house.altar())
	return result


## How far this place is from holy ground.
func holy_distance(at: Vector3) -> float:
	var best := INF
	for place: Marker3D in holy_places():
		best = minf(best, place.global_position.distance_to(at))
	return best


@rpc("authority", "call_local", "unreliable_ordered")
func _ghost(at: Vector3, yaw: float, flags: int, state: int, pace: float) -> void:
	_state_flags = state
	ghost_pace = pace
	if board.mode == "house":
		ghost_at = at
		ghost_yaw = yaw
		ghost_flags = flags


## Footsteps and voices that the ghost can hear.
func _listen_to(id: int, delta: float) -> void:
	var player: Player = Player.all[id]
	_step[id] = _step.get(id, 0.0) - delta
	if _step[id] > 0.0:
		return
	_step[id] = STEP_EVERY
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if player.talking > 0.2:
		noise(player.global_position, 12.0, id)
	elif speed > 5.0:
		noise(player.global_position, 17.0, id)
	elif speed > HauntedHouse.QUIET_SPEED:
		noise(player.global_position, 10.0, id)
	elif speed > 0.3:
		noise(player.global_position, 1.6, id)


## Host only: something was heard. `strength` is how far it carries, in metres.
func noise(at: Vector3, strength: float, by := 0) -> void:
	if phase != &"running":
		return
	if _mind:
		_mind.hear(at, strength, by)
	elif ghost_player() > 0 and strength > 2.0:      # walking crouched makes no ring
		_ring.rpc_id(ghost_player(), at, strength)


@rpc("authority", "call_local", "unreliable")
func _ring(at: Vector3, strength: float) -> void:
	ring_heard.emit(at, strength)


# ---------------------------------------------------------------- things people use, on the host
func _may_use(peer: int, node: Interactable) -> bool:
	return multiplayer.is_server() and phase == &"running" and state_of(peer) != "" and not is_ghost(peer) \
			and Player.all.has(peer) and Player.all[peer].global_position.distance_to(node.global_position) < REACH


func _free_to_use(peer: int, node: Interactable) -> bool:
	return _may_use(peer, node) and state_of(peer) == "free"


func _boxed(box: int) -> bool:
	return box >= 0 and not board.boxes[box].open


func open_box(peer: int, i: int) -> void:
	if not _free_to_use(peer, _things.boxes[i]) or i >= board.boxes.size() or board.boxes[i].open:
		return
	var lock: String = board.boxes[i].lock
	if lock != "" and not holds(peer, lock):
		say_to(peer, "It is locked. You need the %s." % HorrorRules.TOOL_NAMES[lock])
		return
	board.boxes[i].open = true
	_sound.rpc(&"lock_open" if lock != "" else &"drawer_open", board.boxes[i].at)
	noise(board.boxes[i].at, 12.0 if lock != "" else 7.0, peer)
	share()


func open_lock(peer: int, i: int) -> void:
	if not _free_to_use(peer, _things.locks[i]) or i >= board.doors.size() or board.doors[i].open:
		return
	var lock: Dictionary = board.doors[i]
	if not holds(peer, lock.tool):
		say_to(peer, "It is shut. You need the %s." % HorrorRules.TOOL_NAMES[lock.tool])
		return
	lock.open = true
	_shut.clear()
	_hold_door.rpc(NodePath(lock.path), false)
	var at := (house.get_node(NodePath(lock.path)) as Node3D).global_position
	_sound.rpc(&"planks_break" if lock.tool == "crowbar" else &"camp/fence_cut" if lock.tool == "pliers" else &"lock_open", at)
	noise(at, 18.0 if lock.tool != "key" else 9.0, peer)
	share()


func open_back(peer: int, tool: String) -> void:
	if not _free_to_use(peer, _things.back[tool]) or board.back.done[tool]:
		return
	if not holds(peer, tool):
		say_to(peer, "You need the %s for this." % HorrorRules.TOOL_NAMES[tool])
		return
	board.back.done[tool] = true
	if tool == "fuse":                   # it stays in the box
		board.tools.fuse.by = -1
		members[peer].tool = ""
	_sound.rpc(&"fuse_in" if tool == "fuse" else &"camp/fence_cut" if tool == "pliers" else &"lock_open", _things.back[tool].global_position)
	noise(_things.back[tool].global_position, 16.0, peer)
	if board.back.done.values().all(func(done: bool) -> bool: return done):
		board.back_open = true
		_sound.rpc(&"iron_gate", board.back.at)
		say_all("The back way is open. Run!", 5.0)
	share()


## The point on the floor before a hiding place.
func front_of(spot: int) -> Vector3:
	var pose := house.hides()[spot]
	var out := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, pose.global_position + pose.global_basis.z * 0.9)
	if out.distance_to(pose.global_position) > 2.0:
		out = pose.global_position
	return Vector3(out.x, pose.global_position.y, out.z)


## She stands before a hiding place and tries its door: a hider has to keep their nerve now.
func rattle_hide(spot: int) -> void:
	_sound.rpc(&"door_creak", house.hides()[spot].global_position + Vector3.UP)


## She opens it and looks. Somebody who kept their breath is not seen in the dark.
func open_hide(spot: int) -> void:
	_sound.rpc(&"drawer_open", house.hides()[spot].global_position + Vector3.UP)
	for id: int in seekers(["hidden"]):
		if members[id].spot != spot:
			continue
		if gave_away(id):
			catch(id)
		else:
			say_to(id, "She looks in, and does not see you.")


# ---------------------------------------------------------------- what the scripted moments use, on the host
func sound_for(peer: int, id: StringName, at: Vector3) -> void:
	_sound.rpc_id(peer, id, at)


func knock(at: Vector3) -> void:
	for n in 3:
		get_tree().create_timer(n * 0.45).timeout.connect(func() -> void:
			if phase == &"running":
				_sound.rpc(&"things/door_close", at + Vector3.UP))


## A door falls shut, but is not held.
func slam(door: Interactable) -> void:
	_quiet_door = true
	door.set_shared_state(0)
	_quiet_door = false
	_sound.rpc(&"door_slam", door_middle(door))


func glimpse(peer: int, at: Vector3) -> void:
	_glimpse.rpc_id(peer, at)


@rpc("authority", "call_local", "reliable")
func _glimpse(at: Vector3) -> void:
	_mood.glimpse(at)


func lost_sight(at: Vector3) -> void:
	_sound.rpc(&"whisper", at + Vector3.UP * 1.4)


## The middle of a door leaf: some doors have their origin at the hinge.
func door_middle(door: Interactable) -> Vector3:
	for child in door.get_children():
		if child is CollisionShape3D:
			return door.global_transform * Vector3(child.position.x, 0, child.position.z)
	return door.global_position


func door_locked(door: Interactable) -> bool:
	var path := String(house.get_path_to(door))
	return board.doors.any(func(lock: Dictionary) -> bool: return lock.path == path and not lock.open)


func open_as_ghost(door: Interactable) -> void:
	_quiet_door = true
	door.set_shared_state(1)
	_quiet_door = false


func take_item(peer: int, i: int) -> void:
	if not _free_to_use(peer, _things.items[i]) or board.items[i].by != 0 or _boxed(board.items[i].box):
		return
	board.items[i].by = peer
	_sound.rpc(&"found", _things.items[i].global_position)
	CharacterVoice.say(Player.all[peer], &"found_it")
	say_to(peer, "You took the %s. Bring it to the altar." % Relics.ITEMS[board.items[i].id].name.to_lower())
	noise(_things.items[i].global_position, 7.0, peer)
	share()


func take_battery(peer: int, i: int) -> void:
	if not _free_to_use(peer, _things.batteries[i]) or not board.batteries[i].there:
		return
	board.batteries[i].there = false
	_charge[peer] = 1.0
	_recharge.rpc_id(peer)
	share()


func take_salt(peer: int, i: int) -> void:
	if not _free_to_use(peer, _things.salt[i]) or not board.salt[i].there:
		return
	if members[peer].salt >= HorrorRules.SALT_CARRIED:
		say_to(peer, "Your hands are full of %s." % house.ward_name())
		return
	members[peer].salt += 1
	board.salt[i].there = false
	share()


func take_tool(peer: int, tool: String) -> void:
	if not _free_to_use(peer, _things.tools[tool]) or board.tools[tool].by != 0 or _boxed(board.tools[tool].box):
		return
	var at: Vector3 = board.tools[tool].at
	if members[peer].tool != "":             # one tool in the hands: the other stays here
		_put_down(peer, at, board.tools[tool].box)
	board.tools[tool].by = peer
	members[peer].tool = tool
	say_to(peer, "You took the %s." % HorrorRules.TOOL_NAMES[tool])
	share()


func _put_down(peer: int, at: Vector3, box := -1) -> void:
	var tool: String = members[peer].tool
	if tool == "":
		return
	members[peer].tool = ""
	board.tools[tool].by = 0
	board.tools[tool].at = at
	board.tools[tool].box = box


@rpc("any_peer", "call_local", "reliable")
func _drop_tool() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or phase != &"running" or state_of(peer) != "free" or members[peer].tool == "":
		return
	var at := _floor_at(Player.all[peer].global_position)
	_put_down(peer, at)
	_sound.rpc(&"tool_drop", at)
	noise(at, 11.0, peer)
	share()


## Salt thrown at her stuns her; thrown at a doorway it shuts her out for a while.
@rpc("any_peer", "call_local", "reliable")
func _throw() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or phase != &"running" or state_of(peer) != "free" or members[peer].salt <= 0:
		return
	var player: Player = Player.all[peer]
	var forward := Vector3.FORWARD.rotated(Vector3.UP, player.yaw)
	var way := ghost_at - player.global_position
	var there := bool(ghost_flags & GhostMind.SEEN) and way.length() < HorrorRules.SALT_REACH and forward.dot(way.normalized()) > 0.6 \
			and sees(player.global_position, ghost_at)
	var door := nearest_door(player.global_position + forward, 1.8)
	if there:
		_weak.stun = HorrorRules.STUN
		if _mind:
			_mind.calm()
		say_all("The %s hit her" % house.ward_name())
	elif door:
		var across := door_middle(door)
		if across not in board.wards:
			board.wards.append(across)
		_wards[across] = HorrorRules.WARD
	else:
		say_to(peer, "Throw it at her, or at a doorway.")
		return
	members[peer].salt -= 1
	_sound.rpc(&"salt_throw", player.global_position + forward * 2.0)
	if there:
		_sound.rpc(&"ghost_stunned", ghost_at + Vector3.UP * 1.4)
	share()


## Whether salt lies across the way at this place.
func warded(at: Vector3) -> bool:
	return board.wards.any(func(ward: Vector3) -> bool: return absf(ward.y - at.y) < 1.5 and Vector2(ward.x - at.x, ward.z - at.z).length() < HorrorRules.WARD_REACH)


func ring_bell(peer: int) -> void:
	if not _free_to_use(peer, _things.bell):
		return
	if _bell > 0.0:
		say_to(peer, "The bell is still humming.")
		return
	_bell = HorrorRules.BELL_PAUSE
	_weak.rest = HorrorRules.BELL_REST
	_sound.rpc(&"things/temple_bell", _things.bell.global_position)
	say_all("The bell throws her back")
	var spawn := _far_spawn()
	if _mind:
		_mind.rung(spawn.global_position, Player.all[peer].global_position)
	elif ghost_player() > 0:
		_move(ghost_player(), spawn.global_transform)
		_who_rang.rpc_id(ghost_player(), peer)


@rpc("authority", "call_local", "reliable")
func _who_rang(peer: int) -> void:
	ringer = peer
	ringer_left = HorrorRules.BELL_KNOWS


func use_altar(peer: int) -> void:
	if not _free_to_use(peer, _things.altar):
		return
	if carried_by(peer) > 0:
		for item: Dictionary in board.items:
			if item.by == peer:
				item.by = -1
				members[peer].found += 1
		_sound.rpc(&"altar", _things.altar.global_position)
		say_all("%d of %d lost things are home" % [on_altar(), HorrorRules.WANTED])
		if on_altar() == HorrorRules.WANTED:
			board.exit_open = true
			_sound.rpc(&"iron_gate", house.exits()[0].global_position)
			say_all("The front way out is open. Run!", 5.0)
		share()
		return
	for id: int in seekers(["spirit"]):
		if not members[id].freed:
			members[id].freed = true
			members[id].state = "free"
			_score(members[peer].name, "freed")
			_sound.rpc(&"incense", _things.altar.global_position)
			_move(id, Transform3D(Basis.IDENTITY, Player.all[peer].global_position))
			say_to(id, "%s lit incense for you. You are back." % members[peer].name)
			say_all("%s is back" % members[id].name)
			share()
			return
	say_to(peer, "There is nothing to do here yet.")


func use_hide(peer: int, i: int) -> void:
	if not _may_use(peer, _things.hides[i]):
		return
	if state_of(peer) == "hidden" and members[peer].spot == i:
		come_out(peer)
	elif state_of(peer) == "free" and not members.values().any(func(m: Dictionary) -> bool: return m.spot == i and m.state == "hidden"):
		var watched: bool = _mind != null and _mind.mood in [GhostMind.CHASE, GhostMind.HUSH] and _mind.notices(peer)
		members[peer].state = "hidden"
		members[peer].spot = i
		torches[peer] = false
		if seekers(["free"]).any(func(id: int) -> bool: return Player.all[id].global_position.distance_to(Player.all[peer].global_position) < 8.0):
			CharacterVoice.say(Player.all[peer], &"quiet")
		share()
		if watched:
			say_to(peer, "She saw you go in!")
			_give_away(peer, 8.0)
			_mind.saw_hide(i)
		else:
			noise(front_of(i), 4.0, peer)


## Host only.
func come_out(peer: int) -> void:
	var spot: int = members[peer].spot
	members[peer].state = "free"
	members[peer].spot = -1
	_gasped.erase(peer)
	members[peer].gasped = false
	share()
	_move(peer, Transform3D(house.hides()[spot].global_basis, front_of(spot)))


@rpc("authority", "call_local", "reliable")
func _sound(id: StringName, at: Vector3) -> void:
	house.play_at(id, at, 0.0, 45.0)


func _score(who: String, what: String) -> void:
	var line: Dictionary = board.score.get_or_add(who, {"caught": 0, "freed": 0, "escaped": 0})
	line[what] += 1


# ---------------------------------------------------------------- caught
func _friend_rules() -> Array:
	return HorrorRules.friend(house.ghost_kind, board.seekers, board.level)


## Host only.
func catch(peer: int, why := "") -> void:
	if phase != &"running" or state_of(peer) not in ["free", "hidden"]:
		return
	if why == "":
		why = _why_caught(peer)
	var at: Vector3 = Player.all[peer].global_position
	if state_of(peer) == "hidden":
		come_out(peer)
		at = Player.all[peer].global_position
	_weak.rest = _friend_rules()[1] if board.mode == "friend" else HorrorRules.REST
	torches[peer] = false
	_drop(peer, at)
	_score(members[ghost_player()].name if ghost_player() else "The house", "caught")
	_sound.rpc(&"scream", at)
	CharacterVoice.say(Player.all[peer], &"help", true)
	if members[peer].lives > 0:          # few friends: the caught one wakes at the start again
		members[peer].lives -= 1
		if _mind and _seeker_count == 1:
			_mind.faster += HorrorRules.FASTER_EACH_LIFE
		members[peer].day += 1
		_caught.rpc_id(peer, members[peer].lives, why)
		_move(peer, _facing_house(house.starts().pick_random()))
		_withdraw()
		share()
		return
	members[peer].state = "spirit"
	_caught.rpc_id(peer, -1, why)
	_withdraw()
	say_all("%s was caught" % members[peer].name)
	_check_end()
	share()


## Host only: the words that tell the caught one what gave them away.
func _why_caught(peer: int) -> String:
	if ghost_player() > 0:
		return "%s reached out and took you." % members[ghost_player()].name
	if state_of(peer) == "hidden":
		return "She heard you gasp in your hiding place." if gave_away(peer) else "She found you in your hiding place."
	if _mind and _mind.target == peer and _mind.why != "":
		return _mind.why
	return "You walked right into her."


## The computer ghost goes far from the start after a catch: the caught one is not waited for.
func _withdraw() -> void:
	if _mind:
		_mind.withdraw(_far_spawn().global_position)
		ghost_at = _mind.at


## The floor by a place where somebody can stand: what is dropped there can be picked up again.
func _floor_at(at: Vector3) -> Vector3:
	var near := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, at)
	if Vector2(near.x - at.x, near.z - at.z).length() > 3.0:
		near = at
	var ask := PhysicsRayQueryParameters3D.create(near + Vector3.UP * 0.6, near + Vector3.DOWN * 1.5, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ask)
	return hit.position if hit else near


func _drop(peer: int, at: Vector3) -> void:
	var i := 0
	for item: Dictionary in board.items:
		if item.by == peer:
			item.by = 0
			item.box = -1
			item.at = _floor_at(at + Vector3(i * 0.35, 0, 0))
			i += 1
	_put_down(peer, _floor_at(at + Vector3(0, 0, 0.4)))


@rpc("authority", "call_local", "reliable")
func _caught(spare: int, why: String) -> void:  # spare: catches still survived after this one, -1 for none
	torch_on = false
	_mood.capture()
	_hud.capture()
	told.emit("", 0.0)
	if spare >= 0:
		var rest: String = "This is your last life." if spare == 0 else "%d lives left." % (spare + 1)
		died.emit("SHE CAUGHT YOU", why, "You wake by the gate. %s\nWhat you carried lies where she took you." % rest)
	else:
		died.emit("SHE CAUGHT YOU", why, "You are a spirit now. %s flickers the lamps to warn your friends.\nA friend can call you back with incense at the altar." % Controls.key_name("torch"))


func _check_end() -> void:
	if phase != &"running" or not seekers(["free", "hidden"]).is_empty():
		return
	if seekers(["out"]).is_empty():
		_finish("ghost", "Everybody was caught.")
	else:
		_finish("seekers", "")


# ---------------------------------------------------------------- hiding and breath
## From the own screen: the breath ran out inside a hiding place.
func gasp() -> void:
	_gasp.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _gasp() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and state_of(peer) == "hidden":
		_give_away(peer, 4.0)
		_sound.rpc(&"gasp", Player.all[peer].global_position)
		noise(Player.all[peer].global_position, 12.0, peer)


func _give_away(peer: int, seconds: float) -> void:
	_gasped[peer] = seconds
	members[peer].gasped = true
	share()


func gave_away(peer: int) -> bool:
	return _gasped.has(peer)


# ---------------------------------------------------------------- torches, hands and spirits
func _own_torch(delta: float) -> void:
	var mine := Player.mine
	focusing = false
	if mine == null or not members.has(mine.peer) or phase != &"running" or is_ghost(mine.peer):
		return
	if torch_on:
		focusing = bool(ghost_flags & GhostMind.SEEN) and beam_on(mine, ghost_at)
		battery = maxf(battery - delta / (HorrorRules.BATTERY_LIFE * level().battery) * (HorrorRules.FOCUS_COST if focusing else 1.0), 0.0)
		if battery == 0.0:
			_set_torch(false)
			told.emit("The torch is empty. Find a battery.", 3.0)


## While the capture is shown the caught one stands still; while hidden, "Come out" stays in front of the eyes,
## wherever they look.
func _own_body() -> void:
	var mine := Player.mine
	if mine == null or not members.has(mine.peer) or is_ghost(mine.peer):
		return
	var held := phase == &"running" and _mood.capturing()
	if held != _frozen:
		_frozen = held
		mine.motion.pace = 0.0 if held else 1.0
	if _hidden_here and members[mine.peer].spot >= 0:
		var camera := mine.view.camera
		_things.hides[members[mine.peer].spot].global_position = camera.global_position - camera.global_basis.z * 0.5


func _set_torch(on: bool) -> void:
	torch_on = on
	_ask_torch.rpc_id(1, on)


@rpc("any_peer", "call_local", "reliable")
func _ask_torch(on: bool) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or state_of(peer) != "free":
		return
	if on and _charge.get(peer, 1.0) <= 0.0:
		_torch_died.rpc_id(peer)
		return
	torches[peer] = on
	_board.rpc(board, torches)


## Host only: every lit torch runs down here too, so that nobody shines longer than their battery.
func _drain(delta: float) -> void:
	for id: int in seekers(["free"]):
		if not torches.get(id, false):
			continue
		var focused := bool(ghost_flags & GhostMind.SEEN) and beam_on(Player.all[id], ghost_at)
		_charge[id] = _charge.get(id, 1.0) - delta / (HorrorRules.BATTERY_LIFE * level().battery) * (HorrorRules.FOCUS_COST if focused else 1.0)
		if _charge[id] <= -HorrorRules.BATTERY_GRACE:
			_charge[id] = 0.0
			torches[id] = false
			_torch_died.rpc_id(id)
			_board.rpc(board, torches)


@rpc("authority", "call_local", "reliable")
func _torch_died() -> void:
	torch_on = false
	battery = 0.0


@rpc("authority", "call_local", "reliable")
func _recharge() -> void:
	battery = 1.0
	told.emit("New battery", 2.0)


func _unhandled_input(event: InputEvent) -> void:
	var mine := Player.mine
	if phase != &"running" or mine == null or not members.has(mine.peer) or not Controls.active():
		return
	if is_ghost(mine.peer):
		for pair: Array in [["grenade", "unseen"], ["slot_1", "door"], ["slot_2", "call"]]:
			if event.is_action_pressed(pair[0]):
				use_power(pair[1])
		return
	if event.is_action_pressed("torch"):
		if state_of(mine.peer) == "spirit":
			_flicker_near.rpc_id(1)
		elif state_of(mine.peer) == "free" and (battery > 0.0 or torch_on):
			_set_torch(not torch_on)
	elif event.is_action_pressed("fire"):
		_throw.rpc_id(1)
	elif event.is_action_pressed("reload"):
		_drop_tool.rpc_id(1)


# ---------------------------------------------------------------- the friend who is the ghost
func _own_ghost(delta: float) -> void:
	var mine := Player.mine
	var pace: float = _friend_rules()[0] * ghost_pace
	mine.motion.pace = 0.0 if blind_left() > 0.0 else pace
	if warded(mine.global_position):
		mine.teleport(_free_spot)
	else:
		_free_spot = mine.global_position
	_hand(delta)


## The catch: the button held for a moment with somebody near and in view. A grab at nothing costs time.
func _hand(delta: float) -> void:
	var able: bool = blind_left() == 0.0 and not members[own_peer()].unseen and grab_wait == 0.0 \
			and ghost_flags & (GhostWeakness.STILL | GhostWeakness.STUNNED | GhostWeakness.RESTING | GhostWeakness.WEAK) == 0
	if not able or not Input.is_action_pressed("fire") or not Controls.active():
		if grab > 0.0:
			_miss()
		return
	if _victim(Player.mine) == 0:
		_miss()
		return
	if grab == 0.0:
		_reach_out.rpc_id(1, true)
	grab += delta
	if grab >= HorrorRules.GRAB_HOLD:
		grab = 0.0
		grab_wait = 0.5
		_grab.rpc_id(1)


func _miss() -> void:
	if grab > 0.0:
		_reach_out.rpc_id(1, false)
	grab = 0.0
	grab_wait = HorrorRules.GRAB_MISS


## The host times the hand: a grab counts only after it was held out long enough.
@rpc("any_peer", "call_local", "reliable")
func _reach_out(on: bool) -> void:
	if not multiplayer.is_server() or not is_ghost(multiplayer.get_remote_sender_id()):
		return
	if not on:
		_reaching = -1.0
		_rested.hand = HorrorRules.GRAB_MISS
	elif _rested.get("hand", 0.0) <= 0.1:
		_reaching = 0.0


## Who stands within reach in front of the ghost.
func _victim(ghost: Player) -> int:
	var forward := Vector3.FORWARD.rotated(Vector3.UP, ghost.yaw)
	for id: int in seekers():
		var other: Player = Player.all[id]
		if state_of(id) == "hidden" and not members[id].gasped:
			continue
		var way := other.global_position - ghost.global_position
		if way.length() < HorrorRules.GRAB_REACH and forward.dot(Vector3(way.x, 0, way.z).normalized()) > 0.4 \
				and sees(ghost.global_position, other.global_position):
			return id
	return 0


## The friend who is the ghost: "unseen", "door" or "call".
func use_power(power: String) -> void:
	if pauses[power] > 0.0 or blind_left() > 0.0:
		return
	pauses[power] = HorrorRules.POWER_PAUSE[power] * _friend_rules()[2]
	_power.rpc_id(1, power)


@rpc("any_peer", "call_local", "reliable")
func _power(power: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or phase != &"running" or not is_ghost(peer) or blind_left() > 0.0 \
			or not power in pauses or _rested.get(power, 0.0) > 0.5:
		return
	_rested[power] = HorrorRules.POWER_PAUSE[power] * _friend_rules()[2]
	var player: Player = Player.all[peer]
	match power:
		"unseen":
			members[peer].unseen = true
			share()
			get_tree().create_timer(HorrorRules.UNSEEN).timeout.connect(func() -> void:
				if members.has(peer):
					members[peer].unseen = false
					share())
		"door":
			var door := nearest_door(player.global_position, 12.0)
			if door:
				shut_door(door)
		"call":
			var near := seekers(["free"])
			near.sort_custom(func(a: int, b: int) -> bool: return Player.all[a].global_position.distance_to(player.global_position) < Player.all[b].global_position.distance_to(player.global_position))
			if not near.is_empty():
				call_name(near[0], player.global_position)


func nearest_door(at: Vector3, reach: float) -> Interactable:
	var best: Interactable
	for door: Interactable in house.doors():
		if door_middle(door).distance_to(at) < reach:
			reach = door_middle(door).distance_to(at)
			best = door
	return best


## Host only: slams a door and holds it for a while.
func shut_door(door: Interactable) -> void:
	if not door.enabled:
		return
	if door.state != 0:
		_quiet_door = true
		door.set_shared_state(0)
		_quiet_door = false
	_held[door] = HorrorRules.DOOR_HELD
	_hold_door.rpc(house.get_path_to(door), true)
	_sound.rpc(&"door_slam", door.global_position)


func _release_doors(delta: float) -> void:
	for door: Interactable in _held.keys():
		_held[door] -= delta
		if _held[door] <= 0.0:
			_held.erase(door)
			_hold_door.rpc(house.get_path_to(door), false)


@rpc("authority", "call_local", "reliable")
func _hold_door(path: NodePath, on: bool) -> void:
	var door := house.get_node_or_null(path) as Interactable
	if door:
		door.enabled = not on


## Host only: the lure. The seeker alone hears the name, from the place `from`.
func call_name(peer: int, from: Vector3) -> void:
	var player: Player = Player.all[peer]
	var moving := Vector3(player.velocity.x, 0, player.velocity.z)
	var way := -moving.normalized() if moving.length() > 0.4 else Vector3.FORWARD.rotated(Vector3.UP, player.yaw + PI)
	_called.rpc_id(peer, from, way)


@rpc("authority", "call_local", "reliable")
func _called(from: Vector3, way: Vector3) -> void:
	if not members.has(own_peer()):
		return
	# The words always point against the way the listener was walking.
	var local := way.rotated(Vector3.UP, -Player.mine.yaw)
	var side := ("behind you" if local.z > 0.0 else "ahead of you") if absf(local.z) > absf(local.x) else ("on your right" if local.x > 0.0 else "on your left")
	told.emit("\"%s...\"\nsomebody calls, %s" % [members[own_peer()].name, side], 4.0)
	house.play_at(&"call", from + Vector3.UP * 1.5, 4.0, 40.0)


@rpc("any_peer", "call_local", "reliable")
func _grab() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or phase != &"running" or not is_ghost(peer) or members[peer].unseen or not _weak.can_catch() or blind_left() > 0.0 \
			or _reaching < HorrorRules.GRAB_HOLD * 0.8:
		return
	_reaching = -1.0
	_rested.hand = 0.5
	var id := _victim(Player.all[peer])
	if id != 0:
		catch(id)


## Whether no wall stands between two people.
func sees(from: Vector3, to: Vector3) -> bool:
	var ask := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.4, to + Vector3.UP * 0.9, Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(ask).is_empty()


## Whether the ghost may catch now.
func ghost_can_catch() -> bool:
	return _weak.can_catch()


func ghost_weak() -> bool:
	return _weak.weak


@rpc("any_peer", "call_local", "reliable")
func _flicker_near() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and state_of(peer) == "spirit":
		flicker(Player.all[peer].global_position)


## Host only: the lamps near a place stutter for everybody.
func flicker(at: Vector3) -> void:
	_flicker.rpc(at)


@rpc("authority", "call_local", "reliable")
func _flicker(at: Vector3) -> void:
	_mood.flicker(at)
	house.play_at(&"flicker", at + Vector3.UP * 2.0, -4.0)


## Whether this member's side won the night that just ended, for the music.
func won(peer: int) -> bool:
	return members.has(peer) and (board.winner == "ghost") == (members[peer].role == "ghost")


# ---------------------------------------------------------------- what the own screen shows of it
## Neither side sees the other on the map.
func shows_place(peer: int, to: int) -> bool:
	return phase != &"running" or not (is_ghost(peer) or is_ghost(to))


func _refresh() -> void:
	var running := phase in [&"running", &"results"]
	var own: Dictionary = members.get(own_peer(), {})
	# Spirits, those who got out and everybody at the results have nothing to use.
	_things.show(board, running, is_seeking() and phase == &"running" and own.state in ["free", "hidden"], own)
	_make_reachable()
	_apply_own_state()


## Hidden, spirit, ghost: what changes about the own player and about how the others look.
func _apply_own_state() -> void:
	for peer: int in Player.all:
		var player: Player = Player.all[peer]
		var away: bool = phase == &"running" and members.has(peer) and (members[peer].state in ["hidden", "spirit"] or members[peer].role == "ghost")
		if away or player.has_meta("night_hidden"):
			player.human.visible = not away
			if away:
				player.set_meta("night_hidden", true)
			else:
				player.remove_meta("night_hidden")
			for child in player.get_children():
				if child is Footsteps:           # spirits and the ghost make no steps
					child.set_physics_process(not away)
		var voice := player.get_node("Voice")
		var whisper: bool = state_of(peer) == "spirit"
		for speaker in voice.get_children():
			if speaker is AudioStreamPlayer3D or speaker is AudioStreamPlayer:
				speaker.volume_db = -16.0 if whisper else 0.0
	var mine := Player.mine
	if mine == null:
		return
	var playing := phase == &"running" and members.has(mine.peer)
	if not (playing and is_ghost(mine.peer)):
		mine.motion.pace = 1.0
	if playing and mine.arms.drawn:
		mine.arms.draw(false)
	if playing and state_of(mine.peer) == "hidden":
		_enter_hiding(members[mine.peer].spot)
	elif _hidden_here:
		_leave_hiding()


func _enter_hiding(spot: int) -> void:
	var mine := Player.mine
	var pose := house.hides()[spot]
	_hidden_here = true
	torch_on = false
	mine.motion.set_physics_process(false)
	mine.velocity = Vector3.ZERO
	mine.stance = &"crouch"
	mine.teleport(pose.global_position, pose.global_rotation.y + PI)
	mine.pitch = 0.0
	mine.view.set_first_person(true)


func _leave_hiding() -> void:
	if not _hidden_here or Player.mine == null:
		return
	_hidden_here = false
	Player.mine.motion.set_physics_process(true)
	Player.mine.stance = &"ground"
	Player.mine.view.set_first_person((_mood.active and phase == &"running") or _mood.chosen_view)
