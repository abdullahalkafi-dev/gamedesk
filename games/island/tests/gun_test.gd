extends SceneTree
## Checks the gunfight, one part a run (about a minute each):
## godot --headless --path games/island -s tests/gun_test.gd -- part=feel

var _failed := 0
var _args := {"part": "feel", "out": ""}
var _range: Node3D
var _walker: CharacterBody3D
var _gun: Node3D
var _climbed := Vector2.ZERO


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	_run.call_deferred()


func _run() -> void:
	seed(3)
	root.get_node("Controls").without_mouse = true
	await call("_part_" + _args.part)
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)


func _seconds(s: float) -> void:
	for i in ceili(s * Engine.physics_ticks_per_second):
		await physics_frame


# ---------------------------------------------------------------- how the guns feel
func _open_range() -> void:
	_range = load("res://weapons/range_test.tscn").instantiate()
	root.add_child(_range)
	current_scene = _range
	await _seconds(0.3)
	_walker = _range.walker
	_walker.set_process(false)
	_walker.set_physics_process(false)
	_gun = _walker.gun
	_gun.kicked.connect(func(up: float, left: float) -> void: _climbed += Vector2(left, up))


func _play(input: Dictionary, time: float) -> void:
	for i in ceili(time * 60.0):
		_gun.update(1.0 / 60.0, input)
		await physics_frame


func _pick(id: StringName) -> void:
	_gun.refill()
	_gun.select(_gun.IDS.find(id))
	await _play({}, 0.8)
	_climbed = Vector2.ZERO


## The path of the view over the first shots of a long burst.
func _burst_path(shots: int) -> PackedVector2Array:
	var path := PackedVector2Array()
	var start: int = _gun.mag_ammo
	var pressed := true
	var seen := 0
	_climbed = Vector2.ZERO
	for i in 600:
		_gun.update(1.0 / 60.0, {"trigger": pressed})
		pressed = true if _gun.data.action == &"auto" else not pressed
		await physics_frame
		var fired: int = start - _gun.mag_ammo
		if fired > seen:
			seen = fired
			path.append(_climbed)
		if fired >= shots:
			break
	_gun.update(1.0 / 60.0, {})
	return path


