class_name HideSeek
extends MiniGame
## Hide and seek in one of the two villages. Join at its board. Hiders have 40 seconds, and may turn into a village
## thing and lock in place; the seeker is blind for that time and then catches by touch. Those who are found help to
## seek. Three rounds. Alone you seek computer hiders.

const VILLAGES := [
	{"name": "Bangladeshi village", "centre": Vector2(-320, 490), "radius": 36.0},
	{"name": "Japanese village", "centre": Vector2(-300, -380), "radius": 36.0},
]
const GATHER := 15.0
const HIDE := 40.0
const SEEK := 150.0
const PAUSE := 9.0
const RESULTS := 14.0
const ROUNDS := 3
const TAUNT_EVERY := 30.0
const TOUCH := 1.25
const BOTS := {-1: "Mitu", -2: "Sora", -3: "Bablu", -4: "Hana"}
const DECOYS := 18
const POINTS := {"hidden": 100, "catch": 50, "taunt": 10}
const WATCH := 45.0

var _boards: Array[Vector3] = []
var _things := {}                      # id -> [prop node, kind]
var _decoys: Array[Node3D] = []
var _decoys_shown := ""
var _border: Node3D
var _border_village := -1
var _blind: CanvasLayer
var _frozen := false
var _hidden_people := {}               # peer -> true while their model is hidden
var _taunt := 0.0
var _clock := 0.0


func _ready() -> void:
	title = "Hide and seek"
	most_members = 8
	super()
	_blind = CanvasLayer.new()
	_blind.layer = 10
	add_child(_blind)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.01, 0.02)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blind.add_child(shade)
	IslandUI.fill(shade)
	_blind.hide()
	await get_tree().physics_frame
	await get_tree().physics_frame
	for i in VILLAGES.size():
		var centre: Vector2 = VILLAGES[i].centre
		var at := _open_spot(centre, 14.0, 1.4, RandomNumberGenerator.new())
		_boards.append(at)
		var board := GameKit.sign_board(self, "Hide and seek", "Play hide and seek", Color(0.42, 0.16, 0.32))
		board.position = at
		board.rotation.y = atan2(centre.x - at.x, centre.y - at.z) + PI
		GameKit.lamp(board, Vector3(0, 2.5, 0), 3.0, 12.0)
		board.used.connect(_on_board.bind(i))


func fresh() -> Dictionary:
	return {"village": 0, "stage": "gather", "left": 0.0, "round": 0, "props": {}, "decoys": []}


func may_join() -> bool:
	return phase in [&"open", &"countdown"]


func _on_board(peer: int, village: int) -> void:
	if peer != multiplayer.get_unique_id():
		return
	if members.has(peer):
		_start_now.rpc_id(1)
	elif phase == &"open":
		_pick.rpc_id(1, village)
		ask_join()
	elif phase == &"countdown" and data.village == village:
		ask_join()
	else:
		Hud.say("A game is on in the %s. Wait for it to end." % VILLAGES[data.village].name)


## The first to join chooses the village.
@rpc("any_peer", "call_local", "reliable")
func _pick(village: int) -> void:
	if multiplayer.is_server() and phase == &"open" and members.is_empty():
		data.village = clampi(village, 0, VILLAGES.size() - 1)


func details_for(_peer: int) -> Dictionary:
	return {}


@rpc("any_peer", "call_local", "reliable")
func _start_now() -> void:
	if multiplayer.is_server() and members.has(multiplayer.get_remote_sender_id()) and phase == &"countdown" and data.left > 3.0:
		data.left = 3.0
		sync()


# ---------------------------------------------------------------- places
## A flat free spot within `reach` of a village centre.
func _open_spot(centre: Vector2, reach: float, room: float, dice: RandomNumberGenerator) -> Vector3:
	var space := get_world_3d().direct_space_state
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = room
	ball.collision_mask = Layers.WORLD
	var at := Vector3.ZERO
	for attempt in 80:
		var p := centre + Vector2.from_angle(dice.randf() * TAU) * sqrt(dice.randf()) * reach
		var ground := Terrain.current.height_at(p.x, p.y)
		at = Vector3(p.x, GameKit.floor_at(get_world_3d(), p.x, p.y, ground + 1.2), p.y)
		ball.transform.origin = at + Vector3.UP * (room + 0.15)
		if at.y > 0.3 and absf(at.y - ground) < 0.8 and space.intersect_shape(ball, 1).is_empty():
			break
	return at


