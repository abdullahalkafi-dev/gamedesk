extends SceneTree
## The small games. One part alone: "-- fishing", "-- fights", "-- race", "-- boat", "-- lapcar", "-- lapboat",
## "-- football", "-- hide" or "-- ludo".
## Three copies on one PC: "-- host", "-- join" and "-- late". Add "port=<n>" for another port.
## The game's classes are loaded at run time: they need the autoloads, which do not exist yet when this file compiles.

var _failed := 0
var _main: Node
var _me: Node3D
var _people: GDScript
var _games: Node
var _port := 24611


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var part := args[0] if not args.is_empty() else "fishing"
	for a: String in args:
		if a.begins_with("port="):
			_port = int(a.get_slice("=", 1))
	load("res://activities/games/mini_game.gd").records_file = "user://games_test_%s.cfg" % part
	DirAccess.remove_absolute("user://games_test_%s.cfg" % part)
	_people = load("res://player/player.gd")
	_main = load("res://core/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	_games = _main.get_node("Games")
	root.get_node("Controls").without_mouse = true
	if part in ["host", "join", "late"]:
		await _network(part)
	else:
		root.get_node("Net").play_alone()
		_me = _people.mine
		await _seconds(1.5)
		await call("_" + part)
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _fishing() -> void:
	var game := _games.get_node("Fishing")
	_check(game.title == "Fishing", "fishing is on the island")
	for i in 3:
		var spot: Vector3 = game._spots[i]
		var way := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(game.STANDS[i][2]))
		var far: Vector3 = spot + way * 9.0
		_check(-_height(far.x, far.z) > 0.5, "stand %d faces water (floor %.2f, depth %.1f)" % [i, spot.y, -_height(far.x, far.z)])
	_me.arms.draw(true)
	await _to(game._spots[0])
	game.ask_join()
	await _seconds(0.5)
	_check(game.playing() and not _me.arms.drawn, "takes a rod and the gun goes away")
	game._to(_me.peer, "reel")
	game._timers[_me.peer] = game.LONGEST_FIGHT - 0.1
	await _seconds(0.4)
	_check(_state(game).stage == "ready", "an endless fight ends by itself")
	_me.yaw = deg_to_rad(game.STANDS[0][2])
	game._cast.rpc_id(1, 0.4, _me.yaw)
	await _seconds(0.3)
	_check(_state(game).stage == "wait", "the float is on the water")
	_check(await _until(func() -> bool: return _state(game).stage == "bite", 14.0), "a fish bites")
	game._strike.rpc_id(1)
	await _seconds(0.2)
	_check(_state(game).stage == "reel", "a strike in time hooks it")
	await _seconds(2.5)
	game._reeled.rpc_id(1, true)
	await _seconds(0.5)
	_check(_state(game).stage == "show" and not game.records.is_empty(), "the fish is shown and recorded: %s" % str(game.records))
	_check(game._stands.all(func(s: Area3D) -> bool: return s.enabled and s.collision_layer == 0), "the host's rod leaves the stands open to friends")
	_check(await _until(func() -> bool: return _state(game).stage == "ready", 7.0), "ready for the next cast")
	game.stop()
	await _seconds(0.3)
	_check(not game.playing() and _me.arms.drawn, "puts the rod back and gets the gun back")
	game.ask_join()
	await _seconds(0.3)
	await _to(game._spots[0] + Vector3(-8, 0, 0))
	await _seconds(0.3)
	_check(game.members.is_empty(), "walking away ends it")


## Many fights with a careful angler, who lets go when the line is tight, and with one who only pulls.
func _fights() -> void:
	var fishing: GDScript = load("res://activities/games/fishing.gd")
	for size: Array in [["a small", 4, 12], ["a middle", 0, 55], ["a huge", 9, 125]]:
		var force: float = fishing.strength(size[1], size[2])
		var careful := _fight(fishing, force, true)
		var rash := _fight(fishing, force, false)
		print("  %s fish (%.2f): careful %d of 200 landed in %.1f s, rash %d" % [size[0], force, careful[0], careful[1], rash[0]])
		_check(careful[0] > (185 if force < 1.2 else 130) and careful[1] > 4.0 and careful[1] < 28.0, "%s fish can be landed with care" % size[0])
		_check(rash[0] < (150 if force < 1.0 else 40), "%s fish is not landed by only pulling" % size[0])


