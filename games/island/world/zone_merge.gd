class_name ZoneMerge
extends RefCounted
## Draws the still meshes of a place as one mesh per material and 32 m cell, with lighter levels far away.
## It works on any place: what moves, has its own script or is see-through is left as it is.
## Far away, each 128 m of a place is swapped for its far look (FarLook) and small things are not drawn at all.
## Make one on the main thread, await prepare(), run build(i) for i below count() on any thread, call show() until it
## says true, then look(eye) a few times a second.

const CELL := 32.0
const SWAP_USEC := 2000
## A longer mesh than this would spoil culling in a cell, and is one draw call anyway.
const LONGEST := 48.0
## The two looks change with a script and not with the engine's ranges, so all of a cell changes in the same frame.
## What cannot be joined and is shorter than this is not drawn beyond so many times its length: a few pixels.
const SMALL := 10.0
const SEEN_FROM := 90.0
const PER_FAR_CELL := int(FarLook.CELL / CELL)
## Scripts whose meshes stand still.
const STILL: Array[String] = ["res://zones/japan/piece.gd", "res://zones/home/piece.gd", "res://zones/shrine/torii.gd", "res://zones/bangla/lamps.gd"]
## What a shader may not do with a mesh that loses its own transform.
const OWN_SPACE := "(VERTEX(\\.\\w+)?\\s*[-+*/]?=[^=])|NODE_POSITION|MODEL_MATRIX\\[3\\]|instance uniform|blend_(add|sub|mul)"
const PARTS: Array[int] = [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]

var _groups: Array[Dictionary] = []
var _swaps := {}
var _by_key := {}
var _arrays := {}   # mesh -> one array set for each surface
var _kinds := {}   # material -> [may merge, one shadow mesh can stand in for it, culls no side]
var _own_space := RegEx.create_from_string(OWN_SPACE)
var _two_sided := StandardMaterial3D.new()
var _far := FarLook.new()
var _halves := {}   # [place, far cell] -> {"near": Node3D, "far": MeshInstance3D, "bounds": AABB}
var _far_done := 0


func _init(places: Array[Node]) -> void:
	_two_sided.cull_mode = BaseMaterial3D.CULL_DISABLED
	for place: Node3D in places:
		for thing: GeometryInstance3D in place.find_children("*", "GeometryInstance3D", true, false):
			var mesh := thing as MeshInstance3D
			if mesh != null and _still(mesh, place):
				if _length(mesh) <= LONGEST:
					_add(mesh, place)
				elif mesh.visibility_range_end == 0.0:
					_add_long(mesh, place)
			elif thing.visibility_range_end == 0.0 and not _glows_somewhere(thing):
				var size := _size_of_one(thing)
				if size < SMALL:
					thing.visibility_range_end = maxf(FarLook.FROM, size * SEEN_FROM) + _length(thing) / 2.0
	_arrays.clear()
	_by_key.clear()


## Nobody looks at a server, so it needs no colours.
func prepare(parent: Node) -> void:
	if DisplayServer.get_name() != "headless":
		await _far.sample(parent)


func count() -> int:
	return _groups.size() + (_far.count() if DisplayServer.get_name() != "headless" else 0)


