extends SceneTree
## The real player body (0.35 m wide, 1.8 m high) walks both haunted houses with the forward key: up and down
## every stair, through every door and to every marker.
##
## godot --headless --path games/island -s tests/house_walk_test.gd -- house=mansion   (or school)

const SPEED_UP := 3
const CELL := 0.1
const REACHED := 0.35
const PATIENCE := 6.0                # seconds without getting nearer before it counts as stuck
const SIDE_STEP := 0.8               # seconds of no progress before trying to get round a corner, as a person does

## Each stair as the points to walk through, in the house's own metres: up, then the same way down.
const STAIRS := {
	"mansion": {
		"front steps": [Vector3(0, 0, 24), Vector3(0, 3.27, 15.2)],
		"garden stair": [Vector3(-18.5, 0, 14.6), Vector3(-18.5, 0, 13.6), Vector3(-18.5, 3.27, 6.6), Vector3(-18.5, 3.27, 5.9)],
		"hall stair west": [Vector3(0, 3.27, 11.8), Vector3(0, 5.42, 7.9), Vector3(-1.5, 5.42, 7.35), Vector3(-6.3, 7.67, 7.35), Vector3(-7.3, 7.67, 7.35)],
		"hall stair east": [Vector3(0, 3.27, 11.8), Vector3(0, 5.42, 7.9), Vector3(1.5, 5.42, 7.35), Vector3(6.3, 7.67, 7.35), Vector3(7.3, 7.67, 7.35)],
		"gallery stair": [Vector3(-20, 3.27, 6.4), Vector3(-20, 3.27, 5.6), Vector3(-20, 7.67, -4.1), Vector3(-20, 7.67, -5)],
	},
	"school": {
		"north stair": [Vector3(-21, 0.42, -18), Vector3(-21.6, 0.42, -18), Vector3(-27.6, 3.82, -18), Vector3(-28.4, 3.82, -18)],
		"south stair": [Vector3(-21, 0.42, 18), Vector3(-21.6, 0.42, 18), Vector3(-27.6, 3.82, 18), Vector3(-28.4, 3.82, 18)],
		"porch": [Vector3(-16, 0, 0.87), Vector3(-20, 0.42, 0.87)],
	},
}

var _failed := 0
var _me: Node3D
var _house: Node3D
var _map: RID


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var id := "mansion"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("house="):
			id = a.get_slice("=", 1)
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	root.get_node("Controls").without_mouse = true
	root.get_node("Net").play_alone()
	_me = main.get_node("Players/1")
	_house = main.get_node("Island/Places").find_child(id.capitalize(), false, false)
	Engine.time_scale = SPEED_UP
	Engine.physics_ticks_per_second = 60 * SPEED_UP
	await _seconds(1.0)
	_map = _house.get_world_3d().navigation_map
	var doors: Array = _house.call("doors")
	for door: Node3D in doors:
		door.set_shared_state(1)
	await _seconds(1.0)
	await _bake_for_this_body()
	for stair: String in STAIRS[id]:
		var way: Array = STAIRS[id][stair].map(func(p: Vector3) -> Vector3: return _house.to_global(p))
		var up: bool = await _walk_points(way)
		way.reverse()
		_check(up and await _walk_points(way), "%s up and down" % stair)
	for door: Node3D in doors:
		var through := door.global_basis.z * 1.1
		var a := NavigationServer3D.map_get_closest_point(_map, door.global_position + through)
		var b := NavigationServer3D.map_get_closest_point(_map, door.global_position - through)
		_check(await _walk_points([a, door.global_position, b]) and await _walk_points([b, door.global_position, a]), "through %s both ways" % _house.get_path_to(door))
	await _visit_markers()
	print("%d FAILED" % _failed if _failed else "ALL PASSED")
	quit(1 if _failed else 0)


