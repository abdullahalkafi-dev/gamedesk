extends SceneTree
## Bakes the static collision and checks the marker routes through it.

const PATH := "res://zones/mansion/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var mansion := load(PATH + "mansion.tscn").instantiate() as Zone
	root.add_child(mansion)
	var region := mansion.get_node_or_null("NavigationRegion3D") as NavigationRegion3D
	if region == null:
		region = NavigationRegion3D.new()
		mansion.add_child(region)
	var nav := NavigationMesh.new()
	nav.agent_radius = 0.4
	nav.agent_height = 1.8
	nav.agent_max_climb = 0.3
	nav.cell_size = 0.25
	nav.cell_height = 0.25
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = 1
	var data := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, data, mansion.get_node("Collision"))
	NavigationServer3D.bake_from_source_geometry_data(nav, data)
	region.navigation_mesh = nav
	var error := ResourceSaver.save(nav, PATH + "navigation.tres")
	print("Navigation save ", error, " polygons ", nav.get_polygon_count())
	await process_frame
	await physics_frame
	await process_frame
	var map := mansion.get_world_3d().navigation_map
	NavigationServer3D.map_force_update(map)
	print("Map active ", NavigationServer3D.map_is_active(map), " regions ", NavigationServer3D.map_get_regions(map).size())
	var start: Vector3 = mansion.starts()[0].global_position
	var failed := 0
	var total := 0
	for marker: Marker3D in mansion.items() + mansion.hides() + mansion.patrols():
		var pos := marker.global_position
		var closest := NavigationServer3D.map_get_closest_point(map, pos)
		var route := NavigationServer3D.map_get_path(map, start, pos, true)
		var distance := closest.distance_to(pos)
		if route.is_empty() or route[-1].distance_to(closest) > 0.5 or distance > 0.6:
			print("FAIL ", marker.name, " at ", pos, " closest ", closest, " distance ", distance, " end ", route[-1] if not route.is_empty() else Vector3.ZERO)
			failed += 1
		total += 1
	print("Reachable markers ", total - failed, "/", total)
	var passages := [
		[Vector3(0, 0.12, 11.5), Vector3(6.5, 4.52, 7.35), 15.0],
		[Vector3(-18.5, 0.12, 6.0), Vector3(-18.5, 4.52, -6), 16.0],
		[Vector3(0, 0.02, -19.5), Vector3(0, -3.15, -10), 15.0],
		[Vector3(45.6, 0.02, 0), Vector3(33, -3.15, 0), 18.0],
	]
	for passage: Array in passages:
		var route := NavigationServer3D.map_get_path(map, passage[0], passage[1], true)
		var length := 0.0
		for i in range(1, route.size()):
			length += route[i].distance_to(route[i - 1])
		if route.is_empty() or route[-1].distance_to(passage[1]) > 0.8 or length > passage[2]:
			failed += 1
			print("FAIL passage ", passage[0], " to ", passage[1], " length ", length)
		else:
			print("Passage length ", length)
	var door := mansion.get_node("Near/Doors/Door1") as Interactable
	var heard := [false]
	mansion.creak.connect(func(_at: Vector3) -> void: heard[0] = true)
	door._set_state(1, false)
	await create_timer(0.9).timeout
	if not heard[0] or absf(door.get_node("Leaf").rotation.y + 1.5) > 0.02:
		failed += 1
		print("FAIL door swing or creak")
	else:
		print("Door swing and creak passed")
	door._set_state(0, true)
	quit(1 if failed else 0)