func _part_feel() -> void:
	await _open_range()
	var paths := {}
	for id: StringName in _gun.IDS:
		await _pick(id)
		var shots: int = mini(_gun.data.magazine, 12)
		if _gun.data.action in [&"pump", &"bolt"]:
			shots = 2
		var first := await _burst_path(shots)
		await _play({}, 2.0)
		var left := _climbed.y / maxf(first[first.size() - 1].y, 0.0001)
		_gun.refill()
		_climbed = Vector2.ZERO
		var second := await _burst_path(shots)
		var apart := 0.0
		for i in mini(first.size(), second.size()):
			apart = maxf(apart, first[i].distance_to(second[i]))
		paths[id] = first
		var top := rad_to_deg(first[first.size() - 1].y)
		_check(apart < deg_to_rad(0.25 + top * 0.04) and top > 0.5 and left < 0.6,
			"%-8s %2d shots climb %.1f deg, repeat within %.2f deg, %d%% stays after resting" % [id, first.size(), top, rad_to_deg(apart), roundi(left * 100.0)])
		await _play({}, 1.0)
		_gun.refill()
		var still: float = _gun.spread()
		await _play({"speed": 4.0}, 0.2)
		var walking: float = _gun.spread()
		await _play({"grounded": false}, 0.2)
		var air: float = _gun.spread()
		await _play({}, 1.0)
		_check(still < walking and walking < air, "%-8s spread %.2f, walking %.2f, in the air %.2f" % [id, still, walking, air])
		# the last round, the empty click and the count
		_gun._mags[_gun.index] = 1
		var reserve: int = _gun.reserve_ammo
		await _play({"trigger": true}, 0.05)
		_check(_gun.mag_ammo == 0, "%-8s the last round leaves it empty" % id)
		await _play({}, 0.6)
		_check(_gun.reloading, "%-8s an empty gun reloads" % id)
		var whole: float = _gun.data.reload_time * (_gun.data.magazine if _gun.data.single_shells else 1.0)
		await _play({}, whole + 0.2)
		var loaded := mini(_gun.data.magazine, reserve)
		_check(_gun.mag_ammo == loaded and _gun.reserve_ammo == reserve - loaded, "%-8s reload: %d / %d" % [id, _gun.mag_ammo, _gun.reserve_ammo])
	var same := 0
	var ids: Array = paths.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: PackedVector2Array = paths[ids[i]]
			var b: PackedVector2Array = paths[ids[j]]
			same += int(a.size() == b.size() and a[a.size() - 1].distance_to(b[b.size() - 1]) < 0.002)
	_check(same == 0, "no two guns kick the same way")
	# nobody dies faster or slower than the balance table allows (docs/handover/guns.md)
	var odd: Array[String] = []
	for gun: Resource in _gun.guns:
		var hits := ceili(100.0 / roundi(gun.damage_at(5.0, &"body") * gun.pellets))
		var time: float = (hits - 1) * 60.0 / gun.shots_per_minute
		if gun.action == &"auto" and (time < 0.27 or time > 0.45) or roundi(gun.damage_at(5.0, &"head") * gun.pellets) < 34:
			odd.append("%s %.2f s" % [gun.id, time])
	_check(odd.is_empty(), "time to kill in range, three head hits are enough with any gun %s" % [odd])
	# a magazine that is already in stays in, even when the reload is broken off
	await _pick(&"m416")
	_gun._mags[_gun.index] = 10
	await _play({"reload": true}, _gun.data.reload_time * 0.7)
	await _pick_without_refill(&"akm")
	await _pick_without_refill(&"m416")
	_check(_gun.mag_ammo == 30, "a magazine that went in counts (%d)" % _gun.mag_ammo)


func _pick_without_refill(id: StringName) -> void:
	_gun.select(_gun.IDS.find(id))
	await _play({}, 0.8)


