extends SceneTree
## Checks of the living island, one part a run: "-- vehicles", "-- villagers", "-- things", or "-- ride host" or "-- folk host" with two times the same with "join".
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
	if part in ["ride", "folk"]:
		await call("_" + part, args[1])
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
		dusty = dusty or not car._dust.is_empty() and car._dust[0].emitting     # made when first needed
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


func _villagers() -> void:
	var folk := _main.get_node("Island/Villagers")
	var daylight: Node = _main.get_node("Island/Daylight")
	var clock := _main.get_node("Island/Clock")
	clock.running = false
	daylight.rain = 0.0
	daylight.hour = 12.0
	_check(folk.people.size() >= 20, "%d people live here" % folk.people.size())
	_check(await _until(folk.walks_ready, 60.0), "the ways are found")
	await _seconds(2.0)
	# every way of every day, from spot to spot and home, without a wall or water
	var bad: Array[String] = []
	var ways := 0
	for person: Node3D in folk.people:
		var data: Dictionary = person.data
		var grid: RefCounted = folk.grid_of(data.zone)
		var spots: Array = data.day + data.get("eve", [])
		var origin := Vector2(grid.origin.x, grid.origin.z)
		var points: Array[Vector2] = [origin + data.home]
		for spot: Array in spots:
			points.append(origin + Vector2(spot[0], spot[1]))
		points.append(origin + data.home)
		for i in points.size() - 1:
			var way: PackedVector2Array = grid.path(points[i], points[i + 1])
			ways += 1
			if way.is_empty():
				bad.append("%s: no way from %s to %s" % [data.name, points[i] - origin, points[i + 1] - origin])
		for i in range(1, points.size() - 1):
			var p: Vector2 = points[i]
			var spot: Array = spots[i - 1]
			var free := false
			for dx: int in [-1, 0, 1]:
				for dz: int in [-1, 0, 1]:
					free = free or grid.is_free(p + Vector2(dx, dz) * (1.2 if spot[3] == "sit" else 0.5))
			if not free:
				bad.append("%s: spot %s is shut in" % [data.name, p - origin])
	for line in bad:
		print("   ", line)
	_check(bad.is_empty(), "%d ways found, every spot can be reached" % ways)

	var seller: Node3D = folk.people[0]
	_me.teleport(seller.global_position + Vector3(0, 0.1, -1.6), PI)
	await _seconds(1.0)
	_check(seller.human.visible and seller.talk.enabled and seller.talk.prompt == "Talk to the tea seller", "the tea seller stands there and can be talked to")
	seller.talk.use()
	await _seconds(0.5)
	_check(folk._text != null and "Rafiq" in folk._text.text, "and answers: %s" % (folk._text.text if folk._text else ""))
	var voice: Node = seller.get_node("Speech")
	_check(voice.stream != null, "with a voice")
	folk.bang(seller.global_position + Vector3(5, 1, 0))
	await _seconds(0.5)
	_check(seller.ducking > 0.0 and seller.stance == &"crouch", "ducks when somebody shoots")
	await _seconds(5.5)
	_check(seller.stance == &"ground", "and stands up again")

	var walker: Node3D = folk.people[7]
	folk._stay[7] = 0.0
	await _seconds(1.0)
	var from: Vector3 = walker.global_position
	await _seconds(4.0)
	_check(walker.global_position.distance_to(from) > 2.0, "the shopper walks to the next stall")

	daylight.rain = 0.8
	await _seconds(1.5)
	_check(walker.speed > 2.0 and not folk.people[0].indoors, "in rain people run for cover, the stall keepers stay")
	daylight.rain = 0.0
	daylight.hour = 23.5
	_me.teleport(Vector3(600, 4, -300))
	await _seconds(1.5)
	_check(folk.people.all(func(p: Node) -> bool: return p.indoors or p._goes_home), "at night everybody is at home or on the way there")
	daylight.hour = 9.0
	await _seconds(1.5)
	_check(folk.people.all(func(p: Node) -> bool: return not p.indoors), "and out again in the morning")


