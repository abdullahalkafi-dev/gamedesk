extends Node3D
## Test stand for the plants, used with tests/shot.gd (add floor=0 for grove and bench).
## show=id,id gap=8 [level=0]   plants in a row
## grove=1                      a sakura grove with grass, shrubs, rocks and a pond
## bench=2000 [plants=0]        many mixed trees and full grass; plants=0 leaves the bare ground to compare

const AREA := 400.0
const GRASS := Color(0.16, 0.22, 0.05, 0.85)

var _args := {"show": "sakura_old", "gap": "12", "plants": "1"}
var _random := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	_random.seed = 7
	_noise.frequency = 0.08
	if _args.has("grove"):
		_ground()
		_grove()
	elif _args.has("bench"):
		_ground()
		if _args.plants == "1":
			_bench(int(_args.bench))
	elif _args.has("levels"):
		_levels()
	else:
		_row()


func _row() -> void:
	var ids: PackedStringArray = _args.show.split(",")
	for i in ids.size():
		var node := MeshInstance3D.new()
		node.mesh = Plants.mesh(ids[i], int(_args.get("level", "0")))
		node.position.x = (i - (ids.size() - 1) * 0.5) * float(_args.gap)
		add_child(node)


## Near, middle and far of each plant, one behind the other, to compare colour and size.
func _levels() -> void:
	var ids: PackedStringArray = _args.show.split(",")
	for i in ids.size():
		for level in 3:
			var node := MeshInstance3D.new()
			node.mesh = Plants.mesh(ids[i], level)
			node.position.x = i * 3.0 * float(_args.gap) + level * float(_args.gap)
			add_child(node)


func _ground() -> void:
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1400, 1400)
	mesh.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://textures/leafy_grass_diffuse.jpg")
	material.albedo_color = Color(0.62, 0.74, 0.45)
	material.uv1_scale = Vector3.ONE * 500
	material.roughness = 0.95
	mesh.material_override = material
	add_child(mesh)


func _sample(point: Vector2) -> Array:
	var patch := _noise.get_noise_2d(point.x, point.y)
	return [0.0, Vector3.UP, clampf(0.85 + patch, 0.0, 1.0), GRASS]


func _field(id: String, copies: Array[Transform3D]) -> void:
	var field := PlantField.new()
	add_child(field)
	field.setup(id, copies)


func _place(x: float, z: float, id: String, turn := -1.0) -> Transform3D:
	var sizes: Vector2 = Plants.TABLE[id].scale
	var basis := Basis(Vector3.UP, _random.randf() * TAU if turn < 0.0 else turn)
	return Transform3D(basis.scaled(Vector3.ONE * _random.randf_range(sizes.x, sizes.y)), Vector3(x, 0, z))


func _scatter(id: String, count: int, centre: Vector2, inner: float, outer: float) -> void:
	var copies: Array[Transform3D] = []
	for i in count:
		var p := centre + Vector2.from_angle(_random.randf() * TAU) * sqrt(_random.randf_range(inner * inner, outer * outer))
		copies.append(_place(p.x, p.y, id))
	_field(id, copies)


func _grass_field(id: String, spacing: float, sample: Callable) -> void:
	var field := GrassField.new()
	add_child(field)
	field.setup(id, sample, spacing)


func _grove() -> void:
	var spots := {
		"sakura_old": [Vector2(-9, -12), Vector2(17, -30)],
		"sakura_mid": [Vector2(8, -8), Vector2(-16, -30), Vector2(2, -38), Vector2(-27, -14), Vector2(27, -14)],
		"sakura_young": [Vector2(-4, -24), Vector2(12, -20), Vector2(-22, -2)],
		"sakura_weep": [Vector2(12, 2), Vector2(-14, -48)],
		"pine_cloud": [Vector2(-18, 6)],
		"maple_red": [Vector2(23, -4)],
	}
	for id: String in spots:
		var copies: Array[Transform3D] = []
		for p: Vector2 in spots[id]:
			copies.append(_place(p.x, p.y, id))
		_field(id, copies)
	for id: String in ["sakura_mid", "sakura_young", "sakura_old"]:
		_scatter(id, 45, Vector2(0, -40), 34.0, 230.0)
	_scatter("cedar", 120, Vector2(0, -40), 150.0, 320.0)
	_scatter("bamboo_clump_a", 14, Vector2(38, -40), 0.0, 18.0)
	for id: String in ["bush_a", "bush_c", "hydrangea", "fern"]:
		_scatter(id, 16, Vector2(0, -16), 9.0, 34.0)
	for id: String in ["flower_a", "flower_b", "flower_c"]:
		_scatter(id, 40, Vector2(0, -10), 3.0, 30.0)
	_scatter("boulder_b", 6, Vector2(0, -16), 8.0, 28.0)
	_scatter("boulder_d", 14, Vector2(0, -8), 4.0, 24.0)
	_scatter("petals_ground", 90, Vector2(-9, -12), 0.0, 8.0)
	_scatter("petals_ground", 60, Vector2(8, -8), 0.0, 6.0)
	for id: String in ["lotus", "water_hyacinth", "petals_water"]:
		_scatter(id, 12, Vector2(-22, 24), 0.0, 8.0)
	_scatter("reed", 30, Vector2(-22, 24), 7.0, 10.0)
	_scatter("river_stones", 8, Vector2(-22, 24), 8.0, 10.0)
	for id: String in ["dead_a", "dead_b", "dead_c", "thorn"]:
		_scatter(id, 9, Vector2(45, 30), 0.0, 16.0)
	for p: Vector3 in [Vector3(-9, 5, -12), Vector3(8, 4, -8)]:
		var petals: Node3D = load("res://nature/falling_petals.tscn").instantiate()
		petals.position = p
		add_child(petals)
	_grass_field("grass_short", 0.38, _sample)
	_grass_field("grass_tall", 1.3, func(point: Vector2) -> Array:
		return [0.0, Vector3.UP, clampf(_noise.get_noise_2d(point.x + 90.0, point.y) * 2.5, 0.0, 1.0), GRASS])


func _bench(count: int) -> void:
	var ids: Array = Plants.ids().filter(func(id: String) -> bool: return Plants.TABLE[id].kind == "tree")
	var copies := {}
	var side := ceili(sqrt(count))
	var gap := AREA / side
	for i in (count if _args.get("trees", "1") == "1" else 0):
		var x := (i % side + _random.randf() * 0.8) * gap - AREA * 0.5
		var z := (i / side + _random.randf() * 0.8) * gap - AREA * 0.5
		# One kind rules each part of the wood, as in a real one.
		var kind := int((_noise.get_noise_2d(x * 0.12, z * 0.12) + 1.0) * 23.0) % ids.size()
		if _random.randf() < 0.15:
			kind = _random.randi() % ids.size()
		if Vector2(x, z).length() < 5.0:
			continue
		if not copies.has(ids[kind]):
			copies[ids[kind]] = [] as Array[Transform3D]
		copies[ids[kind]].append(_place(x, z, ids[kind]))
	for id: String in copies:
		_field(id, copies[id])
	if _args.get("grass", "1") == "1":
		_grass_field("grass_short", 0.42, _sample)
