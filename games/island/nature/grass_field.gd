class_name GrassField
extends Node3D
## Grass (or any small plant) around the camera: blocks of copies that are refilled as the camera moves.
## The sampler is asked func(point: Vector2) -> Array [height, normal, density 0..1, ground colour].
## The colour is optional; its alpha is how strongly the roots take it. Points are world x and z.
## Blocks are filled on worker threads, so the sampler must only read data: it may not touch nodes.

## Each ring: block size in metres, spacing as a multiple of `spacing`, mesh level.
const RINGS: Array[Dictionary] = [{"block": 10.0, "spread": 1.0, "level": 0}, {"block": 24.0, "spread": 3.0, "level": 1}]
## Blocks being filled at the same time.
const BLOCKS_AT_ONCE := 3
const UPLOADS_PER_FRAME := 2
const PLAN_STEP := 1.0
const NEAR_REACH := 22.0
const BLEND := 4.0

var id := ""
## Metres between two tufts close to the camera at full grass quality.
var spacing := 0.38

var _sample: Callable
var _used: Array[Dictionary] = [{}, {}]
var _spare: Array[Array] = [[], []]
var _stale: Array[Dictionary] = [{}, {}]   # blocks of the last graphics level, shown until the new ones are filled
var _round := 0   # grows with every graphics level; jobs of an older round are thrown away
var _tasks := {}   # task id -> job
var _filled := false
var _planned := Vector2.INF
var _missing := false


func _ready() -> void:
	Graphics.changed.connect(_change_level)


func setup(plant_id: String, sample: Callable, tuft_spacing := 0.38) -> void:
	id = plant_id
	spacing = tuft_spacing
	_sample = sample
	refresh()


## Fills everything anew; call it after the ground changed.
func refresh() -> void:
	_drop_tasks()
	for child in get_children():
		child.queue_free()
	_used = [{}, {}]
	_spare = [[], []]
	_stale = [{}, {}]
	_filled = false
	_planned = Vector2.INF


## The blocks are filled again a few at a time, and each old one stays until its new one is ready, so the game
## neither stands still nor loses its grass for a moment.
func _change_level() -> void:
	_round += 1
	_planned = Vector2.INF
	for ring in RINGS.size():
		for cell: Vector2i in _used[ring]:
			if _used[ring][cell]:
				_drop_stale(ring, cell)
				_stale[ring][cell] = _used[ring][cell]
		_used[ring] = {}
		for node: Node in _spare[ring]:
			node.queue_free()
		_spare[ring] = []


func _drop_stale(ring: int, cell: Vector2i) -> void:
	if _stale[ring].has(cell):
		_stale[ring][cell].queue_free()
		_stale[ring].erase(cell)


func _exit_tree() -> void:
	_drop_tasks()


func _drop_tasks() -> void:
	for task: int in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or id.is_empty():
		return
	var eye := Vector2(camera.global_position.x, camera.global_position.z)
	var moved := eye.distance_to(_planned)
	var full := not _filled or (_planned.is_finite() and moved > _ring_range(1).y)
	if full:
		_drop_tasks()
		for ring in RINGS.size():
			for cell: Vector2i in _used[ring].keys():
				if _used[ring][cell] == null:
					_used[ring].erase(cell)
		_filled = false
	else:
		var uploads := 0
		for task: int in _tasks.keys():
			if WorkerThreadPool.is_task_completed(task):
				WorkerThreadPool.wait_for_task_completion(task)
				_show(_tasks[task])
				_tasks.erase(task)
				uploads += 1
				if uploads >= UPLOADS_PER_FRAME:
					break
	if full or moved >= PLAN_STEP or (_missing and _tasks.size() < BLOCKS_AT_ONCE):
		_planned = eye
		_missing = false
		for ring in RINGS.size():
			_update_ring(ring, eye)
	if full:
		_filled = true
		for task: int in _tasks:
			WorkerThreadPool.wait_for_task_completion(task)
			_show(_tasks[task])
		_tasks.clear()


func _ring_range(ring: int) -> Vector2:
	var far: float = Graphics.now.grass_range
	var near := minf(NEAR_REACH, far * 0.4)
	return Vector2(0.0, near) if ring == 0 else Vector2(near - BLEND, far)


func _update_ring(ring: int, eye: Vector2) -> void:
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
			if node:
				node.visible = false
				_spare[ring].append(node)
			_used[ring].erase(cell)
	for cell: Vector2i in _stale[ring].keys():
		if not wanted.has(cell):
			_drop_stale(ring, cell)
	var missing: Array = wanted.keys().filter(func(c: Vector2i) -> bool: return not _used[ring].has(c))
	missing.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return wanted[a] < wanted[b])
	for cell: Vector2i in missing:
		if _filled and _tasks.size() >= BLOCKS_AT_ONCE:
			_missing = true
			return
		# A null entry means the block is being filled.
		_used[ring][cell] = null
		var job := {"ring": ring, "cell": cell, "round": _round}
		_tasks[WorkerThreadPool.add_task(_fill.bind(job))] = job


func _show(job: Dictionary) -> void:
	var ring: int = job.ring
	if job.round != _round:
		return
	_drop_stale(ring, job.cell)
	if not _used[ring].has(job.cell) or _used[ring][job.cell] != null:
		return
	var node: MultiMeshInstance3D = _spare[ring].pop_back() if not _spare[ring].is_empty() else _make_node(ring)
	node.visible = job.count > 0
	node.multimesh.instance_count = job.count
	if job.count > 0:
		node.multimesh.buffer = job.buffer
	_used[ring][job.cell] = node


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


func _fill(job: Dictionary) -> void:
	var ring: int = job.ring
	var cell: Vector2i = job.cell
	var size: float = RINGS[ring].block
	var gap: float = spacing * RINGS[ring].spread / sqrt(maxf(Graphics.now.grass, 0.1))
	var count := ceili(size / gap)
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector3i(cell.x, cell.y, ring))
	var sizes: Vector2 = Plants.TABLE[id].scale
	var buffer := PackedFloat32Array()
	var copies := 0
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
			var tint: Color = ground[3] if ground.size() > 3 else Color(0, 0, 0, 0)
			buffer.append_array([basis.x.x, basis.y.x, basis.z.x, point.x, basis.x.y, basis.y.y, basis.z.y, ground[0],
				basis.x.z, basis.y.z, basis.z.z, point.y, tint.r, tint.g, tint.b, tint.a])
			copies += 1
	job.buffer = buffer
	job.count = copies
