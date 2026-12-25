extends SceneTree
## Sitting, the notice board, the tea stall and the port barrels, in one copy, or a host and a joiner ("-- host", "-- join").
## The game's classes are loaded at run time: they need the autoloads, which do not exist yet when this file compiles.

var _failed := 0
var _main: Node
var _me: Node3D
var _spots: Array[Node]
var _people: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_people = load("res://player/player.gd")
	_main = load("res://core/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	_spots = _place("bazaar").get_node("Seats").get_children()
	root.get_node("Controls").without_mouse = true
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] in ["host", "join"]:
		await _network(args[0])
	else:
		await _alone()
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _alone() -> void:
	root.get_node("Net").play_alone()
	_me = _people.mine
	await _seconds(1.0)
	for place: String in ["bazaar", "bangla", "japan", "onsen", "pagoda"]:
		var seats := _place(place).get_node("Seats").get_child_count()
		_check(seats > 0, "%s has %d places to sit" % [place, seats])

	var spot: Area3D = _spots[0]
	var stood := await _go_to(spot)
	spot.use()
	await _seconds(0.5)
	_check(_me.seat == spot and _me.stance == &"sit" and spot.state == _me.peer and not spot.enabled, "sits down")
	_check(_me.global_position.distance_to(spot.global_position) < 0.1, "stays on the seat")
	await _hold("forward", 0.2)
	await _seconds(0.2)
	_check(not _me.seat and _me.stance == &"ground" and spot.state == 0 and spot.enabled, "a movement key stands up")
	_check(_me.global_position.distance_to(stood) < 1.0, "stands where it stood before")

	var entries: Array = load("res://zones/bazaar/notice_panel.gd").entries()
	_check(entries.size() == 5, "the notice board lists five activities")
	var by_name := {}
	for entry: Dictionary in entries:
		by_name[entry.name] = entry
	_check(by_name["Port arena"].players.begins_with("0 of") and by_name["Port arena"].state == "Open to join", "port arena is open with nobody in it")
	_check(by_name["Camp raid"].state == "Coming soon", "an activity that is not there says so")
	load("res://ui/hud.gd").open("notices")
	await _seconds(0.2)
	_check(not root.find_children("NoticePanel", "Control", true, false).is_empty(), "the panel opens")

	var stall: Area3D = _place("bangla").get_node("Buildings/TeaStall")
	await _go_to(stall)
	stall.use()
	await _seconds(0.5)
	_check(_me.human.has_node("TeaCup"), "the tea stall puts a cup in the hand")
	await _seconds(12.0)
	_check(not _me.human.has_node("TeaCup"), "the cup is finished")

	var barrels := _place("port").get_node("Barrels").get_children()
	_check(barrels.size() == 10, "ten barrels stand in the port")
	var space: PhysicsDirectSpaceState3D = _me.get_world_3d().direct_space_state
	var grounded := 0
	for barrel: Node3D in barrels:
		var ray := PhysicsRayQueryParameters3D.create(barrel.global_position + Vector3.UP * 0.1, barrel.global_position + Vector3.DOWN * 0.3, 1)
		var found := space.intersect_ray(ray)
		grounded += int(not found.is_empty())
	_check(grounded == barrels.size(), "%d barrels stand on a floor" % grounded)


func _network(role: String) -> void:
	var net := root.get_node("Net")
	if role == "join":
		await create_timer(3.0).timeout
	var error: Error = net.host() if role == "host" else net.join("127.0.0.1")
	if error != OK or not await _until(func() -> bool: return _people.mine != null):
		_check(false, "network starts: %s" % error)
		return
	_me = _people.mine
	var first: Area3D = _spots[0]
	var second: Area3D = _spots[1]
	await create_timer(1.0).timeout
	if role == "host":
		await _go_to(first)
		first.use()
		_check(await _until(func() -> bool: return second.state > 1), "the guest takes the other seat")
		var guest: int = second.state
		await create_timer(1.0).timeout
		var person: Node3D = _people.all.get(guest)
		_check(person != null and person.seat == second and person.stance == &"sit", "sees the guest sitting")
		_check(first.state == 1 and _me.seat == first, "keeps its own seat")
		_check(await _until(func() -> bool: return second.state == 0), "the seat is free after the guest leaves")
	else:
		_check(await _until(func() -> bool: return first.state == 1 and _people.all.has(1) and _people.all[1].seat == first),
			"a late joiner sees the host already sitting")
		await _go_to(second)
		first.use()
		await create_timer(1.0).timeout
		_check(not _me.seat and first.state == 1, "a taken seat is refused")
		second.use()
		_check(await _until(func() -> bool: return _me.seat == second), "sits beside the host")
		await create_timer(2.0).timeout
		net.leave()
		await create_timer(1.0).timeout


func _place(id: String) -> Node:
	for place: Node in _main.get_node("Island/Places").get_children():
		if place.scene_file_path.ends_with("/%s.tscn" % id):
			return place
	return null


func _go_to(thing: Node3D) -> Vector3:
	var at := thing.global_position + thing.global_basis.z * 1.0
	at.y = thing.global_position.y + 0.1
	_me.teleport(at)
	await _seconds(0.6)
	return _me.global_position


func _seconds(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _hold(action: StringName, seconds: float) -> void:
	Input.action_press(action)
	await _seconds(seconds)
	Input.action_release(action)


func _until(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 30000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)
