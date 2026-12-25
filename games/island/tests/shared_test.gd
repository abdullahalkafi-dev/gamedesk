extends SceneTree
## Shared seats, use requests, clothing and positions after a player leaves.

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var net := root.get_node("Net")
	net.play_alone()
	root.get_node("Controls").without_mouse = true
	var people: GDScript = load("res://player/player.gd")
	var me: Node3D = people.mine
	me.motion.set_physics_process(false)
	var car: Node3D = main.find_child("BazaarCoupe", true, false)
	car.set_physics_process(false)
	var at: Vector3 = car.to_global(car.seats[0].entry)
	me.teleport(at)
	car.reserved_for = 2
	car.ask_board(0)
	_check(me.seat == null and car.seats[0].occupant == 0, "reserved driver seat refuses another peer")
	car.reserved_for = 1
	car.ask_board(0)
	_check(me.seat == car.seats[0], "reserved driver can board")
	car.linear_velocity = Vector3(20, 0, 0)
	me.release_seat()
	me.teleport(at + Vector3(12, 0, 0))
	await process_frame
	_check(me.seat == null and car.seats[0].occupant == 0 and me.global_position.distance_to(at + Vector3(12, 0, 0)) < 0.1, "forced release at speed leaves the placement alone")
	car.put_driver(1)
	me.set_health(0)
	_check(me.seat == null and car.seats[0].occupant == 0 and me.stance == &"dead", "death frees the driver")
	Input.action_press("forward")
	car._physics_process(0.016)
	Input.action_release("forward")
	_check(car.throttle == 0.0, "a car without a living driver cannot accelerate")
	me.set_health(100)

	var spot: Node3D = load("res://zones/sit_spot.gd").new()
	main.add_child(spot)
	spot.global_position = at
	me.teleport(at + Vector3.RIGHT)
	spot.use()
	_check(me.seat == spot, "sits on a bench")
	me.release_seat()
	me.teleport(at + Vector3(12, 0, 0))
	await physics_frame
	_check(me.seat == null and spot.state == 0 and me.global_position.distance_to(at + Vector3(12, 0, 0)) < 0.1, "forced bench release leaves the placement alone")
	me.teleport(at)
	spot.use()
	me.set_health(0)
	_check(me.seat == null and spot.state == 0 and me.stance == &"dead", "death frees the bench")
	me.set_health(100)

	var thing: Area3D = load("res://core/interactable.gd").new()
	thing.states = 2
	main.add_child(thing)
	thing.global_position = at
	me.teleport(at + Vector3(20, 0, 0))
	thing.use()
	_check(thing.state == 0, "distant use is refused")
	me.teleport(at)
	me.set_health(0)
	thing.use()
	_check(thing.state == 0, "dead player cannot use things")
	me.set_health(100)
	me.nearest = thing
	thing.offered = false
	thing.use()
	_check(me.nearest == null and thing.state == 0, "locally hidden use has no prompt or action")
	thing.rpc_id(1, "_ask")
	_check(thing.state == 1, "local hiding does not change the host request rules")
	thing.enabled = false
	thing.rpc_id(1, "_ask")
	_check(thing.state == 1, "disabled use is refused on the host")

	me.wear({"outfit": "port", "team_color": Color.RED})
	net.update_me("New name", {"outfit": "japan", "face": 2})
	_check(me.human.look.outfit == "port" and me.human.look.team_color == Color.RED and me.human.look.face == 2, "clothes survive character info changes")
	me.wear({})
	_check(me.outfit.is_empty() and me.human.look.outfit == "japan", "taking off activity clothes restores the new look")

	net.people[2] = {"name": "Friend", "look": {}}
	net.people_changed.emit()
	var friend: Node3D = people.all[2]
	friend.teleport(at + Vector3(8, 2, 3))
	var last: Vector3 = friend.global_position
	net.people.erase(2)
	net.people_changed.emit()
	_check(not people.all.has(2) and load("res://activities/activity.gd").position_of(2) == last, "departed player position remains readable")

	var port: Node = main.find_child("Match", true, false)
	port.ask_join()
	_check(port.members.is_empty(), "port refuses the inherited join request")
	var race := main.get_node("Games/CarRace")
	race.phase = &"running"
	race.ask_join()
	_check(race.members.is_empty(), "a running race refuses new racers")
	race.data.left = 10.0
	race._sync_clock(10.2)
	_check(race.data.left == 10.0, "small clock differences are ignored")
	race._sync_clock(8.0)
	_check(race.data.left == 8.0, "larger clock differences are corrected")
	race.phase = &"open"
	race.ask_join()
	_check(race.members.has(1), "an open race accepts the base join request")
	race.stop()
	var football := main.get_node("Games/Football")
	me.teleport(football.CENTRE)
	football.ask_join()
	_check(football.members.has(1), "football accepts the base join request")
	football.data.score = [3, 0]
	football.stop()
	_check(football.members.is_empty() and football.data.score == [0, 0], "base leave runs the game's cleanup")
	await physics_frame
	await physics_frame
	var fishing := main.get_node("Games/Fishing")
	me.teleport(fishing._spots[0])
	fishing.ask_join()
	_check(fishing.members.has(1) and fishing.members[1].stage == "ready", "fishing accepts the base join request")
	fishing.stop()
	_check(fishing.members.is_empty(), "fishing accepts the base leave request")

	var stopped: Vector3 = me.global_position
	me.motion.pace = 0.0
	me.motion.slide = 5.0
	me.motion.climb_time = 1.0
	me.velocity = Vector3(1, 2, 3)
	me.motion._physics_process(0.016)
	_check(me.global_position == stopped and me.velocity == Vector3.ZERO and me.motion.slide == 0.0 and me.motion.climb_time == 0.0, "zero pace cancels movement, sliding and climbing")
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)
