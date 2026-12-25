extends SceneTree
## Checks of the living island, one part a run: "-- vehicles", or "-- ride host" with two times "-- ride join".
## The game's classes are loaded at run time: they need the autoloads, which do not exist yet when this file compiles.

const PORT := 25200

var _failed := 0
var _main: Node
var _me: Node3D
var _people: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_people = load("res://player/player.gd")
	_main = load("res://core/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	root.get_node("Controls").without_mouse = true
	root.get_node("Net").port = PORT
	var args := OS.get_cmdline_user_args()
	var part := args[0] if not args.is_empty() else "vehicles"
	if part == "ride":
		await _ride(args[1])
	else:
		root.get_node("Net").play_alone()
		_me = _people.mine
		await _seconds(1.0)
		await call("_" + part)
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _vehicles() -> void:
	var parking := _main.get_node("Island/Parking")
	var car: Node3D = parking.get_node("PortCoupe")
	var home: Vector3 = car.global_position
	var daylight: Node = _main.get_node("Island/Daylight")
	daylight.hour = 12.0

	# a wall on the driver's side
	var wall := _wall(car.global_transform * Transform3D(Basis.IDENTITY, Vector3(1.15, 1.0, 0)), Vector3(0.15, 2.5, 6.0))
	await _board(car, 1)
	car.ask_exit()
	await _seconds(0.5)
	var local: Vector3 = car.to_local(_me.global_position)
	_check(_me.seat == null and local.x < 1.0, "a wall beside the car: comes out on the free side (x %.1f)" % local.x)
	await _board(car, 0)
	car.ask_exit()
	await _seconds(0.5)
	local = car.to_local(_me.global_position)
	_check(_me.seat == null and local.x < 1.0, "the driver too, not through the wall (x %.1f)" % local.x)
	wall.free()

	# flipped
	_me.teleport(home + Vector3(6, 0.2, 6))
	await _seconds(0.3)
	car.place(Transform3D(Basis(Vector3.BACK, PI), home + Vector3.UP * 2.2))
	await _seconds(4.5)
	_check(car.global_basis.y.y < 0.15 and car.seats[0].prompt == "Turn it back over", "a flipped car says it can be turned back")
	_me.teleport(car.to_global(car.seats[0].entry) * Vector3(1, 0, 1) + Vector3.UP * (home.y + 0.1))
	await _seconds(0.5)
	car.ask_board(0)
	await _seconds(2.0)
	_check(car.global_basis.y.y > 0.9 and car.seats[0].prompt == "Drive", "and is turned back")

	# lamps by themselves at night
	daylight.hour = 23.0
	await _board(car, 0)
	_check(_me.seat == car.seats[0] and car.lights_on, "the lamps come on when a driver gets in at night")
	car.ask_exit()
	await _seconds(0.5)
	_check(not car.lights_on, "and go out when the driver leaves")
	for id: String in ["RiverNouka", "BazaarRickshaw"]:
		var small: Node = parking.get_node(id)
		small.set_lights(true)
		_check(not small._lantern.is_empty() and small._lantern[1].visible, "%s has a lantern" % id)
		small.set_lights(false)

	# dust on earth
	daylight.hour = 12.0
	var field := Vector3(-60, 0, 120)
	field.y = load("res://world/terrain.gd").current.height_at(field.x, field.z) + 0.2
	car.place(Transform3D(Basis.IDENTITY, field))
	await _seconds(1.5)
	await _board(car, 0)
	Input.action_press("forward")
	var dusty := false
	var fastest := 0.0
	for i in 30:
		await _seconds(0.1)
		dusty = dusty or car._dust[0].emitting
		fastest = maxf(fastest, car.speed)
	Input.action_release("forward")
	_check(dusty, "dust behind the wheels on earth (%.0f m/s)" % fastest)
	await _hold("handbrake", 3.0)
	car.ask_exit()
	await _seconds(0.5)

	# left far away, then fallen out of the world
	_me.teleport(Vector3(400, 3, -300))
	await _seconds(0.3)
	car._lost_time = 239.0
	await _seconds(1.5)
	_check(car.global_position.distance_to(home) < 1.0, "a car left far away goes back to its place")
	var truck: Node3D = parking.get_node("PortTruck")
	var truck_home: Vector3 = truck.global_position
	truck.place(Transform3D(Basis.IDENTITY, Vector3(0, -40, 0)))
	await _seconds(0.5)
	_check(truck.global_position.distance_to(truck_home) < 1.5, "one that fell out of the world comes back at once")

	# helicopter help and keys
	var heli: Node3D = parking.get_node("BazaarHeli")
	await _board(heli, 0)
	await _seconds(4.5)
	var said: String = heli._hud._advice.text
	var keys: String = heli._hud._keys.text
	_check("Space" in said and "lift off" in said, "the pilot is told how to lift off: %s" % said)
	_check("W/S" in keys and "A/D" in keys and "Q/E" in keys and not "mouse" in keys, "the keys shown are the real ones")
	daylight.hour = 23.0
	heli.ask_exit()
	await _seconds(0.5)
	await _board(heli, 0)
	_check(heli.lights_on, "the search light is on for a night flight")
	heli.place(Transform3D(Basis.IDENTITY, heli.global_position + Vector3.UP * 60.0))
	heli.rotor = 1.0
	await _seconds(0.3)
	heli.ask_exit()
	await _seconds(1.2)
	_check(_me.has_node("Parachute") and _me.get_node("Parachute").find_children("*", "Label", true, false).size() == 1,
		"the parachute shows its keys")


## A host that only watches, a driver and a passenger: what the others see must move evenly.
func _ride(role: String) -> void:
	var net := root.get_node("Net")
	var error: Error = net.host() if role == "host" else net.join("127.0.0.1")
	if error != OK:
		_check(false, "network starts: %s" % error)
		return
	if not await _until(func() -> bool: return _people.all.size() == 3 and _people.mine != null, 60.0):
		_check(false, "three players connected")
		return
	_me = _people.mine
	var car: Node3D = _main.get_node("Island/Parking/PortCoupe")
	var others: Array = net.people.keys().filter(func(id: int) -> bool: return id != 1)
	others.sort()
	await _seconds(2.0)
	if role == "join":
		var seat := 0 if _me.peer == others[0] else 1
		await create_timer(seat * 1.0).timeout
		for attempt in 5:
			await _board(car, seat)
			if _me.seat:
				break
	if not await _until(func() -> bool: return car.seats[0].occupant != 0 and car.seats[1].occupant != 0):
		_check(false, "driver and passenger seated")
		return
	var driver: bool = _me.peer == car.seats[0].occupant
	if driver:
		await _seconds(1.0)
		Input.action_press("forward")
		await _seconds(4.0)
		Input.action_release("forward")
		await create_timer(3.0).timeout
		net.leave()
		return
	var from: Vector3 = car.global_position
	_check(await _until(func() -> bool: return car.speed > 8.0), "sees the car pick up speed")
	var last: Vector3 = car.global_position
	var steps: Array[float] = []
	for i in 180:
		await physics_frame
		steps.append(car.global_position.distance_to(last))
		last = car.global_position
	var mean := 0.0
	for step in steps:
		mean += step / steps.size()
	var rough := 0.0
	for i in range(1, steps.size()):
		rough += absf(steps[i] - steps[i - 1]) / (steps.size() - 1)
	_check(mean > 0.03 and rough < mean * 0.25, "moves evenly: %.3f m a step, %.3f m uneven" % [mean, rough])
	if _me.seat:
		_check(_me.global_position.distance_to(car.seats[1].global_position) < 0.35, "the passenger stays in the seat")
	_check(car.global_position.distance_to(from) > 8.0, "and has travelled")
	await create_timer(3.0).timeout


func _wall(at: Transform3D, size: Vector3) -> Node3D:
	var body := StaticBody3D.new()
	var holder := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	holder.shape = box
	body.add_child(holder)
	_main.add_child(body)
	body.global_transform = at
	return body


## Stands the player at a seat's door and takes it.
func _board(vehicle: Node3D, index: int) -> void:
	var at: Vector3 = vehicle.to_global(vehicle.seats[index].entry)
	at.y = maxf(load("res://world/terrain.gd").current.height_at(at.x, at.z) + 0.1, vehicle.global_position.y)
	_me.teleport(at)
	await create_timer(0.6).timeout
	vehicle.ask_board(index)
	await create_timer(0.5).timeout


func _seconds(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _hold(action: StringName, seconds: float) -> void:
	Input.action_press(action)
	await _seconds(seconds)
	Input.action_release(action)


func _until(condition: Callable, seconds := 20.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)
