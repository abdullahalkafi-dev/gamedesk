class_name HorrorNight
extends Activity
## The horror night at a haunted house. Seekers bring five lost things to the altar and get out;
## a ghost, played by the computer or by a friend, hunts them. The host runs the rules.

signal told(text: String, seconds: float)        # a short line on the own screen
signal ring_heard(at: Vector3, strength: float)  # for the friend who plays the ghost

const COUNTDOWN := 20.0
const LENGTH := 900.0
const RESULTS := 15.0
const WANTED := 5
const LOST: Array[String] = ["music_box", "doll", "ghungroo", "photo", "diary", "key", "beads", "letter", "oil_lamp"]
const BATTERY_COUNT := 3
const BATTERY_LIFE := 110.0          # seconds of light in one battery
const REACH := 3.4                   # host check: how near somebody must be to use something
const EXIT_REACH := 2.6
const CATCH_REACH := 1.15
const PLAYER_CATCH_REACH := 1.9
const GHOST_SPEED := 0.8             # a friend who is the ghost walks slower while seen
const UNSEEN := 6.0
const POWER_PAUSE := {"unseen": 20.0, "door": 25.0, "call": 30.0}
const DOOR_HELD := 9.0
const SEND_GHOST := 1.0 / 15.0
const STEP_EVERY := 0.45

var house: HauntedHouse
## Everything about the night that all PCs must agree on.
var board := {"mode": "house", "items": [], "batteries": [], "exit_open": false, "winner": "", "volunteer": 0}
var left := 0.0
var battery := 1.0                   # own torch, 0 to 1
var torch_on := false
var torches := {}                    # peer -> whether their torch is lit
var pauses := {"unseen": 0.0, "door": 0.0, "call": 0.0}
var ghost_at := Vector3.ZERO         # where the ghost is now, on every PC
var ghost_yaw := 0.0
var ghost_flags := 0                 # GhostMind.SEEN, CHASING, CRAWLING, STILL

var _mind: GhostMind
var _mood: HorrorMood
var _items: Array[Interactable] = []
var _batteries: Array[Interactable] = []
var _hides: Array[Interactable] = []
var _altar: Interactable
var _send := 0.0
var _step := {}                      # host: peer -> seconds until the next footstep counts
var _gasped := {}                    # host: peer -> seconds in which the ghost knows where they hide
var _held := {}                      # host: door -> seconds it stays shut
var _hidden_here := false


func _ready() -> void:
	title = "Horror night"
	_build_gate()
	_build_things()
	_mood = HorrorMood.new()
	_mood.night = self
	add_child(_mood)
	var hud := HorrorHud.new()
	hud.night = self
	add_child(hud)
	phase_changed.connect(_on_phase)
	members_changed.connect(_refresh)
	house.creak.connect(func(at: Vector3) -> void:
		if multiplayer.is_server():
			noise(at, 14.0))
	multiplayer.peer_disconnected.connect(_on_left)
	Net.closed.connect(func(_reason: String) -> void: _forget_all())


# ---------------------------------------------------------------- what is where
func is_ghost(peer: int) -> bool:
	return members.has(peer) and members[peer].role == "ghost"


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


func _build_gate() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.19, 0.11, 0.06)
	wood.roughness = 0.85
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.62, 0.54, 0.38)
	paper.roughness = 0.95
	for x: float in [-1.45, 1.45]:
		_box(self, Vector3(x, 1.05, 0), Vector3(0.14, 2.1, 0.14), wood, true)
	_box(self, Vector3(0, 1.38, 0), Vector3(2.9, 1.25, 0.08), wood, true)
	_box(self, Vector3(0, 2.17, 0), Vector3(3.3, 0.09, 0.4), wood)
	_words(self, Vector3(0, 1.86, 0.06), "HORROR NIGHT\nfind 5 lost things, bring them to the altar, get out", 26)
	var choices := [["Pad_hunt", -0.94, "The house\nhunts you", "Play: the house hunts you"],
			["Pad_friend", 0.0, "One of you\nis the ghost", "Play: one of you is the ghost"],
			["Pad_ghost", 0.94, "I will be\nthe ghost", "Play: be the ghost"]]
	for choice: Array in choices:
		_box(self, Vector3(choice[1], 1.22, 0.05), Vector3(0.82, 0.8, 0.02), paper)
		_words(self, Vector3(choice[1], 1.22, 0.075), choice[2], 24, Color(0.1, 0.05, 0.03))
		var pad := _thing(choice[0], choice[3], Vector3(0.85, 1.0, 0.5))
		pad.position = Vector3(choice[1], 1.2, 0.3)
		pad.used.connect(_on_pad.bind(String(choice[0])))
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.0, 0.5)
	light.light_color = Color(1.0, 0.66, 0.34)
	light.light_energy = 0.7
	light.omni_range = 3.5
	add_child(light)


