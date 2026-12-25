extends SceneTree
## The camp raid alone with bots and one stand-in friend: the board, both modes from start to result,
## what the guards notice, drops, the radio crackle, the change of sides, medkits and helping up.
## All of it runs in one go, or in three parts side by side: `-- part=guards`, `part=friends`, `part=raiders`.

const FRIEND := 2
const PARTS := ["guards", "friends", "raiders"]
const PORT := 24547                  # each part hosts on its own: this one and the two after it, never the game's
const FASTER := 2                    # the game runs this many times faster, with steps as short as in play
enum { CALM, SUSPICIOUS, SEARCHING, FIGHTING }

var _failed := 0
var net_port := PORT
var _game: Node
var _camp: Node3D
var _me: Node3D
var _bots: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(7)
	Engine.physics_ticks_per_second *= FASTER
	Engine.max_physics_steps_per_frame *= FASTER
	Engine.time_scale = FASTER
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	root.get_node("Controls").without_mouse = true
	root.get_node("Net").play_alone()
	main.get_node("Island/Clock").running = false
	main.get_node("Island/Daylight").hour = 13.0
	_game = main.get_node("CampRaid")
	_camp = _game.camp
	_me = load("res://player/player.gd").mine
	_bots = load("res://activities/bot.gd").all
	await _ground()
	var parts := PARTS
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("part="):
			parts = [arg.trim_prefix("part=")]
	for part: String in parts:
		net_port = PORT + PARTS.find(part)
		match part:
			"guards":
				_senses()
				await _board()
				await _stealth()
				await _server()
			"friends":
				await _start_mission()
				await _mission()
				await _mission_lost()
				await _leavers()
				await _faults()
			"raiders":
				await _secrets()
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


## Until the camp brings its own navigation mesh, one is baked here the way the camp bakes it:
## from a second copy of the camp without doors and gates, and the ground in and around it.
func _ground() -> void:
	var region: NavigationRegion3D = _camp.get_node("NavigationRegion3D")
	if region.navigation_mesh == null and ResourceLoader.exists("res://zones/camp/navigation.tres"):
		region.navigation_mesh = load("res://zones/camp/navigation.tres")
	if region.navigation_mesh == null:
		var copy: Node3D = load("res://zones/camp/camp.tscn").instantiate()
		root.add_child(copy)
		await process_frame
		for body: Node in copy.find_children("*", "AnimatableBody3D", true, false):
			body.free()
		var nav := NavigationMesh.new()
		nav.agent_radius = 0.25
		nav.agent_height = 1.75
		nav.agent_max_climb = 0.5
		nav.agent_max_slope = 46.0
		nav.region_min_size = 4.0
		nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		nav.geometry_collision_mask = 1
		var data := NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(nav, data, copy)
		data.add_faces(_terrain(), Transform3D.IDENTITY)
		NavigationServer3D.bake_from_source_geometry_data(nav, data)
		copy.free()
		region.navigation_mesh = nav
	await _seconds(1.0)


func _terrain() -> PackedVector3Array:
	var heights := FileAccess.get_file_as_bytes("res://world/terrain/height.r32").to_float32_array()
	var origin := _camp.global_position
	var faces := PackedVector3Array()
	var at := func(x: int, z: int) -> Vector3:
		var i := roundi((x + origin.x + 1024) / 2)
		var j := roundi((z + origin.z + 1024) / 2)
		return Vector3(x, heights[j * 1025 + i] - origin.y, z)
	for z in range(-96, 196, 2):
		for x in range(-136, 104, 2):
			var a: Vector3 = at.call(x, z)
			var b: Vector3 = at.call(x + 2, z)
			var c: Vector3 = at.call(x + 2, z + 2)
			if minf(a.y, minf(b.y, c.y)) > -origin.y + 0.2:
				faces.append_array([a, b, c, a, c, at.call(x, z + 2)])
	return faces