## Joins one group's surfaces. Touches no node.
func build(index: int) -> void:
	if index >= _groups.size():
		_far.build(index - _groups.size())
		return
	var group := _groups[index]
	var joined := []
	joined.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uvs2 := PackedVector2Array()
	for part: Array in group.parts:
		var source: Array = part[0]
		var place: Transform3D = part[1]
		var mirrored := place.basis.determinant() < 0.0
		var base := vertices.size()
		vertices.append_array(place * (source[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		var own: PackedInt32Array = source[Mesh.ARRAY_INDEX] if source[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(source[Mesh.ARRAY_VERTEX].size()))
		var at := indices.size()
		indices.resize(at + own.size())
		for i in range(0, own.size(), 3):
			indices[at + i] = base + own[i]
			indices[at + i + 1] = base + own[i + 2 if mirrored else i + 1]
			indices[at + i + 2] = base + own[i + 1 if mirrored else i + 2]
		if group.shadow:
			continue
		if source[Mesh.ARRAY_NORMAL] != null:
			var turn := Transform3D(place.basis.inverse().transposed(), Vector3.ZERO)
			var turned: PackedVector3Array = turn * (source[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			for i in turned.size():
				turned[i] = turned[i].normalized()
			normals.append_array(turned)
		if source[Mesh.ARRAY_TANGENT] != null:
			var from: PackedFloat32Array = source[Mesh.ARRAY_TANGENT]
			var start := tangents.size()
			tangents.append_array(from)
			for i in range(0, from.size(), 4):
				var tangent := (place.basis * Vector3(from[i], from[i + 1], from[i + 2])).normalized()
				tangents[start + i] = tangent.x
				tangents[start + i + 1] = tangent.y
				tangents[start + i + 2] = tangent.z
				if mirrored:
					tangents[start + i + 3] = -from[i + 3]
		if source[Mesh.ARRAY_COLOR] != null:
			colors.append_array(source[Mesh.ARRAY_COLOR])
		if source[Mesh.ARRAY_TEX_UV] != null:
			uvs.append_array(source[Mesh.ARRAY_TEX_UV])
		if source[Mesh.ARRAY_TEX_UV2] != null:
			uvs2.append_array(source[Mesh.ARRAY_TEX_UV2])
	joined[Mesh.ARRAY_VERTEX] = vertices
	joined[Mesh.ARRAY_INDEX] = indices
	var filled := [normals, tangents, colors, uvs, uvs2]
	for i in PARTS.size():
		if not filled[i].is_empty():
			joined[PARTS[i]] = filled[i]
	var made := ImporterMesh.new()
	# Compressed normals come out wrong once lighter levels are added, so the arrays stay as they are.
	made.add_surface(Mesh.PRIMITIVE_TRIANGLES, joined, [], {}, group.material)
	made.generate_lods(60.0, 25.0, [])
	group.made = made
	group.parts = []


## Puts the joined meshes where the originals are and hides those.
func show() -> bool:
	var until := Time.get_ticks_usec() + SWAP_USEC
	while not _swaps.is_empty():
		var key: Array = _swaps.keys().back()
		var swap: Dictionary = _swaps[key]
		for group: Dictionary in swap.groups:
			_show_group(group)
		for mesh: MeshInstance3D in swap.originals:
			mesh.visible = false
			mesh.mesh = null              # its copy in video memory is not needed any more
		for rest: Array in swap.rests:
			(rest[0] as MeshInstance3D).add_sibling(rest[1])
		_swaps.erase(key)
		if Time.get_ticks_usec() >= until:
			break
	while _swaps.is_empty() and _groups.size() + _far_done < count() and Time.get_ticks_usec() < until:
		var made := _far.make(_far_done)
		_far_done += 1
		_half(made.key).far = made.far
	return _swaps.is_empty() and _groups.size() + _far_done == count()


## Shows each part of the places in its near or its far look. A zoomed-in sight brings the near look closer.
func look(camera: Camera3D) -> void:
	var zoom := tan(deg_to_rad(camera.fov) / 2.0) / tan(deg_to_rad(37.0))
	var eye := camera.global_position
	for half: Dictionary in _halves.values():
		var bounds: AABB = half.bounds
		var away := eye.distance_to(eye.clamp(bounds.position, bounds.end)) * minf(zoom, 1.0)
		var far: bool = away > FarLook.FROM - (0.0 if half.near.visible else FarLook.BACK)
		if far == half.near.visible:
			half.near.visible = not far
			for mesh: MeshInstance3D in half.long:
				mesh.visible = not far
			if half.far:
				half.far.visible = far


func _show_group(group: Dictionary) -> void:
	var node := MeshInstance3D.new()
	node.mesh = (group.made as ImporterMesh).get_mesh()
	node.cast_shadow = group.cast
	node.layers = group.layers
	node.gi_mode = group.gi
	if group.range > 0.0:
		# The range was measured from each mesh's middle; the joined mesh has one middle for all.
		var middle := node.mesh.get_aabb().get_center()
		var spread := 0.0
		for centre: Vector3 in group.centres:
			spread = maxf(spread, middle.distance_to(centre))
		node.visibility_range_end = group.range + spread
	if group.half == null:
		(group.anchor as Node3D).add_child(node)
		return
	_half(group.half).near.add_child(node)
	_widen(_half(group.half), node)


## What belongs to one far cell of a place: the joined meshes near by, the long ones, and the one mesh for afar.
func _half(key: Array) -> Dictionary:
	if not _halves.has(key):
		var near := Node3D.new()
		(key[0] as Node3D).add_child(near)
		_halves[key] = {"near": near, "far": null, "long": [] as Array[MeshInstance3D], "bounds": AABB()}
	return _halves[key]


func _widen(half: Dictionary, mesh: MeshInstance3D) -> void:
	var box := mesh.global_transform * mesh.get_aabb()
	half.bounds = box if (half.bounds as AABB).size == Vector3.ZERO else (half.bounds as AABB).merge(box)


func _size_of_one(thing: GeometryInstance3D) -> float:
	var many := (thing as MultiMeshInstance3D).multimesh if thing is MultiMeshInstance3D else null
	return many.mesh.get_aabb().get_longest_axis_size() if many != null and many.mesh != null else _length(thing)


func _glows_somewhere(thing: GeometryInstance3D) -> bool:
	var mesh := thing as MeshInstance3D
	return mesh != null and mesh.mesh != null and range(mesh.mesh.get_surface_count()).any(func(i: int) -> bool: return _glows(mesh.get_active_material(i)))


func _length(mesh: GeometryInstance3D) -> float:
	var size := (mesh.global_transform * mesh.get_aabb()).size
	return maxf(size.x, maxf(size.y, size.z))


## Lit windows and lamps are seen from far away at night.
func _glows(material: Material) -> bool:
	if material is ShaderMaterial:
		var shader := (material as ShaderMaterial).shader
		var glow: Variant = (material as ShaderMaterial).get_shader_parameter("glow")
		if glow == null:
			glow = RenderingServer.shader_get_parameter_default(shader.get_rid(), "glow")
		return shader.code.contains("EMISSION =") and not (glow is Vector3 and glow == Vector3.ZERO)
	return material is BaseMaterial3D and (material as BaseMaterial3D).emission_enabled


func _still(mesh: MeshInstance3D, place: Node3D) -> bool:
	if mesh.mesh is not ArrayMesh or mesh.get_script() != null or mesh.skin != null:
		return false
	if mesh.get_children().any(func(child: Node) -> bool: return child is not StaticBody3D or not child.find_children("*", "VisualInstance3D", true, false).is_empty()):
		return false
	if mesh.material_overlay != null or mesh.transparency > 0.0 or mesh.visibility_range_begin > 0.0:
		return false
	if (mesh.mesh as ArrayMesh).get_blend_shape_count() > 0:
		return false
	var node: Node = mesh
	while node != place:
		if node is Node3D and not (node as Node3D).visible:
			return false
		node = node.get_parent()
		if node == place:
			break
		var script: Script = node.get_script()
		if script != null and script.resource_path not in STILL:
			return false
		if node is Skeleton3D or (node is CollisionObject3D and node is not StaticBody3D):
			return false
		for child in node.get_children():
			if child is AnimationPlayer:
				return false
	return range(mesh.mesh.get_surface_count()).any(func(i: int) -> bool: return _joins(mesh, i))


func _joins(mesh: MeshInstance3D, surface: int) -> bool:
	return (mesh.mesh as ArrayMesh).surface_get_primitive_type(surface) == Mesh.PRIMITIVE_TRIANGLES and _kind(mesh.get_active_material(surface))[0]


func _kind(material: Material) -> Array:
	if not _kinds.has(material):
		var kind := [false, false, false]
		if material is BaseMaterial3D:
			var base := material as BaseMaterial3D
			var cut := base.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]
			var merges := (cut or base.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED) and base.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED
			merges = merges and base.blend_mode == BaseMaterial3D.BLEND_MODE_MIX and not base.grow and base.next_pass == null
			kind = [merges, not cut and base.cull_mode != BaseMaterial3D.CULL_FRONT, base.cull_mode == BaseMaterial3D.CULL_DISABLED]
		elif material is ShaderMaterial and material.next_pass == null:
			var code: String = (material as ShaderMaterial).shader.code
			var cut := code.contains("ALPHA_SCISSOR_THRESHOLD")
			var merges := _own_space.search(code) == null and (cut or not code.contains("ALPHA ="))
			kind = [merges, not cut and not code.contains("cull_front"), code.contains("cull_disabled")]
		_kinds[material] = kind
	return _kinds[material]


func _add(mesh: MeshInstance3D, place: Node3D) -> void:
	var near: Node = place.get_node_or_null("Near")
	var anchor: Node3D = near if near != null and near.is_ancestor_of(mesh) else place
	var box := mesh.global_transform * mesh.get_aabb()
	var cell := Vector2i(floori(box.get_center().x / CELL), floori(box.get_center().z / CELL))
	var into := anchor.global_transform.affine_inverse()
	var transform := into * mesh.global_transform
	var centre := into * box.get_center()
	if not _arrays.has(mesh.mesh):
		var surfaces := []
		for i in mesh.mesh.get_surface_count():
			surfaces.append(mesh.mesh.surface_get_arrays(i))
		_arrays[mesh.mesh] = surfaces
	var casts := mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var long := _length(mesh) >= FarLook.SMALLEST
	var far_cell := _far_cell(cell)
	var left: Array[int] = []             # surfaces that cannot be joined, such as cloth that sways
	for i in mesh.mesh.get_surface_count():
		if not _joins(mesh, i):
			left.append(i)
			continue
		var source: Array = _arrays[mesh.mesh][i]
		var material := mesh.get_active_material(i)
		var kind := _kind(material)
		var glows := _glows(material)
		# What glows, and what is cut out like a net, keeps its own look at any distance.
		var half: Variant = null
		if anchor == place and not glows and (kind[1] or not long) and source[Mesh.ARRAY_NORMAL] != null:
			half = [place, far_cell]
			if long and mesh.visibility_range_end == 0.0:
				_far.add(place, far_cell, [mesh.mesh, i, material], source, material, transform, kind[2])
		var parts_in := PARTS.map(func(part: int) -> bool: return source[part] != null)
		var shared: bool = casts and kind[1]
		var cast := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if shared or not casts else mesh.cast_shadow
		_put([anchor, far_cell * PER_FAR_CELL if glows else cell, material, parts_in, cast, mesh.visibility_range_end, mesh.layers, mesh.gi_mode, half], source, transform, centre, false)
		if shared:
			# One shadow mesh for all materials of the cell: shadows cost a draw for each mesh and split.
			var stand_in: Material = _two_sided if kind[2] else null
			_put([anchor, cell, stand_in, [], GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, mesh.visibility_range_end, mesh.layers, mesh.gi_mode, half],
				source, transform, centre, true)
	_swaps[[anchor, cell]].originals.append(mesh)
	if not left.is_empty():
		_swaps[[anchor, cell]].rests.append([mesh, _rest(mesh, left)])


static func _far_cell(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / PER_FAR_CELL), floori(float(cell.y) / PER_FAR_CELL))


## The same mesh with only these surfaces.
func _rest(mesh: MeshInstance3D, surfaces: Array[int]) -> MeshInstance3D:
	var made := ArrayMesh.new()
	for i in surfaces:
		made.add_surface_from_arrays((mesh.mesh as ArrayMesh).surface_get_primitive_type(i), _arrays[mesh.mesh][i])
		made.surface_set_material(made.get_surface_count() - 1, mesh.get_active_material(i))
	var node := MeshInstance3D.new()
	node.mesh = made
	node.transform = mesh.transform
	node.cast_shadow = mesh.cast_shadow
	node.layers = mesh.layers
	node.visibility_range_end = mesh.visibility_range_end
	return node


## Too long to be joined, but not to be swapped for a far look.
func _add_long(mesh: MeshInstance3D, place: Node3D) -> void:
	var near: Node = place.get_node_or_null("Near")
	if near != null and near.is_ancestor_of(mesh) or DisplayServer.get_name() == "headless":
		return
	var surfaces := range(mesh.mesh.get_surface_count())
	if not surfaces.all(func(i: int) -> bool: return _joins(mesh, i) and _kind(mesh.get_active_material(i))[1] and not _glows(mesh.get_active_material(i))):
		return
	var middle := (mesh.global_transform * mesh.get_aabb()).get_center()
	var cell := _far_cell(Vector2i(floori(middle.x / CELL), floori(middle.z / CELL)))
	for i: int in surfaces:
		_far.add(place, cell, [mesh.mesh, i, mesh.get_active_material(i)], mesh.mesh.surface_get_arrays(i), mesh.get_active_material(i),
			place.global_transform.affine_inverse() * mesh.global_transform, _kind(mesh.get_active_material(i))[2])
	var half := _half([place, cell])
	half.long.append(mesh)
	_widen(half, mesh)


func _put(key: Array, source: Array, transform: Transform3D, centre: Vector3, shadow: bool) -> void:
	if not _by_key.has(key):
		var group := {"anchor": key[0], "material": key[2], "cast": key[4], "range": key[5], "layers": key[6], "gi": key[7], "half": key[8],
			"shadow": shadow, "parts": [], "centres": PackedVector3Array()}
		_by_key[key] = group
		_groups.append(group)
		var cell_key := [key[0], key[1]]
		if not _swaps.has(cell_key):
			_swaps[cell_key] = {"groups": [], "originals": [], "rests": []}
		_swaps[cell_key].groups.append(group)
	_by_key[key].parts.append([source, transform])
	_by_key[key].centres.append(centre)
