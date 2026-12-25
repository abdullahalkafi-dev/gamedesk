extends SceneTree
## Vehicle checks in one copy, or a host and two local joining copies ("-- host", "-- join").
## The game's classes are loaded at run time: they need the autoloads, which do not exist yet when this file compiles.

var _failed := 0
var _car: Node3D
var _boat: Node3D
var _me: Node3D
var _parking: Node3D
var _people: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_people = load("res://player/player.gd")
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_parking = main.get_node_or_null("Island/Parking")
	if not _parking:
		_parking = load("res://vehicles/parking.gd").new()
		_parking.name = "Parking"
		main.get_node("Island").add_child(_parking)
	_car = _parking.get_node("PortCoupe")
	_boat = _parking.get_node("RiverNouka")
	root.get_node("Controls").without_mouse = true
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] in ["host", "join"]:
		await _network(args[0])
	else:
		await _alone()
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _alone() -> void:
	var net := root.get_node("Net")
	net.play_alone()
	_me = _people.mine
	await _seconds(1.0)
	_at_seat(_car, 0)
	await _seconds(0.15)
	_car.seats[0].use()
	await _seconds(1.0)
	_check(_me.seat == _car.seats[0] and _me.stance == &"drive", "driver enters")
	_check(_car.seats[0].camera_view().has("eye"), "seat provides the camera")
	_car.ask_board(1)
	await _seconds(0.2)
	_check(_car.seats[1].occupant == 0 and _me.seat == _car.seats[0], "one person cannot occupy two seats")
	var before: Vector3 = _car.global_position
	await _hold("forward", 5.0)
	var span := before.distance_to(_car.global_position)
	_check(span > 12.0 and _car.speed > 4.0, "drives %.1f m on the port road" % span)
	_check(_me.global_position.distance_to(_car.seats[0].global_position) < 0.3, "driver follows the car")
	_car.ask_exit()
	await _seconds(0.1)
	_check(_me.seat == _car.seats[0], "cannot exit at speed")
	Input.action_press("back")
	for i in range(Engine.physics_ticks_per_second * 5):
		await physics_frame
		if absf(_car.speed) < 1.0:
			break
	Input.action_release("back")
	await _hold("handbrake", 1.0)
	_check(_car.current_velocity().length() < 15.0 / 3.6, "brakes below exit speed")
	_use_key()
	await _seconds(0.4)
	_check(_me.seat == null and _me.global_position.distance_to(_car.global_position) < 5.0, "F gets out beside the car")

	_boat.place(Transform3D(Basis.IDENTITY, Vector3(122, 0, -40)))
	await _seconds(4.0)
	_check(absf(_boat.global_position.y) < 0.3 and _boat.global_basis.y.y > 0.97, "nouka floats level")
	_at_seat(_boat, 0)
	await _seconds(0.15)
	_boat.seats[0].use()
	await _seconds(0.2)
	_check(_me.seat == _boat.seats[0], "boards the nouka")
	before = _boat.global_position
	await _hold("forward", 5.0)
	_check(before.distance_to(_boat.global_position) > 4.0, "nouka moves under oar power")
	_check(_boat.global_basis.y.y > 0.94 and absf(_boat.global_position.y) < 0.35, "nouka stays afloat underway")
	var motor: Node3D = _parking.get_node("JettyMotor")
	_check(motor.seats.size() == 4 and _boat.seats.size() == 5, "boat capacities")
	var truck: Node3D = _parking.get_node("PortTruck")
	_check(truck.seats.size() == 4 and _car.seats.size() == 2, "car capacities")
	await _parked_cars()


