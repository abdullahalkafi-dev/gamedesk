class_name FarLook
extends RefCounted
## The far look of the places: every 128 m of a place becomes one plain mesh whose vertices carry the average colour
## of the materials it stands for. From afar nobody sees the difference, and a place costs a few draws instead of hundreds.
## Add the still meshes, await sample() on the main thread, run build(i) for i below count() on any thread, then make(i).

const CELL := 128.0
## Metres from a cell at which it changes to its far look, and how much closer it changes back.
const FROM := 230.0
const BACK := 15.0
## A mesh whose longest side is shorter than this is not seen from there.
const SMALLEST := 2.0
## How far a lighter mesh may be off, in metres: less than a pixel at that distance.
const COARSE := 0.2
const TILE := 8                   # pixels of the colour sheet for one surface
const PICKS := 4                  # by 4 triangles are looked at for its average

var _tiles: Array[Array] = []     # [arrays of the surface, material]
var _tile_of := {}
var _colors := PackedColorArray()
var _cells: Array[Dictionary] = []
var _by_key := {}
var _materials: Array[StandardMaterial3D] = []


func _init() -> void:
	for two_sided: bool in [false, true]:
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.6
		material.metallic_specular = 0.5
		if two_sided:
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials.append(material)


## `look` names the surface and its material, `source` holds its arrays.
func add(place: Node3D, cell: Vector2i, look: Array, source: Array, material: Material, transform: Transform3D, two_sided: bool) -> void:
	if not _tile_of.has(look):
		_tile_of[look] = _tiles.size()
		_tiles.append([source, material])
	var key := [place, cell]
	if not _by_key.has(key):
		_by_key[key] = _cells.size()
		_cells.append({"place": place, "cell": cell, "parts": [[], []], "made": null})
	_cells[_by_key[key]].parts[int(two_sided)].append([source, transform, _tile_of[look]])


func count() -> int:
	return _cells.size()


## Draws a few triangles of every surface without light and reads the average colours back.
func sample(parent: Node) -> void:
	_by_key.clear()
	_tile_of.clear()
	var side := ceili(sqrt(_tiles.size()))
	if side == 0:
		return
	var sheet := SubViewport.new()
	sheet.size = Vector2i.ONE * side * TILE
	sheet.own_world_3d = true
	sheet.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = side
	camera.position = Vector3(side / 2.0, -side / 2.0, 5.0)
	sheet.add_child(camera)
	for i in _tiles.size():
		var tile := MeshInstance3D.new()
		tile.mesh = _swatch(_tiles[i][0])
		tile.material_override = _tiles[i][1]
		tile.position = Vector3(i % side, -(i / side) - 1, 0.0)
		sheet.add_child(tile)
	parent.add_child(sheet)
	for i in 3:                       # the first frames may still wait for shaders
		await RenderingServer.frame_post_draw
	var picture := sheet.get_texture().get_image()
	sheet.queue_free()
	for i in _tiles.size():
		var sum := Color.BLACK
		for y in TILE:
			for x in TILE:
				sum += picture.get_pixel(i % side * TILE + x, i / side * TILE + y).srgb_to_linear()
		_colors.append(sum / (TILE * TILE))
	_tiles.clear()


