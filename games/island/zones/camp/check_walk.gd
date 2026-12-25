extends SceneTree
## Walks the camp with real key presses: every door, the gates, the stairs, the towers, the drain, the bunker,
## the rock climb and the three fence cuts, then switches the power, the radar and the alarm.
## godot --path games/island --windowed --resolution 640x360 -s zones/camp/check_walk.gd

var _failed := 0
var _me: Node3D
var _camp: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	root.get_node("Net").play_alone()
	_me = main.get_node("Players/1")
	root.get_node("Controls").without_mouse = true
	_camp = main.find_children("Camp", "Node3D", true, false)[0]
	await _seconds(1.0)
	await _doors()
	await _gates()
	await _stairs()
	await _towers()
	await _drain_and_bunker()
	await _climb()
	await _cuts()
	await _switches()
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


## Every door of a house: from one side, open it, walk to the other side.
func _doors() -> void:
	var passed := 0
	var total := 0
	for door: Node3D in get_nodes_in_group("camp_door"):
		if door.name.begins_with("Gate") or not _camp.is_ancestor_of(door):
			continue
		total += 1
		door.get_node("Use").call("set_shared_state", 1, true)
		var through := false
		for side: float in [1.0, -1.0]:
			var middle := door.global_transform * Vector3(0.65, 0.05, 0.0)
			var out: Vector3 = door.global_basis.z * side
			await _put(middle + out * 1.1)
			if await _walk([middle - out * 1.0], 2.0):
				through = true
				break
		passed += int(through)
		if not through:
			print("      stuck at ", door.name, " ", _camp.to_local(door.global_position))
		door.get_node("Use").call("set_shared_state", 0, true)
	_check(passed == total, "%d of %d house doors can be walked through" % [passed, total])


func _gates() -> void:
	for i in 8:
		_camp.get_node("Gate_%d/Use" % (i + 1)).call("set_shared_state", 1, true)
	_camp.get_node("Boom/Use").call("set_shared_state", 1, true)
	await _seconds(1.5)
	await _route("main gate and barrier", [Vector3(-24, 0, 60), Vector3(-24, 0, 44)])
	await _route("cove gate", [Vector3(26, 0, 60), Vector3(26, 0, 47)])


func _stairs() -> void:
	await _route("headquarters stair up", [Vector3(-4.2, 0.15, -40.95), Vector3(2.6, 3.4, -40.95)])
	await _route("headquarters stair to the roof", [Vector3(10, 3.4, -31.6), Vector3(10, 6.9, -38.8)])


func _towers() -> void:
	var towers := [[Vector3(-52, 0, -47), 0.0], [Vector3(56, 0, -42), 0.0], [Vector3(-58, 0, 38), PI], [Vector3(40, 0, 44), 0.0]]
	for i in towers.size():
		var points: Array = []
		for p: Vector3 in [Vector3(-2.4, 0.1, 7.4), Vector3(-2.4, 5.2, -1.1), Vector3(-0.6, 5.2, -1.1)]:
			points.append((towers[i][0] as Vector3) + p.rotated(Vector3.UP, towers[i][1]))
		await _route("tower %d" % (i + 1), points)


func _drain_and_bunker() -> void:
	await _route("drain under both fences", [Vector3(-78.5, 0, -6), Vector3(-65, 0, -6)])
	var bunker := Vector3(4, 0, 6)
	var points: Array = []
	for p: Vector3 in [Vector3(16, 0.1, 0), Vector3(10.9, 3.6, 0), Vector3(9.6, 3.4, 0), Vector3(4.2, 0.1, 0),
			Vector3(-4.2, 0.1, 0), Vector3(-9.6, 3.4, 0), Vector3(-11.5, 3.6, 0)]:
		points.append(bunker + p)
	await _route("over the mound, down into the bunker and out the other side", points)


func _climb() -> void:
	var outside := Vector3(79, 0.0, 12)
	await _put_on_ground(_camp.to_global(outside))
	_check(await _walk([_camp.to_global(Vector3(70.5, 3.8, 12))], 9.0, true), "climbs the rock from outside (at %s)" % _camp.to_local(_me.global_position))
	_check(await _walk([_camp.to_global(Vector3(63, 0, 12))], 6.0), "comes down inside the camp (at %s)" % _camp.to_local(_me.global_position))


func _cuts() -> void:
	for i in 3:
		var cut := _camp.get_node("Cut_%d" % (i + 1))
		var link := cut.find_children("*", "NavigationLink3D", false, false)[0] as NavigationLink3D
		var from := _camp.to_global(link.end_position)
		var to := _camp.to_global(link.start_position)
		await _put_on_ground(from)
		var blocked := not await _walk([to], 2.0)
		cut.get_node("Use").call("use")
		await _seconds(0.3)
		await _put_on_ground(from)
		var open: bool = await _walk([to], 3.0)
		_check(blocked and cut.call("is_cut") and open and link.enabled, "fence cut %d: closed %s, open after cutting %s" % [i + 1, blocked, open])


func _switches() -> void:
	_camp.call("set_power", false)
	_camp.call("alarm", true)
	_camp.call("set_radar", false)
	await _seconds(0.5)
	var cameras: Array = _camp.call("cameras")
	_check(not cameras.any(func(c: Node) -> bool: return c.get("watching")), "without power no camera watches")
	_check(_camp.get_node("Siren_1/Turn").visible and _camp.get_node("Siren_1/Voice").playing, "the alarm turns and sounds")
	_camp.call("set_power", true)
	_camp.call("alarm", false)
	_camp.call("set_radar", true)
	_check(cameras.all(func(c: Node) -> bool: return c.get("watching")), "with power the cameras watch again")


## Walks from the first point (camp coordinates) through the others.
func _route(what: String, points: Array) -> void:
	await _put(_camp.to_global(points[0]))
	var rest: Array = points.slice(1).map(func(p: Vector3) -> Vector3: return _camp.to_global(p))
	_check(await _walk(rest, 4.0 * rest.size() + 2.0), "%s (ends at %s)" % [what, _camp.to_local(_me.global_position)])


## True if every point is reached in time; the height must fit too.
func _walk(points: Array, limit: float, jumping := false) -> bool:
	_key(KEY_W, true)
	var frames := ceili(limit * Engine.physics_ticks_per_second)
	var next := 0
	while next < points.size() and frames > 0:
		var way: Vector3 = points[next] - _me.global_position
		if Vector2(way.x, way.z).length() < 0.45 and absf(way.y) < 0.9:
			next += 1
			continue
		_me.set("yaw", atan2(-way.x, -way.z))
		if jumping and frames % 30 == 0:     # a new press each half second
			_key(KEY_SPACE, true)
		elif jumping and frames % 30 == 20:
			_key(KEY_SPACE, false)
		await physics_frame
		frames -= 1
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	await _seconds(0.1)
	return next == points.size()


func _put(at: Vector3) -> void:
	_me.call("teleport", at + Vector3.UP * 0.1, 0.0)
	await _seconds(0.4)


func _put_on_ground(at: Vector3) -> void:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 30.0, 1)
	var hit := root.world_3d.direct_space_state.intersect_ray(query)
	await _put(hit.position if hit else at)


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)


## Game time, not real time, so a busy PC does not change the result.
func _seconds(s: float) -> void:
	for i in ceili(s * Engine.physics_ticks_per_second):
		await physics_frame


func _key(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = down
	Input.parse_input_event(e)