## The game's navigation mesh is made for the ghost, which is slimmer. This one is made for the player's body, with
## the doors standing open where they really are, so a way on it is a way the body should be able to walk.
func _bake_for_this_body() -> void:
	var region: NavigationRegion3D = _house.get_node("NavigationRegion3D")
	var nav := NavigationMesh.new()
	nav.agent_radius = 0.4
	nav.agent_height = 1.8
	nav.agent_max_climb = 0.3
	nav.cell_size = CELL
	nav.cell_height = CELL
	nav.region_min_size = 12.0
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = 1
	var ground := StaticBody3D.new()     # the island's ground is not part of the house
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(120, 0.2, 120)
	shape.position.y = -0.12
	ground.add_child(shape)
	_house.add_child(ground)
	var data := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, data, _house)
	NavigationServer3D.bake_from_source_geometry_data(nav, data)
	ground.queue_free()
	NavigationServer3D.map_set_cell_size(_map, CELL)
	NavigationServer3D.map_set_cell_height(_map, CELL)
	region.navigation_mesh = nav
	await _seconds(1.0)


## Walks from marker to marker, always to the nearest one not yet visited.
func _visit_markers() -> void:
	var open: Array = _house.call("items") + _house.call("hides") + _house.call("patrols") + _house.call("exits") + [_house.call("altar")]
	var total := open.size()
	var lost := []
	var at: Vector3 = _house.call("starts")[0].global_position
	_me.teleport(at + Vector3.UP * 0.1)
	while not open.is_empty():
		open.sort_custom(func(a: Node3D, b: Node3D) -> bool: return at.distance_squared_to(a.global_position) < at.distance_squared_to(b.global_position))
		var marker: Node3D = open.pop_front()
		var goal := NavigationServer3D.map_get_closest_point(_map, marker.global_position)
		var path := NavigationServer3D.map_get_path(_map, NavigationServer3D.map_get_closest_point(_map, _me.global_position), goal, true)
		if not await _follow(Array(path)):
			lost.append("%s at %s stuck at %s" % [marker.name, _house.to_local(marker.global_position).snapped(Vector3.ONE * 0.1), _house.to_local(_me.global_position).snapped(Vector3.ONE * 0.1)])
			_me.teleport(goal + Vector3.UP * 0.1)
		at = goal
		await _seconds(0.05)
	for line: String in lost:
		print("    ", line)
	_check(lost.is_empty(), "%d of %d markers walked to" % [total - lost.size(), total])


func _walk_points(points: Array) -> bool:
	_me.teleport(points[0] + Vector3.UP * 0.1)
	await _seconds(0.2)
	var fine: bool = await _follow(points.slice(1))
	if not fine:
		print("    stuck at ", _house.to_local(_me.global_position).snapped(Vector3.ONE * 0.1))
	return fine


func _follow(points: Array) -> bool:
	for point: Vector3 in points:
		var best := 1e9
		var waited := 0.0
		while true:
			var way: Vector3 = point - _me.global_position
			var flat := Vector2(way.x, way.z).length()
			if flat < REACHED and absf(way.y) < 0.9:
				break
			if flat + absf(way.y) < best - 0.05:
				best = flat + absf(way.y)
				waited = 0.0
			waited += 1.0 / 60.0
			if waited > PATIENCE:
				Input.action_release("forward")
				var hits := []
				for i in _me.get_slide_collision_count():
					var hit: KinematicCollision3D = _me.get_slide_collision(i)
					hits.append([_house.get_path_to(hit.get_collider()), hit.get_collider_shape().name, _house.to_local(hit.get_position()).snapped(Vector3.ONE * 0.1)])
				print("      towards ", _house.to_local(point).snapped(Vector3.ONE * 0.1), " touching ", hits)
				return false
			var round_it := 0.0
			if waited > SIDE_STEP:
				round_it = 1.2 if int(waited / SIDE_STEP) % 2 else -1.2
			_me.yaw = atan2(-way.x, -way.z) + round_it
			Input.action_press("forward")
			await physics_frame
	Input.action_release("forward")
	return true


func _check(fine: bool, what: String) -> void:
	_failed += 0 if fine else 1
	print("pass  " if fine else "FAIL  ", what)


func _seconds(time: float) -> void:
	await create_timer(time).timeout