func _senses() -> void:
	var senses: Object = load("res://activities/camp/camp_senses.gd")
	var near: float = senses.notice_rate(10.0, 1.0, &"ground", 0.0, false, 1.0, false)
	_check(near > senses.notice_rate(40.0, 1.0, &"ground", 0.0, false, 1.0, false), "far people are noticed later")
	_check(near > senses.notice_rate(10.0, 0.25, &"ground", 0.0, false, 1.0, false), "darkness hides")
	_check(near > senses.notice_rate(10.0, 1.0, &"crouch", 0.0, false, 1.0, false), "crouching hides")
	_check(near < senses.notice_rate(10.0, 1.0, &"ground", 5.0, false, 1.0, false), "running shows")
	_check(senses.notice_rate(10.0, 1.0, &"ground", 0.0, true, 1.0, false) == 0.0, "a uniform fools at 10 m")
	_check(senses.notice_rate(5.0, 1.0, &"ground", 0.0, true, 1.0, false) > 0.0, "but not close up")
	_check(senses.notice_rate(10.0, 1.0, &"ground", 0.0, false, -0.5, false) == 0.0, "nothing is seen behind the back")
	_check(senses.step_sound(&"prone", 1.0) == "" and senses.step_sound(&"ground", 4.6) == "run", "crawling makes no sound, running does")


func _board() -> void:
	var board: Node3D = _game.props.get_node("Board")
	_me.teleport(board.global_position + Vector3(0, -1.2, 1.4), 0.0)
	await _seconds(0.5)
	_check(_me.nearest == board, "the board at the gate can be used")
	board.use()
	await _seconds(0.3)
	_check(is_instance_valid(_game.props.panel), "it opens the join panel")
	_game.props.panel.close()
	_game.ask_raid(&"mission", "Normal", 0)
	await _seconds(0.4)
	_check(_game.phase == &"countdown" and _guards().size() == 8, "joining starts the countdown with 8 guards")
	_check(_me.arms.drawn and _me.arms.quiet and _me.arms.gun.silenced and _me.arms.gun.guns.size() == 3, "raiders get silenced guns")
	_game.ask_start()
	await _seconds(3.5)
	_check(_game.phase == &"running", "the raid starts")
	var west: Vector3 = _camp.raider_starts()[0].global_position
	var beach: Vector3 = _camp.raider_starts()[4].global_position
	_check(minf(_me.global_position.distance_to(west), _me.global_position.distance_to(beach)) < 6.0, "the raider stands at a start outside")
	var starts := {}
	for guard: Node3D in _guards():
		starts[guard.peer] = guard.global_position
	await _seconds(12.0)
	var moved := _guards().filter(func(g: Node3D) -> bool: return g.global_position.distance_to(starts[g.peer]) > 4.0).size()
	_check(moved >= 3, "%d guards walk their rounds" % moved)
	_check(_guards().all(func(g: Node3D) -> bool: return g.mood == CALM), "nobody has noticed anything")


## The mission under way with its guards standing still.
func _start_mission() -> void:
	_game.ask_raid(&"mission", "Normal", 0)
	_game.ask_start()
	await _seconds(3.5)
	_freeze_guards()


func _freeze_guards() -> void:
	for guard: Node3D in _guards():
		guard.process_mode = Node.PROCESS_MODE_DISABLED
		guard.station(Transform3D(Basis.IDENTITY, guard.post), guard.route)


