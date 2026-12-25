class_name PlantField
extends Node3D
## Many copies of one plant: near and middle meshes in 64 m blocks, far pictures in 384 m blocks, solid trunks everywhere.
## Which copies each mesh shows is worked out on a worker thread, so moving never stalls a frame.

const BLOCK := 64.0
## The far level needs no sorting, so it is drawn in large blocks: a thirty-sixth of the draw calls.
const FAR_BLOCK := 384.0
const FAR_END := 1500.0
## Metres the camera moves before the copies are sorted into levels again.
const STEP := 3.0
const UPLOAD_USEC := 1000
## Half the width of the dissolve between near and middle, and between later levels.
const NEAR_BLEND := 3.0
const LATE_BLEND := 8.0
## Trees farther than this throw no shadow that anyone would miss.
const SHADOW_REACH := 70.0

var id := ""

var _copies: Array[Transform3D] = []
var _tints: Array[Color] = []
var _blocks: Array[Dictionary] = []
var _bands: Array[Vector2] = []   # from and to distance of each level
var _sorted := 0   # how many levels the blocks sort; the one past them is the far level
var _far: Array[MultiMeshInstance3D] = []
var _meshes: Array[Mesh] = []   # one for each level, whose materials know the level's distances
var _seen := Vector3.INF
var _new_reach := false   # the graphics level changed; the distances follow when the worker is free
var _again := false   # the distances changed: sort again, but on the worker
var _task := -1
var _results: Array[Array] = []   # what the worker found to have changed, waiting to be shown
var _shapes: Array[Shape3D] = []
var _body: Array[StaticBody3D] = []


func _ready() -> void:
	Graphics.changed.connect(func() -> void: _new_reach = true)


## Positions are in this node's space. Colours tint single copies; their alpha is the strength.
func setup(plant_id: String, transforms: Array[Transform3D], colors: Array[Color] = []) -> void:
	id = plant_id
	_copies = transforms
	_tints = colors
	_rebuild()


func _exit_tree() -> void:
	_finish()


func _process(_delta: float) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		_finish()
	var camera := get_viewport().get_camera_3d()
	if camera == null or _blocks.is_empty():
		_show_results()
		return
	var eye := to_local(camera.global_position)
	var moved := eye.distance_to(_seen)
	var jump := moved > BLOCK and not _again
	_show_results(jump)
	if not _results.is_empty():
		return
	if _new_reach:
		_change_reach()
		moved = INF
	if moved < STEP:
		return
	var previous := _seen
	_seen = eye
	if jump and not _again:
		_sort_all(eye, Vector3.INF)
		_show_results(true)
	else:
		_again = false
		_task = WorkerThreadPool.add_task(_sort_all.bind(eye, previous))


## All levels of one block change together, so copies never disappear between uploads.
func _show_results(full := false) -> void:
	var until := Time.get_ticks_usec() + UPLOAD_USEC
	while not _results.is_empty():
		for result: Dictionary in _results.pop_back():
			_show(result)
		if not full and Time.get_ticks_usec() >= until:
			break


func _finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Another graphics level only moves the distances between the levels. Blocks, copies and meshes stay, so the
## game does not stand still: giving a filled MultiMesh another mesh would read its buffer back from the card.
func _change_reach() -> void:
	_new_reach = false
	if _blocks.is_empty():
		return
	_bands = _level_bands()
	_fade_meshes()
	for block in _blocks:
		for k: int in block.nodes.size():
			_set_reach(block.nodes[k], k if k < _sorted else 0, block.bounds)
	for node in _far:
		_set_reach(node, _sorted, node.get_meta("bounds"))
	_seen = Vector3.INF
	_again = true


func _rebuild() -> void:
	_finish()
	_results.clear()
	for child in get_children():
		if child is not StaticBody3D:
			child.queue_free()
	_blocks.clear()
	_far.clear()
	_new_reach = false
	_seen = Vector3.INF
	if id.is_empty():
		return
	_bands = _level_bands()
	_sorted = _bands.size() - (1 if _bands.back().y == FAR_END else 0)
	_meshes.clear()
	for level in _bands.size():
		# Rocks have no far mesh: their far level is the middle one.
		_meshes.append(Plants.own_mesh(id, mini(level, 1) if Plants.TABLE[id].kind == "rock" else level))
	_fade_meshes()
	var cells := _cells(BLOCK)
	for cell: Vector2i in cells:
		_blocks.append(_make_block(cells[cell]))
	if _sorted < _bands.size():
		var far := _cells(FAR_BLOCK)
		for cell: Vector2i in far:
			_make_far(far[cell])
	if _body.is_empty() and Plants.TABLE[id].solid != "":
		for cell: Vector2i in cells:
			_body.append(_make_body(cells[cell]))