# ---------------------------------------------------------------- grenades
func _part_grenades() -> void:
	await _open_range()
	var grenade_script: GDScript = load("res://weapons/grenade.gd")
	var thrower_script: GDScript = load("res://weapons/grenade_thrower.gd")
	var smoke: GDScript = load("res://weapons/smoke_cloud.gd")
	var thrower: Node3D = _walker.thrower
	_walker.global_position = Vector3(0, 0, 2)
	_walker.reset_physics_interpolation()
	await _seconds(0.2)
	# the arc tells where it really goes
	var from := Vector3(0, 1.6, 1.0)
	var speed := Vector3(1.5, 3.0, -11.0)
	var arc: PackedVector3Array = thrower_script.path(_walker.get_world_3d(), from, speed, 3.4, &"frag")
	var frag: Node3D = grenade_script.throw(_range, &"frag", from, speed, false)
	var last := {"at": Vector3.ZERO}
	frag.exploded.connect(func(_kind: StringName, at: Vector3) -> void: last.at = at)
	await _seconds(3.7)
	var apart: float = last.at.distance_to(arc[arc.size() - 1])
	_check(apart < 2.5, "the arc ends %.1f m from where the frag goes off (%.0f m throw)" % [apart, from.distance_to(last.at)])
	# cooking: the fuse is shorter in the air, and it goes off in the hand when held too long
	thrower.refill()
	var fuses: Array[float] = []
	thrower.thrown.connect(func(_k: StringName, _f: Vector3, _v: Vector3, fuse: float) -> void: fuses.append(fuse))
	thrower.update(true, Vector3.ZERO, true, 0.0)
	for i in 60:
		thrower.update(true, Vector3.ZERO, false, 1.0 / 60.0)
	thrower.update(false)
	_check(fuses.size() == 1 and absf(fuses[0] - 2.5) < 0.1, "cooked for a second, %.1f s are left" % fuses[-1])
	thrower.update(true, Vector3.ZERO, true, 0.0)
	for i in 230:
		thrower.update(true, Vector3.ZERO, false, 1.0 / 60.0)
		if not thrower.holding:
			break
	_check(fuses.size() == 2 and fuses[1] == 0.0 and thrower.counts[&"frag"] == 0, "held too long it goes off in the hand")
	await _seconds(1.0)
	# smoke hides
	var a := Vector3(0, 1.5, 0)
	var b := Vector3(0, 1.5, -20)
	grenade_script.throw(_range, &"smoke", Vector3(0, 0.1, -10), Vector3.ZERO, false, 0.0)
	await _seconds(0.3)
	_check(not smoke.blocks(self, a, b), "a fresh cloud does not hide yet")
	await _seconds(2.0)
	_check(smoke.blocks(self, a, b) and not smoke.blocks(self, a + Vector3(6, 0, 0), b + Vector3(6, 0, 0)), "a grown cloud hides what is behind it, not what passes 6 m beside")
	# fire hurts what stands in it, and smoke puts it out
	var target: Node3D = _range.find_children("*", "RangeTarget", true, false)[0]
	var place: Vector3 = target.global_position
	grenade_script.throw(_range, &"fire", Vector3(place.x, 1.0, place.z + 0.8), Vector3(0, -3, 0))
	await _seconds(0.8)
	var fires := func() -> Array: return _range.get_children().filter(func(c: Node) -> bool: return c.get_script() == load("res://weapons/fire_patch.gd"))
	_check(fires.call().size() == 1, "a fire grenade breaks on the ground")
	await _seconds(9.0)
	_check(fires.call().is_empty(), "the fire burns out")
	grenade_script.throw(_range, &"fire", Vector3(0, 1.0, -10), Vector3(0, -3, 0), false)
	await _seconds(2.0)
	grenade_script.throw(_range, &"smoke", Vector3(0, 0.1, -10), Vector3.ZERO, false, 0.0)
	await _seconds(4.0)
	_check(fires.call().is_empty(), "smoke puts a fire out")


# ---------------------------------------------------------------- bots: eight of them, three minutes
func _open_island() -> Node:
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	root.get_node("Net").play_alone()
	await _seconds(0.5)
	return main.get_node("Island/Places").find_child("Match", true, false)