func _stealth() -> void:
	var guards := _guards()
	var guard: Node3D = guards.filter(func(g: Node3D) -> bool: return not g.route.is_empty())[0]
	for other: Node3D in guards:
		if other != guard:
			other.process_mode = Node.PROCESS_MODE_DISABLED
	var stand := Transform3D(Basis(Vector3.UP, -PI / 2), _spot(-12, 17))     # looking east
	guard.station(stand, [])
	guard._reload = 9999.0                      # it must not shoot the test away
	_game.state.cameras = false                 # they would tell on the test
	_game.share_state()
	_me.teleport(_spot(30, 17), PI / 2)
	await _seconds(0.8)
	_check(guard.aware.get(_me.peer, 0.0) > 0.0 and guard.mood < FIGHTING, "at 42 m the guard only begins to wonder (%.2f)" % guard.aware.get(_me.peer, 0.0))
	await _until(func() -> bool: return guard.mood == SUSPICIOUS, 4.0)
	_check(guard.mood == SUSPICIOUS and guard._mark.text == "?", "it grows suspicious and shows a question mark")
	await _seconds(0.3)
	_check(not _game.personal.sense.is_empty(), "the raider's screen is told who notices")
	_me.teleport(_spot(30, -40))
	await _seconds(2.0)
	var walked: float = guard.global_position.distance_to(stand.origin)
	_check(walked > 1.5, "it walks over to look (%.1f m)" % walked)
	await _until(func() -> bool: return guard.mood == CALM, 34.0)
	_check(guard.mood == CALM, "finding nothing it calms down")
	guard.station(stand, [])
	_me.teleport(_spot(2, 17), PI / 2)
	await _until(func() -> bool: return guard.mood == FIGHTING, 4.0)
	_check(guard.mood == FIGHTING and guard._mark.text == "!", "close and in the open it is sure")
	_check(guard.caller and not _game.state.alarm, "it runs to call the alarm")
	await _until(func() -> bool: return _game.state.alarm, 20.0)
	_check(_game.state.alarm and _camp.alarmed, "the alarm sounds after it reaches the siren")
	_me.teleport(_spot(30, -40))
	await _seconds(1.0)
	_check(guard.mood == SEARCHING, "having lost sight it searches")
	_game.garrison._quiet = 100.0
	guard._mood_time = 100.0
	await _until(func() -> bool: return guard.mood == CALM and not _game.state.alarm, 8.0)
	_check(guard.mood == CALM and not _camp.alarmed, "quiet long enough, everybody is calm again")
	guard.station(stand, [])
	_me.teleport(_spot(-4, 2))
	guard.yaw = PI / 2
	await _seconds(0.2)
	_game.ask_noise(_spot(2, 8))
	await _seconds(0.5)
	_check(guard.mood == SUSPICIOUS and guard.goal.distance_to(_spot(2, 8)) < 2.0 and _game.personal.noise == 2, "a noise maker draws it away")
	guard.station(stand, [])
	_game.garrison.sound(_spot(20, 17), "silenced", 0)
	_check(guard.mood == CALM, "a silenced shot 32 m away is not heard")
	_game.garrison.sound(_spot(20, 17), "shot", 0)
	_check(guard.mood == SEARCHING, "a loud shot is")
	await _bodies(guard, guards[1], stand)
	_game.ask_quit()
	await _seconds(0.5)


## A fallen guard is found by a friend who comes upon him, who then searches around that spot and no farther.
func _bodies(finder: Node3D, victim: Node3D, stand: Transform3D) -> void:
	finder.process_mode = Node.PROCESS_MODE_INHERIT
	finder.station(stand, [])
	finder.yaw = -PI / 2
	_game.state.alarm = false
	_game.share_state()
	_me.teleport(_spot(30, -40))
	await _seconds(0.5)
	var lies := _spot(-2, 17)
	victim.global_position = lies
	victim.hurt(200, _me.peer, &"head")
	_check(victim.health == 0 and victim.collision_layer == 0, "nobody bumps into a fallen guard")
	await _seconds(0.8)
	_check(finder.mood == SEARCHING and finder.caller and finder.goal.distance_to(lies) < 2.0, "a friend who sees the body searches there and runs for the alarm")
	_game.state.armed = false
	_game.garrison.stand_down()
	_check(not finder.caller, "with the alarm switched off nobody runs for it")
	_game.state.alarm = true
	var farthest := 0.0
	for i in 40:
		await _seconds(0.5)
		farthest = maxf(farthest, finder.goal.distance_to(lies))
	_check(finder.mood == SEARCHING and farthest < 17.0, "while the alarm lasts it searches, never far from there (%.0f m)" % farthest)
	_game.state.alarm = false