func _cells(size: float) -> Dictionary:
	var cells := {}
	for i in _copies.size():
		var origin := _copies[i].origin
		var cell := Vector2i(floori(origin.x / size), floori(origin.z / size))
		if not cells.has(cell):
			cells[cell] = PackedInt32Array()
		cells[cell].append(i)
	return cells


func _level_bands() -> Array[Vector2]:
	var reach: float = Graphics.now.tree_range
	var ends: Array[float] = []
	match Plants.TABLE[id].kind:
		"tree":
			ends = [reach * 0.25, reach, FAR_END]
		"rock":
			# The middle level is the one that still throws shadows.
			ends = [reach * 0.25, reach * 0.5, FAR_END]
		"grass":
			ends = [Graphics.now.grass_range * 0.3, Graphics.now.grass_range]
		"flat":
			ends = [reach * 0.3]
		_:
			ends = [reach * 0.2, reach * 0.6]
	var bands: Array[Vector2] = []
	var start := 0.0
	for end in ends:
		bands.append(Vector2(start, end))
		start = end
	return bands


func _blend(boundary: int) -> float:
	return NEAR_BLEND if boundary == 0 else LATE_BLEND


func _make_block(members: PackedInt32Array) -> Dictionary:
	var bounds := _bounds(members)
	var nodes: Array[MultiMeshInstance3D] = []
	for level in _sorted:
		nodes.append(_make_node(level, members.size(), bounds))
	if Plants.TABLE[id].kind == "tree":
		nodes.append(_make_shadow_node(members.size(), bounds))
	# "shown" is what each node holds now, so that only changes reach the main thread.
	var shown: Array[PackedFloat32Array] = []
	shown.resize(nodes.size())
	return {"members": members, "bounds": bounds, "packed": _pack(members), "nodes": nodes, "shown": shown, "shadow": true}


## Holds every copy from the start: the shader drops the ones nearer than the far level.
func _make_far(members: PackedInt32Array) -> void:
	var bounds := _bounds(members)
	var node := _make_node(_sorted, members.size(), bounds)
	node.set_meta("bounds", bounds)
	_far.append(node)
	node.multimesh.buffer = _pack(members)
	node.multimesh.visible_instance_count = members.size()
	node.visible = true


func _bounds(members: PackedInt32Array) -> AABB:
	var bounds := AABB(_copies[members[0]].origin, Vector3.ZERO)
	for i in members:
		bounds = bounds.expand(_copies[i].origin)
	return bounds


func _pack(members: PackedInt32Array) -> PackedFloat32Array:
	var packed := PackedFloat32Array()
	for i in members:
		var copy := _copies[i]
		var b := copy.basis
		packed.append_array([b.x.x, b.y.x, b.z.x, copy.origin.x, b.x.y, b.y.y, b.z.y, copy.origin.y, b.x.z, b.y.z, b.z.z, copy.origin.z])
		if not _tints.is_empty():
			var tint := _tints[i]
			packed.append_array([tint.r, tint.g, tint.b, tint.a])
	return packed


## Near trees throw the shadow of their lighter mesh: it looks the same on the ground at a third of the cost.
func _make_shadow_node(count: int, bounds: AABB) -> MultiMeshInstance3D:
	var node := _make_node(0, count, bounds)
	node.multimesh.mesh = Plants.mesh(id, 1)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return node


func _make_node(level: int, count: int, bounds: AABB) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = not _tints.is_empty()
	multimesh.instance_count = count
	multimesh.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	multimesh.mesh = _meshes[level]
	node.multimesh = multimesh
	_set_reach(node, level, bounds)
	# Given here so that an upload does not work it out, from the unused end of the buffer as well.
	var reach := multimesh.mesh.get_aabb()
	multimesh.custom_aabb = bounds.grow(Plants.TABLE[id].scale.y * maxf(reach.position.length(), reach.end.length()))
	var kind: String = Plants.TABLE[id].kind
	if level == 2 or kind in ["grass", "flat"] or (level == 0 and kind == "tree"):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 1.0
	node.visible = false
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	return node


func _fade_meshes() -> void:
	for level in _bands.size():
		var fade_in := Vector2(-2.0, -1.0)
		if level > 0:
			fade_in = Vector2.ONE * _bands[level].x + Vector2(-1, 1) * _blend(level - 1)
		Plants.set_fade(_meshes[level], fade_in, Vector2.ONE * _bands[level].y + Vector2(-1, 1) * _blend(level))


