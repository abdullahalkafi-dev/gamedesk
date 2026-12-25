extends RefCounted
## Is a parking spot usable: flat dry ground, nothing in it, room to drive off, clear of doors, villagers and trees.
## The vehicle test asks this about every parked car, and a new spot can be searched for with it.

const SIZE := Vector2(2.5, 5.0)                  # width and length kept free
const LEVEL_WITHIN := 0.5                        # metres the ground may differ under the four wheels
const AHEAD := 7.0                               # metres that must be open in front or behind
const DOOR_ROOM := 3.0                           # from markers: doors, spawn points, spots of things
const PLANT_ROOM := 3.0
const SOFT := ["fern", "flower", "petals", "grass", "lotus"]

var _world: World3D
var _terrain: Node
var _layers: GDScript
var _markers: Array[Vector3] = []
var _people: Array[Vector3] = []
var _plants: Array[Vector2] = []


func _init(main: Node) -> void:
	_world = main.get_viewport().find_world_3d()
	_terrain = main.get_node("Island/Terrain")
	_layers = load("res://core/layers.gd")
	for marker: Marker3D in main.get_node("Island/Places").find_children("*", "Marker3D", true, false):
		_markers.append(marker.global_position)
	for person: Node3D in main.get_node("Island/Villagers").people:
		_people.append(person.global_position)
	var names: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/terrain/plants.json"))
	var data := FileAccess.get_file_as_bytes("res://world/terrain/plants.r32").to_float32_array()
	var at := 0
	for plant: String in names:
		var soft := SOFT.any(func(s: String) -> bool: return plant.begins_with(s))
		for i in int(names[plant]):
			if not soft:
				_plants.append(Vector2(data[at], data[at + 2]))
			at += 5


## What is wrong with it, empty when nothing is. `own` is the parked vehicle itself.
func fault(at: Vector3, yaw: float, own: Array[RID] = []) -> String:
	var turn := Basis(Vector3.UP, yaw)
	var space := _world.direct_space_state
	var low := INF
	var high := -INF
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var point := at + turn * Vector3(corner.x * 0.9, 0, corner.y * 1.7)
		var ground := maxf(float(_terrain.height_at(point.x, point.z)), at.y - 1.5)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(point.x, at.y + 1.6, point.z), Vector3(point.x, ground - 0.5, point.z), _layers.WORLD, own)
		var hit := space.intersect_ray(ray)
		var floor_: float = hit.position.y if hit else ground
		low = minf(low, floor_)
		high = maxf(high, floor_)
	if high - low > LEVEL_WITHIN:
		return "uneven %.2f" % (high - low)
	if low < 0.35:
		return "wet"
	var middle := Vector3(at.x, high + 1.15, at.z)
	var inside := _in_box(middle, turn, Vector3(SIZE.x, 1.6, SIZE.y), 0xFFFFFFFF, own)
	if inside:
		return "something in it: %s" % inside
	var door := _in_box(middle, turn, Vector3(SIZE.x + 1.2, 1.6, SIZE.y + 0.6), _layers.INTERACT | _layers.PLAYER, own)
	if door:
		return "blocks %s" % door
	var ahead := _in_box(at + turn * Vector3(0, 0, SIZE.y / 2 + AHEAD / 2) + Vector3.UP * (high - at.y + 1.4), turn, Vector3(2.2, 1.2, AHEAD), _layers.WORLD | _layers.VEHICLE, own)
	var behind := _in_box(at + turn * Vector3(0, 0, -SIZE.y / 2 - AHEAD / 2) + Vector3.UP * (high - at.y + 1.4), turn, Vector3(2.2, 1.2, AHEAD), _layers.WORLD | _layers.VEHICLE, own)
	if ahead and behind:
		return "boxed in by %s and %s" % [ahead, behind]
	var inverse := Transform3D(turn, at).affine_inverse()
	for marker in _markers:
		var local := inverse * marker
		if absf(local.y) < 3.0 and Vector2(maxf(absf(local.x) - SIZE.x / 2, 0), maxf(absf(local.z) - SIZE.y / 2, 0)).length() < DOOR_ROOM - 1.5:
			return "on a marker"
	for person in _people:
		if Vector2(person.x - at.x, person.z - at.z).length() < 4.0:
			return "beside a villager"
	for plant in _plants:
		var local := inverse * Vector3(plant.x, at.y, plant.y)
		if Vector2(maxf(absf(local.x) - 1.0, 0), maxf(absf(local.z) - 2.3, 0)).length() < PLANT_ROOM - 1.5:
			return "tree"
	return ""


func _in_box(middle: Vector3, turn: Basis, size: Vector3, mask: int, own: Array[RID]) -> String:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size
	query.shape = box
	query.transform = Transform3D(turn, middle)
	query.collision_mask = mask
	query.collide_with_areas = true
	query.exclude = own
	for found: Dictionary in _world.direct_space_state.intersect_shape(query, 8):
		if (found.collider as Node).name != &"Side":       # the neighbours' own room to get in
			return String((found.collider as Node).name)
	return ""
