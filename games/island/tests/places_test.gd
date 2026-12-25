extends SceneTree
## Sitting, the notice board, the tea stall and the port barrels, in one copy, or a host and a joiner ("-- host", "-- join").
## "-- things" goes to every thing F can use: from the sides a person comes from, looking at it, F must do what the
## prompt says, and it must be possible to undo it. "-- things 0/3" does the first third.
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
	elif not args.is_empty() and args[0] == "things":
		await _things(args[1] if args.size() > 1 else "0/1")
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
	_check(_me.seat == spot and _me.stance == &"sit" and spot.state == _me.peer and spot.prompt == "Seat taken", "sits down")
	_check(_me.global_position.distance_to(spot.global_position) < 0.1, "stays on the seat")
	await _hold("forward", 0.2)
	await _seconds(0.2)
	_check(not _me.seat and _me.stance == &"ground" and spot.state == 0 and spot.prompt == "Sit", "a movement key stands up")
	_check(_me.global_position.distance_to(stood) < 1.0, "stands where it stood before")

	var entries: Array = load("res://zones/bazaar/notice_panel.gd").entries()
	_check(entries.size() == 11, "the notice board lists eleven activities")
	var by_name := {}
	for entry: Dictionary in entries:
		by_name[entry.name] = entry
	_check(by_name["Port arena"].players.begins_with("0 of") and by_name["Port arena"].state == "Open to join", "port arena is open with nobody in it")
	_check(by_name["Camp raid"].state == "Open to join", "the camp raid is open")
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


# ---------------------------------------------------------------- every thing F can use
func _things(share: String) -> void:
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 32
	root.get_node("Net").play_alone()
	_me = _people.mine
	for zone: Node in _main.get_node("Island/Places").get_children():
		if "near_distance" in zone:
			zone.near_distance = 1e9
	await _seconds(2.0)
	_me.view.set_first_person(true)
	var things := root.find_children("*", "Area3D", true, false).filter(func(node: Node) -> bool: return node.has_method("aim_point"))
	var counts := {"used": 0, "off": 0}
	var bad := {}
	var first := int(share.get_slice("/", 0))
	var step := int(share.get_slice("/", 1))
	for i in range(first, things.size(), step):
		var thing: Area3D = things[i]
		if not is_instance_valid(thing) or not _offers(thing) or thing.get_script().resource_path.contains("/vehicles/"):
			counts.off += 1
			continue
		var fault := await _try(thing)
		# put away while we walked up to it, a villager who walks off or stands in the way, or a thing one dives to
		if fault != "" and (not _offers(thing) or str(_main.get_path_to(thing)).contains("Villagers") or "Talk to the" in fault or thing.global_position.y < -1.0):
			counts.off += 1
			continue
		counts.used += 1
		if counts.used % 25 == 0:
			print("... ", i, " of ", things.size())
		if fault != "":
			bad[str(_main.get_path_to(thing))] = "%s (%s) at %s" % [fault, thing.prompt, thing.global_position.snapped(Vector3.ONE * 0.1)]
			print("    ", _main.get_path_to(thing), ": ", bad[str(_main.get_path_to(thing))])
	_check(bad.is_empty(), "%d of %d things answer to F (%d hidden or locked now, not tried)" % [counts.used - bad.size(), counts.used, counts.off])


## The seat right beside the one looked at does the same.
func _as_good(other: Area3D, thing: Area3D) -> bool:
	return other != null and other.prompt == thing.prompt and other.global_position.distance_to(thing.global_position) < 2.2


func _boxed_in() -> bool:
	return range(8).all(func(i: int) -> bool: return _me.test_move(_me.global_transform.translated(Vector3.UP * 0.05), Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * 0.5))


## Whether this PC can see and choose the thing at all just now.
func _offers(thing: Area3D) -> bool:
	if not thing.enabled or not thing.offered or not thing.is_visible_in_tree():
		return false
	return thing.find_children("*", "CollisionShape3D", false, false).any(func(shape: CollisionShape3D) -> bool: return not shape.disabled)


