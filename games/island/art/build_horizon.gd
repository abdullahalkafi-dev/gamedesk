extends SceneTree
## Makes world/horizon.res: the snow mountain far behind the island and small islands in the haze.
## godot --headless --path games/island -s art/build_horizon.gd

## x, z, radius, height, roughness, snow line (share of the height)
const HILLS: Array[Array] = [
	[-2500.0, -3300.0, 2100.0, 980.0, 0.30, 0.56],
	[-900.0, -3900.0, 900.0, 210.0, 0.9, 9.0],
	[-3900.0, -1500.0, 800.0, 170.0, 0.9, 9.0],
	[1900.0, -3300.0, 1000.0, 260.0, 1.0, 9.0],
	[3400.0, -1600.0, 620.0, 130.0, 1.0, 9.0],
	[3000.0, 700.0, 330.0, 85.0, 1.0, 9.0],
	[-2700.0, 1500.0, 420.0, 70.0, 1.0, 9.0],
	[1500.0, 3000.0, 520.0, 90.0, 1.0, 9.0],
	[-1000.0, 3300.0, 380.0, 55.0, 1.0, 9.0],
]


func _initialize() -> void:
	var ridges := FastNoiseLite.new()
	ridges.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridges.fractal_octaves = 5
	ridges.frequency = 0.0016
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := 0
	for hill in HILLS:
		var great: bool = hill[3] > 500.0
		var around := 288 if great else 96
		var rings := 90 if great else 26
		for r in rings + 1:
			for a in around + 1:
				var out := pow(r / float(rings), 0.8)
				var turn := TAU * a / around
				var at := Vector2(cos(turn), sin(turn)) * out * float(hill[2])
				var height := _height(hill, ridges, at, turn, out, great)
				surface.set_color(Color(height / float(hill[3]), hill[5], 0))
				surface.add_vertex(Vector3(hill[0] + at.x, height, hill[1] + at.y))
		for r in rings:
			for a in around:
				var i := first + r * (around + 1) + a
				for n: int in [i, i + around + 1, i + 1, i + 1, i + around + 1, i + around + 2]:
					surface.add_index(n)
		first += (rings + 1) * (around + 1)
	surface.generate_normals()
	var mesh := surface.commit()
	mesh.surface_set_material(0, load("res://world/horizon.tres"))
	ResourceSaver.save(mesh, "res://world/horizon.res", ResourceSaver.FLAG_COMPRESS)
	print("horizon: ", mesh.surface_get_array_index_len(0) / 3, " triangles")
	quit()


func _height(hill: Array, ridges: FastNoiseLite, at: Vector2, turn: float, out: float, great: bool) -> float:
	var x: float = hill[0]
	var z: float = hill[1]
	if great:  # a volcano: steep top with a small crater, long flat foot, gullies running down
		var cone := (exp(-out * 3.3) - exp(-3.3)) / (1.0 - exp(-3.3))
		cone = minf(cone, 0.86 + out * 0.5)
		var gully := ridges.get_noise_2d(cos(turn) * 900.0 + at.x * 0.25, sin(turn) * 900.0 + at.y * 0.25)
		return hill[3] * (cone + gully * hill[4] * 0.16 * smoothstep(0.02, 0.25, out) * (1.0 - out)) - out * 12.0
	var body := pow(maxf(1.0 - out, 0.0), 1.3)
	return hill[3] * body * (0.65 + hill[4] * 0.55 * ridges.get_noise_2d(x + at.x * 2.0, z + at.y * 2.0)) - out * 12.0
