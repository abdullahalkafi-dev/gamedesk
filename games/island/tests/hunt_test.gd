extends SceneTree
## An Island Hunt with three made-up friends on one PC: vote, hiding, shooting, ghosts, spotting, coming back, the end.

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(3)
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	root.get_node("Controls").without_mouse = true
	var net := root.get_node("Net")
	net.play_alone()
	for id in [2, 3, 4]:
		net.people[id] = {"name": "Friend %d" % id, "look": {}}
	net.people_changed.emit()
	var hunt: Node = main.get_node("IslandHunt")
	var all: Dictionary = load("res://player/player.gd").all
	var me: Node3D = load("res://player/player.gd").mine
	await _seconds(0.5)
	_check(all.size() == 4 and me != null, "four people stand on the island")
	_check(me.global_position.distance_to(load("res://world/places.gd").position_of("bazaar")) < 120.0, "they start in the bazaar")

	hunt.propose()
	await _seconds(0.1)
	_check(hunt.vote.need == 3 and hunt.vote.yes == [1], "a vote opens: 3 of 4 must agree")
	hunt.count(2, false)
	hunt.count(3, true)
	_check(hunt.phase == &"open", "2 of 4 are not enough")
	hunt.count(2, true)
	await _seconds(0.1)
	_check(hunt.phase == &"countdown" and hunt.members.size() == 4 and hunt.vote.is_empty(), "3 of 4 start the hunt")
	_check(not me.arms.drawn, "no guns while hiding")
	_check(not load("res://activities/activity.gd").knows_place(2), "the others are not on the map")

	hunt.left = 0.05
	await _seconds(0.3)
	_check(hunt.phase == &"running" and me.arms.drawn, "the hunt runs and the guns are out")
	_check(me.arms.gun.guns.size() == 1 and me.arms.gun_id == &"deagle", "everybody starts with a pistol only")
	_check(hunt.caches.spots.size() >= 10, "%d guns lie on the roads" % hunt.caches.spots.size())
	me.teleport(hunt.caches.spots[0] + Vector3(0, 0.2, 1.2), 0.0)
	await _seconds(0.6)
	_check(me.nearest != null and me.nearest.prompt.begins_with("Take the "), "a gun can be taken: %s" % (me.nearest.prompt if me.nearest else "nothing near"))
	if me.nearest:
		me.nearest.use()
	await _seconds(0.3)
	_check(me.arms.gun.guns.size() == 2 and me.arms.gun_id == hunt.caches.guns[0] and 0 in hunt.caches.gone, "I hold the gun I found")
	all[2].hurt(200, 1, &"body")
	await _seconds(0.1)
	_check(hunt.members[2].state == &"down" and hunt.members[1].kills == 1, "a kill counts")
	await _seconds(3.3)
	_check(all[2].ghost and all[2].health == 100, "the dead friend is a ghost")
	all[2].hurt(50, 1, &"body")
	_check(all[2].health == 100, "a ghost cannot be hurt")

	all[2].global_position = all[3].global_position + Vector3(0, 5, 20)
	all[2]._track = load("res://player/remote_track.gd").new()
	hunt.spot(2, 3)
	_check(hunt.members[2].spots == 1 and hunt.clues.size() == 1, "a ghost shows a hider")
	hunt.members[2].wait = 0.0
	hunt.bring_back(2)
	_check(all[2].ghost, "no way back far from a light")
	var light: Vector2 = hunt.lights()[0]
	all[2].global_position = Vector3(light.x, me.global_position.y + 2.0, light.y)
	hunt.bring_back(2)
	await _seconds(0.1)
	_check(not all[2].ghost and hunt.members[2].state == &"alive" and hunt.members[2].lives == 1, "back to life at a light")
	all[2].hurt(200, 1, &"body")
	_check(all[2].health == 100, "safe for a moment")

	hunt.left = 100.0
	me.teleport(Vector3(hunt.centre.x + 300.0, 90.0, hunt.centre.y))
	_check(absf(hunt.radius() - hunt.LAST_RADIUS) < 1.0, "the circle is small at the end")
	hunt._hurt_wait = 0.0
	await _seconds(0.2)
	_check(me.health < 100, "the mist hurts (%d left)" % me.health)
	hunt._drum = 0.0
	await _seconds(0.1)
	_check(hunt.clues.size() >= 3, "the drum gives rough places away")
	me.hurt(200, 3, &"head")
	await _seconds(3.4)
	_check(me.ghost and not me.arms.drawn, "I am a ghost without guns")
	var from := me.global_position
	Input.action_press("forward")
	await _seconds(1.0)
	Input.action_release("forward")
	_check(me.global_position.distance_to(from) > 6.0, "ghosts are fast (%.1f m in a second)" % me.global_position.distance_to(from))
	_check(not hunt.can_return(1), "nobody comes back at the end")
	hunt._timers[2].safe = 0.0
	all[2].hurt(200, 3, &"body")
	all[4].hurt(200, 3, &"body")
	await _seconds(0.3)
	_check(hunt.phase == &"results", "the last one alive ends the hunt")
	hunt.left = 0.05
	await _seconds(0.4)
	_check(hunt.phase == &"open" and hunt.members.is_empty() and not me.ghost and me.health == 100, "everybody is a normal person again")
	_check(me.arms.loadout.is_empty() and hunt.caches.spots.is_empty(), "the found guns are gone again")
	# votes while somebody is busy elsewhere or leaves
	var port: Node = main.get_node("Island/Places").find_child("Match", true, false)
	port.bots_wanted = false
	port.add_player(2, 0)
	hunt.propose()
	await _seconds(0.1)
	_check(hunt.vote.of == 3 and hunt.vote.need == 3, "who is in a match does not vote")
	hunt.count(3, true)
	net.people.erase(4)
	net.people_changed.emit()
	await _seconds(0.2)
	_check(hunt.phase == &"countdown" and not hunt.members.has(2), "when one leaves, the two yes votes of two are enough")
	hunt.ask_leave()
	await _seconds(0.3)
	_check(hunt.phase == &"results" and not hunt.members.has(1), "who gives up is out, and one friend alone ends the hunt")
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _seconds(time: float) -> void:
	await create_timer(time).timeout


func _check(good: bool, text: String) -> void:
	_failed += int(not good)
	print("%s  %s" % ["pass" if good else "FAIL", text])
