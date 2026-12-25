class_name PlantField
extends Node3D
## Many copies of one plant: 64 m blocks with a near, middle and far mesh, and solid trunks around the player.

const BLOCK := 64.0
const FAR_END := 1500.0
## Metres the camera moves before the copies are sorted into levels again.
const STEP := 3.0
## Half the width of the dissolve between near and middle, and between later levels.
const NEAR_BLEND := 3.0
const LATE_BLEND := 8.0
## Trees farther than this throw no shadow that anyone would miss.
const SHADOW_REACH := 90.0
const SOLID_ON := 60.0
const SOLID_OFF := 75.0

var id := ""

var _copies: Array[Transform3D] = []
var _tints: Array[Color] = []
var _blocks: Array[Dictionary] = []
var _bands: Array[Vector2] = []   # from and to distance of each level
var _seen := Vector3.INF


func _ready() -> void:
	Graphics.changed.connect(_rebuild)


## Positions are in this node's space. Colours tint single copies; their alpha is the strength.
func setup(plant_id: String, transforms: Array[Transform3D], colors: Array[Color] = []) -> void:
	id = plant_id
	_copies = transforms
	_tints = colors
	_rebuild()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := to_local(camera.global_position)
	if eye.distance_to(_seen) < STEP:
		return
	_seen = eye
	for block in _blocks:
		_sort(block, eye)


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	_blocks.clear()
	_seen = Vector3.INF
	if id.is_empty():
		return
	_bands = _level_bands()
	var cells := {}
	for i in _copies.size():
		var origin := _copies[i].origin
		var cell := Vector2i(floori(origin.x / BLOCK), floori(origin.z / BLOCK))
		if not cells.has(cell):
			cells[cell] = PackedInt32Array()
		cells[cell].append(i)
	for cell: Vector2i in cells:
		_blocks.append(_make_block(cells[cell]))


func _level_bands() -> Array[Vector2]:
	var reach: float = Graphics.now.tree_range
	var ends: Array[float] = []
	match Plants.TABLE[id].kind:
		"tree":
			ends = [reach * 0.25, reach, FAR_END]
		"rock":
			ends = [reach * 0.25, FAR_END]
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
	var bounds := AABB(_copies[members[0]].origin, Vector3.ZERO)
	for i in members:
		bounds = bounds.expand(_copies[i].origin)
	var nodes: Array[MultiMeshInstance3D] = []
	for level in _bands.size():
		nodes.append(_make_node(level, members.size(), bounds))
	if Plants.TABLE[id].kind == "tree":
		nodes.append(_make_shadow_node(members.size(), bounds))
	return {"members": members, "bounds": bounds, "nodes": nodes, "whole": [false, false, false, false], "body": null}


## Near trees throw the shadow of their lighter mesh: it looks the same on the ground at a third of the cost.
func _make_shadow_node(count: int, bounds: AABB) -> MultiMeshInstance3D:
	var node := _make_node(0, count, bounds)
	node.multimesh.mesh = Plants.mesh(id, 1)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return node


func _make_node(level: int, count: int, bounds: AABB) -> MultiMeshInstance3D:
	var fade_in := Vector2(-2.0, -1.0)
	if level > 0:
		fade_in = Vector2.ONE * _bands[level].x + Vector2(-1, 1) * _blend(level - 1)
	var fade_out := Vector2.ONE * _bands[level].y + Vector2(-1, 1) * _blend(level)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = not _tints.is_empty()
	multimesh.mesh = Plants.banded_mesh(id, level, fade_in, fade_out)
	multimesh.instance_count = count
	multimesh.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	var span := bounds.size.length() * 0.5 + _blend(level) + STEP + 10.0
	node.visibility_range_begin = maxf(0.0, _bands[level].x - span)
	node.visibility_range_end = _bands[level].y + span
	var kind: String = Plants.TABLE[id].kind
	if level == 2 or kind in ["grass", "flat"] or (level == 0 and kind == "tree"):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 1.0
	node.visible = false
	add_child(node)
	return node


## Puts each copy of a block into the levels its distance calls for.
func _sort(block: Dictionary, eye: Vector3) -> void:
	var bounds: AABB = block.bounds
	var closest := eye.distance_to(eye.clamp(bounds.position, bounds.end))
	var farthest := 0.0
	for corner in 8:
		farthest = maxf(farthest, eye.distance_to(bounds.get_endpoint(corner)))
	var members: PackedInt32Array = block.members
	for k: int in block.nodes.size():
		# The node past the last level is the near trees' shadow.
		var level := k if k < _bands.size() else 0
		var from := _bands[level].x - (_blend(level - 1) + STEP if level > 0 else 1.0)
		var to := _bands[level].y + (_blend(level) + STEP if k < _bands.size() else 0.0)
		var node: MultiMeshInstance3D = block.nodes[k]
		if farthest < from or closest > to:
			node.visible = false
			block.whole[k] = false
			continue
		if level == 1 and k < _bands.size():
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if closest < SHADOW_REACH else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var all := closest >= from and farthest <= to
		if all and block.whole[k]:
			node.visible = true
			continue
		block.whole[k] = all
		var shown := 0
		for i in members:
			var distance := eye.distance_to(_copies[i].origin)
			if distance >= from and distance <= to:
				node.multimesh.set_instance_transform(shown, _copies[i])
				if not _tints.is_empty():
					node.multimesh.set_instance_custom_data(shown, _tints[i])
				shown += 1
		node.multimesh.visible_instance_count = shown
		node.visible = shown > 0
	_update_solid(block, closest)


func _update_solid(block: Dictionary, closest: float) -> void:
	if Plants.TABLE[id].solid == "":
		return
	if block.body == null and closest < SOLID_ON:
		block.body = _make_body(block.members)
	elif block.body != null and closest > SOLID_OFF:
		block.body.queue_free()
		block.body = null


func _make_body(members: PackedInt32Array) -> StaticBody3D:
	var plant: Dictionary = Plants.TABLE[id]
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var rock: Shape3D = Plants.mesh(id, 1).create_trimesh_shape() if plant.solid == "mesh" else null
	var cylinders := {}
	for i in members:
		var copy := _copies[i]
		var shape := CollisionShape3D.new()
		if rock != null:
			shape.shape = rock
			shape.transform = copy
		else:
			var scale_step := snappedf(copy.basis.get_scale().y, 0.1)
			if not cylinders.has(scale_step):
				var cylinder := CylinderShape3D.new()
				cylinder.radius = plant.radius * scale_step
				cylinder.height = plant.height * scale_step
				cylinders[scale_step] = cylinder
			shape.shape = cylinders[scale_step]
			shape.position = copy.origin + Vector3.UP * plant.height * scale_step * 0.5
		body.add_child(shape)
	add_child(body)
	return body
