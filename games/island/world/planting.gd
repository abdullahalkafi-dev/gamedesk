class_name Planting
extends Node3D
## Everything that grows: trees, bushes and rocks from the plan of tools/place_plants.py, the trees that
## places ask for with markers named Tree_<plant>, and grass and rice around the camera.

const FOLDER := "res://world/terrain/"
const MARKER := "Tree_"
const FIELDS := 5  # numbers per plant in the plan
## Short marker names and the plants they may become.
const KINDS: Dictionary[String, Array] = {
	"sakura": ["sakura_mid", "sakura_mid", "sakura_old", "sakura_young", "sakura_weep"], "pine": ["pine_cloud"],
	"bamboo": ["bamboo_clump_a", "bamboo_clump_b"], "banana": ["banana_a", "banana_b"], "coconut": ["coconut_a", "coconut_b"],
	"mango": ["mango_a", "mango_b"], "dead": ["dead_a", "dead_b", "dead_c"],
}
const NOTHING: Array = [0.0, Vector3.UP, 0.0]

var _grass: Image
var _player_at := Vector3.INF


func _ready() -> void:
	_grass = (load(FOLDER + "grass.png") as Texture2D).get_image()
	var plants := _plan()
	_add_markers(plants)
	for id: String in plants:
		var field := PlantField.new()
		field.name = id
		add_child(field)
		var copies: Array[Transform3D] = plants[id]
		field.setup(id, copies)
	if OS.has_feature("dedicated_server"):
		return
	_add_grass("grass_short", _meadow, 0.42)
	_add_grass("grass_tall", _tall, 1.3)
	_add_grass("rice_young", _young_rice, 0.34)
	_add_grass("rice_gold", _gold_rice, 0.34)


## Grass bends away from where this PC's player stands.
func _process(_delta: float) -> void:
	if Player.mine and Player.mine.global_position != _player_at:
		_player_at = Player.mine.global_position
		RenderingServer.global_shader_parameter_set("player_pos", _player_at)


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


## Tree_sakura_old_3 becomes one more "sakura_old" where the marker stands, Tree_sakura_12 any of the cherry trees.
func _add_markers(plants: Dictionary[String, Array]) -> void:
	for marker: Node3D in get_tree().root.find_children(MARKER + "*", "Marker3D", true, false):
		var id := _plant_for(String(marker.name).trim_prefix(MARKER))
		if id.is_empty():
			push_warning("no plant for the marker %s" % marker.get_path())
			continue
		if not plants.has(id):
			var none: Array[Transform3D] = []
			plants[id] = none
		plants[id].append(marker.global_transform)


func _plant_for(asked: String) -> String:
	var id := asked
	while not Plants.TABLE.has(id) and not KINDS.has(id):
		if not id.contains("_"):
			return ""
		id = id.substr(0, id.rfind("_"))
	return KINDS[id][absi(hash(asked)) % KINDS[id].size()] if KINDS.has(id) else id


func _add_grass(id: String, sampler: Callable, spacing: float) -> void:
	var field := GrassField.new()
	field.name = "grass_" + id
	add_child(field)
	field.setup(id, sampler, spacing)


func _meadow(point: Vector2) -> Array:
	return _grown(point, _grass_at(point).r)


func _tall(point: Vector2) -> Array:
	return _grown(point, _grass_at(point).b * 0.8)


## The northern terraces are young and green, the southern fields are ripe.
func _young_rice(point: Vector2) -> Array:
	return _grown(point, _grass_at(point).g if point.y < 0.0 else 0.0)


func _gold_rice(point: Vector2) -> Array:
	return _grown(point, _grass_at(point).g if point.y > 0.0 else 0.0)


func _grown(point: Vector2, share: float) -> Array:
	if share < 0.04:
		return NOTHING
	return [Terrain.current.height_at(point.x, point.y), Terrain.current.normal_at(point.x, point.y), share]


## The map from tools/build_cover.py, one pixel a metre.
func _grass_at(point: Vector2) -> Color:
	var side := _grass.get_width()
	return _grass.get_pixel(clampi(int(point.x + side * 0.5), 0, side - 1), clampi(int(point.y + side * 0.5), 0, side - 1))