func _build_things() -> void:
	for i in WANTED:
		var item := _thing("Item%d" % i, "Take it", Vector3(0.7, 0.9, 0.7))
		item.used.connect(_on_item.bind(i))
		var glint := OmniLight3D.new()
		glint.light_color = Color(0.75, 0.85, 1.0)
		glint.light_energy = 0.12
		glint.omni_range = 0.9
		glint.position.y = 0.3
		item.add_child(glint)
		_items.append(item)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.12, 0.13, 0.14)
	iron.metallic = 0.7
	var copper := StandardMaterial3D.new()
	copper.albedo_color = Color(0.75, 0.45, 0.2)
	copper.metallic = 0.8
	copper.roughness = 0.35
	for i in BATTERY_COUNT:
		var cell := _thing("Battery%d" % i, "Take the battery", Vector3(0.7, 0.9, 0.7))
		cell.used.connect(_on_battery.bind(i))
		for x: float in [-0.04, 0.04]:
			_box(cell, Vector3(x, 0.07, 0), Vector3(0.055, 0.14, 0.055), iron)
			_box(cell, Vector3(x, 0.155, 0), Vector3(0.03, 0.03, 0.03), copper)
		_batteries.append(cell)
	var poses := house.hides()
	for i in poses.size():
		var spot := _thing("Hide%d" % i, "Hide", Vector3(1.0, 1.4, 1.0))
		spot.global_position = poses[i].global_position + Vector3.UP * 0.7
		spot.used.connect(_on_hide.bind(i))
		_hides.append(spot)
	_altar = _thing("Altar", "Altar", Vector3(1.8, 1.2, 1.4))
	_altar.global_position = house.altar().global_position
	_altar.used.connect(_on_altar)


func _thing(id: String, prompt: String, size: Vector3) -> Interactable:
	var thing := Interactable.new()
	thing.name = id
	thing.prompt = prompt
	thing.enabled = id.begins_with("Pad")
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	thing.add_child(shape)
	add_child(thing)
	return thing


static func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material, solid := false) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.material_override = material
	mesh.position = at
	mesh.visibility_range_end = 70.0
	parent.add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = size
		body.position = at
		body.add_child(shape)
		parent.add_child(body)


static func _words(parent: Node3D, at: Vector3, text: String, size: int, tint := Color(0.95, 0.86, 0.66)) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.font_size = size
	label.pixel_size = 0.0036
	label.modulate = tint
	label.outline_size = 0
	label.shaded = false
	label.visibility_range_end = 25.0
	parent.add_child(label)


# ---------------------------------------------------------------- joining, on the host
func _on_pad(peer: int, pad: String) -> void:
	if not multiplayer.is_server() or phase not in [&"open", &"countdown"] or not Player.all.has(peer):
		return
	var other := Activity.of(peer)
	if other != null and other != self:
		return
	if phase == &"open":
		board.mode = "house" if pad == "Pad_hunt" else "friend"
		board.volunteer = 0
		board.winner = ""
	if pad == "Pad_ghost" and board.mode == "friend":
		board.volunteer = peer
	if not members.has(peer):
		members[peer] = {"name": Net.people[peer].name, "role": "seeker", "state": "free", "freed": false, "found": 0, "spot": -1, "unseen": false}
	if phase == &"open":
		_go(&"countdown", COUNTDOWN)
	share()


