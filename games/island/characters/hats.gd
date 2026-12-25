class_name Hats
extends RefCounted
## The hats that finding relics unlocks, made in code, each with its origin on the top of the skull,
## and how much of the hair a cap or hat covers.

const STRAW := Color(0.80, 0.66, 0.36)
## Body height of the soft cap's lower edge at the middle of the head, and how much higher it is per metre forwards.
const CAP_EDGE := 1.714
const CAP_RISE := 0.07
const CAP_FRINGE := 1.662
## How far under the top of the skull the straw hat's crown ends.
const STRAW_EDGE := 0.026

static func make(id: String) -> Node3D:
	return _straw() if id == "hat_straw" else _fox_mask()


static func _straw() -> Node3D:
	var hat := Node3D.new()
	var straw := Node3D.new()
	straw.position.y = 0.016     # clear of the brows
	hat.add_child(straw)
	# profile from the middle of the crown to the rim: [radius, height]
	var crown := [Vector2(0.0, 0.052), Vector2(0.055, 0.047), Vector2(0.093, 0.030), Vector2(0.108, 0.0), Vector2(0.116, -0.042)]
	var brim := [Vector2(0.116, -0.042), Vector2(0.158, -0.052), Vector2(0.215, -0.074), Vector2(0.222, -0.082), Vector2(0.214, -0.083),
			Vector2(0.150, -0.063), Vector2(0.106, -0.050)]
	straw.add_child(_part(_turned(crown + brim), _matt(STRAW, 0.85)))
	var band := [Vector2(0.1135, -0.016), Vector2(0.120, -0.040)]
	straw.add_child(_part(_turned(band), _matt(Color(0.55, 0.10, 0.08), 0.8)))
	return hat


## A white fox face pushed up to one side of the forehead, as worn at a shrine festival.
static func _fox_mask() -> Node3D:
	var hat := Node3D.new()
	var mask := Node3D.new()
	var white := _matt(Color(0.90, 0.88, 0.83), 0.35)
	var red := _matt(Color(0.62, 0.05, 0.04), 0.4)
	var black := _matt(Color(0.03, 0.02, 0.02), 0.25)
	_ball(mask, white, Vector3.ZERO, Vector3(0.064, 0.060, 0.028))
	_ball(mask, white, Vector3(0, -0.030, 0.022), Vector3(0.027, 0.024, 0.040))
	_ball(mask, black, Vector3(0, -0.028, 0.061), Vector3(0.009, 0.007, 0.006))
	for side: float in [-1.0, 1.0]:
		var ear := _cone(0.026, 0.066, white)
		ear.position = Vector3(side * 0.042, 0.068, 0.0)
		ear.rotation.z = -side * 0.34
		mask.add_child(ear)
		var inner := _cone(0.014, 0.042, red)
		inner.position = Vector3(side * 0.041, 0.064, 0.011)
		inner.rotation.z = -side * 0.34
		mask.add_child(inner)
		var eye := _ball(mask, black, Vector3(side * 0.026, 0.006, 0.027), Vector3(0.015, 0.0045, 0.004))
		eye.rotation.z = side * 0.42
		var lid := _ball(mask, red, Vector3(side * 0.028, 0.015, 0.026), Vector3(0.019, 0.0040, 0.004))
		lid.rotation.z = side * 0.42
		for i in 2:
			var whisker := _ball(mask, red, Vector3(side * 0.040, -0.014 - i * 0.012, 0.020), Vector3(0.015, 0.0025, 0.004))
			whisker.rotation = Vector3(0, side * 0.55, -side * (0.1 + i * 0.25))
	_ball(mask, red, Vector3(0, 0.035, 0.022), Vector3(0.006, 0.015, 0.006))
	mask.position = Vector3(0.060, -0.030, 0.082)
	mask.rotation = Vector3(-0.28, 0.72, -0.24)
	hat.add_child(mask)
	var cord := [Vector2(0.093, -0.054), Vector2(0.096, -0.060)]
	hat.add_child(_part(_turned(cord), red))
	return hat


static func _matt(colour: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _part(mesh: Mesh, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.visibility_range_end = 120.0
	return part


static func _ball(to: Node3D, material: Material, at: Vector3, radii: Vector3) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 10
	var ball := _part(sphere, material)
	ball.transform = Transform3D(Basis.from_scale(radii), at)
	to.add_child(ball)
	return ball


static func _cone(radius: float, height: float, material: Material) -> MeshInstance3D:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = radius
	cone.height = height
	cone.radial_segments = 12
	var part := _part(cone, material)
	part.scale.z = 0.45
	return part


## A profile turned round the upright axis.
static func _turned(profile: Array, around := 40) -> ArrayMesh:
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		for k in around:
			var corners: Array[Vector3] = []
			for step: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var point: Vector2 = profile[i + step.x]
				var angle := TAU * (k + step.y) / around
				corners.append(Vector3(sin(angle) * point.x, point.y, cos(angle) * point.x))
			for corner in corners:
				shape.add_vertex(corner)
	shape.index()
	shape.generate_normals()
	return shape.commit()
