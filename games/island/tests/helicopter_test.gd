extends SceneTree
## Helicopter checks in one copy, or a host and two local joining copies ("-- host", "-- join"),
## or a server without a player and two joining copies ("-- server").
## The game's classes are loaded at run time: they need the autoloads, which do not exist yet when this file compiles.

var _failed := 0
var _heli: Node3D
var _me: Node3D
var _people: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_people = load("res://player/player.gd")
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_heli = main.get_node("Island/Parking/BazaarHeli")
	root.get_node("Controls").without_mouse = true
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		await _alone()
	else:
		await _network(args[0])
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _alone() -> void:
	var net := root.get_node("Net")
	net.play_alone()
	_me = _people.mine
	await _seconds(1.5)
	var pad: Vector3 = _heli.global_position
	_check(_heli.global_basis.y.y > 0.99 and _heli.height_above_ground() < 0.4, "rests on the pad")
	await _take_seat()
	_check(_me.seat == _heli.seats[0] and _me.stance == &"drive", "pilot gets in")
	Input.action_press("jump")
	await _seconds(2.0)
	_check(_heli.rotor > 0.3 and _heli.global_position.y - pad.y < 0.3, "no lift while the rotor starts (rotor %.2f)" % _heli.rotor)
	await _seconds(5.0)
	Input.action_release("jump")
	var up: float = _heli.global_position.y - pad.y
	_check(up > 12.0, "lifts off: %.1f m up" % up)
	await _seconds(4.0)
	var held: Vector3 = _heli.global_position
	await _seconds(5.0)
	_check(_heli.global_position.distance_to(held) < 3.0 and _heli.linear_velocity.length() < 1.0,
		"hovers by itself, moved %.2f m in 5 s" % _heli.global_position.distance_to(held))
	await _hold("jump", 4.0)
	held = _heli.global_position
	await _hold("forward", 8.0)
	var fast: float = _heli.speed
	_check(fast > 30.0 and fast < 46.0, "flies forward at %.1f m/s" % fast)
	_check(_heli.global_basis.z.y < -0.02, "leans into the way it goes")
	await _seconds(1.0)
	_check(_heli.speed > 15.0, "drifts on when the key is let go (%.1f m/s)" % _heli.speed)
	await _seconds(9.0)
	_check(_heli.current_velocity().length() < 2.0, "comes to a hover again")
	var heading: float = atan2(_heli.global_basis.z.x, _heli.global_basis.z.z)
	await _hold("left", 2.0)
	_check(angle_difference(heading, atan2(_heli.global_basis.z.x, _heli.global_basis.z.z)) > 1.0, "turns left")

	# landing on flat ground does no harm
	_heli.place(Transform3D(Basis.IDENTITY, pad + Vector3.UP * 25.0))
	_heli.rotor = 1.0
	await _seconds(1.0)
	Input.action_press("crouch")
	await _until(func() -> bool: return not _heli.airborne)
	await _seconds(0.5)
	Input.action_release("crouch")
	_check(_heli.height_above_ground() < 0.4 and _heli.condition == 100.0 and _heli.global_basis.y.y > 0.98,
		"lands softly (condition %.0f)" % _heli.condition)

	# seats
	_key(KEY_R)
	await _seconds(0.3)
	_check(_me.seat == _heli.seats[1] and _heli.seats[0].occupant == 0, "changes to the next seat")
	for i in 4:
		_key(KEY_R)
		await _seconds(0.2)
	_check(_me.seat == _heli.seats[0], "comes round to the pilot's seat")
	_key(KEY_F)
	await _seconds(0.5)
	_check(_me.seat == null and _me.global_position.distance_to(pad) < 5.0, "gets out beside it on the ground")

	# jump from high up
	await _take_seat()
	_heli.place(Transform3D(Basis.IDENTITY, pad + Vector3.UP * 80.0))
	_heli.rotor = 1.0
	await _seconds(0.5)
	_key(KEY_R)
	await _seconds(0.3)
	_check(_me.seat == _heli.seats[1], "passenger seat in the air")
	_key(KEY_F)
	await _seconds(0.3)
	_check(_me.seat == null and _me.has_node("Parachute"), "jumps out and has a parachute")
	await _seconds(3.0)
	_check(_me.velocity.y > -6.5 and Vector2(_me.velocity.x, _me.velocity.z).length() > 3.0,
		"canopy glides, sinking %.1f m/s" % -_me.velocity.y)
	var landed := await _until(func() -> bool: return not _me.has_node("Parachute"), 30.0)
	await _seconds(0.5)
	_check(landed and _me.health == 100 and _me.motion.is_physics_processing(), "lands unhurt and walks again")

	# unmanned, then a crash
	await _until(func() -> bool: return _heli.height_above_ground() < 0.5, 25.0)
	_back_on_pad(pad)
	await _take_seat()
	_heli.place(Transform3D(Basis.IDENTITY, pad + Vector3.UP * 40.0))
	_heli.rotor = 1.0
	_heli.linear_velocity = Vector3.ZERO
	await _seconds(0.5)
	_heli._condition.rpc(25.0)
	await _seconds(2.0)
	_check(_heli.linear_velocity.y < -4.0 and _heli.linear_velocity.y > -12.0 and _heli.rotor > 0.5,
		"engine out: glides down at %.1f m/s on the free rotor" % -_heli.linear_velocity.y)
	await _until(func() -> bool: return _heli.height_above_ground() < 12.0, 20.0)
	await _hold("jump", 2.5)
	await _until(func() -> bool: return not _heli.airborne, 10.0)
	_check(_heli.condition > 0.0, "a flared landing without engine is survived (condition %.0f)" % _heli.condition)
	_back_on_pad(pad)
	_heli.place(Transform3D(Basis.IDENTITY, pad + Vector3.UP * 60.0))
	await _seconds(1.1)
	_heli.linear_velocity = Vector3(0, -30, 0)
	_heli._last_velocity = _heli.linear_velocity
	var broke := await _until(func() -> bool: return _heli.condition <= 0.0, 10.0)
	await _seconds(0.5)
	_check(broke and _me.seat == null, "a hard hit wrecks it and throws the pilot out")
	_check(_me.health > 0 and _me.health < 100, "hurt, not dead (%d)" % _me.health)
	await _take_seat()
	_check(_me.seat == null, "nobody boards a wreck")
	_heli._wreck_time = 59.0
	await _seconds(2.0)
	_check(_heli.condition == 100.0 and _heli.global_position.distance_to(pad) < 1.0, "returns to its pad after a minute")

	# a running activity keeps its people out, unless it allows flying
	var activity: Node = load("res://activities/activity.gd").new()
	activity.name = "TestActivity"
	current_scene.add_child(activity)
	activity.members = {_me.peer: {}}
	activity.phase = &"running"
	await _take_seat()
	_check(_me.seat == null, "members of a running activity cannot board")
	activity.allows_flying = true
	await _take_seat()
	_check(_me.seat == _heli.seats[0], "unless the activity allows flying")
	activity.allows_flying = false
	await _seconds(0.3)
	_check(_me.seat == null, "and are set down when it does not")