## A 1 m card of small squares, each showing what one triangle of the surface shows.
func _swatch(source: Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = _indices(source)
	var random := RandomNumberGenerator.new()
	random.seed = points.size()
	var spots: Array[int] = []
	for i in PICKS * PICKS:
		# The bigger of a few triangles, so tiny ones do not decide the colour.
		var best := 0
		var most := -1.0
		for k in 6:
			var at := random.randi_range(0, indices.size() / 3 - 1) * 3
			var area := (points[indices[at + 1]] - points[indices[at]]).cross(points[indices[at + 2]] - points[indices[at]]).length()
			if area > most:
				most = area
				best = at
		spots.append(best)
	var corners := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	for i in spots.size():
		var from := Vector3(i % PICKS, i / PICKS, 0) / PICKS
		var step := 1.0 / PICKS
		for corner: Vector3 in [from, from + Vector3(0, step, 0), from + Vector3(step, 0, 0), from + Vector3(step, 0, 0), from + Vector3(0, step, 0), from + Vector3(step, step, 0)]:
			corners.append(corner)
			normals.append(Vector3.BACK)
			tangents.append_array([1.0, 0.0, 0.0, 1.0])
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	if source[Mesh.ARRAY_TEX_UV] != null:
		arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(_spread(source[Mesh.ARRAY_TEX_UV], indices, spots))
	if source[Mesh.ARRAY_TEX_UV2] != null:
		arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array(_spread(source[Mesh.ARRAY_TEX_UV2], indices, spots))
	if source[Mesh.ARRAY_COLOR] != null:
		arrays[Mesh.ARRAY_COLOR] = PackedColorArray(_spread(source[Mesh.ARRAY_COLOR], indices, spots))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The values of each picked triangle laid over its square; the fourth corner completes the parallelogram.
static func _spread(values: Variant, indices: PackedInt32Array, spots: Array[int]) -> Array:
	var laid := []
	for at in spots:
		var a: Variant = values[indices[at]]
		var b: Variant = values[indices[at + 1]]
		var c: Variant = values[indices[at + 2]]
		laid.append_array([a, b, c, c, b, b + c - a])
	return laid


static func _indices(source: Array) -> PackedInt32Array:
	return source[Mesh.ARRAY_INDEX] if source[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(source[Mesh.ARRAY_VERTEX].size()))


## Joins one cell and keeps only its coarsest level that still looks right. Touches no node.
func build(index: int) -> void:
	var made := ArrayMesh.new()
	for two_sided in 2:
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		for part: Array in _cells[index].parts[two_sided]:
			var source: Array = part[0]
			var transform: Transform3D = part[1]
			var mirrored := transform.basis.determinant() < 0.0
			var base := vertices.size()
			vertices.append_array(transform * (source[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			var turned: PackedVector3Array = Transform3D(transform.basis.inverse().transposed(), Vector3.ZERO) * (source[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			for i in turned.size():
				turned[i] = turned[i].normalized()
			normals.append_array(turned)
			var own := PackedColorArray()
			own.resize(turned.size())
			own.fill(_colors[part[2]])
			colors.append_array(own)
			var order := _indices(source)
			var at := indices.size()
			indices.resize(at + order.size())
			for i in range(0, order.size(), 3):
				indices[at + i] = base + order[i]
				indices[at + i + 1] = base + order[i + 2 if mirrored else i + 1]
				indices[at + i + 2] = base + order[i + 1 if mirrored else i + 2]
		if indices.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var levels := ImporterMesh.new()
		levels.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		levels.generate_lods(60.0, 25.0, [])
		for level in levels.get_surface_lod_count(0):
			if levels.get_surface_lod_size(0, level) <= COARSE:
				indices = levels.get_surface_lod_indices(0, level)
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _used_only(arrays, indices), [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		made.surface_set_material(made.get_surface_count() - 1, _materials[two_sided])
	_cells[index].made = made
	_cells[index].parts = []


static func _used_only(arrays: Array, indices: PackedInt32Array) -> Array:
	var place := PackedInt32Array()
	place.resize(arrays[Mesh.ARRAY_VERTEX].size())
	place.fill(-1)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for i in indices.size():
		var old := indices[i]
		if place[old] < 0:
			place[old] = vertices.size()
			vertices.append(arrays[Mesh.ARRAY_VERTEX][old])
			normals.append(arrays[Mesh.ARRAY_NORMAL][old])
			colors.append(arrays[Mesh.ARRAY_COLOR][old])
		indices[i] = place[old]
	var kept := []
	kept.resize(Mesh.ARRAY_MAX)
	kept[Mesh.ARRAY_VERTEX] = vertices
	kept[Mesh.ARRAY_NORMAL] = normals
	kept[Mesh.ARRAY_COLOR] = colors
	kept[Mesh.ARRAY_INDEX] = indices
	return kept


## Puts one cell's far mesh into the island, hidden, and says where it belongs.
func make(index: int) -> Dictionary:
	var cell := _cells[index]
	var node := MeshInstance3D.new()
	node.mesh = cell.made
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.visible = false
	(cell.place as Node3D).add_child(node)
	return {"key": [cell.place, cell.cell], "far": node}
