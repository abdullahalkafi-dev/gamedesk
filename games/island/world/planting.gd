class_name Planting
extends Node3D
## Everything that grows: trees, bushes and rocks from the plan of tools/place_plants.py, the trees that
## places ask for with markers named Tree_<plant>, and grass and rice around the camera.

const FOLDER := "res://world/terrain/"
const MARKER := "Tree_"
const FIELDS := 5  # numbers per plant in the plan
const GRASS_LIMIT := 0.72   # steepest ground with grass, as rise over run


func _ready() -> void:
	var plants := _plan()
	_add_markers(plants)
	for id: String in plants:
		var field := PlantField.new()
		field.name = id
		add_child(field)
		var copies: Array[Transform3D] = plants[id]
		field.setup(id, copies)
	_add_grass("grass_short", _meadow, 0.42)
	_add_grass("rice_young", _young_rice, 0.34)
	_add_grass("rice_gold", _gold_rice, 0.34)


func _plan() -> Dictionary[String, Array]:
	var counts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "plants.json"))
	var numbers := FileAccess.get_file_as_bytes(FOLDER + "plants.r32").to_float32_array()
	var plants: Dictionary[String, Array] = {}
	var at := 0
	for id: String in counts:
		var copies: Array[Transform3D] = []
		for i in int(counts[id]):
			var turned := Basis(Vector3.UP, numbers[at + 3]).scaled(Vector3.ONE * numbers[at + 4])
			copies.append(Transform3D(turned, Vector3(numbers[at], numbers[at + 1], numbers[at + 2])))
			at += FIELDS
		plants[id] = copies
	return plants


## Tree_sakura_old_3 becomes one more "sakura_old" where the marker stands.
func _add_markers(plants: Dictionary[String, Array]) -> void:
	for marker: Node3D in get_tree().root.find_children(MARKER + "*", "Marker3D", true, false):
		var id := String(marker.name).trim_prefix(MARKER)
		while not Plants.TABLE.has(id) and id.contains("_"):
			id = id.substr(0, id.rfind("_"))
		if not Plants.TABLE.has(id):
			push_warning("no plant for the marker %s" % marker.get_path())
			continue
		if not plants.has(id):
			var none: Array[Transform3D] = []
			plants[id] = none
		plants[id].append(marker.global_transform)


func _add_grass(id: String, sampler: Callable, spacing: float) -> void:
	var field := GrassField.new()
	field.name = "grass_" + id
	add_child(field)
	field.setup(id, sampler, spacing)


func _meadow(point: Vector2) -> Array:
	var ground := Terrain.current
	var height := ground.height_at(point.x, point.y)
	if height < 1.0:
		return [height, Vector3.UP, 0.0]
	var mask := ground.mask_at(point.x, point.y)
	var share := (1.0 - mask.r * 2.0) * (1.0 - mask.g * 3.0) * (1.0 - mask.a) * smoothstep(1.0, 2.2, height) * (1.0 - mask.b * 0.6)
	if share <= 0.02:
		return [height, Vector3.UP, 0.0]
	var normal := ground.normal_at(point.x, point.y)
	return [height, normal, share * (1.0 - smoothstep(GRASS_LIMIT * 0.6, GRASS_LIMIT, sqrt(1.0 - normal.y * normal.y) / normal.y))]


func _young_rice(point: Vector2) -> Array:
	return _rice(point, point.y < 0.0)


func _gold_rice(point: Vector2) -> Array:
	return _rice(point, point.y > 0.0)


## The northern terraces are young and green, the southern fields are ripe.
func _rice(point: Vector2, here: bool) -> Array:
	var wet := Terrain.current.mask_at(point.x, point.y).g if here else 0.0
	return [Terrain.current.height_at(point.x, point.y) if wet > 0.5 else 0.0, Vector3.UP, smoothstep(0.5, 0.9, wet)]