func _mission() -> void:
	var state: Dictionary = _game.state
	# medkits
	_me.set_health(30)
	var kit: Node3D = _game.props.get_node("Medkit_1")
	_me.teleport(kit.global_position + Vector3(0, -0.3, 0.8))
	await _seconds(6.0)
	_check(_me.health == 30, "no health comes back by itself")
	kit.use()
	await _seconds(0.2)
	_check(_me.health == 80 and kit.state == 1 and not kit.visible, "a medkit heals 50 and is gone")
	# uniform
	var clothes: Node3D = _game.props.get_node("Uniform_0")
	_me.teleport(clothes.global_position + Vector3(0, -0.3, 0.8))
	await _seconds(0.3)
	clothes.use()
	await _seconds(0.2)
	_check(_me.peer in state.disguised and _me.human.look.outfit == "guard", "a uniform disguises")
	_me.arms.shot.emit(PackedVector3Array([Vector3.ZERO]))
	await _seconds(0.2)
	_check(not _me.peer in state.disguised, "shooting gives the wearer away")
	_game.props.get_node("Item_0").use()
	await _seconds(0.2)
	await _use_job(1, 0.3)
	_check(state.items[0].carrier == 0 and state.step == 0 and not _game.busy(_me.peer), "the files and the radar wait for the alarm")
	await _use_job(0, 3.5)
	_check(not state.power and not _camp.power, "the power can be cut")
	await _use_job(2, 5.5)
	_check(state.step == 1 and not state.armed, "the alarm is switched off")
	var files: Node3D = _game.props.get_node("Item_0")
	_me.teleport(files.global_position + Vector3(-1.2, -0.6, 0))
	await _seconds(0.3)
	files.use()
	await _seconds(0.2)
	_check(state.items[0].carrier == _me.peer and state.step == 2, "the files are taken from the bunker")
	await _use_job(1, 5.5)
	_check(state.charge > 10.0, "a charge is set at the radar")
	state.charge = 0.2
	await _seconds(0.8)
	_check(state.step == 3 and not state.radar and not _camp.radar, "the radar blows up")
	var truck: Node3D = root.get_node("Main/Island").find_child("CampTruck", true, false)
	_me.teleport(truck.global_position + Vector3(0, 0, 6.0))
	await _seconds(0.5)
	_check(_game.phase == &"running" and state.leaving < 0.0, "standing beside the truck is not enough")
	_me.teleport(truck.to_global(truck.seats[0].entry))
	await _seconds(0.3)
	truck.ask_board(0)
	await _seconds(0.5)
	_check(_me.seat != null and state.leaving > 0.0, "aboard with the files, the way out begins")
	truck.ask_exit()
	await _seconds(0.5)
	_check(_me.seat == null and state.leaving < 0.0, "getting out again stops it")
	_me.teleport(truck.to_global(truck.seats[0].entry))
	truck.ask_board(0)
	await _seconds(6.8)
	_check(_game.phase == &"results" and state.winner == 0 and state.result == "The files are out", "the files leave by truck")
	_check(_game.hud._outcome.text == "MISSION COMPLETE", "a success screen says so")
	state.left = 0.1
	await _seconds(0.5)
	_check(_me.seat == null and truck.global_position.distance_to(truck.parking_place.origin) < 2.0, "out of the truck, which is back at the gate")
	_check(_game.phase == &"open" and _game.members.is_empty() and _bots.is_empty(), "back at the gate, the guards are gone")
	_check(not _me.arms.drawn and _me.arms.loadout.is_empty() and _me.health == 100 and _camp.power and _camp.radar, "guns away, the camp as before")