## [fish landed out of 200, average seconds of those]. The angler reacts a quarter of a second late.
func _fight(fishing: GDScript, force: float, careful: bool) -> Array:
	var landed := 0
	var time := 0.0
	for i in 200:
		var line: Dictionary = fishing.new_line()
		var seen: Array[float] = []
		var pull := true
		var seconds := 0.0
		while not fishing.is_over(line) and seconds < 90.0:
			seen.append(line.tension)
			var felt: float = seen[maxi(seen.size() - 15, 0)]
			if careful:
				pull = felt < 0.45 if not pull else felt < 0.72
			fishing.fight_step(line, force, pull, 1.0 / 60.0)
			seconds += 1.0 / 60.0
		if line.landed >= 1.0:
			landed += 1
			time += seconds
	return [landed, time / maxi(landed, 1)]


func _race() -> void:
	await _drive(_games.get_node("CarRace"))


func _boat() -> void:
	var game := _games.get_node("BoatRace")
	var dry := 0
	var line: Array = game._gates.map(func(g: Transform3D) -> Vector3: return g.origin)
	for i in line.size() - 1:
		for t in 20:
			var p: Vector3 = line[i].lerp(line[i + 1], t / 20.0)
			dry += int(_height(p.x, p.z) > -0.8)
	_check(dry == 0, "the boat course is in deep water (%d shallow points)" % dry)
	await _drive(game)


## A full lap under real physics: a scripted driver in the own vehicle against the rivals.
func _lapcar() -> void:
	await _laps("CarRace")


func _lapboat() -> void:
	await _laps("BoatRace")


func _laps(name_: String) -> void:
	var game := _games.get_node(name_)
	await _to(game._board + Vector3(1.0, 0.2, 0))
	game._on_board(_me.peer)
	await _seconds(0.3)
	game._start_now.rpc_id(1)
	await _until(func() -> bool: return game.phase == &"running", 8.0)
	var car: Node3D = game._cars[_me.peer]
	var memory: Dictionary = load("res://activities/games/race_course.gd").new_memory()
	car.pilot = func() -> Vector3: return game._course.drive(car, memory, game._spec.top, 1.0 / 120.0)
	var lost := [0]
	var last := {}
	var began := Time.get_ticks_msec()
	while game.phase == &"running" and Time.get_ticks_msec() - began < 200000:
		for peer: int in game._cars:
			var at: Vector3 = game._cars[peer].global_position
			if last.has(peer) and at.distance_to(last[peer]) > 4.0:
				lost[0] += 1
				print("  %s: %s put back near %s" % [name_, game.player_name(peer), last[peer].round()])
			last[peer] = at
		await create_timer(0.1).timeout
	var times: Array = game.members.keys().map(func(id: int) -> String:
		return "%s %.1f (gate %d)" % [game.player_name(id), game.members[id].time, game.members[id].gate])
	_check(game.members.size() == 4 and game.members[_me.peer].time > 0.0, "%s: a full lap with three rivals: %s" % [name_, times])
	_check(game.members.values().filter(func(m: Dictionary) -> bool: return m.time > 0.0).size() >= 3, "%s: the rivals finish too" % name_)
	_check(lost[0] <= 2, "%s: hardly anybody gets stuck (%d)" % [name_, lost[0]])
	if game.phase == &"running":
		game.stop()
	await _until(func() -> bool: return game.phase == &"open", 20.0)
	await _seconds(1.0)