func _on_left(peer: int) -> void:
	torches.erase(peer)
	if not multiplayer.is_server() or not members.has(peer):
		return
	var was_ghost := is_ghost(peer)
	_drop(peer, _spot_of_items(peer))
	members.erase(peer)
	if phase == &"running" and was_ghost:
		_finish("seekers")
	elif phase == &"running":
		_check_end()
	share()


func _spot_of_items(peer: int) -> Vector3:
	return Player.all[peer].global_position if Player.all.has(peer) else house.altar().global_position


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


func _start() -> void:
	var ids := members.keys()
	if board.mode == "friend" and ids.size() > 1:
		var ghost: int = board.volunteer if members.has(board.volunteer) else ids.pick_random()
		members[ghost].role = "ghost"
	else:
		board.mode = "house"
	_scatter_things()
	_step.clear()
	_gasped.clear()
	_go(&"running", LENGTH)
	share()
	var starts := house.starts()
	var i := 0
	for id: int in members:
		if is_ghost(id):
			_place.rpc(id, house.ghost_spawns().pick_random().global_transform)
		else:
			_place.rpc(id, starts[i % starts.size()].global_transform)
			i += 1
	_mind = null if board.mode == "friend" else GhostMind.new(self)


func _scatter_things() -> void:
	var places := house.items()
	places.shuffle()
	var ids := LOST.duplicate()
	ids.shuffle()
	board.items = []
	for i in WANTED:
		board.items.append({"id": ids[i], "at": places[i].global_position, "by": 0})
	board.batteries = []
	for i in BATTERY_COUNT:
		board.batteries.append({"at": places[WANTED + i].global_position, "there": true})
	board.exit_open = false
	board.winner = ""


func _finish(winner: String) -> void:
	board.winner = winner
	_mind = null
	_release_doors(1e9)
	_go(&"results", RESULTS)
	share()


func _on_phase(to: StringName) -> void:
	if to == &"running":
		battery = 1.0
		torch_on = false
		pauses = {"unseen": 0.0, "door": 0.0, "call": 0.0}
	if to != &"running" and Player.mine and members.has(Player.mine.peer):
		_leave_hiding()
	_refresh()
	if not multiplayer.is_server() or to != &"open":
		return
	var i := 0
	for id: int in members:
		if Player.all.has(id):
			_place.rpc(id, _gate_place(i))
			i += 1
	members.clear()
	torches.clear()
	board.items = []
	board.batteries = []
	board.exit_open = false
	share()


func _gate_place(i: int) -> Transform3D:
	var at := global_transform * Vector3(-1.4 + (i % 4) * 0.95, 0.1, 1.8 + (i / 4) * 0.9)
	return Transform3D(Basis(Vector3.UP, global_rotation.y), at)


func _forget_all() -> void:
	members = {}
	torches = {}
	phase = &"open"
	board.items = []
	board.batteries = []
	_mind = null
	_leave_hiding()
	_refresh()


@rpc("authority", "call_local", "reliable")
func _place(id: int, at: Transform3D) -> void:
	if Player.mine and Player.mine.peer == id:
		_leave_hiding()
		Player.mine.teleport(at.origin + Vector3.UP * 0.05, at.basis.get_euler().y)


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
	_own_torch(delta)
	if ghost_player() > 0 and Player.all.has(ghost_player()):
		var player: Player = Player.all[ghost_player()]
		ghost_at = player.global_position
		ghost_yaw = player.facing
		ghost_flags = 0 if members[player.peer].unseen else GhostMind.SEEN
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
			_finish("ghost")
		&"results":
			_go(&"open", 0.0)


