extends SceneTree
## One player of `tools/server_test.py`: joins a real server, walks, plays a match, drives, lives
## through a horror night and writes down what it saw. More words: `tcp`, `part=walk,match,drive,horror`.
## godot --headless --path games/island -s tests/server_test.gd -- <address:port> <players> <number> <file for the notes>

const WALK_SECONDS := 10.0
const MATCH_SECONDS := 25.0
const DRIVE_SECONDS := 5.0
const NIGHT_SECONDS := 40.0

var _net: Node
var _main: Node
var _notes := {"tracks": [], "answers": [], "ping": [], "loss": [], "seats": [], "drive": [], "ghost": [], "checks": {}}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var count := int(args[1])
	var number := int(args[2])
	_main = load("res://core/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	root.get_node("Controls").without_mouse = true
	_net = root.get_node("Net")
	_net.me = {"name": "Tester %d" % number, "look": {}}
	var places: Node = _main.get_node("Island/Places")
	await _until(func() -> bool: return not places.loading, 60.0)
	await _seconds(1.0)
	var started := Time.get_ticks_msec()
	if "tcp" in args:
		_net.direct_for = 0.0                  # straight to the way for homes without UDP
	_net.join(args[0])
	await _until(func() -> bool: return _net.online(), 20.0)
	_notes.checks["joined"] = _net.online()
	if _net.online():
		_notes["join_ms"] = Time.get_ticks_msec() - started
		var players: Node = _main.get_node("Players")
		await _until(func() -> bool: return players.get_child_count() == count, 90.0)
		_notes.checks["sees everybody"] = players.get_child_count() == count
		var parts := "walk,match,drive,horror"
		for arg in args:
			parts = arg.trim_prefix("part=") if arg.begins_with("part=") else parts
		if "walk" in parts:
			await _walk(players, number)
		if "match" in parts:
			await _match(number)
		if "drive" in parts:
			await _drive(number)
		if "horror" in parts:
			await _haunt()
	_notes.checks["the server is still there"] = _net.online()
	FileAccess.open(args[3], FileAccess.WRITE).store_string(JSON.stringify(_notes))
	await _seconds(2.0)
	quit()


## Everybody walks and writes down where they are and where they see the others.
func _walk(players: Node, number: int) -> void:
	var me: Node3D = players.get_node(str(_net.my_id()))
	var ground: Node = _main.get_node("Island/Terrain")
	me.teleport(Vector3(number * 3.0, ground.height_at(number * 3.0, 160) + 0.1, 160), 0.0)
	await _seconds(2.0)
	_press(KEY_W, true)
	var enet: ENetPacketPeer = _net.multiplayer.multiplayer_peer.get_peer(1)
	var end := Time.get_ticks_msec() + WALK_SECONDS * 1000
	while Time.get_ticks_msec() < end:
		await physics_frame
		var seen := {}
		for p: Node3D in players.get_children():
			seen[p.name] = [p.global_position.x, p.global_position.z]
		_notes.tracks.append([Time.get_unix_time_from_system(), seen])
		_notes.ping.append(enet.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
		_notes.loss.append(enet.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) / float(ENetPacketPeer.PACKET_LOSS_SCALE))
	_notes["id"] = _net.my_id()
	_press(KEY_W, false)


## Joins the port match, shoots at bots and measures how long the server takes to answer.
func _match(number: int) -> void:
	var game: Node = _main.get_node("Island/Places").find_child("Match", true, false)
	var me: Node3D = load("res://player/player.gd").mine
	var bots: Dictionary = load("res://activities/bot.gd").all
	var team := number % 2
	var board: Node3D = game.get_node("../Team_%s" % ["red", "blue"][team])
	me.teleport(board.global_position + Vector3(-1.5, -1.4, 0), -PI / 2)
	await _seconds(1.0)
	board.use()
	await _until(func() -> bool: return game.phase == &"running" and game.members.has(me.peer), 15.0)
	_notes.checks["the match runs"] = game.phase == &"running" and game.members.has(me.peer)
	await _seconds(2.5)
	var before := {}
	for id: int in bots:
		before[id] = bots[id].global_position
	var end := Time.get_ticks_msec() + MATCH_SECONDS * 1000
	while Time.get_ticks_msec() < end:
		for bot: Node3D in bots.values().filter(func(b: Node3D) -> bool: return game.team_of(b.peer) != team and b.health > 1):
			var health: int = bot.health
			var asked := Time.get_ticks_usec()
			bot.take_hit(1, &"body")
			await _until(func() -> bool: return not is_instance_valid(bot) or bot.health != health, 1.0)
			_notes.answers.append((Time.get_ticks_usec() - asked) / 1000.0)
			break
		await _seconds(0.3)
	var moved := 0
	for id: int in bots:
		moved += int(before.has(id) and bots[id].global_position.distance_to(before[id]) > 4.0)
	_notes.checks["bots walk"] = bots.is_empty() or moved >= bots.size() / 2
	_notes["scores"] = game.scores


## The first player drives a car, the second sits beside, the others watch. Everybody notes how far the car is.
func _drive(number: int) -> void:
	var car: Node3D = _main.find_child("BazaarCoupe", true, false)
	var me: Node3D = load("res://player/player.gd").mine
	me.teleport(car.to_global(car.seats[number].entry if number < 2 else Vector3(4.0 + number, 0.5, 0.0)) + Vector3.UP * 0.2, 0.0)
	await _seconds(2.0)
	if number < 2:
		var asked := Time.get_ticks_usec()
		car.ask_board(number)
		await _until(func() -> bool: return car.seats[number].occupant == me.peer, 5.0)
		_notes.seats.append((Time.get_ticks_usec() - asked) / 1000.0)
	_notes.checks["the car has its driver"] = await _until(func() -> bool: return car.seats[0].occupant != 0 and car.seats[1].occupant != 0, 10.0)
	await _seconds(1.0)
	var start := car.global_position
	if number == 0:
		_press(KEY_W, true)
	var end := Time.get_ticks_msec() + DRIVE_SECONDS * 1000
	while Time.get_ticks_msec() < end:
		await physics_frame
		_notes.drive.append([Time.get_unix_time_from_system(), car.global_position.distance_to(start)])
	if number == 0:
		_press(KEY_W, false)
		_press(KEY_SPACE, true)
	await _seconds(3.0)
	_notes.checks["the car drove"] = car.global_position.distance_to(start) > 4.0
	_notes["car"] = [car.global_position.x, car.global_position.y, car.global_position.z]
	if number < 2:
		car.ask_exit()
		_notes.checks["got out"] = await _until(func() -> bool: return car.seats[number].occupant == 0 and me.seat == null, 5.0)
	_press(KEY_SPACE, false)


## A night in the school for everybody: the ghost is moved by the server, each player notes where they see her.
func _haunt() -> void:
	var night: Node3D = _main.get_node("Island/Places").find_child("School", false, false).get_node("Night")
	var pad: Node3D = night.get_node("Pad_hunt")
	var me: Node3D = load("res://player/player.gd").mine
	me.teleport(night.to_global(Vector3(pad.position.x, 0.05, 1.3)), 0.0)
	await _seconds(1.5)
	pad.use()
	_notes.checks["the night starts with everybody"] = await _until(func() -> bool: return night.phase == &"running" and night.members.size() == _net.people.size(), 60.0)
	_notes.checks["sees the ghost"] = await _until(func() -> bool: return night.ghost_at != Vector3.ZERO and night._mood.ghost != null, 5.0)
	var end := Time.get_ticks_msec() + NIGHT_SECONDS * 1000
	while Time.get_ticks_msec() < end and night.phase == &"running":
		await physics_frame
		_notes.ghost.append([Time.get_unix_time_from_system(), night.ghost_at.x, night.ghost_at.y, night.ghost_at.z])


func _press(code: Key, down: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = down
	Input.parse_input_event(key)


func _until(what: Callable, most: float) -> bool:
	var end := Time.get_ticks_msec() + most * 1000
	while not what.call() and Time.get_ticks_msec() < end:
		await process_frame
	return what.call()


func _seconds(s: float) -> void:
	await create_timer(s).timeout
