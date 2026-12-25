class_name ParkedMesh
extends RefCounted
## A parked vehicle as one still mesh with a few surfaces and distance levels: dozens of parts and
## materials would else cost hundreds of draw calls. One mesh is made per model and look and shared.

static var _made := {}                 # key -> [ArrayMesh, index of the paint surface]
static var _making := {}               # key -> [task, ImporterMesh, index of the paint surface]


## `model` is read as it stands: hidden parts are left out. `key` names the kind and its fittings.
## The distance levels of a big model take half a second, so they are worked out on another thread:
## until they are ready the answer is empty, unless `wait` is set.
static func of(model: Node3D, key: String, wait := false) -> Array:
	if _made.has(key):
		return _made[key]
	if not _making.has(key):
		var joined := _join(model)
		var mesh: ImporterMesh = joined[0]
		_making[key] = [WorkerThreadPool.add_task(mesh.generate_lods.bind(25.0, 60.0, [])), mesh, joined[1]]
	var job: Array = _making[key]
	if not wait and not WorkerThreadPool.is_task_completed(job[0]):
		return []
	WorkerThreadPool.wait_for_task_completion(job[0])
	_making.erase(key)
	_made[key] = [(job[1] as ImporterMesh).get_mesh(), job[2]]
	return _made[key]


static func _join(model: Node3D) -> Array:
	var buckets := {}                  # name -> {material, vertices, normals, uvs, colors, indices}
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var node: Node3D = part
		var shown := true
		while node != model:
			shown = shown and node.visible
			at = node.transform * at
			node = node.get_parent()
		if not shown:
			continue
		for i in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(i) as BaseMaterial3D
			var arrays := part.mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = at * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var normals: PackedVector3Array = Transform3D(at.basis.orthonormalized(), Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(vertices.size()))
			var name_ := _bucket_of(material)
			if not buckets.has(name_):
				buckets[name_] = {"material": _material(name_, material), "vertices": PackedVector3Array(),
					"normals": PackedVector3Array(), "uvs": PackedVector2Array(), "colors": PackedColorArray(), "indices": PackedInt32Array()}
			var bucket: Dictionary = buckets[name_]
			var base: int = bucket.vertices.size()
			bucket.vertices.append_array(vertices)
			bucket.normals.append_array(normals)
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] else PackedVector2Array()
			uvs.resize(vertices.size())
			bucket.uvs.append_array(uvs)
			var colors := PackedColorArray()
			colors.resize(vertices.size())
			colors.fill(material.albedo_color if material else Color.GRAY)
			bucket.colors.append_array(colors)
			var moved := indices.duplicate()
			for k in moved.size():
				moved[k] += base
			bucket.indices.append_array(moved)
	var joined := ImporterMesh.new()
	var paint := -1
	for name_: String in buckets:
		var bucket: Dictionary = buckets[name_]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = bucket.vertices
		arrays[Mesh.ARRAY_NORMAL] = bucket.normals
		arrays[Mesh.ARRAY_TEX_UV] = bucket.uvs
		arrays[Mesh.ARRAY_COLOR] = bucket.colors
		arrays[Mesh.ARRAY_INDEX] = bucket.indices
		if name_ == "PAINT":
			paint = joined.get_surface_count()
		joined.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, bucket.material, name_)
	return [joined, paint]


## Paint, glass and textured materials keep their own surface; plain ones share a dull and a shiny one.
static func _bucket_of(material: BaseMaterial3D) -> String:
	if not material:
		return "DULL"
	if material.resource_name == "PAINT":
		return "PAINT"
	if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return "GLASS"
	if material.albedo_texture:
		return material.resource_name
	return "SHINY" if material.metallic > 0.5 else "DULL"


static func _material(name_: String, first: BaseMaterial3D) -> Material:
	if name_ != "DULL" and name_ != "SHINY":
		return first
	var shared := StandardMaterial3D.new()
	shared.vertex_color_use_as_albedo = true
	shared.vertex_color_is_srgb = true
	shared.metallic = 0.9 if name_ == "SHINY" else 0.0
	shared.roughness = 0.3 if name_ == "SHINY" else 0.7
	shared.cull_mode = first.cull_mode if first else BaseMaterial3D.CULL_BACK
	return shared