func _drive(game: Node) -> void:
	await _to(game._board + Vector3(1.0, 0.2, 0))
	_check(game._board.y > 0.3, "the start board stands on dry ground (%.1f)" % game._board.y)
	game._on_board(_me.peer)
	await _seconds(0.3)
	_check(game.phase == &"countdown", "%s gathers" % game.title)
	game._start_now.rpc_id(1)
	await _seconds(2.0)
	var car: Node3D = game._cars.get(_me.peer)
	_check(car != null and _me.seat in car.seats and car.held, "sits in an own vehicle that waits")
	_check(await _until(func() -> bool: return game.phase == &"running", 6.0), "the race starts")
	var at := car.global_position
	Input.action_press("forward")
	await _seconds(2.0)
	Input.action_release("forward")
	_check(car.global_position.distance_to(at) > 2.0, "it drives (%.1f m)" % car.global_position.distance_to(at))
	for i in range(1, game._gates.size()):
		car.place(Transform3D(game._gates[i].basis, game._gates[i] * Vector3(0, 0.8, 1.0)))
		await _seconds(0.4)
		if i == 2:
			game._ask_back.rpc_id(1)
			await _seconds(0.3)
			_check(car.global_position.distance_to(game._gates[2].origin) < 3.0, "goes back to the last gate")
	_check(game.members[_me.peer].time > 0.0, "the last gate finishes the own race")
	game._ask_back.rpc_id(1)
	await _seconds(0.3)
	_check(game.phase != &"open", "going back after the finish is refused")
	_check(await _until(func() -> bool: return game.phase == &"results", 30.0), "finishes")
	_check(game.records.get("best", []).size() == 1, "keeps the best time: %s" % str(game.records))
	_check(await _until(func() -> bool: return game.phase == &"open", 18.0), "opens again")
	await _seconds(1.5)
	_check(not _me.seat and game._cars.is_empty() and not is_instance_valid(car) and _me.global_position.distance_to(game._board) < 8.0, "vehicle gone, back at the board")


func _football() -> void:
	var game := _games.get_node("Football")
	var centre: Vector3 = game.CENTRE
	await _to(centre + Vector3(-1.0, 0, 0))
	game.ask_join()
	await _seconds(0.5)
	_check(game.playing() and game.members[_me.peer].team == 0, "joins the red team")
	_check(game._ball.global_position.distance_to(centre) < 0.5, "the ball lies in the middle")
	_me.yaw = -PI / 2.0
	game._kick.rpc_id(1, 0.1, _me.yaw, true, 0.0)
	await _seconds(1.5)
	_check(game._ball.global_position.x > centre.x + 2.0, "a pass rolls ahead (%.1f m)" % (game._ball.global_position.x - centre.x))
	game._place_ball(centre + Vector3(9.0, 0, 0))
	await _to(centre + Vector3(8.0, 0, 0))
	game._kick.rpc_id(1, 0.3, -PI / 2.0, false, 0.0)
	_check(await _until(func() -> bool: return game.data.score == [1, 0], 3.0), "a shot into the goal counts")
	_check(await _until(func() -> bool: return game._ball.global_position.distance_to(centre) < 0.5, 6.0), "the ball goes back to the middle")
	await _to(centre + Vector3(-1.0, 0, 0))
	Input.action_press("forward")
	_me.yaw = -PI / 2.0
	await _seconds(1.0)
	Input.action_release("forward")
	await _seconds(0.5)
	_check(game._ball.global_position.x > centre.x + 0.6, "running into the ball dribbles it")
	game._place_ball(centre)
	await _seconds(0.3)
	game._ball.linear_velocity = Vector3(0, 0, 9.0)
	await _seconds(2.0)
	_check(absf(game._ball.global_position.z - centre.z) < game.HALF_WIDE + 0.6, "the rope keeps the ball in")
	game._place_ball(centre + Vector3(6.0, 0.6, 0))
	await _to(centre + Vector3(10.0, 0, 0))
	_me.facing = PI / 2.0
	_me.yaw = PI / 2.0
	_me.teleport(centre + Vector3(10.0, 0.1, 0), PI / 2.0)
	await _seconds(0.3)
	game._dive.rpc_id(1, 1.0)
	var right := Vector3.RIGHT.rotated(Vector3.UP, PI / 2.0)
	game._ball.global_position = _me.global_position + right * 0.9 + Vector3(-1.2, 0.8, 0)
	game._ball.linear_velocity = Vector3(10.0, 0, 0)
	await _seconds(0.4)
	_check(game._ball.linear_velocity.x < 1.0, "a dive stops a shot")
	await _to(centre + Vector3(0, 0, 40))
	await _seconds(0.5)
	_check(game.members.is_empty() and game.data.score == [0, 0], "walking away ends it and clears the score")
	await _to(centre + Vector3(-1.0, 0, 0))
	game.ask_join()
	await _seconds(0.3)
	game.data.score = [4, 0]
	game.stop()
	await _seconds(0.3)
	_check(game.members.is_empty() and game.data.score == [0, 0], "the last one stopping clears the score")