## Every land vehicle where it was parked: free, level, dry, able to leave, costing nothing until it is used.
func _parked_cars() -> void:
	await _seconds(4.0)
	var spots: RefCounted = load("res://tests/parking_spots.gd").new(current_scene)
	var land := _parking.get_children().filter(func(v: Node) -> bool: return v.has_method("_visual") and v._visual() != null and v.kind not in ["nouka", "motor_boat", "heli"] and v.global_position.distance_to(v.parking_place.origin) < 3.0)
	var bad := 0
	var asleep := 0
	for vehicle: Node3D in land:
		var at := vehicle.global_position
		var yaw := atan2(vehicle.global_basis.z.x, vehicle.global_basis.z.z)
		var own: Array[RID] = [vehicle.get_rid()]
		for seat: Area3D in vehicle.seats:
			own.append(seat.get_rid())
		var fault: String = spots.fault(at, yaw, own)
		if vehicle.global_basis.y.y < 0.97 or absf(at.y - vehicle.parking_place.origin.y) > 0.6:
			fault = "tipped or sunk (%.2f)" % (at.y - vehicle.parking_place.origin.y)
		if fault and String(vehicle.name) in vehicle.get_parent().CARS.map(func(c: Array) -> String: return c[0]):
			bad += 1
			print("  %s at %s: %s" % [vehicle.name, at.snappedf(0.1), fault])
		asleep += int(vehicle.dozing())
	_check(land.size() >= 60 and bad == 0, "%d parked vehicles stand free, level and dry" % land.size())
	_check(asleep >= land.size() - 3, "%d of them cost nothing while they stand" % asleep)
	_boat.release_peer(_me.peer)
	var car: Node3D = _parking.get_node("Start1")
	_check(car.dozing() and not car.model.visible, "the car beside the start waits as one mesh")
	_at_seat(car, 0)
	await _seconds(0.2)
	car.seats[0].use()
	await _seconds(0.5)
	_check(_me.seat == car.seats[0] and car.model.visible and not car.dozing(), "it wakes when someone gets in")
	var before := car.global_position
	await _hold("forward", 3.0)
	_check(before.distance_to(car.global_position) > 8.0, "and drives away (%.1f m)" % before.distance_to(car.global_position))
	await _hold("handbrake", 3.0)
	car.ask_exit()
	await _seconds(8.0)
	_check(_me.seat == null and car.dozing(), "and rests again where it was left")


func _network(role: String) -> void:
	var net := root.get_node("Net")
	var error: Error = net.host() if role == "host" else net.join("127.0.0.1")
	if error != OK:
		_check(false, "network starts: %s" % error)
		return
	if not await _until(func() -> bool: return _people.all.size() == 3 and _people.mine != null):
		_check(false, "three players connected")
		return
	_me = _people.mine
	if role == "host":
		_me.teleport(_car.global_position + Vector3(0, 1, 12))
	else:
		_at_seat(_car, 0)
	await create_timer(4.0).timeout
	var still: Node3D = _parking.get_node("Start3")
	var spot: Array = _parking.CARS[2]
	_check(still.dozing() and Vector2(still.global_position.x - spot[1], still.global_position.z - spot[2]).length() < 0.6,
		"a parked car rests in its place on this copy too")
	if role == "join":
		_car.ask_board(0)
	if not await _until(func() -> bool: return _car.seats[0].occupant != 0):
		_check(false, "a driver won the seat")
		return
	await create_timer(1.0).timeout
	var driver: int = _car.seats[0].occupant
	_check(driver != 1 and _car.get_multiplayer_authority() == driver, "driver owns the simulation")
	_check(_car.seats[1].occupant == 0, "simultaneous requests gave only one driver seat")
	if role == "join" and _me.peer != driver:
		for attempt in 5:      # on a busy PC the host may not know the new position yet
			_at_seat(_car, 1)
			await create_timer(1.0).timeout
			_car.ask_board(1)
			await create_timer(0.5).timeout
			if _me.seat:
				break
	if not await _until(func() -> bool: return _car.seats[1].occupant != 0):
		_check(false, "second client became passenger")
		return
	var passenger: int = _car.seats[1].occupant
	_check(passenger != driver and passenger != 1, "seats have distinct owners")
	await create_timer(1.0).timeout
	var before: Vector3 = _car.global_position
	if _me.peer == driver:
		Input.action_press("forward")
	await create_timer(5.0).timeout
	Input.action_release("forward")
	_check(_car.global_position.distance_to(before) > 8.0, "sees the driven car move")
	var person: Node3D = _people.all.get(passenger)
	_check(is_instance_valid(person) and person.seat == _car.seats[1] and person.stance == &"sit", "passenger is seated on this copy")
	if is_instance_valid(person):
		_check(person.global_position.distance_to(_car.seats[1].global_position) < 0.35, "passenger follows the driver")
	if _me.peer == driver:
		await create_timer(2.0).timeout
		net.leave()
	else:
		_check(await _until(func() -> bool: return _car.seats[0].occupant == 0 and _car.get_multiplayer_authority() == 1), "host reclaims the car when driver leaves")
		await create_timer(1.0).timeout


func _at_seat(vehicle: Node3D, index: int) -> void:
	var at: Vector3 = vehicle.to_global(vehicle.seats[index].entry)
	at.y = maxf(load("res://world/terrain.gd").current.height_at(at.x, at.z) + 0.08, load("res://world/water.gd").LEVEL - 0.7)
	_me.teleport(at)


func _seconds(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _hold(action: StringName, seconds: float) -> void:
	Input.action_press(action)
	await _seconds(seconds)
	Input.action_release(action)
	await _seconds(0.06)


func _use_key() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.keycode = KEY_F
	key.pressed = true
	Input.parse_input_event(key)
	key = InputEventKey.new()
	key.physical_keycode = KEY_F
	key.keycode = KEY_F
	key.pressed = false
	Input.parse_input_event(key)


func _until(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 20000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)