# ---------------------------------------------------------------- host rules
func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	for peer: int in members.keys():
		if peer > 0 and (gone(peer) or Player.all[peer].seat != null):
			drop(peer)
	var humans := _humans()
	if humans.is_empty():
		if phase != &"open":
			_finish_all()
		return
	match phase:
		&"open":
			data.left = GATHER
			_go(&"countdown", "gather")
		&"countdown":
			data.left -= delta
			if data.left <= 0.0:
				data.round = 0
				for peer: int in humans:
					members[peer] = {"seeker": false, "found": false, "points": 0}
				_new_round()
		&"running":
			_run(delta)
		&"results":
			data.left -= delta
			if data.left <= 0.0:
				_finish_all()


func gone(peer: int) -> bool:
	if super(peer):
		return true
	var centre: Vector2 = VILLAGES[data.village].centre
	var at: Vector3 = Player.all[peer].global_position
	return Vector2(at.x, at.z).distance_to(centre) > VILLAGES[data.village].radius + 20.0


func _humans() -> Array:
	return members.keys().filter(func(id: int) -> bool: return id > 0)


func _finish_all() -> void:
	members = {}
	var village: int = data.village
	data = fresh()
	data.village = village
	phase = &"open"
	sync()


func _go(to: StringName, stage: String) -> void:
	data.stage = stage
	phase = to
	phase_changed.emit(to)
	sync()


func _new_round() -> void:
	var humans := _humans()
	data.round += 1
	for bot: int in BOTS:
		members.erase(bot)
	data.props = {}
	for peer: int in humans:
		members[peer] = {"seeker": false, "found": false, "points": members[peer].get("points", 0)}
	var seekers := 2 if humans.size() >= 6 else 1
	for i in seekers:
		members[humans[(data.round - 1 + i * 3) % humans.size()]].seeker = true
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	var village: Dictionary = VILLAGES[data.village]
	data.decoys = []
	for i in DECOYS:
		data.decoys.append([_open_spot(village.centre, village.radius - 2.0, 0.55, dice), dice.randi() % HideProps.NAMES.size(), dice.randf() * TAU])
	if humans.size() == 1:
		for bot: int in BOTS:
			members[bot] = {"seeker": false, "found": false, "points": 0}
			data.props[bot] = {"kind": dice.randi() % HideProps.NAMES.size(), "locked": true, "at": _open_spot(village.centre, village.radius - 3.0, 0.6, dice), "yaw": dice.randf() * TAU}
	data.left = HIDE
	_taunt = TAUNT_EVERY
	_go(&"running", "hide")


func _hiders() -> Array:
	return members.keys().filter(func(id: int) -> bool: return not members[id].seeker and not members[id].found)


func _spot_of(id: int) -> Vector3:
	return data.props[id].at if id < 0 else Activity.position_of(id)


func _run(delta: float) -> void:
	data.left -= delta
	if data.stage == "pause":
		if data.left <= 0.0:
			if data.round >= ROUNDS:
				_end()
			else:
				_new_round()
		return
	var humans := _humans()
	if not humans.any(func(id: int) -> bool: return members[id].seeker):
		var free := _hiders().filter(func(id: int) -> bool: return id > 0)
		if free.is_empty():
			_end()
			return
		members[free.pick_random()].seeker = true
		sync()
	if data.stage == "hide":
		if data.left <= 0.0:
			data.stage = "seek"
			data.left = SEEK
			sync()
			_roll.rpc()
		return
	_catch()
	_taunt -= delta
	if _taunt <= 0.0:
		_taunt = TAUNT_EVERY
		var places := PackedVector3Array()
		for id: int in _hiders():
			places.append(_spot_of(id))
			members[id].points += POINTS.taunt
		_call_out.rpc(places)
		sync()
	if _hiders().is_empty() or data.left <= 0.0:
		for id: int in _hiders():
			members[id].points += POINTS.hidden
		data.stage = "pause"
		data.left = PAUSE
		sync()


func _catch() -> void:
	for seeker: int in _humans():
		if not members[seeker].seeker:
			continue
		var at := Activity.position_of(seeker)
		for id: int in _hiders():
			var there := _spot_of(id)
			if Vector2(at.x - there.x, at.z - there.z).length() < TOUCH and absf(at.y - there.y) < 1.8:
				members[id].found = true
				members[id].seeker = id > 0
				members[seeker].points += POINTS.catch
				data.props.erase(id)
				_found.rpc(id, seeker, there)
				sync()


