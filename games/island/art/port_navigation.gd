extends SceneTree
## Bakes the walking area of the river port again. Run it after solid things moved there:
## godot --headless --path games/island -s art/port_navigation.gd

const FILE := "res://zones/port/navigation.tres"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var port: Node3D = load("res://zones/port/port.tscn").instantiate()
	root.add_child(port)
	await process_frame
	var mesh: NavigationMesh = load(FILE)
	var data := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, data, port)
	NavigationServer3D.bake_from_source_geometry_data(mesh, data)
	ResourceSaver.save(mesh, FILE)
	print("%d polygons" % mesh.get_polygon_count())
	quit()