func _mission_lost() -> void:
	var net := root.get_node("Net")
	net.people[FRIEND] = {"name": "Friend", "look": {}}
	net.people_changed.emit()
	await _seconds(0.3)
	var friend: Node3D = load("res://player/player.gd").all[FRIEND]
	friend.motion.set_physics_process(false)
	_game.ask_raid(&"mission", "Hard", 0)
	_game.add_player(FRIEND, &"mission", "Easy", 1)
	_check(_game.state.level == "Hard" and _game.team_of(FRIEND) == 0 and _guards().size() == 12, "two friends on Hard meet 12 guards")
	_game.state.left = 0.1
	await _seconds(0.4)
	for guard: Node3D in _guards():
		guard.process_mode = Node.PROCESS_MODE_DISABLED
	await _seconds(3.2)
	var place := _spot(-4, 17)
	friend.teleport(place)
	_me.teleport(place + Vector3(1.5, 0, 0))
	await _seconds(0.3)
	friend.hurt(200, _guards()[0].peer, &"body")
	await _seconds(0.3)
	var help: Node3D = _game.props.get_node("Help_%d" % FRIEND)
	_check(friend.health == 0 and help.visible and _game.phase == &"running", "a fallen friend waits for help")
	help.use()
	await _seconds(4.5)
	_check(friend.health == 40, "helped up after 4 s")
	await _seconds(3.0)
	friend.hurt(200, _guards()[0].peer, &"body")
	_me.hurt(200, _guards()[0].peer, &"body")
	await _seconds(0.3)
	_check(_game.phase == &"results" and _game.state.result == "All raiders are down", "all raiders down: lost")
	_game.state.left = 0.1
	await _seconds(0.5)
	net.people.erase(FRIEND)
	net.people_changed.emit()
	_check(_game.phase == &"open" and _me.health == 100, "up again at the gate")


func _secrets() -> void:
	var state: Dictionary = _game.state
	_game.ask_raid(&"secrets", "Normal", 0)
	await _seconds(0.3)
	var raiders: Array = _game.side_members(0)
	var guards: Array = _game.side_members(1)
	_check(raiders.size() == 2 and guards.size() == 2, "bots fill 2 against 2")
	_game.ask_start()
	await _seconds(3.5)
	var places := {}
	for item: Dictionary in state.items:
		places[item.at] = true
	_check(places.size() == 5 and _camp.secrets().size() == 8, "5 secrets in 8 places")
	_check(_game._view_for(guards[0]).items.is_empty() and _game._view_for(_me.peer).items.size() == 5, "only raiders are told where")
	var bot: Node3D = _bots[raiders.filter(func(id: int) -> bool: return id < 0)[0]]
	for id: int in guards:
		_bots[id].process_mode = Node.PROCESS_MODE_DISABLED
	bot.place(Transform3D(Basis.IDENTITY, _spot(-4, 17)))
	var before: float = bot.global_position.distance_to(_game.rules.goal_of(bot))
	await _seconds(10.0)
	var after: float = bot.global_position.distance_to(_game.rules.goal_of(bot))
	_check(after < before - 8.0 or state.items.any(func(i: Dictionary) -> bool: return i.carrier == bot.peer), "the raider bot makes for a secret (%.0f to %.0f m)" % [before, after])
	bot.process_mode = Node.PROCESS_MODE_DISABLED
	_game.rules.drop(bot.peer)
	bot.global_position = _spot(-70, -70)      # or it would pick its secret up again
	# camping guard
	var watcher: Node3D = _bots[guards[0]]
	watcher.global_position = state.items[4].at + Vector3(6, 0, 0)
	_game.hud._crackle_left = 0.0
	_game.rules._near.clear()
	_game.rules.think(19.0)
	_check(_game.hud._crackle_left <= 0.0, "no crackle before 20 s")
	_game.rules.think(2.0)
	_check(_game.hud._crackle_left > 0.0, "a camping guard makes the radio crackle")
	watcher.global_position = _spot(-70, -70)
	# taking, dropping, coming back
	await _take(0)
	_check(state.items[0].carrier == _me.peer, "a secret is taken")
	await _take(1)
	_check(state.items[1].carrier != _me.peer, "only one at a time")
	_me.teleport(_spot(-4, 17))
	await _seconds(0.3)
	_me.hurt(200, guards[0], &"body")
	await _seconds(0.3)
	_check(state.items[0].carrier == 0 and state.items[0].at.distance_to(_spot(-4, 17)) < 1.5, "the carrier drops it where they fall")
	_game._back[_me.peer] = 0.1
	await _seconds(3.6)
	_check(_me.health == 100, "and comes back")
	await _use_job(1, 3.5)
	_check(not state.radar, "raiders break the radar")
	for number in 3:
		await _take(number)
		_me.teleport(_camp.exits()[1].global_position)
		await _seconds(0.6)
	_check(state.out == 3 and state.totals[0] == 3 and _game.phase == &"results", "3 secrets out win the round")
	state.disguised.append(_me.peer)
	state.left = 0.1
	await _seconds(0.5)
	_check(state.disguised.is_empty(), "nobody keeps a uniform into the next round")
	_check(state.round == 2 and _game.phase == &"countdown" and _game.team_of(_me.peer) == 1, "round 2: sides change")
	_check(_game.side_members(0).size() == 2 and _game.side_members(1).size() == 2 and not _me.arms.quiet and _me.arms.gun.guns.size() == 4, "and the guns")
	state.left = 0.1
	await _seconds(0.5)
	for id: int in _game.side_members(0):
		_bots[id].process_mode = Node.PROCESS_MODE_DISABLED
	state.power = false
	_game.share_state()
	await _use_job(0, 7.5)
	_check(state.power and _camp.power, "guards repair the generator")
	var helper: Node3D = _bots[_game.side_members(1).filter(func(id: int) -> bool: return id < 0)[0]]
	state.cameras = false
	_game.share_state()
	await _until(func() -> bool: return state.cameras, 60.0)
	_check(state.cameras, "a guard bot repairs the cameras")
	if not state.cameras:
		var desk: Vector3 = _camp.jobs()[2].global_position
		print("      guard at %s mood %d duty %s desk %s busy %s" % [helper.global_position, helper.mood, helper.duty, desk, _game.busy(helper.peer)])
	state.left = 0.1
	await _seconds(0.5)
	_check(_game.phase == &"results" and "Team A wins" in state.result, "time is up: the better total wins (%s)" % state.result.replace("\n", " / "))
	state.left = 0.1
	await _seconds(0.5)
	_check(_game.phase == &"open" and _bots.is_empty() and state.round == 1 and not _me.arms.drawn, "the match is over")