func _part_bots() -> void:
	var game: Node = await _open_island()
	var me: Node3D = load("res://player/player.gd").mine
	var bot_script: GDScript = load("res://activities/bot.gd")
	var smoke: GDScript = load("res://weapons/smoke_cloud.gd")
	game.skill = _args.get("level", "Normal")
	game.add_player(me.peer, 0)
	await _seconds(0.3)
	# the host watches from the gate; an eighth bot fights in its place
	var eighth: int = -8
	game.members[eighth] = {"team": 0, "kills": 0, "deaths": 0, "name": "Eighth"}
	game.members_changed.emit()
	var bots: Dictionary = bot_script.all
	game.left = 0.1
	await _seconds(0.3)
	game.left = 1000.0
	me.teleport(game.get_node("../Team_red").global_position + Vector3(-9, -1.4, 0), 0.0)
	me.ghost = true
	game._safe[me.peer] = 100000.0
	var seen := {"shots": 0, "blind": 0, "crouched": 0.0, "stuck": 0.0, "longest": 0.0, "areas": {}, "deaths": 0, "kills": 0}
	for bot: Node3D in bots.values():
		bot.shot_at.connect(func(target: Node3D) -> void:
			seen.shots += 1
			var to := target.global_position + Vector3.UP * (0.9 if target.stance == &"crouch" else 1.35)
			var wall := PhysicsRayQueryParameters3D.create(bot.eye(), to, 1)
			if not bot.get_world_3d().direct_space_state.intersect_ray(wall).is_empty() or smoke.blocks(self, bot.eye(), to):
				seen.blind += 1)
	var time: float = float(_args.get("time", "180"))
	var last := {}
	var still := {}
	var step := 0.5
	var clock := 0.0
	Engine.time_scale = 3.0
	Engine.physics_ticks_per_second *= 3
	Engine.max_physics_steps_per_frame = 24
	while clock < time:
		await create_timer(step, true, true).timeout
		clock += step
		for id: int in bots:
			var bot: Node3D = bots[id]
			if bot.health <= 0:
				still.erase(id)
				last.erase(id)
				continue
			var at: Vector3 = bot.global_position
			var local: Vector3 = game.get_parent().to_local(at)
			seen.areas[Vector2i(floori(local.x / 20.0), floori(local.z / 20.0))] = true
			if bot.stance == &"crouch":
				seen.crouched += step
			# stuck: it has not left a 1 m circle and it neither sits behind cover nor fights
			if last.has(id) and at.distance_to(last[id]) < 1.0 and bot.stance != &"crouch" and bot._target == null and bot._spot == Vector3.INF:
				still[id] = still.get(id, 0.0) + step
				if still[id] > 3.0:
					seen.stuck += step
					seen.longest = maxf(seen.longest, still[id])
			else:
				still[id] = 0.0
				last[id] = at
	for member: Dictionary in game.members.values():
		seen.kills += member.kills
	print("      %d kills, %d shots, %.0f s crouched, %d areas of 20 m used, scores %s" % [seen.kills, seen.shots, seen.crouched, seen.areas.size(), game.scores])
	_check(bots.size() == 8, "eight bots fight (%d)" % bots.size())
	_check(seen.kills >= 8, "they kill each other (%d in %d s)" % [seen.kills, int(time)])
	_check(seen.blind == 0, "no shot at somebody behind a wall or smoke (%d of %d)" % [seen.blind, seen.shots])
	_check(seen.stuck < time * 8 * 0.03, "stuck %.0f s in all, at most %.0f s at once" % [seen.stuck, seen.longest])
	_check(seen.areas.size() >= 12, "they use the whole yard (%d areas)" % seen.areas.size())
	_check(seen.crouched > 10.0, "they crouch behind cover (%.0f s)" % seen.crouched)


# ---------------------------------------------------------------- the port match around the fight
func _part_match() -> void:
	var game: Node = await _open_island()
	var me: Node3D = load("res://player/player.gd").mine
	var bot_script: GDScript = load("res://activities/bot.gd")
	var board: Node = game.get_parent().get_node("Bot_level")
	# F is refused from across the yard
	me.teleport(board.global_position + Vector3(-1.5, -1.5, 0), -PI / 2)
	await _seconds(0.3)
	board.use()
	await _seconds(0.3)
	board.use()
	await _seconds(0.3)
	_check(game.skill == "Easy" and game.get_parent().get_node("BotLevel").text == "BOTS: EASY", "the board sets the bots (%s)" % game.skill)
	game.add_player(me.peer, 0)
	await _seconds(0.3)
	game.left = 0.1
	await _seconds(0.5)
	_check(bot_script.all.values().all(func(b: Node) -> bool: return b.level == "Easy"), "and the match's bots use it")
	game._safe.clear()
	var enemy: Node3D = bot_script.all.values().filter(func(b: Node3D) -> bool: return game.team_of(b.peer) == 1)[0]
	me.hurt(200, enemy.peer, &"body")
	await _seconds(0.2)
	game.watch_next()
	await _seconds(0.2)
	var friend: Node3D = bot_script.all.get(game.watched)
	_check(friend != null and game.team_of(game.watched) == 0 and me.view.camera.global_position.distance_to(friend.global_position) < 4.0, "the dead watch a friend")
	var first: int = game.watched
	game.watch_next()
	_check(game.watched != first, "the same key goes to the next friend")
	await _seconds(3.5)
	_check(me.health == 100 and game.watched == 0 and me.view.camera.global_position.distance_to(me.global_position) < 4.0, "back alive, back in their own eyes")
	# nobody can be shot the moment they appear
	var port: Node3D = game.get_parent()
	var open_views := 0
	for red: Marker3D in port.spawns("Red"):
		for blue: Marker3D in port.spawns("Blue"):
			var ask := PhysicsRayQueryParameters3D.create(red.global_position + Vector3.UP * 1.6, blue.global_position + Vector3.UP * 1.3, 1)
			open_views += int(me.get_world_3d().direct_space_state.intersect_ray(ask).is_empty())
	_check(open_views == 0, "no spawn sees a spawn of the other team (%d do)" % open_views)
	# a flash blinds a bot that looks at it
	var bot: Node3D = bot_script.all.values()[0]
	bot.blind(bot.eye() + Vector3.FORWARD.rotated(Vector3.UP, bot.yaw) * 2.0)
	_check(bot._blind > 2.0 and not bot._sees(me), "a flashed bot sees nothing for %.1f s" % bot._blind)