func _hide() -> void:
	var game := _games.get_node("HideSeek")
	_check(game._boards.size() == 2, "a board in each village")
	for i in 2:
		var at: Vector3 = game._boards[i]
		_check(absf(at.y - _height(at.x, at.z)) < 1.0 and at.y > 0.3, "board %d stands on the ground (%s)" % [i, at.round()])
	for village in 2:
		await _to(game._boards[village] + Vector3(1.2, 0.2, 0))
		game._on_board(_me.peer, village)
		await _seconds(0.3)
		_check(game.phase == &"countdown" and game.data.village == village, "gathers in village %d" % village)
		game._start_now.rpc_id(1)
		_check(await _until(func() -> bool: return game.phase == &"running", 6.0), "the round starts")
		_check(game.members.size() == 5 and game.members[_me.peer].seeker and game.data.decoys.size() == 18, "alone: seeker against four computer hiders among decoys")
		await _seconds(0.3)
		_check(game._blind.visible and not _me.motion.control, "the seeker is blind and cannot move")
		var centre: Vector2 = game.VILLAGES[village].centre
		var inside := 0
		for id: int in game.data.props:
			var at: Vector3 = game.data.props[id].at
			inside += int(Vector2(at.x, at.z).distance_to(centre) < game.VILLAGES[village].radius)
		_check(inside == 4, "the hiders are inside the border")
		game.data.left = 0.1
		await _seconds(0.5)
		_check(game.data.stage == "seek" and not game._blind.visible and _me.motion.control, "then seeks")
		for id: int in game.BOTS:
			var at: Vector3 = game.data.props[id].at
			await _to(at + Vector3(0.5, 0, 0))
		_check(await _until(func() -> bool: return game.data.stage == "pause", 3.0), "touching catches them all, %d points" % game.members[_me.peer].points)
		var edge: Vector2 = centre + Vector2(game.VILLAGES[village].radius + 6.0, 0)
		_me.teleport(Vector3(edge.x, _height(edge.x, edge.y) + 1.0, edge.y))
		await _seconds(0.5)
		_check(Vector2(_me.global_position.x, _me.global_position.z).distance_to(centre) <= game.VILLAGES[village].radius + 0.2, "the border holds")
		game.data.round = 3
		game.data.left = 0.1
		_check(await _until(func() -> bool: return game.phase == &"results", 3.0), "three rounds give results")
		game.data.left = 0.1
		await _seconds(0.5)
		_check(game.phase == &"open" and game.members.is_empty() and game._decoys.is_empty() and _me.motion.control, "clean end")


func _ludo() -> void:
	var rules: GDScript = load("res://activities/games/ludo.gd")
	var tokens := [[-1, -1, -1, -1], [-1, -1, -1, -1]]
	_check(rules.movable(tokens, 0, 5).is_empty() and rules.movable(tokens, 0, 6).size() == 4, "a six is needed to start")
	rules.move(tokens, 0, 0, 6)
	tokens[1][2] = 29
	_check(rules.move(tokens, 0, 0, 3) and tokens[1][2] == -1, "landing on the other sends them home")
	tokens[0] = [54, 56, 56, 56]
	_check(rules.movable(tokens, 0, 3).is_empty() and rules.movable(tokens, 0, 2).size() == 1, "home needs the exact number")
	rules.move(tokens, 0, 0, 2)
	_check(rules.won(tokens, 0), "all four home wins")
	var cells := {}
	for side in 2:
		for step in 56:
			cells[rules.cell(side, step)] = true
	_check(cells.size() == 62, "the track and home columns have their own cells (%d)" % cells.size())
	var game := _games.get_node("Ludo")
	_check(game._seats.size() == 2, "the table has two seats")
	await _to(game._seats[0].global_position + Vector3(1.0, 0, 0))
	game._seats[0].use()
	await _seconds(0.6)
	_check(game.playing() and game.phase == &"open" and game._camera.current, "sitting down joins and looks from above")
	var chosen: bool = _me.view.first_person
	var press := InputEventAction.new()
	press.action = &"view"
	press.pressed = true
	Input.parse_input_event(press)
	await _seconds(0.2)
	_check(not game._overhead and _me.view.first_person == chosen, "the view key turns only the board's view")
	game.members = {998: {"side": 0}, 999: {"side": 1}}
	game.phase = &"running"
	await _seconds(0.2)
	_check(game.phase == &"results" and not game.won(_me.peer), "a newcomer does not take over a game")
	game.stop()
	await _seconds(0.6)
	_check(not _me.seat and not game.playing() and _me.view.camera.current, "standing up leaves")


