extends SceneTree
## Writes every triangle and tree marker that the places put on the island, for tools/build_cover.py, which starts this script.
##
## godot --path games/island --windowed -s art/cover_faces.gd -- C:/folder/faces.f32

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var island: Node3D = load("res://world/island.tscn").instantiate()
	root.add_child(island)
	await process_frame
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	var count := 0
	var holders: Array = [island.get_node("Places")] + get_nodes_in_group("helipads")
	for node: Node in holders.reduce(func(all: Array, holder: Node) -> Array: return all + holder.find_children("*", "GeometryInstance3D", true, false), []):
		var mesh: Mesh = null
		var places: Array[Transform3D] = []
		if node is MeshInstance3D:
			mesh = node.mesh
			places.append(node.global_transform)
		elif node is MultiMeshInstance3D and node.multimesh:
			mesh = node.multimesh.mesh
			for i in node.multimesh.instance_count:
				places.append(node.global_transform * node.multimesh.get_instance_transform(i))
		if mesh == null:
			continue
		var faces := mesh.get_faces()
		for place in places:
			file.store_buffer((place * faces).to_byte_array())
			count += faces.size() / 3
	var trees := []
	for marker: Node3D in island.get_node("Places").find_children("Tree_*", "Marker3D", true, false):
		trees.append([marker.global_position.x, marker.global_position.z])
	FileAccess.open(OS.get_cmdline_user_args()[0] + ".json", FileAccess.WRITE).store_string(JSON.stringify(trees))
	print("%d triangles, %d trees" % [count, trees.size()])
	while island.get_node("Places").loading:      # leaving in the middle of it ends in an error
		await process_frame
	quit()