func _network(role: String) -> void:
	var net := root.get_node("Net")
	var serving := role == "server"
	var error: Error = net.host(serving) if role != "join" else net.join("127.0.0.1")
	if error != OK:
		_check(false, "network starts: %s" % error)
		return
	var joiners := func() -> Array: return net.people.keys().filter(func(id: int) -> bool: return id != 1)
	if not await _until(func() -> bool: return joiners.call().size() == 2 and (serving or _people.mine != null), 40.0):
		_check(false, "players connected")
		return
	await create_timer(3.0).timeout
	var others: Array = joiners.call()
	others.sort()
	_me = _people.mine
	var passengers: bool = role == "join" and _me.peer == others[-1]
	var pilot: bool = role == "join" and not passengers
	var pad: Vector3 = _heli.global_position
	if role == "host":
		_me.teleport(pad + Vector3(20, 1, 20))
	if pilot:
		await _take_seat()
	if passengers:
		await create_timer(1.0).timeout
		for attempt in 6:
			_me.teleport(_heli.to_global(_heli.seats[1].entry) + Vector3.DOWN)
			await create_timer(0.7).timeout
			_heli.ask_board(1)
			await create_timer(0.5).timeout
			if _me.seat:
				break
	if not await _until(func() -> bool: return _heli.seats[0].occupant != 0 and _heli.seats[1].occupant != 0):
		_check(false, "pilot and passenger seated")
		return
	await create_timer(1.0).timeout
	var flyer: int = _heli.seats[0].occupant
	var rider: int = _heli.seats[1].occupant
	_check(flyer != rider and flyer != 1 and _heli.get_multiplayer_authority() == flyer, "the pilot's copy flies it")
	if pilot:
		Input.action_press("jump")
		await create_timer(9.0).timeout
		Input.action_release("jump")
	else:
		await create_timer(9.0).timeout
	var up: float = _heli.global_position.y - pad.y
	_check(up > 10.0 and _heli.rotor > 0.9, "this copy sees it %.1f m up with the rotor turning" % up)
	var person: Node3D = _people.all.get(rider)
	_check(is_instance_valid(person) and person.seat == _heli.seats[1] and person.global_position.distance_to(_heli.seats[1].global_position) < 0.4,
		"the passenger rides along")
	if passengers:
		_heli.ask_exit()
	var chute := func() -> bool: return is_instance_valid(person) and person.has_node("Parachute")
	_check(await _until(chute, 10.0), "everybody sees the parachute")
	var high: float = person.global_position.y
	await create_timer(3.0).timeout
	_check(person.global_position.y < high - 3.0, "and sees it come down")
	_check(await _until(func() -> bool: return not person.has_node("Parachute"), 30.0), "the canopy goes after landing")
	if pilot:
		await create_timer(2.0).timeout
		net.leave()
	else:
		_check(await _until(func() -> bool: return _heli.seats[0].occupant == 0 and _heli.get_multiplayer_authority() == 1, 30.0),
			"the host takes it back when the pilot leaves")
		var from: float = _heli.global_position.y
		await create_timer(3.0).timeout
		_check(_heli.global_position.y < from - 2.0 or _heli.height_above_ground() < 1.0, "with nobody aboard it comes down")


func _back_on_pad(pad: Vector3) -> void:
	_heli._condition.rpc(100.0)
	_heli.place(Transform3D(Basis.IDENTITY, pad))


func _take_seat() -> void:
	var at: Vector3 = _heli.to_global(_heli.seats[0].entry)
	at.y = _heli.global_position.y + 0.1
	_me.teleport(at)
	await create_timer(0.6).timeout
	_heli.ask_board(0)
	await create_timer(0.4).timeout


func _seconds(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _hold(action: StringName, seconds: float) -> void:
	Input.action_press(action)
	await _seconds(seconds)
	Input.action_release(action)
	await _seconds(0.06)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)


func _until(condition: Callable, seconds := 20.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)