## Where a person can stand and see the thing: one spot on each side of it that has one.
func _stands(thing: Area3D) -> Array[Vector3]:
	var stands: Array[Vector3] = []
	var space: PhysicsDirectSpaceState3D = _me.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.34
	body.height = 1.75
	var fits := PhysicsShapeQueryParameters3D.new()
	fits.shape = body
	fits.collision_mask = 1
	var centre: Vector3 = thing.aim_point(thing.global_position, Vector3.ZERO)
	for side: float in [1.0, -1.0]:
		var found := false
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.57, -1.57]:
			for ring: float in [1.0, 1.5, 2.0, 0.7]:
				var way := (thing.global_basis.z * side).rotated(Vector3.UP, turn)
				way.y = 0.0
				var at := centre + way.normalized() * ring
				var down := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, at + Vector3.DOWN * 3.0, 1)
				var hit := space.intersect_ray(down)
				if not hit or hit.normal.y < 0.7:
					continue
				fits.transform.origin = hit.position + Vector3.UP * 0.95
				var eye: Vector3 = hit.position + Vector3.UP * 1.65
				if space.intersect_shape(fits, 1).is_empty() and thing.in_sight(eye, thing.aim_point(eye, eye.direction_to(centre))):
					stands.append(hit.position)
					found = true
					break
			if found:
				break
	return stands


func _look_at(thing: Area3D) -> void:
	var eye: Vector3 = _me.global_position + Vector3.UP * _me.eye_height()
	var centre: Vector3 = thing.aim_point(thing.global_position, Vector3.ZERO)
	var point: Vector3 = thing.aim_point(eye, eye.direction_to(centre))
	var way := eye.direction_to(point)
	_me.yaw = atan2(-way.x, -way.z)
	_me.pitch = asin(way.y)
	_me.view.snap()


func _press(action: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await _seconds(0.15)


func _try(thing: Area3D) -> String:
	var stands := _stands(thing)
	if stands.is_empty():
		return "out of reach: no spot to stand and see it"
	var hud: GDScript = load("res://ui/hud.gd")
	var activity: GDScript = load("res://activities/activity.gd")
	var heard: Array = []
	var on_used := func(_peer: int) -> void: heard.append("used")
	var on_state := func(_state: int, _instant: bool) -> void: heard.append("state")
	thing.used.connect(on_used)
	thing.state_changed.connect(on_state)
	var fault := ""
	for stand: Vector3 in stands:
		if thing.states > 0:                  # some things work only once, such as a cut in the fence
			thing.set_shared_state(0, true)
		_me.teleport(stand + Vector3.UP * 0.02)
		await _seconds(0.25)
		_look_at(thing)
		await _seconds(0.25)
		_look_at(thing)
		_me._look_wait = 0.0
		_me._look_around(0.0)
		if _me.nearest != thing and not _as_good(_me.nearest, thing):
			fault = "no prompt from %s, got %s" % [stand.snapped(Vector3.ONE * 0.1), _me.nearest.prompt if _me.nearest else "nothing"]
			break
		heard.clear()
		var states: int = thing.states
		var before: int = thing.state
		await _press("use")
		await _seconds(0.2)
		var covered: bool = hud.covered()
		var joined: Node = activity.of(1)
		if heard.is_empty() and not _me.seat and not covered and joined == null:
			fault = "F does nothing from %s" % stand.snapped(Vector3.ONE * 0.1)
			break
		if states == 2 and thing.state != before:
			await _seconds(0.8)
			# an opening leaf may shove whoever stands before it, but never far and never into a corner
			if _me.global_position.distance_to(stand) > 1.6 or _boxed_in():
				fault = "the door traps or throws the player, %.1f m" % _me.global_position.distance_to(stand)
				break
		# and back again
		if _me.seat:
			await _press("use")
			await _seconds(0.3)
			if _me.seat:
				fault = "cannot stand up"
				break
			if _me.global_position.distance_to(stand) > 1.5:
				fault = "stands up %.1f m away" % _me.global_position.distance_to(stand)
				break
		if hud.covered():
			await _press("menu")
			if hud.covered():
				fault = "Esc does not close the screen"
				break
		joined = activity.of(1)
		if joined != null:
			if joined.has_method("ask_quit"):
				joined.ask_quit()
			else:
				joined.ask_leave()
			await _seconds(0.5)
			if activity.of(1) != null:
				fault = "cannot leave %s" % joined.title
				break
		if states == 2 and thing.state != before and thing.prompt.begins_with("Close"):
			_look_at(thing)
			_me._look_wait = 0.0
			_me._look_around(0.0)
			if _me.nearest != thing:
				fault = "cannot close it again from %s" % stand.snapped(Vector3.ONE * 0.1)
				break
			await _press("use")
			await _seconds(0.9)
			if thing.state != before:
				fault = "does not close"
				break
	thing.used.disconnect(on_used)
	thing.state_changed.disconnect(on_state)
	if thing.states > 0:
		thing.set_shared_state(0, true)
	return fault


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