func _physics_process(delta: float) -> void:
	if phase != &"running" or not multiplayer.is_server():
		return
	_release_doors(delta)
	for id: int in _gasped.keys():
		_gasped[id] -= delta
		if _gasped[id] <= 0.0:
			_gasped.erase(id)
	for id: int in seekers(["free"]):
		_listen_to(id, delta)
		if board.exit_open and house.exits().any(func(exit: Marker3D) -> bool: return exit.global_position.distance_to(Player.all[id].global_position) < EXIT_REACH):
			members[id].state = "out"
			say_all("%s got out" % members[id].name)
			_check_end()
			share()
	if _mind and phase == &"running":
		_mind.step(delta)
		if _mind == null:                # that step caught the last one
			return
		ghost_at = _mind.at
		ghost_yaw = _mind.yaw
		ghost_flags = _mind.flags
		_send -= delta
		if _send <= 0.0:
			_send = SEND_GHOST
			_ghost.rpc(ghost_at, ghost_yaw, ghost_flags)


@rpc("authority", "call_remote", "unreliable_ordered")
func _ghost(at: Vector3, yaw: float, flags: int) -> void:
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
	elif ghost_player() > 0:
		_ring.rpc_id(ghost_player(), at, strength)


@rpc("authority", "call_local", "unreliable")
func _ring(at: Vector3, strength: float) -> void:
	ring_heard.emit(at, strength)


# ---------------------------------------------------------------- things people use, on the host
func _may_use(peer: int, thing: Interactable) -> bool:
	return multiplayer.is_server() and phase == &"running" and state_of(peer) != "" and not is_ghost(peer) \
			and Player.all.has(peer) and Player.all[peer].global_position.distance_to(thing.global_position) < REACH


func _on_item(peer: int, i: int) -> void:
	if not _may_use(peer, _items[i]) or state_of(peer) != "free" or board.items[i].by != 0:
		return
	board.items[i].by = peer
	_sound.rpc(&"found", _items[i].global_position)
	say_to(peer, "You took the %s. Bring it to the altar." % Relics.ITEMS[board.items[i].id].name.to_lower())
	noise(_items[i].global_position, 7.0, peer)
	share()


func _on_battery(peer: int, i: int) -> void:
	if not _may_use(peer, _batteries[i]) or state_of(peer) != "free" or not board.batteries[i].there:
		return
	board.batteries[i].there = false
	_recharge.rpc_id(peer)
	share()


@rpc("authority", "call_local", "reliable")
func _recharge() -> void:
	battery = 1.0
	told.emit("New battery", 2.0)


func _on_altar(peer: int) -> void:
	if not _may_use(peer, _altar) or state_of(peer) != "free":
		return
	if carried_by(peer) > 0:
		for item: Dictionary in board.items:
			if item.by == peer:
				item.by = -1
				members[peer].found += 1
		_sound.rpc(&"altar", _altar.global_position)
		say_all("%d of %d lost things are home" % [on_altar(), WANTED])
		if on_altar() == WANTED:
			board.exit_open = true
			_sound.rpc(&"iron_gate", house.exits()[0].global_position)
			say_all("The way out is open. Run!", 5.0)
		share()
		return
	for id: int in seekers(["spirit"]):
		if not members[id].freed:
			members[id].freed = true
			members[id].state = "free"
			_sound.rpc(&"incense", _altar.global_position)
			_place.rpc(id, Transform3D(Basis.IDENTITY, Player.all[peer].global_position))
			say_to(id, "%s lit incense for you. You are back." % members[peer].name)
			say_all("%s is back" % members[id].name)
			share()
			return
	say_to(peer, "There is nothing to do here yet.")


func _on_hide(peer: int, i: int) -> void:
	if not _may_use(peer, _hides[i]):
		return
	if state_of(peer) == "hidden" and members[peer].spot == i:
		come_out(peer)
	elif state_of(peer) == "free" and not members.values().any(func(m: Dictionary) -> bool: return m.spot == i and m.state == "hidden"):
		members[peer].state = "hidden"
		members[peer].spot = i
		torches[peer] = false
		share()
		if _mind:
			_mind.someone_hid(house.hides()[i].global_position)