## A server without a screen: the host has no player of its own.
func _server() -> void:
	var net := root.get_node("Net")
	net.leave()
	await _seconds(0.5)
	net.port = net_port
	_check(net.host(true) == OK, "a dedicated server starts")
	net.people[FRIEND] = {"name": "Friend", "look": {}}
	net.people_changed.emit()
	await _seconds(0.5)
	_check(load("res://player/player.gd").mine == null and not net.people.has(1), "the host has no player")
	var friend: Node3D = load("res://player/player.gd").all[FRIEND]
	_game.add_player(FRIEND, &"mission", "Easy", 0)
	_game.state.left = 0.1
	await _seconds(1.0)
	_check(_game.phase == &"running" and _guards().size() == 6, "the raid runs on the server")
	for guard: Node3D in _guards():
		guard._reload = 9999.0
	await _seconds(3.0)
	var guard: Node3D = _guards()[0]
	friend.teleport(guard.global_position + Vector3.FORWARD.rotated(Vector3.UP, guard.yaw) * 4.0)
	await _until(func() -> bool: return guard.mood == FIGHTING, 6.0)
	_check(guard.mood == FIGHTING, "guards notice a friend's player")
	friend.hurt(200, guard.peer, &"body")
	await _seconds(0.5)
	_check(_game.phase == &"results" and not _game.won(FRIEND), "and the mission ends")
	_game.state.left = 0.1
	await _seconds(0.5)
	_check(_game.phase == &"open" and _bots.is_empty(), "the server is ready for the next raid")
	net.leave()