# ---------------------------------------------------------------- three copies
func _network(role: String) -> void:
	var net := root.get_node("Net")
	net.port = _port
	if role != "host":
		await create_timer(2.0 if role == "join" else 22.0).timeout
	var error: Error = net.host() if role == "host" else net.join("127.0.0.1:%d" % _port)
	if error != OK or not await _until(func() -> bool: return _people.mine != null, 40.0):
		_check(false, "network starts: %s" % error)
		return
	_me = _people.mine
	await create_timer(1.5).timeout
	var ludo := _games.get_node("Ludo")
	var football := _games.get_node("Football")
	var fishing := _games.get_node("Fishing")
	var race := _games.get_node("CarRace")
	var centre: Vector3 = football.CENTRE
	if role == "host":
		await _to(ludo._seats[0].global_position + Vector3(1.0, 0, 0))
		ludo._seats[0].use()
		_check(await _until(func() -> bool: return ludo.phase == &"running", 30.0), "ludo starts with two seated")
		ludo.roll(6)
		await create_timer(0.4).timeout
		ludo._move.rpc_id(1, 0)
		await create_timer(0.3).timeout
		_check(ludo.data.tokens[0][0] == 0 and ludo.data.turn == 0, "a six brings a token out and rolls again")
		ludo.roll(2)
		await create_timer(2.0).timeout
		_check(ludo.data.tokens[0][0] == 2 and ludo.data.turn == 1, "a forced move plays itself and the turn passes")
		_check(await _until(func() -> bool: return ludo.data.rolls >= 3, 20.0), "the guest can roll")
		_check(await _until(func() -> bool: return ludo.phase == &"results", 40.0), "the guest leaving does not block the game")
		ludo.stop()
		await _to(centre + Vector3(-1.0, 0, -3.0))
		football.ask_join()
		_check(await _until(func() -> bool: return football.members.size() == 3, 40.0), "three play football: %s of %s" % [football.members, _people.all.values().map(func(p: Node3D) -> Array: return [p.peer, p.global_position.round(), p.seat])])
		await create_timer(3.0).timeout
		await _to(centre + Vector3(-1.0, 0, 0))
		football._kick.rpc_id(1, 0.1, -PI / 2.0, true, 0.0)
		await create_timer(2.0).timeout
		football.stop()
		await _to(fishing._spots[0])
		fishing.ask_join()
		await create_timer(0.5).timeout
		fishing._cast.rpc_id(1, 0.4, -PI / 2.0)
		await create_timer(9.0).timeout
		fishing.stop()
		await _to(race._board + Vector3(1.0, 0.2, 0))
		race.ask_join()
		_check(await _until(func() -> bool: return race.members.size() == 3, 20.0), "three in the race: %d" % race.members.size())
		race._start_now.rpc_id(1)
		_check(await _until(func() -> bool: return race.phase == &"running", 12.0), "the race starts")
		await create_timer(5.0).timeout
		_check(await _until(func() -> bool: return race.members.size() == 1, 20.0), "friends who leave are out of the race")
		race.stop()
		_check(await _until(func() -> bool: return race.phase == &"open", 6.0), "the race closes")
		var hide := _games.get_node("HideSeek")
		await _to(hide._boards[0] + Vector3(1.2, 0.2, 0))
		hide._on_board(_me.peer, 0)
		_check(await _until(func() -> bool: return hide.members.size() == 2, 40.0), "two play hide and seek")
		hide._start_now.rpc_id(1)
		_check(await _until(func() -> bool: return hide.phase == &"running", 6.0), "the hiding starts")
		var other: int = hide.members.keys().filter(func(id: int) -> bool: return id != 1)[0]
		_check(await _until(func() -> bool: return hide.data.props.has(other) and hide.data.props[other].locked, 20.0), "the guest hides as a pot")
		hide.data.left = 0.1
		await create_timer(0.6).timeout
		await _to(hide.data.props[other].at + Vector3(0.6, 0, 0))
		_check(await _until(func() -> bool: return hide.members[other].found, 4.0), "the seeker finds the guest")
		await create_timer(4.0).timeout
	elif role == "join":
		await _to(ludo._seats[1].global_position + Vector3(1.0, 0, 0))
		for attempt in 10:                   # the host may not have heard yet that this copy walked up
			ludo._seats[1].use()
			await create_timer(1.0).timeout
			if _me.seat:
				break
		print("  seated: %s" % _me.seat)
		_check(await _until(func() -> bool: return ludo.data.turn == 1, 40.0), "the guest gets the turn")
		_check(ludo.data.tokens[0][0] == 2, "the guest sees the host's token")
		ludo._roll.rpc_id(1)
		_check(await _until(func() -> bool: return ludo.data.die > 0 and ludo.data.rolls >= 3, 5.0), "the guest rolls")
		await create_timer(14.0).timeout
		ludo.stop()
		await create_timer(1.0).timeout
		await _to(centre + Vector3(-1.0, 0, 3.0))
		football.ask_join()
		_check(await _until(func() -> bool: return football._ball.global_position.x > centre.x + 2.0, 40.0), "the guest sees the ball roll")
		football.stop()
		await _to(race._board + Vector3(1.5, 0.2, 1.0))
		_check(await _until(func() -> bool: return fishing.members.has(1) and fishing.members[1].stage in ["wait", "bite"] and fishing._anglers.has(1), 20.0), "sees the host fishing")
		_check(await _until(func() -> bool: return race.members.has(1), 30.0), "sees the race gather")
		race.ask_join()
		_check(await _until(func() -> bool: return race._cars.size() == 3 and _me.seat != null, 30.0), "sits in a vehicle and sees three")
		_check(await _until(func() -> bool: return race.phase == &"running", 12.0), "the race starts for the guest")
		var car: Node3D = race._cars[_me.peer]
		var at := car.global_position
		Input.action_press("forward")
		await create_timer(2.0).timeout
		Input.action_release("forward")
		_check(car.global_position.distance_to(at) > 2.0, "the guest drives (%.1f m)" % car.global_position.distance_to(at))
		await create_timer(2.0).timeout
		race.stop()
		var hide := _games.get_node("HideSeek")
		_check(await _until(func() -> bool: return hide.phase == &"countdown", 40.0), "hears of hide and seek")
		await _to(hide._boards[0] + Vector3(-1.2, 0.2, 0))
		hide._on_board(_me.peer, 0)
		_check(await _until(func() -> bool: return hide.phase == &"running", 20.0), "plays it")
		await create_timer(0.5).timeout
		hide._become.rpc_id(1, 0, false)
		await create_timer(1.0).timeout
		hide._become.rpc_id(1, 0, true)
		_check(await _until(func() -> bool: return hide._things.has(_me.peer) and not _me.human.visible and not _me.motion.control, 6.0), "turns into a pot and locks")
		_check(await _until(func() -> bool: return hide.members[_me.peer].found, 20.0), "hears it was found")
		await create_timer(0.5).timeout
		_check(_me.human.visible and _me.motion.control, "gets its own body back")
		net.leave()
	else:
		_check(await _until(func() -> bool: return ludo.phase == &"results" or ludo.members.size() > 0 or ludo.data.tokens[0][0] >= 0, 10.0), "a late joiner gets the ludo board: %s" % str(ludo.data.tokens))
		await _to(centre + Vector3(-1.0, 0, -5.0))
		football.ask_join()
		_check(await _until(func() -> bool: return football._ball.global_position.x > centre.x + 2.0, 40.0), "the late joiner sees the ball roll")
		football.stop()
		await _to(race._board + Vector3(-1.5, 0.2, 1.0))
		_check(await _until(func() -> bool: return race.members.has(1), 40.0), "sees the race gather")
		race.ask_join()
		_check(await _until(func() -> bool: return race.phase == &"running", 30.0), "the race starts for the late joiner")
		await create_timer(3.0).timeout
		net.leave()
		await create_timer(1.0).timeout


func _state(game: Node) -> Dictionary:
	return game.members.get(_me.peer, {"stage": ""})


func _height(x: float, z: float) -> float:
	return load("res://world/terrain.gd").current.height_at(x, z)


func _to(at: Vector3) -> void:
	_me.teleport(at + Vector3.UP * 0.1)
	await _seconds(0.5)


func _seconds(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _until(condition: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 2500.0)   # other jobs may slow this PC
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)
