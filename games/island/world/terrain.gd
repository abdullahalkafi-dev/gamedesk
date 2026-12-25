class_name Terrain
extends Node3D
## The island's ground: drawing, collision, and answers about any point on it.
## All blocks share one flat mesh; the shader lifts it to the height map, so the ground costs almost no memory.

const SIZE := 2048.0
const CELL := 2.0
const COUNT := 1025
const BLOCK := 64.0
const FOLDER := "res://world/terrain/"

static var current: Terrain

var _heights := PackedFloat32Array()
var _mask: Image


func _enter_tree() -> void:
	current = self


func _ready() -> void:
	_heights = FileAccess.get_file_as_bytes(FOLDER + "height.r32").to_float32_array()
	_mask = (load(FOLDER + "mask.png") as Texture2D).get_image()
	var material: ShaderMaterial = load("res://world/ground.tres")
	var picture := Image.create_from_data(COUNT, COUNT, false, Image.FORMAT_RF, _heights.to_byte_array())
	material.set_shader_parameter("height_map", ImageTexture.create_from_image(picture))
	_add_blocks(material)
	_add_collision()


## Ground height in metres. Below 0 is under water.
func height_at(x: float, z: float) -> float:
	var u := clampf((x + SIZE / 2) / CELL, 0.0, COUNT - 1.001)
	var v := clampf((z + SIZE / 2) / CELL, 0.0, COUNT - 1.001)
	var i := int(u) + int(v) * COUNT
	return lerpf(lerpf(_heights[i], _heights[i + 1], u - int(u)), lerpf(_heights[i + COUNT], _heights[i + COUNT + 1], u - int(u)), v - int(v))


func normal_at(x: float, z: float) -> Vector3:
	return Vector3(height_at(x - 1, z) - height_at(x + 1, z), 2.0, height_at(x, z - 1) - height_at(x, z + 1)).normalized()


## R road or path, G rice paddy, B forest, A kept free of plants.
func mask_at(x: float, z: float) -> Color:
	return _mask.get_pixel(clampi(roundi((x + SIZE / 2) / CELL), 0, COUNT - 1), clampi(roundi((z + SIZE / 2) / CELL), 0, COUNT - 1))


func _add_blocks(material: Material) -> void:
	var mesh := _block_mesh()
	mesh.surface_set_material(0, material)
	var across := int(SIZE / BLOCK)
	for bz in across:
		for bx in across:
			var corner := Vector2(bx, bz) * BLOCK - Vector2.ONE * SIZE / 2
			var low := INF
			var high := -INF
			for z in range(bz * 32, bz * 32 + 33, 2):
				for x in range(bx * 32, bx * 32 + 33, 2):
					var h := _heights[x + z * COUNT]
					low = minf(low, h)
					high = maxf(high, h)
			if high < -16.0:
				continue
			var block := MeshInstance3D.new()
			block.mesh = mesh
			block.position = Vector3(corner.x, 0, corner.y)
			block.custom_aabb = AABB(Vector3(0, low - 3.0, 0), Vector3(BLOCK, high - low + 4.0, BLOCK))
			add_child(block)


## A flat 64 m square with a hanging edge that hides gaps between detail levels.
func _block_mesh() -> ArrayMesh:
	var side := int(BLOCK / CELL) + 1
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for z in side:
		for x in side:
			points.append(Vector3(x * CELL, 0, z * CELL))
	var skirt := {}
	for i in side:
		for p: Vector2i in [Vector2i(i, 0), Vector2i(i, side - 1), Vector2i(0, i), Vector2i(side - 1, i)]:
			if not skirt.has(p):
				skirt[p] = points.size()
				points.append(Vector3(p.x * CELL, -1.0, p.y * CELL))
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = _indices(side, 1, skirt)
	var levels := {}
	for step: int in [2, 4, 8]:
		levels[CELL * step * 0.11] = _indices(side, step, skirt)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], levels)
	return mesh


func _indices(side: int, step: int, skirt: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	for z in range(0, side - 1, step):
		for x in range(0, side - 1, step):
			var a := x + z * side
			var b := a + step
			var c := a + step * side
			out.append_array([a, b, c, b, c + step, c])
	for i in range(0, side - 1, step):
		var e := side - 1
		for edge: Array in [[Vector2i(i + step, 0), Vector2i(i, 0)], [Vector2i(i, e), Vector2i(i + step, e)],
				[Vector2i(0, i), Vector2i(0, i + step)], [Vector2i(e, i + step), Vector2i(e, i)]]:
			var p: Vector2i = edge[0]
			var q: Vector2i = edge[1]
			var top_p := p.x + p.y * side
			var top_q := q.x + q.y * side
			out.append_array([top_p, top_q, skirt[p], top_q, skirt[q], skirt[p]])
	return out


func _add_collision() -> void:
	var shape := HeightMapShape3D.new()
	shape.map_width = COUNT
	shape.map_depth = COUNT
	var halved := _heights.duplicate()  # the shape is scaled evenly by 2, so heights are stored at half size
	for i in halved.size():
		halved[i] *= 0.5
	shape.map_data = halved
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.set_meta("surface", "earth")
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.scale = Vector3.ONE * CELL
	body.add_child(holder)
	add_child(body)