func _things() -> void:
	var things := _main.get_node("Island/Things")
	var daylight: Node = _main.get_node("Island/Daylight")
	_main.get_node("Island/Clock").running = false
	daylight.hour = 12.0
	await _seconds(1.0)
	var reachable := 0
	var all := things.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return "prompt" in n and n.enabled)
	var lost: Array[String] = []
	for thing: Node3D in all:
		var at: Vector3 = thing.get_child(0).global_position if not thing.has_method("leave") else thing.global_position
		for node: Node in thing.get_children():
			if node is CollisionShape3D:
				at = node.global_position
		var found := false
		for i in 8:
			var spot := at + Vector3(sin(i * TAU / 8.0), 0, cos(i * TAU / 8.0)) * 1.2
			var down := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.8, spot + Vector3.DOWN * 3.5, 1)
			var hit: Dictionary = _me.get_world_3d().direct_space_state.intersect_ray(down)
			if not hit:
				continue
			_me.teleport(hit.position + Vector3.UP * 0.05, atan2(at.x - hit.position.x, at.z - hit.position.z) + PI)
			await _seconds(0.25)
			if _me.nearest == thing:
				found = true
				break
		reachable += int(found)
		if not found:
			lost.append("%s at %s" % [thing.name, at])
	for line in lost:
		print("   cannot aim at ", line)
	_check(all.size() >= 20 and lost.is_empty(), "%d of %d things show their prompt to somebody beside them" % [reachable, all.size()])

	var gate: Node = things.get_node("Garden")
	await _use(gate)
	await _seconds(0.8)
	_check(gate.state == 1 and gate.prompt == "Close the gate" and gate._leaf.rotation.y > 1.5, "the gate opens")
	var radio: Node = things.get_node("Radio")
	await _use(radio)
	await _seconds(0.2)
	_check(radio._voice.playing and radio.prompt == "Turn radio off", "the radio plays")
	var lamp: Node = things.get_node("LampStage")
	await _use(lamp)
	await _seconds(1.0)
	_check(lamp.state == 1 and not lamp._lamp.visible, "a lamp is switched off")
	var fireworks: Node = things.get_node("Fireworks")
	await _use(fireworks)
	await _seconds(0.5)
	_check(fireworks._lit == 0 and "night" in fireworks.prompt, "no fireworks by day")
	daylight.hour = 22.0
	await _seconds(0.3)
	await _use(fireworks)
	await _seconds(2.0)
	_check(fireworks._lit == 1 and not fireworks.find_children("*", "CPUParticles3D", false, false).is_empty(), "fireworks burst at night")
	var food: Node3D = things.get_node("Food_fuchka")
	_me.teleport(food.global_position + Vector3(0, 0.1, 1.0))
	_me.set_health(50)
	food.use()
	await _seconds(0.3)
	_check(_me.health == 60 and _me.human.has_node("TeaCup"), "food in the hand makes a hurt person a little better")
	var edge: Node = things.get_node("Water1")
	await _use(edge)
	await _seconds(0.5)
	_check(edge._lanterns.size() == 1 and absf(edge._lanterns[0].global_position.y) < 0.1, "a paper lantern floats on the river")
	var swing: Node = things.get_node("SwingVillage")
	_me.teleport(swing.global_position + Vector3(1.2, 0.1, 0))
	await _seconds(0.3)
	swing.seat.use()
	await _seconds(6.0)
	_check(_me.seat == swing.seat and absf(swing._swing) > 0.4, "the swing carries whoever sits on it")
	swing.seat.leave()
	await _seconds(0.3)
	_check(_me.seat == null, "and lets them off")


## Friends see the villagers walk, hear them answer and see them duck.
func _folk(role: String) -> void:
	if not await _join_three(role):
		return
	var folk := _main.get_node("Island/Villagers")
	_main.get_node("Island/Daylight").hour = 12.0
	var seller: Node3D = folk.people[0]
	var walker: Node3D = folk.people[7]
	if role == "host":
		_me.teleport(Vector3(-40, 5.3, 25))
		await _until(folk.walks_ready, 60.0)
		for i in 20:
			folk._stay[7] = 0.0 if walker.route.is_empty() else folk._stay[7]
			await create_timer(1.0).timeout
		return
	await create_timer(3.0).timeout
	_me.teleport(seller.global_position + Vector3(randf() - 0.5, 0.1, -1.6), PI)
	var from: Vector3 = walker.global_position
	_check(await _until(func() -> bool: return walker.global_position.distance_to(from) > 3.0, 20.0), "sees the shopper walk")
	seller.talk.use()
	_check(await _until(func() -> bool: return folk._text != null and folk._text.visible, 5.0), "a friend talks to the seller and reads the answer")
	if _me.peer == _friends()[0]:
		folk.bang(seller.global_position)
	_check(await _until(func() -> bool: return seller.ducking > 0.0, 5.0), "and everybody sees the seller duck at a shot")
	var gate := _main.get_node("Island/Things/Garden")
	if _me.peer == _friends()[0]:
		await _use(gate)
	_check(await _until(func() -> bool: return gate.state == 1, 5.0), "a gate one friend opens is open for all")
	await create_timer(3.0).timeout


## A host that only watches, a driver and a passenger: what the others see must move evenly.
func _ride(role: String) -> void:
	if not await _join_three(role):
		return
	var car: Node3D = _main.get_node("Island/Parking/PortCoupe")
	var others := _friends()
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
		root.get_node("Net").leave()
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


func _join_three(role: String) -> bool:
	var net := root.get_node("Net")
	var error: Error = net.host() if role == "host" else net.join("127.0.0.1")
	if error != OK:
		_check(false, "network starts: %s" % error)
		return false
	if not await _until(func() -> bool: return _people.all.size() == 3 and _people.mine != null, 60.0):
		_check(false, "three players connected")
		return false
	_me = _people.mine
	return true


func _friends() -> Array:
	var others: Array = root.get_node("Net").people.keys().filter(func(id: int) -> bool: return id != 1)
	others.sort()
	return others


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


## The host refuses hands from far away.
func _use(thing: Node3D) -> void:
	_me.teleport(thing.global_position + Vector3.LEFT)
	await _seconds(0.1)
	thing.use()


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