## Host only.
func come_out(peer: int) -> void:
	var spot: int = members[peer].spot
	members[peer].state = "free"
	members[peer].spot = -1
	var pose := house.hides()[spot]
	var out := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, pose.global_position)
	if out.distance_to(pose.global_position) > 2.0:
		out = pose.global_position
	share()
	_place.rpc(peer, Transform3D(pose.global_basis, Vector3(out.x, pose.global_position.y, out.z)))


@rpc("authority", "call_local", "reliable")
func _sound(id: StringName, at: Vector3) -> void:
	house.play_at(id, at, 0.0, 45.0)


# ---------------------------------------------------------------- caught
## Host only.
func catch(peer: int) -> void:
	if phase != &"running" or state_of(peer) not in ["free", "hidden"]:
		return
	var at: Vector3 = Player.all[peer].global_position
	var was_hidden := state_of(peer) == "hidden"
	if was_hidden:
		come_out(peer)
		at = Player.all[peer].global_position
	members[peer].state = "spirit"
	torches[peer] = false
	_drop(peer, at)
	_caught.rpc_id(peer)
	_sound.rpc(&"scream", at)
	say_all("%s was caught" % members[peer].name)
	_check_end()
	share()


func _drop(peer: int, at: Vector3) -> void:
	var i := 0
	for item: Dictionary in board.items:
		if item.by == peer:
			item.by = 0
			item.at = Vector3(at.x + i * 0.35, at.y, at.z)
			i += 1


@rpc("authority", "call_local", "reliable")
func _caught() -> void:
	torch_on = false
	_mood.jump_scare()
	told.emit("You are a spirit now. You can whisper, and flicker lamps with %s.\nA friend can call you back with incense at the altar." % Controls.key_name("torch"), 7.0)


func _check_end() -> void:
	if phase != &"running" or not seekers(["free", "hidden"]).is_empty():
		return
	_finish("seekers" if not seekers(["out"]).is_empty() else "ghost")


# ---------------------------------------------------------------- hiding and breath
## From the own screen: the breath ran out inside a hiding place.
func gasp() -> void:
	_gasp.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _gasp() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and state_of(peer) == "hidden":
		_gasped[peer] = 4.0
		_sound.rpc(&"gasp", Player.all[peer].global_position)
		noise(Player.all[peer].global_position, 12.0, peer)


func gave_away(peer: int) -> bool:
	return _gasped.has(peer)


# ---------------------------------------------------------------- torches, spirits and the friend who is the ghost
func _own_torch(delta: float) -> void:
	var mine := Player.mine
	if mine == null or not members.has(mine.peer) or phase != &"running" or is_ghost(mine.peer):
		return
	if torch_on:
		battery = maxf(battery - delta / BATTERY_LIFE, 0.0)
		if battery == 0.0:
			_set_torch(false)
			told.emit("The torch is empty. Find a battery.", 3.0)


func _set_torch(on: bool) -> void:
	torch_on = on
	_ask_torch.rpc_id(1, on)


@rpc("any_peer", "call_local", "reliable")
func _ask_torch(on: bool) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and state_of(peer) == "free":
		torches[peer] = on
		_board.rpc(board, torches)


func _unhandled_input(event: InputEvent) -> void:
	var mine := Player.mine
	if phase != &"running" or mine == null or not members.has(mine.peer) or not Controls.active():
		return
	if is_ghost(mine.peer):
		for pair: Array in [["grenade", "unseen"], ["slot_1", "door"], ["slot_2", "call"]]:
			if event.is_action_pressed(pair[0]):
				use_power(pair[1])
		if event.is_action_pressed("fire"):
			_grab.rpc_id(1)
	elif event.is_action_pressed("torch"):
		if state_of(mine.peer) == "spirit":
			_flicker_near.rpc_id(1)
		elif state_of(mine.peer) == "free" and (battery > 0.0 or torch_on):
			_set_torch(not torch_on)


## The friend who is the ghost: "unseen", "door" or "call".
func use_power(power: String) -> void:
	if pauses[power] > 0.0:
		return
	pauses[power] = POWER_PAUSE[power]
	_power.rpc_id(1, power)