func _set_reach(node: MultiMeshInstance3D, level: int, bounds: AABB) -> void:
	var span := bounds.size.length() * 0.5 + _blend(level) + STEP + 10.0
	node.visibility_range_begin = maxf(0.0, _bands[level].x - span)
	node.visibility_range_end = _bands[level].y + span


## Puts each copy of each block into the levels its distance calls for. Runs on a worker thread, so it
## touches no node: it only notes what _show has to change.
func _sort_all(eye: Vector3, previous: Vector3) -> void:
	var moved := eye.distance_to(previous)
	for block in _blocks:
		_sort(block, eye, moved)


func _sort(block: Dictionary, eye: Vector3, moved: float) -> void:
	var bounds: AABB = block.bounds
	var closest := eye.distance_to(eye.clamp(bounds.position, bounds.end))
	var farthest := ((eye - bounds.get_center()).abs() + bounds.size * 0.5).length()
	# Distances can change by at most the eye's movement.
	var low := closest - moved
	var high := farthest + moved
	var crosses := low <= SHADOW_REACH and high >= SHADOW_REACH
	for k: int in block.nodes.size():
		var level := k if k < _sorted else 0
		var from := _bands[level].x - (_blend(level - 1) + STEP if level > 0 else 1.0)
		var to := _bands[level].y + (_blend(level) + STEP if k < _sorted else 0.0)
		crosses = crosses or (low <= from and high >= from) or (low <= to and high >= to)
	if not crosses:
		return
	var results: Array[Dictionary] = []
	var members: PackedInt32Array = block.members
	var packed: PackedFloat32Array = block.packed
	var stride := packed.size() / members.size()
	for k: int in block.nodes.size():
		# The node past the last level is the near trees' shadow.
		var level := k if k < _sorted else 0
		var from := _bands[level].x - (_blend(level - 1) + STEP if level > 0 else 1.0)
		var to := _bands[level].y + (_blend(level) + STEP if k < _sorted else 0.0)
		if level == 1 and k < _sorted and block.shadow != (closest < SHADOW_REACH):
			block.shadow = closest < SHADOW_REACH
			results.append({"node": block.nodes[k], "shadow": block.shadow})
		var buffer := PackedFloat32Array()
		if farthest >= from and closest <= to:
			if closest >= from and farthest <= to:
				buffer = packed
			else:
				for j in members.size():
					var distance := eye.distance_to(_copies[members[j]].origin)
					if distance >= from and distance <= to:
						buffer.append_array(packed.slice(j * stride, (j + 1) * stride))
		if buffer == block.shown[k]:
			continue
		block.shown[k] = buffer
		var result := {"node": block.nodes[k], "count": buffer.size() / stride}
		if result.count > 0:
			result.buffer = buffer.duplicate()
			result.buffer.resize(packed.size())
		results.append(result)
	if not results.is_empty():
		_results.append(results)


func _show(result: Dictionary) -> void:
	var node: MultiMeshInstance3D = result.node
	if result.has("shadow"):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if result.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	if result.count > 0:
		node.multimesh.buffer = result.buffer
		node.multimesh.visible_instance_count = result.count
	node.visible = result.count > 0


## Collision is the same on every PC, wherever its camera is: the host's bots walk into far trunks too.
func _make_body(members: PackedInt32Array) -> StaticBody3D:
	var plant: Dictionary = Plants.TABLE[id]
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var rock: Shape3D = Plants.mesh(id, 1).create_trimesh_shape() if plant.solid == "mesh" else null
	if rock != null:
		_shapes.append(rock)
	var cylinders := {}
	for i in members:
		var copy := _copies[i]
		if rock != null:
			PhysicsServer3D.body_add_shape(body.get_rid(), rock.get_rid(), copy)
			continue
		var scale_step := snappedf(copy.basis.get_scale().y, 0.1)
		if not cylinders.has(scale_step):
			var cylinder := CylinderShape3D.new()
			cylinder.radius = plant.radius * scale_step
			cylinder.height = plant.height * scale_step
			cylinders[scale_step] = cylinder
			_shapes.append(cylinder)
		PhysicsServer3D.body_add_shape(body.get_rid(), cylinders[scale_step].get_rid(),
			Transform3D(Basis.IDENTITY, copy.origin + Vector3.UP * plant.height * scale_step * 0.5))
	add_child(body)
	return body
