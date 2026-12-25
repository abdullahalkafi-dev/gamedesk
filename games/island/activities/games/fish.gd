class_name Fish
## The fish of the island: where they live, how big they get, how they look and their models.

## length: smallest and biggest in cm. deep: height of the body per length. weight: how often it bites.
const ALL := [
	{"name": "Rui", "water": ["river", "pond"], "length": [30, 90], "weight": 10, "deep": 0.27, "back": Color(0.22, 0.27, 0.22), "belly": Color(0.78, 0.72, 0.62), "fin": Color(0.6, 0.3, 0.25)},
	{"name": "Katla", "water": ["pond", "river"], "length": [35, 110], "weight": 6, "deep": 0.36, "back": Color(0.2, 0.22, 0.24), "belly": Color(0.75, 0.75, 0.72), "fin": Color(0.25, 0.26, 0.28)},
	{"name": "Mrigal", "water": ["pond"], "length": [28, 75], "weight": 8, "deep": 0.23, "back": Color(0.32, 0.3, 0.2), "belly": Color(0.82, 0.76, 0.6), "fin": Color(0.7, 0.4, 0.22)},
	{"name": "Hilsa", "water": ["river"], "length": [28, 60], "weight": 6, "deep": 0.29, "back": Color(0.2, 0.33, 0.4), "belly": Color(0.88, 0.9, 0.93), "fin": Color(0.5, 0.56, 0.62)},
	{"name": "Koi", "water": ["pond"], "length": [10, 24], "weight": 10, "deep": 0.33, "back": Color(0.24, 0.3, 0.12), "belly": Color(0.66, 0.6, 0.28), "fin": Color(0.32, 0.3, 0.14)},
	{"name": "Ayu", "water": ["river"], "length": [12, 30], "weight": 9, "deep": 0.2, "back": Color(0.3, 0.38, 0.18), "belly": Color(0.86, 0.86, 0.74), "fin": Color(0.82, 0.68, 0.2)},
	{"name": "Iwana", "water": ["river"], "length": [18, 45], "weight": 4, "deep": 0.21, "back": Color(0.24, 0.2, 0.14), "belly": Color(0.85, 0.62, 0.3), "fin": Color(0.8, 0.45, 0.18)},
	{"name": "Pabda", "water": ["river", "pond"], "length": [12, 30], "weight": 7, "deep": 0.18, "whiskers": true, "back": Color(0.48, 0.52, 0.5), "belly": Color(0.9, 0.9, 0.86), "fin": Color(0.6, 0.62, 0.58)},
	{"name": "Magur", "water": ["pond"], "length": [18, 45], "weight": 6, "deep": 0.17, "whiskers": true, "back": Color(0.1, 0.08, 0.07), "belly": Color(0.45, 0.36, 0.3), "fin": Color(0.14, 0.1, 0.08)},
	{"name": "Boal", "water": ["river"], "length": [45, 130], "weight": 2, "deep": 0.19, "whiskers": true, "back": Color(0.26, 0.28, 0.24), "belly": Color(0.82, 0.8, 0.7), "fin": Color(0.34, 0.34, 0.28)},
	{"name": "Shol", "water": ["pond"], "length": [25, 70], "weight": 4, "deep": 0.18, "back": Color(0.12, 0.16, 0.08), "belly": Color(0.6, 0.56, 0.4), "fin": Color(0.2, 0.22, 0.12)},
	{"name": "Tilapia", "water": ["pond"], "length": [15, 38], "weight": 9, "deep": 0.38, "back": Color(0.24, 0.28, 0.3), "belly": Color(0.7, 0.68, 0.66), "fin": Color(0.62, 0.25, 0.3)},
]


## A fish for this water, common ones more often: {"id", "cm"}. Big ones are rarer.
static func pick(water: String) -> Dictionary:
	var total := 0
	for fish: Dictionary in ALL:
		if water in fish.water:
			total += fish.weight
	var roll := randi() % total
	for id in ALL.size():
		if water in ALL[id].water:
			roll -= ALL[id].weight
			if roll < 0:
				return {"id": id, "cm": roundi(lerpf(ALL[id].length[0], ALL[id].length[1], pow(randf(), 1.8)))}
	return {"id": 0, "cm": 30}


## Head towards +X, one unit long times `metres`.
static func model(id: int, metres: float) -> Node3D:
	var spec: Dictionary = ALL[id]
	var fish := Node3D.new()
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.roughness = 0.35
	skin.metallic = 0.25
	GameKit.add(fish, _body(spec), skin)
	var fin := StandardMaterial3D.new()
	fin.albedo_color = spec.fin
	fin.cull_mode = BaseMaterial3D.CULL_DISABLED
	fin.roughness = 0.5
	var deep: float = spec.deep
	_fin(fish, fin, [Vector2(-0.38, 0.0), Vector2(-0.52, deep * 0.62), Vector2(-0.45, 0.0), Vector2(-0.52, -deep * 0.62)])
	_fin(fish, fin, [Vector2(0.12, deep * 0.44), Vector2(-0.04, deep * 0.82), Vector2(-0.2, deep * 0.38)])
	_fin(fish, fin, [Vector2(-0.08, -deep * 0.42), Vector2(-0.22, -deep * 0.7), Vector2(-0.24, -deep * 0.3)])
	var black := GameKit.paint(Color(0.02, 0.02, 0.02), 0.1)
	for side: float in [-1.0, 1.0]:
		var z := side * _half(0.36, deep) * 0.55
		GameKit.ball(fish, 0.021, GameKit.paint(Color(0.85, 0.7, 0.3), 0.3), Vector3(0.38, deep * 0.1, z * 0.96))
		GameKit.ball(fish, 0.012, black, Vector3(0.383, deep * 0.1, z * 1.28))
		if spec.get("whiskers", false):
			GameKit.rod(fish, 0.004, 0.001, 0.2, fin, Vector3(0.44, -deep * 0.2, side * 0.07), Vector3(side * 0.9, 0, 0.9))
	fish.scale = Vector3.ONE * metres
	return fish


## Half the height of the body at `x` from tail (-0.4) to nose (0.5).
static func _half(x: float, deep: float) -> float:
	var t := clampf((x + 0.4) / 0.9, 0.0, 1.0)
	return maxf(sin(PI * pow(t, 0.85)) * deep * 0.5, deep * 0.09 if t < 0.5 else 0.0)


static func _body(spec: Dictionary) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const LONG := 20
	const ROUND := 16
	for i in LONG + 1:
		var x := -0.4 + 0.9 * i / LONG
		var half := _half(x, spec.deep)
		for j in ROUND + 1:
			var angle := TAU * j / ROUND
			var up := cos(angle)
			var color: Color = (spec.belly as Color).lerp(spec.back, smoothstep(-0.25, 0.6, up))
			if (i + j) % 2 == 0 and x < 0.24:
				color = color.darkened(0.08)     # scales
			tool.set_color(color)
			tool.add_vertex(Vector3(x, up * half, sin(angle) * half * 0.5))
	for i in LONG:
		for j in ROUND:
			var a := i * (ROUND + 1) + j
			for n: int in [a, a + ROUND + 1, a + 1, a + 1, a + ROUND + 1, a + ROUND + 2]:
				tool.add_index(n)
	tool.generate_normals()
	return tool.commit()


static func _fin(fish: Node3D, material: Material, points: Array) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, points.size() - 1):
		for p: Vector2 in [points[0], points[i], points[i + 1]]:
			tool.add_vertex(Vector3(p.x, p.y, 0))
	tool.generate_normals()
	GameKit.add(fish, tool.commit(), material)
