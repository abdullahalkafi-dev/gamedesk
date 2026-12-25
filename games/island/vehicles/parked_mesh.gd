class_name ParkedMesh
extends RefCounted
## A vehicle as one still mesh: dozens of parts and materials would else cost hundreds of draw calls. There
## is one for close by, where glass and pictures keep their own surface, and one for far off with a single
## surface. Vehicles of a kind share both, so the graphics card draws them together.

const FAR_ERROR := 0.12                # metres the far one may be off: less than a pixel where it is used

static var _made := {}                 # key -> {near, far}
static var _making := {}               # key -> [task, near ImporterMesh, far ImporterMesh]
static var _shared: ShaderMaterial


## `model` is read as it stands: hidden parts are left out. `key` names the kind and its fittings.
## The distance levels of a big model take half a second, so they are worked out on another thread:
## until they are ready the answer is empty, unless `wait` is set.
static func of(model: Node3D, key: String, wait := false) -> Dictionary:
	if _made.has(key):
		return _made[key]
	if not _making.has(key):
		if not _shared:
			_shared = ShaderMaterial.new()
			_shared.shader = load("res://vehicles/vehicle_far.gdshader")
		var near := _join(model, false)
		var far := _join(model, true)
		var work := func() -> void:
			near.generate_lods(25.0, 60.0, [])
			far.generate_lods(60.0, 25.0, [])
		_making[key] = [WorkerThreadPool.add_task(work), near, far]
	var job: Array = _making[key]
	if not wait and not WorkerThreadPool.is_task_completed(job[0]):
		return {}
	WorkerThreadPool.wait_for_task_completion(job[0])
	_making.erase(key)
	_made[key] = {"near": (job[1] as ImporterMesh).get_mesh(), "far": _coarsest(job[2])}
	return _made[key]


static func _join(model: Node3D, far: bool) -> ImporterMesh:
	var buckets := {}                  # name -> {material, vertices, normals, uvs, extra, colors, indices}
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var node: Node3D = part
		var shown := true
		while node != model:
			shown = shown and node.visible
			at = node.transform * at
			node = node.get_parent()
		# from afar nobody sees what is smaller than a hand or inside
		if not shown or far and (String(part.name).contains("CABIN") or (at * part.get_aabb()).get_longest_axis_size() < 0.2):
			continue
		for i in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(i) as BaseMaterial3D
			var arrays := part.mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = at * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var normals: PackedVector3Array = Transform3D(at.basis.orthonormalized(), Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(vertices.size()))
			var clear := material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			var painted := material.resource_name == "PAINT"
			var own := not far and (clear or material.albedo_texture != null)
			var name_ := "BODY" if not own else "GLASS" if clear else material.resource_name
			if not buckets.has(name_):
				buckets[name_] = {"material": material if own else _shared, "vertices": PackedVector3Array(), "normals": PackedVector3Array(),
					"uvs": PackedVector2Array(), "extra": PackedVector2Array(), "colors": PackedColorArray(), "indices": PackedInt32Array()}
			var bucket: Dictionary = buckets[name_]
			var base: int = bucket.vertices.size()
			bucket.vertices.append_array(vertices)
			bucket.normals.append_array(normals)
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] else PackedVector2Array()
			uvs.resize(vertices.size())
			bucket.uvs.append_array(uvs)
			var extra := PackedVector2Array()
			extra.resize(vertices.size())
			extra.fill(Vector2(material.metallic, material.roughness))
			bucket.extra.append_array(extra)
			var colour := _colour(material)
			colour.a = 0.0 if painted else 1.0
			var colors := PackedColorArray()
			colors.resize(vertices.size())
			colors.fill(colour)
			bucket.colors.append_array(colors)
			var moved := indices.duplicate()
			for k in moved.size():
				moved[k] += base
			bucket.indices.append_array(moved)
	var joined := ImporterMesh.new()
	for name_: String in buckets:
		var bucket: Dictionary = buckets[name_]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = bucket.vertices
		arrays[Mesh.ARRAY_NORMAL] = bucket.normals
		arrays[Mesh.ARRAY_TEX_UV] = bucket.uvs
		arrays[Mesh.ARRAY_TEX_UV2] = bucket.extra
		arrays[Mesh.ARRAY_COLOR] = bucket.colors
		arrays[Mesh.ARRAY_INDEX] = bucket.indices
		joined.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, bucket.material, name_)
	return joined


## What a material looks like as one colour. Glass seen from far off is dark.
static func _colour(material: BaseMaterial3D) -> Color:
	var colour := material.albedo_color
	if material.albedo_texture:
		var picture := material.albedo_texture.get_image()
		if picture.is_compressed():
			picture.decompress()
		picture.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
		colour *= picture.get_pixel(0, 0)
	if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		colour = colour.darkened(0.4)
	return colour


## Only the coarsest level that still looks right is kept.
static func _coarsest(levels: ImporterMesh) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for s in levels.get_surface_count():
		var arrays := levels.get_surface_arrays(s)
		for level in levels.get_surface_lod_count(s):
			if levels.get_surface_lod_size(s, level) <= FAR_ERROR:
				arrays[Mesh.ARRAY_INDEX] = levels.get_surface_lod_indices(s, level)
		var far := ImporterMesh.new()
		far.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var used := SurfaceTool.new()      # drops the vertices the coarse level does not use
		used.create_from(far.get_mesh(), 0)
		used.deindex()
		used.index()
		used.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, levels.get_surface_material(s))
	return mesh
