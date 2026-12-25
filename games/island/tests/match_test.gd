extends SceneTree
## A port match alone with bots: join, countdown, spawns, shooting, bots that fight, scores, the end.

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(7)
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	root.get_node("Controls").without_mouse = true
	root.get_node("Net").play_alone()
	var game: Node = main.get_node("Island/Places").find_child("Match", true, false)
	var me: Node3D = load("res://player/player.gd").mine
	var bots: Dictionary = load("res://activities/bot.gd").all
	me.teleport(game.get_node("../Team_red").global_position + Vector3(-1.5, -1.4, 0), -PI / 2)
	await _seconds(1.0)
	_check(me.nearest == game.get_node("../Team_red"), "the red board can be used")
	game.get_node("../Team_red").use()
	await _seconds(0.3)
	_check(game.phase == &"countdown" and game.members.size() == 8 and bots.size() == 7, "7 bots fill the teams")
	_check(me.arms.drawn and me.view.first_person, "the guns come out in first person")
	await _seconds(6.2)
	_check(game.phase == &"running", "the match starts")
	await _seconds(0.5)
	var starts := {}
	for id: int in bots:
		starts[id] = bots[id].global_position
	_check(me.global_position.distance_to(game.global_position) > 20.0, "the player stands at a spawn")
	# shoot a bot of the other team
	var enemy: Node3D = bots.values().filter(func(b: Node3D) -> bool: return game.team_of(b.peer) == 1)[0]
	await _seconds(2.0)
	enemy.take_hit(60, &"body")
	await _seconds(0.1)
	_check(enemy.health <= 40, "a hit counts (%d left)" % enemy.health)
	enemy.take_hit(60, &"head")
	await _seconds(0.1)
	_check(enemy.stance == &"dead" and game.members[me.peer].kills >= 1, "a second hit is a kill")
	var friend: Node3D = bots.values().filter(func(b: Node3D) -> bool: return game.team_of(b.peer) == 0)[0]
	var before: int = friend.health
	friend.take_hit(60, &"body")
	_check(friend.health >= before, "no friendly fire")
	await _seconds(3.4)
	_check(enemy.health == 100 and enemy.stance != &"dead", "the bot is back after 3 s")
	await _seconds(25.0)
	var moved := 0
	for id: int in bots:
		moved += int(bots[id].global_position.distance_to(starts[id]) > 8.0)
	_check(moved >= 5, "%d of 7 bots walked" % moved)
	print("      after 30 s: %s, members %s" % [game.scores, game.members.values().map(func(m: Dictionary) -> String: return "%s %d/%d" % [m.name, m.kills, m.deaths])])
	_check(game.scores[0] + game.scores[1] >= 2, "bots fight")
	# a grenade of a bot harms the other team only
	var thrower: Node3D = bots.values().filter(func(b: Node3D) -> bool: return game.team_of(b.peer) == 1 and b.health > 0)[0]
	var mate: Node3D = bots.values().filter(func(b: Node3D) -> bool: return game.team_of(b.peer) == 1 and b != thrower and b.health > 0)[0]
	mate.global_position = me.global_position + Vector3(1.0, 0, 0)
	me.set_health(100)
	game._safe.clear()
	var mate_health: int = mate.health
	game._blast(thrower.peer, me.global_position + Vector3(0, 0.2, 2.5))
	await _seconds(0.1)
	_check(me.health < 100 and mate.health == mate_health, "a bot's grenade harms the other team only (%d left)" % me.health)
	for barrel: Node3D in game.get_node("../Barrels").get_children():
		var map: RID = barrel.get_world_3d().navigation_map
		var near := NavigationServer3D.map_get_closest_point(map, barrel.global_position + Vector3.UP * 0.4)
		print("      navigation %.2f m from %s" % [Vector2(near.x - barrel.global_position.x, near.z - barrel.global_position.z).length(), barrel.name])
	game.left = 0.1
	await _seconds(0.5)
	_check(game.phase == &"results", "results are shown")
	game.left = 0.1
	await _seconds(0.5)
	_check(game.phase == &"open" and bots.is_empty() and not me.arms.drawn and me.health == 100, "back at the gate, guns away")
	game.add_player(me.peer, 0)
	await _seconds(0.3)
	me.set_health(40)
	game.ask_leave()
	await _seconds(0.3)
	_check(game.members.is_empty() and bots.is_empty() and not me.arms.drawn and me.health == 100, "leaving gives back guns and health and takes the bots away")
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _seconds(s: float) -> void:
	for i in ceili(s * Engine.physics_ticks_per_second):
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)