func _end() -> void:
	var best := 0
	for id: int in _humans():
		if best == 0 or members[id].points > members[best].points:
			best = id
	if best != 0:
		records[player_name(best)] = records.get(player_name(best), 0) + 1
		save_records()
	data.left = RESULTS
	_go(&"results", "over")


@rpc("any_peer", "call_local", "reliable")
func _become(kind: int, locked: bool) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or phase != &"running" or not peer in _hiders():
		return
	if kind < 0:
		data.props.erase(peer)
		if locked:
			data.props[peer] = {"kind": -1, "locked": true, "at": Activity.position_of(peer), "yaw": 0.0}
	else:
		data.props[peer] = {"kind": mini(kind, HideProps.NAMES.size() - 1), "locked": locked, "at": Activity.position_of(peer), "yaw": Player.all[peer].facing}
	sync()


## The drum roll that lets the seekers loose.
@rpc("authority", "call_local", "reliable")
func _roll() -> void:
	var centre: Vector2 = VILLAGES[data.village].centre
	GameKit.sound(self, "games/drum.wav", Vector3(centre.x, Terrain.current.height_at(centre.x, centre.y) + 2.0, centre.y), 6.0)


@rpc("authority", "call_local", "reliable")
func _call_out(places: PackedVector3Array) -> void:
	for at in places:
		GameKit.sound(self, "games/taunt.wav", at + Vector3.UP * 0.6, 2.0, randf_range(0.9, 1.15))


@rpc("authority", "call_local", "reliable")
func _found(id: int, seeker: int, at: Vector3) -> void:
	GameKit.sound(self, "games/whistle.wav", at + Vector3.UP, -4.0, 1.2)
	Hud.say("%s found %s!" % [player_name(seeker), player_name(id)])


func player_name(peer: int) -> String:
	return BOTS[peer] if peer < 0 else super(peer)


func record_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for who: String in records:
		lines.append("%s  %d games won" % [who, records[who]])
	return lines


func shows_place(peer: int, to: int) -> bool:
	return peer == to or phase != &"running" or not peer in _hiders()


# ---------------------------------------------------------------- own player and pictures
func _is_hider(id: int) -> bool:
	return phase == &"running" and members.has(id) and not members[id].get("seeker", false) and not members[id].get("found", false)


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if not playing() or not Controls.active():
		return
	var me := Player.mine.peer
	if not _is_hider(me):
		return
	var mine: Dictionary = data.props.get(me, {"kind": -1, "locked": false})
	for i in 5:
		if event.is_action_pressed("slot_%d" % (i + 1)) and not mine.locked:
			_become.rpc_id(1, i if i < 4 else -1, false)
			get_viewport().set_input_as_handled()
	if event.is_action_pressed("fire") and Player.mine.is_on_floor():
		_become.rpc_id(1, mine.kind, not mine.locked)
		get_viewport().set_input_as_handled()


func _applied() -> void:
	if not is_inside_tree() or _blind == null:
		return
	var key_ := str(data.get("decoys", []))
	if key_ != _decoys_shown:
		_decoys_shown = key_
		for thing in _decoys:
			thing.queue_free()
		_decoys.clear()
		for decoy: Array in data.get("decoys", []):
			var thing := HideProps.make(decoy[1])
			thing.position = decoy[0]
			thing.rotation.y = decoy[2]
			add_child(thing)
			_decoys.append(thing)
	var village: int = data.get("village", 0) if phase != &"open" else -1
	if village != _border_village:
		_border_village = village
		if _border:
			_border.queue_free()
			_border = null
		if village >= 0:
			_border = _build_border(VILLAGES[village])


## Stakes with flags all round the playing area.
func _build_border(village: Dictionary) -> Node3D:
	var border := Node3D.new()
	add_child(border)
	const STAKES := 56
	var spots: Array[Vector3] = []
	for i in STAKES:
		var p: Vector2 = village.centre + Vector2.from_angle(TAU * i / STAKES) * (village.radius + 0.6)
		spots.append(Vector3(p.x, Terrain.current.height_at(p.x, p.y), p.y))
	for i in STAKES:
		GameKit.rod(border, 0.045, 0.035, 1.3, GameKit.wood(), spots[i] + Vector3.UP * 0.65)
		GameKit.bunting(border, spots[i] + Vector3.UP * 1.25, spots[(i + 1) % STAKES] + Vector3.UP * 1.25, 9)
		if i % 7 == 0:
			GameKit.lamp(border, spots[i] + Vector3.UP * 1.45, 3.5, 16.0)
	return border


