extends SceneTree
## Turns the raw files from nature_build.py into mesh resources with their materials.
## godot --headless --path games/island -s art/nature_pack.gd -- <folder with the raw files>

const OUT := "res://nature/meshes"
const MATERIALS := {"leaf": "foliage", "mid": "foliage", "bark": "bark", "grass": "grass", "rock": "rock", "float": "floating"}


func _initialize() -> void:
	var from: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(OUT)
	var count := 0
	for file in DirAccess.get_files_at(from):
		if file.ends_with(".bin"):
			_pack(from.path_join(file), OUT.path_join(file.get_basename() + ".res"))
			count += 1
	print("packed ", count)
	quit()


func _pack(from: String, to: String) -> void:
	var file := FileAccess.open(from, FileAccess.READ)
	var head: Dictionary = JSON.parse_string(file.get_line())
	var mesh := ArrayMesh.new()
	for surface: Dictionary in head.surfaces:
		var n := int(surface.verts)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vectors(file, n)
		arrays[Mesh.ARRAY_NORMAL] = _vectors(file, n)
		arrays[Mesh.ARRAY_TANGENT] = file.get_buffer(n * 16).to_float32_array()
		arrays[Mesh.ARRAY_COLOR] = file.get_buffer(n * 16).to_color_array()
		arrays[Mesh.ARRAY_TEX_UV] = _pairs(file, n)
		arrays[Mesh.ARRAY_TEX_UV2] = _pairs(file, n)
		arrays[Mesh.ARRAY_INDEX] = file.get_buffer(int(surface.indices) * 4).to_int32_array()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var index := mesh.get_surface_count() - 1
		mesh.surface_set_name(index, surface.name)
		mesh.surface_set_material(index, load("res://nature/materials/%s.tres" % MATERIALS[surface.name]))
	ResourceSaver.save(mesh, to, ResourceSaver.FLAG_COMPRESS)


func _vectors(file: FileAccess, n: int) -> PackedVector3Array:
	return file.get_buffer(n * 12).to_vector3_array()


func _pairs(file: FileAccess, n: int) -> PackedVector2Array:
	return file.get_buffer(n * 8).to_vector2_array()
