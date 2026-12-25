extends SceneTree
## Nobody stays stuck: every kind is put into ten tight places. The driver must get out into open air,
## get back in from any side, and put the car back on the road. Then a car is called.
## godot --headless --path games/island -s tests/vehicle_stuck_test.gd [-- kinds=coupe,cng]

const KINDS := ["coupe", "cng", "kei", "jeep", "sedan", "truck", "army_truck"]
const FIELD := Vector3(-60, 0, 130)           # open flat ground south of the bazaar

var _failed := 0
var _main: Node
var _me: Node3D
var _parking: Node3D
var _terrain: Node
var _walls: Array[Node] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = load("res://core/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	_parking = _main.get_node("Island/Parking")
	_terrain = _main.get_node("Island/Terrain")
	root.get_node("Controls").without_mouse = true
	root.get_node("Net").play_alone()
	_me = load("res://player/player.gd").mine
	await _seconds(2.0)
	var kinds: Array = KINDS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("kinds="):
			kinds = Array(a.substr(6).split(","))
	for kind: String in kinds:
		await _kind(kind)
	await _calls()
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


## [name, x, z, walls round the car as [offset, size], how it lies]
func _places() -> Array:
	var side := Vector3(0.3, 3.0, 9.0)
	var end := Vector3(6.0, 3.0, 0.3)
	return [
		["a lane no door opens in", FIELD.x, FIELD.z, [[Vector3(1.9, 1.5, 0), side], [Vector3(-1.9, 1.5, 0), side]], Basis.IDENTITY],
		["the corner of a wall", FIELD.x, FIELD.z, [[Vector3(1.9, 1.5, 0), side], [Vector3(0, 1.5, 4.2), end]], Basis.IDENTITY],
		["walls all round", FIELD.x, FIELD.z, [[Vector3(1.9, 1.5, 0), side], [Vector3(-1.9, 1.5, 0), side], [Vector3(0, 1.5, 4.2), end], [Vector3(0, 1.5, -4.2), end]], Basis.IDENTITY],
		["a shed with a low roof", FIELD.x, FIELD.z, [[Vector3(1.9, 1.5, 0), side], [Vector3(-1.9, 1.5, 0), side], [Vector3(0, 1.5, 4.2), end], [Vector3(0, 3.6, 0), Vector3(4.0, 0.3, 9.0)]], Basis.IDENTITY],
		["lying on its side", FIELD.x, FIELD.z, [], Basis(Vector3.BACK, PI / 2)],
		["on its roof against a wall", FIELD.x, FIELD.z, [[Vector3(2.0, 1.5, 0), side]], Basis(Vector3.BACK, PI)],
		["the edge of a pond", -372.0, 449.5, [], Basis(Vector3.BACK, 0.2)],
		["deep in the river", 122.0, -40.0, [], Basis.IDENTITY],
		["under the road bridge", 122.0, 24.0, [], Basis.IDENTITY],
		["between the village houses", -318.0, 488.0, [], Basis(Vector3.UP, 0.8)],
	]


func _kind(kind: String) -> void:
	var car: VehicleBody3D = load("res://vehicles/car.gd").new()
	car.kind = kind
	car.name = "Stuck_" + kind
	car.position = Vector3(FIELD.x, float(_terrain.height_at(FIELD.x, FIELD.z)) + 0.3, FIELD.z + 30.0)
	_parking.add_child(car)
	await _seconds(1.0)
	var out := 0
	var back := 0
	var sides := 0
	var bad: Array[String] = []
	var places := _places()
	for place: Array in places:
		var ground := maxf(float(_terrain.height_at(place[1], place[2])), -1.0)
		var at := Vector3(place[1], ground + (1.6 if place[4] != Basis.IDENTITY else 0.3), place[2])
		car.place(Transform3D(place[4], at))
		for wall: Array in place[3]:
			_wall(Vector3(place[1], ground, place[2]) + wall[0], wall[1])
		await _seconds(1.2)
		car.put_driver(_me.peer)
		await _seconds(0.4)
		if not _me.seat:
			bad.append("%s: could not be seated" % place[0])
		car.ask_exit()
		await _seconds(0.6)
		var why := _wrong_with_me(car)
		if _me.seat == null and why == "":
			out += 1
		else:
			bad.append("%s: %s" % [place[0], why if why else "still inside"])
		# back in from beside it, then ask for the road
		car.put_driver(_me.peer)
		await _seconds(0.3)
		var help := _parking.get_node("Help")
		help._next_recover.clear()
		help._recover.rpc_id(1)
		await _seconds(1.5)
		if car.global_basis.y.y > 0.9 and _on_road(car.global_position):
			back += 1
		else:
			bad.append("%s: not brought back (%s)" % [place[0], car.global_position.snappedf(0.1)])
		car.ask_exit()
		await _seconds(0.5)
		for wall in _walls:
			wall.free()
		_walls.clear()
	# F from every side
	car.place(Transform3D(Basis.IDENTITY, Vector3(FIELD.x, float(_terrain.height_at(FIELD.x, FIELD.z)) + 0.3, FIELD.z)))
	await _seconds(1.5)
	var size: Vector3 = car._side.box.size
	for offset: Vector3 in [Vector3(size.x / 2 + 1.0, 0, 0), Vector3(-size.x / 2 - 1.0, 0, 0), Vector3(0, 0, size.z / 2 + 1.0), Vector3(0, 0, -size.z / 2 - 1.0)]:
		_me.teleport(car.to_global(offset) + Vector3.UP * 0.1)
		_me.yaw = atan2(offset.x, offset.z)          # facing the car
		_me.view.snap()
		await _seconds(0.5)
		if _me.nearest == car._side:
			_me.nearest.use()
			await _seconds(0.4)
		if _me.seat:
			sides += 1
			car.ask_exit()
			await _seconds(0.5)
	_check(out == places.size(), "%s: out of %d of %d tight places" % [kind, out, places.size()])
	_check(back == places.size(), "%s: back on the road from %d of them" % [kind, back])
	_check(sides == 4, "%s: F gets in from %d of 4 sides" % [kind, sides])
	for line in bad:
		print("   ", line)
	car.queue_free()
	await _seconds(0.2)


func _calls() -> void:
	var help := _parking.get_node("Help")
	_me.teleport(Vector3(-240, float(_terrain.height_at(-240, -100)) + 0.2, -100))
	await _seconds(1.0)
	help._call.rpc_id(1)
	await _seconds(1.5)
	var near: Array = get_nodes_in_group("vehicles").filter(func(v: Node3D) -> bool: return v.global_position.distance_to(_me.global_position) < 50.0 and v.has_method("dozing"))
	_check(not near.is_empty(), "a called car comes to the road beside the player")
	if not near.is_empty():
		_check(near[0].global_basis.y.y > 0.95 and near[0].empty(), "it stands upright and empty %.0f m away" % near[0].global_position.distance_to(_me.global_position))
	var before := near.size()
	_me.teleport(Vector3(-330, float(_terrain.height_at(-330, -40)) + 0.2, -40))
	await _seconds(0.5)
	help._call.rpc_id(1)
	await _seconds(0.5)
	_check(help._next_call[_me.peer] > Time.get_ticks_msec() * 0.001 and get_nodes_in_group("vehicles").filter(func(v: Node3D) -> bool: return v.global_position.distance_to(_me.global_position) < 30.0).is_empty(), "a second call has to wait (%d before)" % before)


## Empty when the player stands in open air on something, or swims.
func _wrong_with_me(car: Node3D) -> String:
	var at := _me.global_position
	if at.y < float(_terrain.height_at(at.x, at.z)) - 0.25:
		return "under the ground"
	var spot: GDScript = load("res://vehicles/free_spot.gd")
	var own: Array[RID] = [_me.get_rid()]
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.5
	query.shape = capsule
	query.transform.origin = at + Vector3.UP * 0.95
	query.collision_mask = 1 | 4
	query.exclude = own
	var hits := _me.get_world_3d().direct_space_state.intersect_shape(query, 2)
	if not hits.is_empty():
		return "inside %s" % hits[0].collider.name
	if at.distance_to(car.global_position) > 200.0:
		return "sent %.0f m away" % at.distance_to(car.global_position)
	return ""


func _on_road(at: Vector3) -> bool:
	for line: PackedVector3Array in load("res://world/roads.gd").current.lines.values():
		for p in line:
			if Vector2(p.x - at.x, p.z - at.z).length() < 4.0:
				return true
	return false


func _wall(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	_main.add_child(body)
	_walls.append(body)


func _seconds(time: float) -> void:
	for i in int(time * Engine.physics_ticks_per_second):
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print("pass  " if ok else "FAIL  ", what)
	if not ok:
		_failed += 1
