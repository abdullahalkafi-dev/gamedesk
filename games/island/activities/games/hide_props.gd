class_name HideProps
## The village things a hider can turn into: a clay pot, a crate, a basket and a paper lantern.

const NAMES := ["pot", "crate", "basket", "lantern"]


static func make(kind: int) -> Node3D:
	var thing := Node3D.new()
	match kind:
		0:
			var clay := Color(0.55, 0.24, 0.11)
			_turned(thing, [[0.05, 0.0], [0.24, 0.04], [0.34, 0.18], [0.36, 0.32], [0.3, 0.47], [0.16, 0.56], [0.15, 0.62], [0.21, 0.67], [0.17, 0.68], [0.11, 0.64]], clay, clay.darkened(0.45), 0.8)
		1:
			var board := GameKit.wood(Color(0.72, 0.52, 0.32))
			var frame := GameKit.wood(Color(0.45, 0.3, 0.18))
			GameKit.box(thing, Vector3(0.66, 0.66, 0.66), board, Vector3(0, 0.33, 0))
			for x: float in [-0.32, 0.32]:
				for z: float in [-0.32, 0.32]:
					GameKit.box(thing, Vector3(0.08, 0.7, 0.08), frame, Vector3(x, 0.35, z))
				for y: float in [0.04, 0.66]:
					GameKit.box(thing, Vector3(0.07, 0.08, 0.66), frame, Vector3(x, y, 0))
					GameKit.box(thing, Vector3(0.66, 0.08, 0.07), frame, Vector3(0, y, x))
			for face: float in [-0.335, 0.335]:
				GameKit.box(thing, Vector3(0.8, 0.07, 0.015), frame, Vector3(0, 0.35, face), Vector3(0, 0, 0.78))
		2:
			var straw := Color(0.72, 0.55, 0.28)
			var profile := [[0.04, 0.0], [0.24, 0.02]]
			for i in 11:
				profile.append([0.26 + i * 0.016 + (0.012 if i % 2 else 0.0), 0.05 + i * 0.036])
			profile.append_array([[0.45, 0.47], [0.4, 0.46], [0.3, 0.3], [0.03, 0.28]])
			_turned(thing, profile, straw, straw.darkened(0.4), 0.95)
		_:
			var paper := Color(0.9, 0.34, 0.18)
			var profile := [[0.05, 0.1], [0.16, 0.12]]
			for i in 13:
				var t := i / 12.0
				profile.append([0.2 + sin(PI * t) * 0.14 + (0.008 if i % 2 else 0.0), 0.15 + t * 0.55])
			profile.append_array([[0.14, 0.72], [0.02, 0.73]])
			_turned(thing, profile, paper, paper.darkened(0.12), 0.7, 0.35)
			var black := GameKit.paint(Color(0.06, 0.05, 0.05), 0.5)
			GameKit.rod(thing, 0.17, 0.15, 0.09, black, Vector3(0, 0.1, 0))
			GameKit.rod(thing, 0.15, 0.13, 0.08, black, Vector3(0, 0.73, 0))
	return thing


## A shape turned on a wheel from [radius, height] pairs, with rings in a second colour.
static func _turned(parent: Node3D, profile: Array, colour: Color, ring: Color, rough: float, glow := 0.0) -> void:
	const AROUND := 20
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size():
		for j in AROUND + 1:
			var angle := TAU * j / AROUND
			tool.set_color(ring if i % 4 == 3 else colour)
			tool.add_vertex(Vector3(cos(angle) * profile[i][0], profile[i][1], sin(angle) * profile[i][0]))
	for i in profile.size() - 1:
		for j in AROUND:
			var a := i * (AROUND + 1) + j
			for n: int in [a, a + 1, a + AROUND + 1, a + 1, a + AROUND + 2, a + AROUND + 1]:
				tool.add_index(n)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = rough
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = colour
		material.emission_energy_multiplier = glow
	GameKit.add(parent, tool.commit(), material)
