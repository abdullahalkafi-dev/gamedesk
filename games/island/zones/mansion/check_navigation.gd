extends SceneTree
## Bakes the static collision of a haunted house and checks that the marker routes go through it.
## It also writes rooms.json: for every door that shuts a room off, the markers behind it. The night's locks use it.
##
## godot --headless --path games/island -s zones/mansion/check_navigation.gd -- [house=mansion|school]

## Routes that must exist: [from, to, longest allowed length], in the house's own metres.
const PASSAGES := {
	"mansion": [],
	"school": [
		[Vector3(-19.0, 0.42, 2.6), Vector3(-19.0, 3.82, -2.0), 80.0],
		[Vector3(-19.0, 0.42, 0.0), Vector3(2.4, 0.1, 6.0), 70.0],
	],
}

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var id := "mansion"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("house="):
			id = a.get_slice("=", 1)
	var folder := "res://zones/%s/" % id
	var house: Node3D = load(folder + id + ".tscn").instantiate()
	root.add_child(house)
	var region := house.get_node_or_null("NavigationRegion3D") as NavigationRegion3D
	if region == null:
		region = NavigationRegion3D.new()
		region.name = "NavigationRegion3D"
		house.add_child(region)
	var nav := NavigationMesh.new()
	nav.agent_radius = 0.25
	nav.agent_height = 1.75
	nav.agent_max_climb = 0.25
	nav.region_min_size = 12.0                        # no islands on top of desks and chests
	nav.cell_size = 0.25
	nav.cell_height = 0.25
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = 1
	var doors: Array = house.call("doors")
	var shut := []                                   # [door, parent, path]
	for door: Node in doors:                         # doors open for people, so they do not cut routes
		shut.append([door, door.get_parent(), String(house.get_path_to(door))])
		door.get_parent().remove_child(door)
	var ground := StaticBody3D.new()                 # the island's ground is not part of the scene
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(80, 0.2, 80) if id == "school" else Vector3(130, 0.2, 130)
	shape.position.y = -0.12
	ground.add_child(shape)
	house.add_child(ground)
	var map := house.get_world_3d().navigation_map
	await _bake(nav, house, region)
	print("Navigation save ", ResourceSaver.save(nav, folder + "navigation.tres"), " polygons ", nav.get_polygon_count())
	var start: Vector3 = house.call("starts")[0].global_position
	var total := 0
	var markers: Array = house.call("items") + house.call("hides") + house.call("patrols") + house.call("ghost_spawns") + house.call("exits")
	for marker: Marker3D in markers:
		var at := marker.global_position
		var closest := NavigationServer3D.map_get_closest_point(map, at)
		var route := NavigationServer3D.map_get_path(map, start, closest, true)
		var away := Vector2(closest.x - at.x, closest.z - at.z).length()
		if route.is_empty() or route[-1].distance_to(closest) > 0.6 or away > 1.2 or absf(closest.y - at.y) > 1.0:
			print("FAIL ", marker.name, " at ", at, " closest ", closest, " end ", route[-1] if not route.is_empty() else Vector3.ZERO)
			_failed += 1
		total += 1
	print("Reachable markers ", total - _failed, "/", total)
	for passage: Array in PASSAGES[id]:
		var route := NavigationServer3D.map_get_path(map, passage[0], passage[1], true)
		var length := 0.0
		for i in range(1, route.size()):
			length += route[i].distance_to(route[i - 1])
		if route.is_empty() or route[-1].distance_to(passage[1]) > 1.0 or length > passage[2]:
			_failed += 1
			print("FAIL passage ", passage[0], " to ", passage[1], " length ", length)
		else:
			print("Passage length ", length)
	await _write_rooms(house, region, nav, shut, start, folder)
	quit(1 if _failed else 0)


func _bake(nav: NavigationMesh, house: Node3D, region: NavigationRegion3D) -> void:
	var data := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, data, house)
	NavigationServer3D.bake_from_source_geometry_data(nav, data)
	var map := house.get_world_3d().navigation_map
	var before := NavigationServer3D.map_get_iteration_id(map)
	region.navigation_mesh = null
	region.navigation_mesh = nav
	for i in 600:                                    # the map takes the region in during the next frames
		await physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > maxi(before, 1):
			break


## Bakes once with each door shut and notes which markers can no longer be reached.
func _write_rooms(house: Node3D, region: NavigationRegion3D, nav: NavigationMesh, shut: Array, start: Vector3, folder: String) -> void:
	var rooms := []
	var markers: Array = house.call("items") + house.call("hides") + house.call("starts") + house.call("exits") + [house.call("altar")]
	var map := house.get_world_3d().navigation_map
	for entry: Array in shut:
		var door: Node3D = entry[0]
		entry[1].add_child(door)
		var test := nav.duplicate() as NavigationMesh
		test.clear()
		await _bake(test, house, region)
		var behind := []
		for marker: Marker3D in markers:
			var closest := NavigationServer3D.map_get_closest_point(map, marker.global_position)
			var route := NavigationServer3D.map_get_path(map, start, closest, true)
			if route.is_empty() or route[-1].distance_to(closest) > 0.6:
				behind.append(String(marker.name))
		entry[1].remove_child(door)
		if not behind.is_empty():
			rooms.append({"door": entry[2], "behind": behind})
	FileAccess.open(folder + "rooms.json", FileAccess.WRITE).store_string(JSON.stringify(rooms, "\t"))
	print("Doors that shut a room off: ", rooms.size(), " of ", shut.size())