## A friend who joins late, carries the files and leaves the game while the other one is down.
func _leavers() -> void:
	var net := root.get_node("Net")
	await _start_mission()
	net.people[FRIEND] = {"name": "Friend", "look": {}}
	net.people_changed.emit()
	await _seconds(0.3)
	var friend: Node3D = load("res://player/player.gd").all[FRIEND]
	friend.motion.set_physics_process(false)
	_game.add_player(FRIEND, &"mission", "Easy", 0)
	await _seconds(0.3)
	_check(_guards().size() == 8, "a late friend does not make new guards appear")
	_check(_game._spawn_at(FRIEND).origin.distance_to(_camp.raider_starts()[_game._start_group * 4 + 1].global_position) < 0.1, "and is given the place beside the others")
	var state: Dictionary = _game.state
	state.step = 2
	_game.share_state()
	var files: Node3D = _game.props.get_node("Item_0")
	friend.teleport(files.global_position + Vector3(-1.2, -0.6, 0))
	_game.rules.take_item(0, FRIEND)
	var last := _spot(-4, 17)
	friend.teleport(last)
	await _seconds(3.5)
	_me.hurt(200, _guards()[0].peer, &"body")
	await _seconds(0.3)
	_check(_game.phase == &"running", "one down, one standing: the raid goes on")
	net.people.erase(FRIEND)
	net.people_changed.emit()
	_game._on_left(FRIEND)
	_check(state.items[0].carrier == 0 and state.items[0].at.distance_to(last) < 1.5, "a friend who leaves drops the files where he was")
	await _seconds(0.5)
	_check(_game.phase == &"results" and state.result == "All raiders are down", "and with nobody left standing the raid is lost")
	state.left = 0.1
	await _seconds(0.5)
	_check(_game.phase == &"open" and _me.health == 100 and not _me.arms.drawn, "back at the gate with own guns and health")


## Faults a review found: revival seen by a friend's copy, camera marks, late deliveries, spawn places, guns lent by others.
func _faults() -> void:
	await _start_mission()
	var guard: Node3D = _guards()[0]
	guard.show_health(0, _me.peer, &"head")
	guard.show_health(100, 0, &"")
	_check(guard.stance == &"ground" and guard.collision_layer != 0, "a guard sent back stands up again on a friend's screen")
	_game.garrison.marked[_me.peer] = [5.0, Vector3(1, 2, 3)]
	_check(_game.garrison.known_to(guard.peer) == [Vector3(1, 2, 3)], "a camera mark stays where the camera saw it")
	var places := {}
	for i in 8:
		places[_game.camp.raider_starts()[i].global_position] = true
	_check(places.size() == 8, "eight raiders have eight places")
	_game.ask_quit()
	await _seconds(0.5)
	_me.arms.loadout.assign([&"ump"])
	_game.share()
	await _seconds(0.3)
	_check(_me.arms.loadout.size() == 1, "guns another activity lent stay")
	_me.arms.loadout.clear()


## Stands beside a secret and takes it.
func _take(number: int) -> void:
	var item: Node3D = _game.props.get_node("Item_%d" % number)
	_me.teleport(item.global_position + Vector3(0, -0.6, 0.9))
	await _seconds(0.3)
	item.use()
	await _seconds(0.2)


func _use_job(number: int, seconds: float) -> void:
	var job: Node3D = _camp.jobs()[number]
	_me.teleport(job.global_position + Vector3(0, -1.0, 1.0))
	await _seconds(0.4)
	job.use()
	await _seconds(seconds)


## A place on the flat ground of the camp.
func _spot(x: float, z: float) -> Vector3:
	return _camp.to_global(Vector3(x, 0.1, z))


func _guards() -> Array:
	return _game.bots().filter(func(b: Node) -> bool: return b.has_method("station"))


func _until(done: Callable, most: float) -> void:
	for i in _frames(most):
		if done.call():
			return
		await physics_frame


func _seconds(s: float) -> void:
	for i in _frames(s):
		await physics_frame


func _frames(seconds: float) -> int:
	return ceili(seconds * Engine.physics_ticks_per_second / FASTER)


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)