@rpc("any_peer", "call_local", "reliable")
func _power(power: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or phase != &"running" or not is_ghost(peer):
		return
	var player: Player = Player.all[peer]
	match power:
		"unseen":
			members[peer].unseen = true
			share()
			get_tree().create_timer(UNSEEN).timeout.connect(func() -> void:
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
		if door.global_position.distance_to(at) < reach:
			reach = door.global_position.distance_to(at)
			best = door
	return best


## Host only: slams a door and holds it for a while.
func shut_door(door: Interactable) -> void:
	if door.state != 0:
		door.set_shared_state(0)
	_held[door] = DOOR_HELD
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
	if Player.mine == null or not members.has(Player.mine.peer):
		return
	# The words always point against the way the listener was walking.
	var local := way.rotated(Vector3.UP, -Player.mine.yaw)
	var side := ("behind you" if local.z > 0.0 else "ahead of you") if absf(local.z) > absf(local.x) else ("on your right" if local.x > 0.0 else "on your left")
	told.emit("\"%s...\"\nsomebody calls, %s" % [members[Player.mine.peer].name, side], 4.0)
	house.play_at(&"call", from + Vector3.UP * 1.5, 4.0, 40.0)


@rpc("any_peer", "call_local", "reliable")
func _grab() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or phase != &"running" or not is_ghost(peer) or members[peer].unseen:
		return
	var player: Player = Player.all[peer]
	for id: int in seekers():
		var other: Player = Player.all[id]
		if state_of(id) == "hidden" and not gave_away(id):
			continue
		if other.global_position.distance_to(player.global_position) < PLAYER_CATCH_REACH and sees(player.global_position, other.global_position):
			catch(id)
			return


## Whether no wall stands between two people.
func sees(from: Vector3, to: Vector3) -> bool:
	var ask := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.4, to + Vector3.UP * 0.9, Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(ask).is_empty()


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


# ---------------------------------------------------------------- what the own screen shows of it
func _refresh() -> void:
	var running := phase in [&"running", &"results"]
	for i in _items.size():
		var there: bool = running and i < board.items.size() and board.items[i].by <= 0
		_show_item(i, there)
		_items[i].enabled = there and board.items[i].by == 0
	for i in _batteries.size():
		var there: bool = running and i < board.batteries.size() and board.batteries[i].there
		_batteries[i].visible = there
		_batteries[i].enabled = there
		if there:
			_batteries[i].global_position = board.batteries[i].at
	var mine := Player.mine
	var own := mine.peer if mine else 0
	var seeking: bool = running and members.has(own) and members[own].role == "seeker"
	for i in _hides.size():
		var here: bool = seeking and members[own].spot == i and members[own].state == "hidden"
		_hides[i].enabled = seeking
		_hides[i].prompt = "Come out" if here else "Hide"
	_altar.enabled = seeking
	_altar.prompt = "Put them on the altar" if carried_by(own) > 0 else "Light incense for a friend"
	_apply_own_state()


## Items lie in their places or stand in a row on the altar.
func _show_item(i: int, there: bool) -> void:
	var item := _items[i]
	item.visible = there
	if not there:
		return
	var id: String = board.items[i].id
	if item.get_meta("id", "") != id:
		if item.has_node("Model"):
			item.get_node("Model").free()
		var model: Node3D = load(Relics.ITEMS[id].model).instantiate()
		model.name = "Model"
		model.scale = Vector3.ONE * float(Relics.ITEMS[id].scale) * 0.7
		item.add_child(model)
		item.set_meta("id", id)
	if board.items[i].by == -1:
		var across := house.altar().global_basis.x
		item.global_position = house.altar().global_position + across * (i - 2) * 0.24
	else:
		item.global_position = board.items[i].at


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
	mine.motion.pace = GHOST_SPEED if playing and is_ghost(mine.peer) and not members[mine.peer].unseen else 1.0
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
	Player.mine.view.set_first_person(false)
