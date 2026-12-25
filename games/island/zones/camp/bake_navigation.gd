extends SceneTree
## Bakes navigation.tres from the camp's walls and the ground around it (doors and gates left out, fences
## closed at the cut places), then checks that every place of the mission rules can be reached.
## godot --headless --path games/island -s zones/camp/bake_navigation.gd

const FOLDER := "res://zones/camp/"
const HEIGHTS := "res://world/terrain/height.r32"
const ORIGIN := Vector3(672, 38, -452)
const PATCH := Rect2(-136, -96, 240, 292)     # ground outside the camp that guards and raiders may cross

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var camp: Node3D = load(FOLDER + "camp.tscn").instantiate()
	root.add_child(camp)
	await process_frame
	var moving: Array[Node] = get_nodes_in_group("camp_door")
	moving.append(camp.get_node("Boom"))
	for node: Node in moving:
		for body: Node in node.find_children("*", "AnimatableBody3D", true, false):
			body.free()
	var nav := NavigationMesh.new()
	nav.agent_radius = 0.25
	nav.agent_height = 1.75
	nav.agent_max_climb = 0.5
	nav.agent_max_slope = 46.0
	nav.cell_size = 0.25
	nav.cell_height = 0.25
	nav.region_min_size = 4.0
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = 1
	var data := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, data, camp)
	data.add_faces(_terrain(), Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(nav, data)
	var region := camp.get_node("NavigationRegion3D") as NavigationRegion3D
	region.navigation_mesh = nav
	print("saved ", ResourceSaver.save(nav, FOLDER + "navigation.tres") == OK, ", polygons ", nav.get_polygon_count())
	for i in 4:
		await physics_frame
	var map := camp.get_world_3d().navigation_map
	NavigationServer3D.map_force_update(map)
	var start: Vector3 = camp.raider_starts()[0].global_position
	var wanted: Array = camp.secrets() + camp.exits() + camp.posts() + camp.guard_starts() + camp.raider_starts() + camp.covers()
	for route: Array in camp.patrols():
		wanted += route
	var total := 0
	for marker: Marker3D in wanted:
		var goal := marker.global_position
		var nearest := NavigationServer3D.map_get_closest_point(map, goal)
		var path := NavigationServer3D.map_get_path(map, start, goal, true)
		# things on tables and in safes are reached when one can stand within arm's length of them
		var reach := 1.3 if marker.name.begins_with("Secret") else 0.7
		var flat := Vector2(nearest.x - goal.x, nearest.z - goal.z).length()
		var ok := not path.is_empty() and path[-1].distance_to(nearest) < 0.6 and flat < reach and absf(nearest.y - goal.y) < 1.4
		total += 1
		if not ok:
			_failed += 1
			print("FAIL ", marker.name, " at ", goal, " nearest ", nearest, " path ends ", path[-1] if path else Vector3.ZERO)
	print("reachable ", total - _failed, " of ", total)
	quit(_failed)


## The terrain outside the flat ground, as triangles in the camp's own coordinates.
func _terrain() -> PackedVector3Array:
	var heights := FileAccess.get_file_as_bytes(HEIGHTS).to_float32_array()
	var faces := PackedVector3Array()
	var at := func(x: float, z: float) -> Vector3:
		var i := roundi((x + ORIGIN.x + 1024) / 2)
		var j := roundi((z + ORIGIN.z + 1024) / 2)
		return Vector3(x, heights[j * 1025 + i] - ORIGIN.y, z)
	for z in range(int(PATCH.position.y), int(PATCH.end.y), 2):
		for x in range(int(PATCH.position.x), int(PATCH.end.x), 2):
			var a: Vector3 = at.call(x, z)
			var b: Vector3 = at.call(x + 2, z)
			var c: Vector3 = at.call(x + 2, z + 2)
			var d: Vector3 = at.call(x, z + 2)
			if minf(a.y, minf(b.y, c.y)) < -ORIGIN.y + 0.2:     # the sea
				continue
			faces.append_array([a, b, c, a, c, d])
	return faces
