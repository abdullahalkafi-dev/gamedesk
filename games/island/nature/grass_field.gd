class_name GrassField
extends Node3D
## Grass (or any small plant) around the camera: blocks of copies that are refilled as the camera moves.
## The sampler is asked func(point: Vector2) -> Array [height, normal, density 0..1, ground colour].
## The colour is optional; its alpha is how strongly the roots take it. Points are world x and z.

## Each ring: block size in metres, spacing as a multiple of `spacing`, mesh level.
const RINGS: Array[Dictionary] = [{"block": 10.0, "spread": 1.0, "level": 0}, {"block": 24.0, "spread": 3.0, "level": 1}]
const BLOCKS_PER_FRAME := 3
const NEAR_REACH := 22.0
const BLEND := 4.0

var id := ""
## Metres between two tufts close to the camera at full grass quality.
var spacing := 0.38

var _sample: Callable
var _used: Array[Dictionary] = [{}, {}]
var _spare: Array[Array] = [[], []]
var _filled := false


func _ready() -> void:
	Graphics.changed.connect(refresh)


func setup(plant_id: String, sample: Callable, tuft_spacing := 0.38) -> void:
	id = plant_id
	spacing = tuft_spacing
	_sample = sample
	refresh()


## Fills everything anew; call it after the ground changed.
func refresh() -> void:
	for child in get_children():
		child.queue_free()
	_used = [{}, {}]
	_spare = [[], []]
	_filled = false


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or id.is_empty():
		return
	var eye := Vector2(camera.global_position.x, camera.global_position.z)
	var budget := 100000 if not _filled else BLOCKS_PER_FRAME
	for ring in RINGS.size():
		budget = _update_ring(ring, eye, budget)
	_filled = true


func _ring_range(ring: int) -> Vector2:
	var far: float = Graphics.now.grass_range
	var near := minf(NEAR_REACH, far * 0.4)
	return Vector2(0.0, near) if ring == 0 else Vector2(near - BLEND, far)


func _update_ring(ring: int, eye: Vector2, budget: int) -> int:
	var size: float = RINGS[ring].block
	var reach := _ring_range(ring)
	var wanted := {}
	var steps := ceili(reach.y / size)
	var centre := Vector2i(floori(eye.x / size), floori(eye.y / size))
	for x in range(-steps, steps + 1):
		for z in range(-steps, steps + 1):
			var cell := centre + Vector2i(x, z)
			var low := Vector2(cell) * size
			var closest := eye.distance_to(eye.clamp(low, low + Vector2(size, size)))
			var farthest := eye.distance_to(low + Vector2(size, size) * 0.5) + size * 0.71
			if closest < reach.y and farthest > reach.x:
				wanted[cell] = closest
	for cell: Vector2i in _used[ring].keys():
		if not wanted.has(cell):
			var node: MultiMeshInstance3D = _used[ring][cell]
			node.visible = false
			_spare[ring].append(node)
			_used[ring].erase(cell)
	var missing: Array = wanted.keys().filter(func(c: Vector2i) -> bool: return not _used[ring].has(c))
	missing.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return wanted[a] < wanted[b])
	for cell: Vector2i in missing:
		if budget <= 0:
			break
		budget -= 1
		var node: MultiMeshInstance3D = _spare[ring].pop_back() if not _spare[ring].is_empty() else _make_node(ring)
		_fill(node, ring, cell)
		_used[ring][cell] = node
	return budget


func _make_node(ring: int) -> MultiMeshInstance3D:
	var reach := _ring_range(ring)
	var fade_in := Vector2(-2.0, -1.0) if ring == 0 else Vector2(reach.x, reach.x + BLEND)
	var fade_out := Vector2(reach.y - BLEND, reach.y) if ring == 0 else Vector2(reach.y - 12.0, reach.y)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = Plants.banded_mesh(id, RINGS[ring].level, fade_in, fade_out)
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	node.top_level = true
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	return node


func _fill(node: MultiMeshInstance3D, ring: int, cell: Vector2i) -> void:
	var size: float = RINGS[ring].block
	var gap: float = spacing * RINGS[ring].spread / sqrt(maxf(Graphics.now.grass, 0.1))
	var count := ceili(size / gap)
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector3i(cell.x, cell.y, ring))
	var sizes: Vector2 = Plants.TABLE[id].scale
	var copies: Array[Transform3D] = []
	var tints: Array[Color] = []
	for x in count:
		for z in count:
			var point := (Vector2(cell) + (Vector2(x, z) + Vector2(random.randf(), random.randf())) / count) * size
			var turn := random.randf() * TAU
			var grown := random.randf_range(sizes.x, sizes.y)
			var chance := random.randf()
			var ground: Array = _sample.call(point)
			if chance >= float(ground[2]):
				continue
			var up := Vector3.UP.lerp(ground[1], 0.7).normalized()
			var basis := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, turn)
			basis = basis.scaled_local(Vector3.ONE * grown * lerpf(0.65, 1.0, ground[2]))
			copies.append(Transform3D(basis, Vector3(point.x, ground[0], point.y)))
			tints.append(ground[3] if ground.size() > 3 else Color(0, 0, 0, 0))
	node.visible = not copies.is_empty()
	node.multimesh.instance_count = copies.size()
	for i in copies.size():
		node.multimesh.set_instance_transform(i, copies[i])
		node.multimesh.set_instance_custom_data(i, tints[i])