func _process(delta: float) -> void:
	if not multiplayer.is_server() and phase != &"open":
		data.left = data.get("left", 0.0) - delta
	_show_things()
	_hold_own()
	super(delta)


## The props in place of the hiders who turned into one.
func _show_things() -> void:
	var wanted := {}
	if phase == &"running":
		for id: int in data.get("props", {}):
			if data.props[id].kind >= 0 and (id < 0 or Player.all.has(id)):
				wanted[id] = data.props[id]
	for id: int in _things.keys():
		if not wanted.has(id) or _things[id][1] != wanted[id].kind:
			_things[id][0].queue_free()
			_things.erase(id)
	for id: int in wanted:
		if not _things.has(id):
			var node := HideProps.make(wanted[id].kind)
			add_child(node)
			node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			_things[id] = [node, wanted[id].kind]
		var thing: Node3D = _things[id][0]
		var prop: Dictionary = wanted[id]
		thing.global_position = prop.at if prop.locked or id < 0 else Player.all[id].get_global_transform_interpolated().origin
		thing.rotation.y = prop.yaw
	for id: int in Player.all:
		var away: bool = wanted.has(id)
		if away != _hidden_people.has(id):
			Player.all[id].human.visible = not away
			if away:
				_hidden_people[id] = true
			else:
				_hidden_people.erase(id)


## The seeker waits blind, a locked hider does not move, and nobody leaves the area.
func _hold_own() -> void:
	var player := Player.mine
	if not player:
		return
	var me := player.peer
	var blind: bool = playing() and phase == &"running" and data.stage == "hide" and members[me].get("seeker", false)
	var freeze: bool = blind or _is_hider(me) and data.props.get(me, {}).get("locked", false)
	_blind.visible = blind
	if freeze != _frozen:
		_frozen = freeze
		player.motion.control = not freeze
	if playing() and phase == &"running":
		var village: Dictionary = VILLAGES[data.village]
		var off: Vector2 = Vector2(player.global_position.x, player.global_position.z) - village.centre
		if off.length() > village.radius:
			var back: Vector2 = village.centre + off.limit_length(village.radius - 0.4)
			player.teleport(Vector3(back.x, maxf(player.global_position.y, Terrain.current.height_at(back.x, back.y) + 0.2), back.y))
			Hud.say("That is the edge of the game.")


func screen() -> Dictionary:
	var player := Player.mine
	var village: Dictionary = VILLAGES[data.get("village", 0)]
	if members.is_empty() or not playing() and Vector2(player.global_position.x, player.global_position.z).distance_to(village.centre) > WATCH:
		return {}
	var leave := "%s: stop" % key("menu")
	match phase:
		&"countdown":
			return {"headline": "Hide and seek starts in %d" % ceili(data.left),
				"hint": "%d playing. Friends join at this board. %s on the board: start now.   %s" % [members.size(), key("use"), leave]} if playing() else {}
		&"results":
			return {"headline": "Hide and seek is over\n" + _scores()}
		&"running":
			if data.stage == "pause":
				return {"headline": "Round %d of %d is over\n%s" % [data.round, ROUNDS, _scores()]}
			var left := ceili(maxf(data.left, 0.0))
			var headline := "Round %d of %d   %s %d   %d still hidden" % [data.round, ROUNDS, "Hide!" if data.stage == "hide" else "Time", left, _hiders().size()]
			if not playing():
				return {"headline": headline}
			if members[player.peer].get("seeker", false):
				return {"headline": headline, "hint": "%s   %s" % ["Wait while they hide." if data.stage == "hide" else "You seek. Touch people and things to catch them.", leave]}
			var mine: Dictionary = data.props.get(player.peer, {})
			if mine.get("locked", false):
				return {"headline": headline, "hint": "Locked. Click %s to move again.   %s" % [key("fire"), leave]}
			return {"headline": headline, "hint": "%s pot   %s crate   %s basket   %s lantern   %s yourself\nClick %s to lock in place.   %s" % [
				key("slot_1"), key("slot_2"), key("slot_3"), key("slot_4"), key("slot_5"), key("fire"), leave]}
	return {}


func won(peer: int) -> bool:
	return members.has(peer) and members.values().all(func(m: Dictionary) -> bool: return m.points <= members[peer].points)


func _scores() -> String:
	var order := _humans()
	order.sort_custom(func(a: int, b: int) -> bool: return members[a].get("points", 0) > members[b].get("points", 0))
	return "\n".join(order.map(func(id: int) -> String: return "%s   %d" % [player_name(id), members[id].get("points", 0)]))
