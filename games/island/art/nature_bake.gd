extends SceneTree
## Photographs every tree from eight sides for its far level and writes the far meshes.
## godot --path games/island -s art/nature_bake.gd -- <folder for the pictures>
## Then run art/nature_bake.py on that folder.

const SHOT := 512
const VIEWS := 8
const PER_ROW := 2

var _shader: Shader = load("res://art/nature_bake.gdshader")
var _atlas: TextureLayered = load("res://textures/nature_atlas.png")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SHOT, SHOT)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 200.0
	viewport.add_child(camera)
	var node := MeshInstance3D.new()
	viewport.add_child(node)
	var trees := Plants.ids().filter(func(id: String) -> bool: return Plants.TABLE[id].kind == "tree")
	var rows := ceili(trees.size() / float(PER_ROW))
	for i in trees.size():
		var mesh := Plants.mesh(trees[i], 0)
		var frame := _frame(mesh)   # x: side of the square, y: its bottom
		node.mesh = mesh
		camera.size = frame.x
		for pass_name: String in ["albedo", "normal"]:
			for s in mesh.get_surface_count():
				node.set_surface_override_material(s, _material(mesh.surface_get_name(s) == "bark", pass_name == "normal"))
			for view in VIEWS:
				var turn := view * TAU / VIEWS
				var middle := Vector3(0, frame.y + frame.x * 0.5, 0)
				camera.position = middle + Vector3(sin(turn), 0, cos(turn)) * 60.0
				camera.rotation = Vector3(0, turn, 0)
				for f in 2:
					await process_frame
				await RenderingServer.frame_post_draw
				viewport.get_texture().get_image().save_png("%s/%s_%02d_%d.png" % [out, pass_name, i, view])
		var cell := Vector2((i % PER_ROW) * VIEWS, i / PER_ROW)
		ResourceSaver.save(_far_mesh(frame, cell, trees[i]), Plants.TABLE[trees[i]].far, ResourceSaver.FLAG_COMPRESS)
	FileAccess.open(out + "/layout.txt", FileAccess.WRITE).store_string("%d %d %d" % [trees.size(), VIEWS * PER_ROW, rows])
	print("baked ", trees.size())
	quit()


func _frame(mesh: Mesh) -> Vector2:
	var radius := 0.0
	var top := 0.0
	for s in mesh.get_surface_count():
		for p: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			radius = maxf(radius, Vector2(p.x, p.z).length())
			top = maxf(top, p.y)
	var side := maxf(top, radius * 2.0) * 1.06
	return Vector2(side, -side * 0.02)


func _material(wood: bool, normals: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _shader
	material.set_shader_parameter("atlas", _atlas)
	material.set_shader_parameter("wood", wood)
	material.set_shader_parameter("normals", normals)
	return material


## One upright square; the far shader turns it to the camera and picks the side.
## UV2 is the atlas cell of the first view, vertex red marks blossom trees.
func _far_mesh(frame: Vector2, cell: Vector2, id: String) -> ArrayMesh:
	var half := frame.x * 0.5
	var low := frame.y
	var high := low + frame.x
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-half, low, 0), Vector3(half, low, 0), Vector3(half, high, 0), Vector3(-half, high, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([cell, cell, cell, cell])
	var mark := Color(1.0 if id.begins_with("sakura") else 0.0, 0, 0)
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray([mark, mark, mark, mark])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_name(0, "far")
	mesh.surface_set_material(0, load("res://nature/materials/far.tres"))
	mesh.custom_aabb = AABB(Vector3(-half, low, -half), Vector3(frame.x, frame.x, frame.x))
	return mesh