# ---------------------------------------------------------------- the rules of teams, guns and the hunt's eyes
func _part_rules() -> void:
	var game: Node = await _open_island()
	var me: Node3D = load("res://player/player.gd").mine
	var net: Node = root.get_node("Net")
	# guns another activity handed out stay
	me.arms.draw(true)
	game.members_changed.emit()
	_check(me.arms.drawn, "a port match does not take guns it did not give")
	me.arms.draw(false)
	for i in range(2, 7):
		net.people[i] = {"name": "Friend %d" % i, "look": {}}
		net.people_changed.emit()
	await _seconds(0.5)
	game.add_player(me.peer, 0)
	for i in range(2, 6):
		game.add_player(i, 0)
	await _seconds(0.3)
	_check(game.people().size() == 4 and game.members.size() == 8, "four a side: the fifth is turned away (%d friends, %d fighters)" % [game.people().size(), game.members.size()])
	game.left = 0.1
	await _seconds(0.5)
	game.add_player(2, 1)
	_check(game.team_of(2) == 0, "teams are locked once the match runs")
	var places := {}
	for i in range(1, 5):
		var at: Vector3 = game._spawned[me.peer if i == 1 else i]
		places[Vector2i(roundi(at.x), roundi(at.z))] = true
	_check(places.size() == 4, "four friends start on four different places (%d)" % places.size())
	# the time of a bot that is gone does not move its successor
	game._back[-4] = 3.0
	game.quit_member(2)
	_check(not game._back.has(-4) or game.members.get(-4, {}).get("team", -1) == 1, "no respawn time is left over for a number that changed")
	game.quit_member(me.peer)
	for i in range(3, 6):
		game.quit_member(i)
	await _seconds(0.3)
	# a ghost cannot report who is behind a wall
	var hunt: Node = load("res://activities/hunt/island_hunt.gd").current
	me.teleport(Vector3(0, 0, 0) + game.get_parent().to_global(Vector3(-20, 0.2, 20)), 0.0)
	await _seconds(0.3)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(8, 6, 0.4)
	wall.add_child(shape)
	current_scene.add_child(wall)
	var player: Node3D = load("res://player/player.gd").all[3]
	player.global_position = me.global_position + Vector3(0, 0, -12)
	wall.global_position = me.global_position + Vector3(0, 2, -6)
	await _seconds(0.2)
	_check(not hunt._in_sight(me.peer, 3), "a wall hides a hider from the host too")
	wall.global_position.x += 30.0
	await _seconds(0.2)
	_check(hunt._in_sight(me.peer, 3), "in the open the hider is seen")


# ---------------------------------------------------------------- three copies over the local network
const PORT := 25310


