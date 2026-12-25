extends SceneTree
## Four copies of the game on this PC: a host and the friends a, b and c. One command starts all of them:
## godot --headless --path games/island -s tests/net_test.gd            (add "-- lag" for a bad connection,
## "-- server" for a host without a player, like a server without a screen, with the friends a and b)
## "-- part=world", "part=match" or "part=hunt" runs one third of it in about a minute; without it, all.
## The copies wait for each other through small files; every copy checks what it sees.

const PORT := 25110
const LAG_PORT := 25111
const WAIT := 60.0

var _role := "host"
var _folder := ""
var _lagged := false
var _part := ""
var _dedicated := false
var _failed := 0
var _net: Node
var _main: Node
var _players: Dictionary
var _bots: Dictionary
var _messages: Array[String] = []
var _closed := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var value := argument.get_slice("=", 1)
		match argument.get_slice("=", 0):
			"role": _role = value
			"folder": _folder = value
			"lag": _lagged = true
			"server": _dedicated = true
			"part": _part = value
	if _folder.is_empty():
		_folder = OS.get_user_data_dir().path_join("net_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(_folder)
	_main = load("res://core/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	_net = root.get_node("Net")
	_net.port = PORT
	_net.me = {"name": _role, "look": {}}
	_players = load("res://player/player.gd").all
	_bots = load("res://activities/bot.gd").all
	root.get_node("Controls").without_mouse = true
	_main.get_node("Hud").social.message.connect(func(text: String) -> void: _messages.append(text))
	_net.closed.connect(func(reason: String) -> void: _closed = reason)
	_add_barrels()
	await call("_play_" + ("server" if _dedicated and _role == "host" else "guest" if _dedicated else _role))
	print("%s: %s" % [_role, "ALL PASSED" if _failed == 0 else "%d FAILED" % _failed])
	_say("done")
	if _role == "host":
		quit(_failed)


# ---------------------------------------------------------------- the four parts
func _play_host() -> void:
	var link: RefCounted
	if _lagged:
		link = load("res://tests/lag_link.gd").new()
		_check(link.start(LAG_PORT, PORT) == OK, "the bad connection is ready")
	_check(_net.host() == OK, "hosting on port %d" % PORT)
	var friends := ["a", "b"] if _part == "world" else ["a", "b", "c"]
	var copies := _start(friends)
	await _everybody_here(3)
	await _shared_parts()
	if _runs("hunt"):
		await _leaving()
	_net.leave()
	_say("host_left")
	for role: String in friends.slice(1):
		await _hear(role, "done")
	await _finish(copies)
	if link:
		link.stop()


func _start(roles: Array) -> Dictionary:
	var copies := {}
	for role: String in roles:
		var arguments := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", _folder.path_join(role + ".log"),
				"-s", "tests/net_test.gd", "--", "role=" + role, "folder=" + _folder]
		if _lagged:
			arguments.append("lag")
		if _dedicated:
			arguments.append("server")
		if _part:
			arguments.append("part=" + _part)
		copies[role] = OS.create_process(OS.get_executable_path(), arguments)
	return copies


## Ends the other copies and takes over what they checked.
func _finish(copies: Dictionary) -> void:
	await _seconds(1.0)
	for role: String in copies:
		if OS.is_process_running(copies[role]):
			OS.kill(copies[role])
		var log := FileAccess.get_file_as_string(_folder.path_join(role + ".log"))
		for line: String in log.split("\n"):
			if line.begins_with("pass") or line.begins_with("FAIL") or line.contains("SCRIPT ERROR"):
				print("  %s  %s" % [role, line])
				_failed += int(not line.begins_with("pass"))


func _play_a() -> void:
	await _join()
	await _everybody_here(3)
	await _shared_parts()
	if not _runs("hunt"):
		await _hear("host", "host_left")
		return
	# the connection of a is lost while driving in the hunt
	var car := _car()
	await _hear("host", "lose_a")
	_me().teleport(car.to_global(car.seats[0].entry) + Vector3.UP * 0.2)
	await _seconds(0.6)
	car.ask_board(0)
	await _until(func() -> bool: return _me().seat == car.seats[0])
	_check(_me().seat == car.seats[0], "I drive in the hunt")
	_press(KEY_W, true)
	await _seconds(1.0)
	print("a: %s" % ("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed))
	_say("driving")
	OS.kill(OS.get_process_id())


func _play_b() -> void:
	await _join()
	await _everybody_here(3)
	await _shared_parts()
	if _runs("hunt"):
		await _rejoin()
	await _hear("host", "host_left")
	await _until(func() -> bool: return _closed != "" and _players.is_empty())
	_check(_closed.contains("host"), "told that the host is gone: " + _closed)
	await _seconds(0.3)
	var car := _car()
	_check(car.seats[1].occupant == 0 and car.global_position.distance_to(car.parking_place.origin) < 1.0, "the car is parked and empty again")
	_check(_door().state == 0 and not _barrel(1).gone, "doors and barrels are as new")
	_net.play_alone()
	await _seconds(0.5)
	_check(_players.size() == 1 and _me() != null and _me().seat == null, "playing alone afterwards works")


func _rejoin() -> void:
	await _hear("host", "b_leaves")
	_net.leave()
	await _seconds(0.3)
	_check(_players.is_empty() and _activity("IslandHunt").phase == &"open", "after leaving a hunt nothing of it stays")
	await _hear("host", "b_back")
	await _join()
	await _until(func() -> bool: return _players.size() == 2)
	await _seconds(1.0)
	var car := _car()
	_me().teleport(car.to_global(car.seats[1].entry) + Vector3.UP * 0.2)
	await _seconds(0.6)
	car.ask_board(1)
	await _seconds(2.0)
	print("      car at %s, speed %.2f, seats %s, me at %s" % [car.global_position, car.current_velocity().length(), str([car.seats[0].occupant, car.seats[1].occupant]), _me().global_position])
	_check(_me() != null and _me().seat == car.seats[1], "back in the game, the seats still work")
	_say("seated")


func _play_c() -> void:
	if _runs("match"):
		await _late_in_a_match()
	if _runs("hunt"):
		await _late_in_a_hunt()


func _late_in_a_match() -> void:
	await _hear("host", "c_joins")
	await _join()
	await _until(func() -> bool: return _players.size() == 4)
	await _seconds(2.0)
	var game := _activity("Match")
	var host_sees: Dictionary = str_to_var(_told("host", "match_now"))
	_check(_players.size() == 4, "late in a match: I see %d of 4 players" % _players.size())
	_check(game.phase == &"running" and game.members.size() == 8 and _bots.size() == 6, "late: the match runs, %d members, %d bots" % [game.members.size(), _bots.size()])
	_check(game.scores[0] >= host_sees.scores[0] and game.scores[1] >= host_sees.scores[1], "late: the score is %s" % str(game.scores))
	_check(_bots.has(host_sees.bot) and _bots[host_sees.bot].health == 50, "late: a wounded bot is wounded")
	if _runs("world"):
		_check(_door().state == 1, "late: the open door is open")
	_check(_barrel(2).gone, "late: the exploded barrel is gone")
	_check(absf(_hour() - host_sees.hour) < 0.3, "late: the clock says %.1f" % _hour())
	_check(_car().global_position.distance_to(host_sees.car) < 1.0, "late: the car is where it was left")
	_say("c_seen")
	await _hear("host", "c_leaves")
	_net.leave()
	await _seconds(0.3)
	_check(_players.is_empty() and game.phase == &"open" and _bots.is_empty(), "after leaving no match and no bots stay")
	_check(_door().state == 0 and not _barrel(2).gone, "after leaving doors and barrels are as new")
	_check(_car().global_position.distance_to(_car().parking_place.origin) < 1.0, "after leaving the car is parked")
	_say("c_left")


func _late_in_a_hunt() -> void:
	await _hear("host", "c_back")
	await _join()
	var hunt := _activity("IslandHunt")
	await _until(func() -> bool: return _players.size() == 4 and hunt.members.has(_net.my_id()))
	await _seconds(1.5)
	_check(hunt.phase == &"running" and hunt.members.size() == 4, "late in a hunt: it runs with %d" % hunt.members.size())
	_check(_me().ghost, "late in a hunt: I start as a ghost")
	_check(hunt.caches.spots.size() >= 10 and 0 in hunt.caches.gone and not hunt.caches.get_node("Gun_0").visible, "late in a hunt: the taken gun is gone for me too")
	_check(_players[_id("b")].ghost and not _players[_id("a")].ghost, "late in a hunt: b is a ghost, a is not")
	_say("c_ghost")
	await _hear("host", "c_leaves_hunt")
	_net.leave()


# ---------------------------------------------------------------- with a host that nobody plays on
func _play_server() -> void:
	_check(_net.host(true) == OK, "a server on port %d" % PORT)
	var copies := _start(["a", "b"])
	_say("started")
	await _until(func() -> bool: return _players.size() == 2)
	_check(_players.size() == 2 and not _net.people.has(1), "two friends, and no person for the server")
	await _hear("a", "done")
	await _hear("b", "done")
	await _finish(copies)


func _play_guest() -> void:
	await _join()
	await _until(func() -> bool: return _players.size() == 2)
	_check(_players.size() == 2 and _net.people.size() == 2 and not _net.people.has(1), "the friends list has the two of us only")
	await _meet("here", ["a", "b"])
	var game := _activity("Match")
	if _role == "a":
		await _walk_up_and_use(game.get_node("../Team_red"))
	await _until(func() -> bool: return game.phase != &"open" and game.members.size() == 8)
	_check(game.members.size() == 8 and _bots.size() == 7, "a friend starts a match on the server")
	await _meet("match", ["a", "b"])
	if _role == "a":
		game.ask_leave()
	await _until(func() -> bool: return game.phase == &"open")
	_check(game.phase == &"open", "the match ends when its last player leaves")
	var hunt := _activity("IslandHunt")
	await _meet("vote", ["a", "b"])
	if _role == "a":
		hunt.propose()
	else:
		await _until(func() -> bool: return not hunt.vote.is_empty())
		hunt.answer(true)
	await _until(func() -> bool: return hunt.phase == &"countdown" and hunt.members.size() == 2)
	_check(hunt.phase == &"countdown" and hunt.members.size() == 2, "a friend's vote starts a hunt on the server")
	await _meet("hunt", ["a", "b"])


# ---------------------------------------------------------------- parts everybody plays
func _runs(part: String) -> bool:
	return _part in ["", part]


func _shared_parts() -> void:
	if _runs("world"):
		await _walk_talk_and_write(["host", "a", "b"])
		await _doors_barrels_and_car()
		await _clock()
	if _runs("match"):
		await _port_match()
	if _runs("hunt"):
		await _hunt()


func _join() -> void:
	if _role != "c":
		await _hear("host", "started")
	_closed = ""
	_check(_net.join("127.0.0.1:%d" % (LAG_PORT if _lagged else PORT)) == OK, "joining")
	await _until(func() -> bool: return _net.online())


func _everybody_here(count: int) -> void:
	if _role == "host":
		_say("started")
	await _until(func() -> bool: return _players.size() == count)
	_check(_players.size() == count, "%d of %d players here" % [_players.size(), count])
	await _meet("here", ["host", "a", "b"])


func _walk_talk_and_write(roles: Array) -> void:
	var spot: int = ["host", "a", "b"].find(_role)
	_me().teleport(Vector3(spot * 3.0, _main.get_node("Island/Terrain").height_at(spot * 3.0, 160) + 0.1, 160), 0.0)
	await _seconds(1.5)
	await _meet("placed", roles)
	_traffic()
	await _seconds(3.0)
	_report_traffic("standing")
	var before := {}
	for id: int in _players:
		before[id] = _players[id].global_position
	await _meet("walk", roles)
	_press(KEY_W, true)
	if _role == "host":
		await _watch_walk(_id("a"))
		_report_traffic("walking")
	else:
		await _seconds(3.0)
	_press(KEY_W, false)
	await _seconds(1.0)
	_say("at", var_to_str(_me().global_position))
	await _meet("walked", roles)
	for role: String in roles:
		if role != _role:
			var other: Node3D = _players[_id(role)]
			var off: float = other.global_position.distance_to(str_to_var(_told(role, "at")))
			_check(other.global_position.distance_to(before[_id(role)]) > 3.0 and off < 0.3, "%s walked and stands within %.2f m" % [role, off])
	# voice: everybody talks, everybody hears the others
	await _meet("talk", roles)
	_traffic()
	var heard := await _talk(2.5)
	_report_traffic("everybody talking")
	for role: String in roles:
		if role != _role:
			_check(heard.has(_id(role)), "I hear " + role)
	_messages.clear()
	await _meet("talked", roles)
	_main.get_node("Hud").social.send_chat("hello from " + _role)
	await _seconds(1.5)
	for role: String in roles:
		_check(_messages.any(func(text: String) -> bool: return text.ends_with("hello from " + role)), "chat from " + role)
	await _meet("chatted", roles)


## The host refuses hands from far away.
func _walk_up_and_use(thing: Node3D) -> void:
	_me().teleport(thing.global_position + Vector3(0, -1.0, 0.5))
	await _seconds(1.0)
	thing.use()


func _doors_barrels_and_car() -> void:
	var roles := ["host", "a", "b"]
	var door := _door()
	if _role == "a":
		_me().teleport(door.global_position + Vector3.UP * 0.1)
		await _seconds(0.5)
		door.use()
	await _until(func() -> bool: return door.state == 1)
	_check(door.state == 1, "the door a opened is open")
	await _meet("door", roles)
	if _role == "b":
		_me().teleport(door.global_position + Vector3(0.4, 0.1, 0.4))
	await _seconds(0.5)
	await _meet("both_at_door", roles)
	if _role != "host":
		door.use()
	await _seconds(1.5)
	_say("door_now", str(door.state))
	await _meet("both_pressed", roles)
	_check(door.state == 1 and _told("host", "door_now") == "1" and _told("a", "door_now") == "1", "a and b press at once: it closes, opens, and is the same for all")
	await _meet("same_door", roles)
	await _one_seat_for_two()
	if _role == "a":
		_barrel(1).take_hit(200, &"body", Vector3.FORWARD)
	await _until(func() -> bool: return _barrel(1).gone)
	_check(_barrel(1).gone, "the barrel a shot is gone")
	await _meet("barrel", roles)
	var car := _car()
	var seat: int = ["a", "b"].find(_role)
	if seat >= 0:
		_me().teleport(car.to_global(car.seats[seat].entry) + Vector3.UP * 0.2)
		await _seconds(0.8)
		await _meet("at_car", ["a", "b"])
		car.ask_board(seat)
	await _until(func() -> bool: return car.seats[0].occupant != 0 and car.seats[1].occupant != 0)
	await _seconds(0.5)
	_check(car.seats[0].occupant == _id("a") and car.seats[1].occupant == _id("b"), "a drives, b sits beside")
	_check(_players[_id("a")].seat == car.seats[0] and _players[_id("b")].seat == car.seats[1], "both are shown in the car")
	await _meet("seated", roles)
	var start: Vector3 = car.global_position
	_traffic()
	if _role == "a":
		_press(KEY_W, true)
		await _seconds(1.5)
		print("      driving: throttle %.1f, mine %s, frozen %s, speed %.1f" % [car.throttle, car.is_multiplayer_authority(), car.freeze, car.current_velocity().length()])
		_press(KEY_W, false)
		_press(KEY_SPACE, true)
		await _until(func() -> bool: return car.current_velocity().length() < 0.2)
		await _seconds(0.5)
		_say("car", var_to_str(car.global_position))
	var where: Vector3 = str_to_var(await _hear("a", "car"))
	_report_traffic("one car driving")
	await _seconds(1.5)
	_check(car.global_position.distance_to(start) > 2.0 and car.global_position.distance_to(where) < 0.5, "the car drove %.1f m and stands within %.2f m" % [car.global_position.distance_to(start), car.global_position.distance_to(where)])
	await _meet("drove", roles)
	if seat >= 0:
		car.ask_exit()                      # a still holds the handbrake: it stands on a slope
	await _until(func() -> bool: return car.seats[0].occupant == 0 and car.seats[1].occupant == 0)
	await _seconds(0.5)
	if _role == "a":
		_press(KEY_SPACE, false)
	_check(car.seats[0].occupant == 0 and _players[_id("a")].seat == null and _players[_id("b")].seat == null, "both got out")
	await _meet("out", roles)


func _clock() -> void:
	var clock := _main.get_node("Island/Clock")
	if _role == "host":
		_main.get_node("Island/Daylight").hour = 3.0
		clock._wanted_rain = 0.8
		clock._change = 600.0
	await _seconds(10.0)
	_check(_hour() > 2.9 and _hour() < 3.6, "the clock says %.2f" % _hour())
	_check(_main.get_node("Island/Daylight").rain > 0.1, "it rains here too")
	await _meet("clock", ["host", "a", "b"])


func _port_match() -> void:
	var roles := ["host", "a", "b"]
	var game := _activity("Match")
	if _role == "a":
		await _walk_up_and_use(game.get_node("../Team_red"))
	if _role == "b":
		await _until(func() -> bool: return game.members.size() > 0)
		await _walk_up_and_use(game.get_node("../Team_blue"))
	if _role == "host":
		await _until(func() -> bool: return game.people().size() == 2)
		game.left = 0.1
	await _until(func() -> bool: return game.phase == &"running" and game.members.size() == 8 and _bots.size() == 6)
	_check(game.members.size() == 8 and _bots.size() == 6, "match: %d members, %d bots" % [game.members.size(), _bots.size()])
	await _seconds(2.5)
	await _meet("match", roles)
	_traffic()
	await _seconds(3.0)
	_report_traffic("match with six bots")
	# a shoots a bot of the other team, b shoots a
	var enemy: int = game.members.keys().filter(func(id: int) -> bool: return id < 0 and game.team_of(id) == 1)[0]
	if _role == "a":
		_bots[enemy].take_hit(200, &"body")
	await _until(func() -> bool: return _bots[enemy].health == 0)
	_check(_bots[enemy].health == 0, "the bot a shot is down")
	await _meet("bot_down", roles)
	var a: Node3D = _players[_id("a")]
	# a may be freshly back and protected for a moment, so b shoots again until it counts
	var next := [0]
	await _until(func() -> bool:
		if _role == "b" and Time.get_ticks_msec() > next[0]:
			next[0] = Time.get_ticks_msec() + 700
			a.take_hit(10, &"body")
		return a.health < 100)
	_check(a.health < 100, "b's shot hurts a (%d left)" % a.health)
	await _meet("a_hurt", roles)
	# c comes late
	if _role == "host":
		_barrel(2).take_hit(200, &"body", Vector3.FORWARD)
		var wounded: int = _bots.keys()[0]
		game.set_bot_health(wounded, 50, 0, &"body")
		await _seconds(1.0)
		_say("match_now", var_to_str({"scores": game.scores, "bot": wounded, "hour": _hour(), "car": _car().global_position}))
		_say("c_joins")
		await _hear("c", "c_seen")
		_say("c_leaves")
		await _hear("c", "c_left")
		await _seconds(1.0)
		_check(_players.size() == 3, "c is gone again")
		game.left = 0.1
		await _until(func() -> bool: return game.phase == &"results")
		game.left = 0.1
	await _until(func() -> bool: return game.phase == &"open" and _bots.is_empty())
	_check(game.phase == &"open" and _bots.is_empty(), "the match is over, the bots are gone")
	await _meet("match_over", roles)


func _hunt() -> void:
	var roles := ["host", "a", "b"]
	var hunt := _activity("IslandHunt")
	if _role == "a":
		await _seconds(0.5)
		hunt.propose()
	await _until(func() -> bool: return not hunt.vote.is_empty() or hunt.phase != &"open")
	if _role != "a":
		_check(hunt.vote.get("by", "") == "a", "a's vote is shown")
		hunt.answer(true)
	await _until(func() -> bool: return hunt.phase == &"countdown" and hunt.members.size() == 3)
	_check(hunt.phase == &"countdown" and hunt.members.size() == 3, "the vote passed, %d hunt" % hunt.members.size())
	await _meet("hiding", roles)
	if _role == "host":
		hunt.left = 0.05
	await _until(func() -> bool: return hunt.phase == &"running")
	_check(hunt.phase == &"running", "the hunt runs")
	await _meet("running", roles)
	await _two_grab_one_gun(hunt)
	if _role == "host":
		_players[_id("b")].hurt(200, 1, &"body")
	await _until(func() -> bool: return _players[_id("b")].ghost)
	_check(_players[_id("b")].ghost, "b is a ghost")
	await _meet("ghost", roles)
	_messages.clear()
	if _role == "b":
		_main.get_node("Hud").social.send_chat("they hide at the bridge")
	var heard := await _talk(1.5) if _role == "b" else await _listen(2.5)
	if _role != "b":
		_check(not heard.has(_id("b")) and _messages.is_empty(), "the living do not hear the ghost")
	await _meet("quiet", roles)
	# c comes late into the hunt
	if _role == "host":
		_say("c_back")
		await _hear("c", "c_ghost")
		hunt.members[_id("b")].wait = 0.0
		hunt.share()
		_say("return")
	if _role == "b":
		await _hear("host", "return")
		var light: Vector2 = hunt.lights()[0]
		_me().teleport(Vector3(light.x, _main.get_node("Island/Terrain").height_at(light.x, light.y) + 1.0, light.y))
		await _seconds(1.5)
		hunt._ask_return.rpc_id(1)
	await _until(func() -> bool: return hunt.state_of(_id("b")) == &"alive")
	await _seconds(0.5)
	_check(hunt.state_of(_id("b")) == &"alive" and not _players[_id("b")].ghost, "b came back to life")
	await _meet("back", roles)
	var b := _id("b")
	if _role == "b":
		hunt.ask_leave()
	await _until(func() -> bool: return not hunt.members.has(b))
	await _seconds(1.0)
	_check(not hunt.members.has(b) and hunt.phase == &"running" and _players[b].health == 100, "b gave up and stays out; the hunt goes on")
	if _role == "b":
		_check(not _me().arms.drawn and _me().arms.loadout.is_empty(), "b's hunt guns are given back")
	await _meet("gave_up", roles)


## a and b want the same place to sit in the same moment.
func _one_seat_for_two() -> void:
	var roles := ["host", "a", "b"]
	var spots := get_nodes_in_group("shared_state").filter(func(thing: Node) -> bool: return thing.has_method("pose") and thing is Area3D)
	spots.sort_custom(func(a: Node, b: Node) -> bool: return str(a.get_path()) < str(b.get_path()))
	var spot: Area3D = spots[0]
	if _role != "host":
		_me().teleport(spot.global_position + Vector3(0.3 if _role == "a" else -0.3, 0.2, 0.6))
	await _seconds(1.0)
	await _meet("at_seat", roles)
	if _role != "host":
		spot.use()
	await _seconds(1.5)
	_say("sitter", str(spot.state))
	await _meet("sat", roles)
	_check(spot.state in [_id("a"), _id("b")] and _told("host", "sitter") == _told("a", "sitter") and _told("a", "sitter") == _told("b", "sitter"), "a and b want one seat: one sits, all see the same")
	await _meet("seat_seen", roles)
	if spot.state == _net.my_id():
		spot.leave()
	await _until(func() -> bool: return spot.state == 0)
	await _meet("stood", roles)


## a and b press F on the same gun in the same moment: one of them gets it, and all agree.
func _two_grab_one_gun(hunt: Node) -> void:
	var roles := ["host", "a", "b"]
	_check(hunt.caches.spots.size() >= 10, "%d guns lie on the roads" % hunt.caches.spots.size())
	var gun: StringName = hunt.caches.guns[0]
	if _role != "host":
		_me().teleport(hunt.caches.spots[0] + Vector3(0.6 if _role == "a" else -0.6, 0.2, 0))
	await _seconds(1.0)
	await _meet("at_gun", roles)
	if _role != "host":
		hunt.caches.get_node("Gun_0/Use").use()
	await _until(func() -> bool: return 0 in hunt.caches.gone)
	await _seconds(1.0)
	var holders := [_id("a"), _id("b")].filter(func(id: int) -> bool: return gun in hunt.members[id].guns)
	_check(0 in hunt.caches.gone and holders.size() == 1, "one gun, one owner (%s)" % str(holders.map(func(id: int) -> String: return hunt.members[id].name)))
	_say("owner", str(holders))
	await _meet("grabbed", roles)
	_check(_told("host", "owner") == _told("a", "owner") and _told("a", "owner") == _told("b", "owner"), "all three see the same owner")
	if not holders.is_empty() and holders[0] == _net.my_id():
		_check(_me().arms.gun_id == gun, "I hold the gun I took")
	await _meet("armed", roles)


## The host watches a lose the connection, then b and c leave until nobody is left to hunt.
func _leaving() -> void:
	var hunt := _activity("IslandHunt")
	var car := _car()
	var lost := _id("a")
	_say("lose_a")
	await _hear("a", "driving")
	var since := Time.get_ticks_msec()
	await _until(func() -> bool: return not _players.has(lost))
	_check(not _players.has(lost), "a lost the connection and is gone after %.0f s" % ((Time.get_ticks_msec() - since) / 1000.0))
	await _seconds(0.5)
	_check(car.seats[0].occupant == 0 and car.is_multiplayer_authority() and not car.freeze, "a's car is free and rolls on the host")
	_check(not hunt.members.has(lost) and hunt.phase == &"running", "the hunt goes on without a")
	_say("b_leaves")
	await _until(func() -> bool: return _players.size() == 2)
	_check(hunt.members.size() == 2 and hunt.phase == &"running", "the hunt goes on without b")
	_say("c_leaves_hunt")
	await _until(func() -> bool: return _players.size() == 1)
	await _seconds(0.5)
	_check(hunt.phase == &"results", "alone, the hunt ends")
	hunt.left = 0.05
	await _until(func() -> bool: return hunt.phase == &"open")
	_say("b_back")
	await _hear("b", "seated")


# ---------------------------------------------------------------- tools
func _me() -> Node3D:
	return _players.get(_net.my_id())


func _id(role: String) -> int:
	for id: int in _net.people:
		if _net.people[id].name == role:
			return id
	return 0


func _activity(node: String) -> Node:
	return _main.find_child(node, true, false)


## The first door of the island, the same on every copy.
func _door() -> Node:
	var doors := get_nodes_in_group("shared_state").filter(func(thing: Node) -> bool: return thing is Area3D and thing.get("states") == 2)
	doors.sort_custom(func(a: Node, b: Node) -> bool: return str(a.get_path()) < str(b.get_path()))
	return doors[0]


func _car() -> Node3D:
	return _main.find_child("BazaarCoupe", true, false)


func _hour() -> float:
	return _main.get_node("Island/Daylight").hour


## Barrels stand only on the shooting range, so the test brings two of its own.
func _add_barrels() -> void:
	for i in [1, 2]:
		var barrel: Node3D = load("res://weapons/explosive_barrel.tscn").instantiate()
		barrel.name = "TestBarrel%d" % i
		barrel.position = Vector3(20.0 + i * 12.0, 40.0, 200.0)
		_main.add_child(barrel)


func _barrel(number: int) -> Node3D:
	return _main.get_node("TestBarrel%d" % number)


func _press(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


## Sends a tone for a while; returns who was heard meanwhile.
func _talk(seconds: float) -> Dictionary:
	var tone := PackedFloat32Array()
	for i in 640:
		tone.append(sin(i * 0.2) * 0.4)
	var heard := {}
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	var sent := Time.get_ticks_msec()
	while Time.get_ticks_msec() < end:
		if Time.get_ticks_msec() >= sent:
			sent += 40
			_me().get_node("Voice").send(tone)
		await process_frame
		_note_speakers(heard)
	return heard


func _listen(seconds: float) -> Dictionary:
	var heard := {}
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		await process_frame
		_note_speakers(heard)
	return heard


func _note_speakers(heard: Dictionary) -> void:
	for id: int in _players:
		if id != _net.my_id() and _players[id].get_node("Voice").level > 0.2:
			heard[id] = true


## Watches another player walk: how evenly it moves on this screen.
func _watch_walk(id: int) -> void:
	await _seconds(0.8)
	var speeds: Array[float] = []
	var at: Vector3 = _players[id].global_position
	var time := Time.get_ticks_usec()
	for i in 15:
		await _seconds(0.1)
		var now := Time.get_ticks_usec()
		speeds.append(_players[id].global_position.distance_to(at) / ((now - time) / 1e6))
		at = _players[id].global_position
		time = now
	var sorted := speeds.duplicate()
	sorted.sort()
	var middle: float = sorted[7]
	var uneven := speeds.filter(func(speed: float) -> bool: return absf(speed - middle) > middle * 0.35).size()
	_check(middle > 1.0 and uneven <= 2, "a moves evenly: %.1f m/s, from %.1f to %.1f, %d of 15 tenths uneven" % [middle, sorted[0], sorted[14], uneven])
	await _seconds(0.3)


func _traffic() -> void:
	if _role != "host":
		return
	var connection: ENetConnection = (root.multiplayer.multiplayer_peer as ENetMultiplayerPeer).host
	connection.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
	connection.pop_statistic(ENetConnection.HOST_TOTAL_SENT_PACKETS)
	set_meta("measured", Time.get_ticks_msec())


## The host's upload to one friend, with 28 bytes of internet headers for each packet.
func _report_traffic(what: String) -> void:
	if _role != "host":
		return
	var connection: ENetConnection = (root.multiplayer.multiplayer_peer as ENetMultiplayerPeer).host
	var bytes := connection.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA) + 28.0 * connection.pop_statistic(ENetConnection.HOST_TOTAL_SENT_PACKETS)
	var seconds: float = (Time.get_ticks_msec() - get_meta("measured")) / 1000.0
	print("      %s: %.1f kB/s to each of %d friends" % [what, bytes / 1000.0 / seconds / maxi(root.multiplayer.get_peers().size(), 1), root.multiplayer.get_peers().size()])
	_traffic()


# ---------------------------------------------------------------- waiting for each other
func _say(what: String, content := "") -> void:
	var path := _folder.path_join("%s.%s" % [what, _role])
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	file.store_string(content)
	file.close()
	DirAccess.rename_absolute(path + ".new", path)


func _told(role: String, what: String) -> String:
	return FileAccess.get_file_as_string(_folder.path_join("%s.%s" % [what, role]))


func _hear(role: String, what: String) -> String:
	var path := _folder.path_join("%s.%s" % [what, role])
	await _until(func() -> bool: return FileAccess.file_exists(path))
	if not FileAccess.file_exists(path):
		_check(false, "waited in vain for %s of %s" % [what, role])
	return FileAccess.get_file_as_string(path)


## Everybody named waits here for the others.
func _meet(step: String, roles: Array) -> void:
	_say("meet_" + step)
	for role: String in roles:
		await _hear(role, "meet_" + step)


func _until(true_now: Callable) -> void:
	var end := Time.get_ticks_msec() + int(WAIT * 1000)
	if _role == "c":
		end += int(WAIT * 3000)        # c waits through everything before it
	while not true_now.call() and Time.get_ticks_msec() < end:
		await process_frame


func _seconds(time: float) -> void:
	await create_timer(time).timeout


func _check(ok: bool, what: String) -> void:
	_failed += int(not ok)
	print("%s  %s" % ["pass" if ok else "FAIL", what])