func _until(condition: Callable, time := 40.0) -> bool:
	var end := Time.get_ticks_msec() + int(time * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < end:
		await process_frame
	return condition.call()


## part=net starts the other two itself.
func _part_net() -> void:
	var role: String = _args.get("role", "host")
	var net: Node = root.get_node("Net")
	net.port = PORT
	net.me = {"name": role, "look": {}}
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var game: Node = main.get_node("Island/Places").find_child("Match", true, false)
	if role == "host":
		await _net_host(net, game)
	else:
		_check(net.join("127.0.0.1") == OK, "joining")
		_check(await _until(func() -> bool: return game.phase == &"running" and load("res://player/player.gd").mine != null), "the match reaches this copy")
		await call("_net_" + role, game)


func _net_host(net: Node, game: Node) -> void:
	_check(net.host() == OK, "hosting on port %d" % PORT)
	var folder := OS.get_user_data_dir().path_join("gun_net_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(folder)
	var copies := {}
	for role: String in ["a", "b"]:
		copies[role] = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
				"--log-file", folder.path_join(role + ".log"), "-s", "tests/gun_test.gd", "--", "part=net", "role=" + role])
	_check(await _until(func() -> bool: return net.people.size() == 3, 60.0), "two friends are here")
	await _seconds(3.0)
	var ids := {}
	for id: int in net.people:
		ids[net.people[id].name] = id
	var board: Node3D = game.get_parent().get_node("Bot_level")
	load("res://player/player.gd").mine.teleport(board.global_position + Vector3(-1.5, -1.5, 0), -PI / 2)
	await _seconds(0.3)
	for i in 2:
		board.use()
		await _seconds(0.3)
	game.add_player(1, 0)
	game.add_player(ids.a, 1)
	game.add_player(ids.b, 0)
	await _seconds(1.0)
	game.left = 0.1
	var thrown := {"a": false}
	current_scene.child_entered_tree.connect(func(node: Node) -> void: thrown.a = thrown.a or node is RigidBody3D and node.get("kind") == &"frag")
	_check(await _until(func() -> bool: return thrown.a), "a friend's cooked grenade flies here too")
	await _seconds(4.0)
	game._safe.clear()
	load("res://player/player.gd").all[ids.b].hurt(200, ids.a, &"body")
	await _until(func() -> bool: return not copies.values().any(func(pid: int) -> bool: return OS.is_process_running(pid)), 50.0)
	for role: String in copies:
		if OS.is_process_running(copies[role]):
			OS.kill(copies[role])
		var log := FileAccess.get_file_as_string(folder.path_join(role + ".log"))
		for line: String in log.split("\n"):
			if line.begins_with("pass") or line.begins_with("FAIL") or line.contains("SCRIPT ERROR"):
				print("  %s  %s" % [role, line])
				_failed += int(not line.begins_with("pass"))
		_check("ALL PASSED" in log, "copy %s finished" % role)


func _net_a(game: Node) -> void:
	var me: Node3D = load("res://player/player.gd").mine
	var bots: Dictionary = load("res://activities/bot.gd").all
	_check(await _until(func() -> bool: return me.arms.drawn and bots.size() == 5), "armed, with five bots (%d)" % bots.size())
	_check(game.skill == "Easy" and game.get_parent().get_node("BotLevel").text == "BOTS: EASY", "the board says the same here (%s)" % game.skill)
	me.arms.thrower.thrown.emit(&"frag", me.global_position + Vector3.UP * 1.5, Vector3(0, 4, 0), 2.0)
	_check(await _until(func() -> bool: return bots.values().any(func(b: Node3D) -> bool: return b.stance == &"crouch"), 40.0), "a crouching bot is seen crouching")


func _net_b(game: Node) -> void:
	var me: Node3D = load("res://player/player.gd").mine
	_check(await _until(func() -> bool: return me.health <= 0), "the host says this player is down")
	game.watch_next()
	await _seconds(0.5)
	var friend: Node3D = load("res://activities/activity.gd").person_of(game.watched)
	_check(friend != null and me.view.camera.global_position.distance_to(friend.global_position) < 5.0, "watching a friend from here")
	_check(await _until(func() -> bool: return me.health == 100 and game.watched == 0), "back again")
