class_name Roads
extends Node3D
## Builds the asphalt roads and bridges along the lines in terrain/roads.json. Dirt and stone paths are part of the ground.

const PIECE := 40                     # line points per mesh, about 80 m, so far pieces can be skipped
const THICK := 0.55

static var current: Roads

var lines := {}                       # road id -> PackedVector3Array, for signs, traffic and races
var _road: Material = preload("res://world/road.tres")
var _concrete: Material = preload("res://world/bridge.tres")


func _enter_tree() -> void:
	current = self


func _ready() -> void:
	var file := FileAccess.get_file_as_string("res://world/terrain/roads.json")
	for road: Dictionary in JSON.parse_string(file).roads:
		var line := PackedVector3Array()
		for p: Array in road.points:
			line.append(Vector3(p[0], p[1], p[2]))
		lines[road.id] = line
		if road.kind != "asphalt":
			continue
		var side := _sides(line)
		var from := -1
		var to := -1
		if road.bridge:
			from = int(road.bridge[0]) - 2
			to = int(road.bridge[1]) + 2
			_bridge(line, side, from, to, road.width / 2.0)
		for start in range(0, line.size() - 1, PIECE):
			_surface(line, side, start, mini(start + PIECE, line.size() - 1), road.width / 2.0)


func _sides(line: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in line.size():
		var ahead := line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		out.append(Vector3(-ahead.z, 0, ahead.x).normalized())
	return out


func _surface(line: PackedVector3Array, side: PackedVector3Array, a: int, b: int, half: float) -> void:
	var rows := [Vector2(-half - 0.5, -0.12), Vector2(-half, 0.0), Vector2(0, 0.05), Vector2(half, 0.0), Vector2(half + 0.5, -0.12)]
	var mesh := _strip(line, side, a, b, rows, true)
	_place(mesh, _road, true, "concrete")


func _bridge(line: PackedVector3Array, side: PackedVector3Array, a: int, b: int, half: float) -> void:
	var h := half + 0.7
	var deck := [Vector2(-half, -0.01), Vector2(-half - 0.02, 0.18), Vector2(-h, 0.18), Vector2(-h, -THICK), Vector2(h, -THICK), Vector2(h, 0.18), Vector2(half + 0.02, 0.18), Vector2(half, -0.01)]
	_place(_strip(line, side, a, b, deck, false), _concrete, true, "concrete")
	for s: float in [-1.0, 1.0]:
		var rail := [Vector2(s * (h - 0.22), 0.92), Vector2(s * (h - 0.22), 1.02), Vector2(s * (h - 0.06), 1.02), Vector2(s * (h - 0.06), 0.92), Vector2(s * (h - 0.22), 0.92)]
		_place(_strip(line, side, a, b, rail, false), _concrete, false, "")
		var wall := [Vector2(s * (h - 0.14), 0.1), Vector2(s * (h - 0.14), 1.05)]
		_place(_strip(line, side, a, b, wall, false), null, true, "metal")
	var post := BoxMesh.new()
	post.size = Vector3(0.12, 0.8, 0.12)
	post.material = _concrete
	var spots: Array[Transform3D] = []
	for i in range(a, b + 1):
		for s: float in [-1.0, 1.0]:
			spots.append(Transform3D(Basis.IDENTITY, line[i] + side[i] * s * (h - 0.14) + Vector3.UP * 0.55))
	_many(post, spots)
	var pier := CylinderMesh.new()
	pier.top_radius = 0.62
	pier.bottom_radius = 0.7
	pier.height = 14.0
	pier.radial_segments = 20
	pier.material = _concrete
	spots = []
	for i in range(a + 7, b - 4, 8):
		for s: float in [-0.6, 0.6]:
			var at := line[i] + side[i] * s * half
			spots.append(Transform3D(Basis.IDENTITY, Vector3(at.x, line[i].y - THICK - 7.0, at.z)))
			_pier_collision(spots[-1].origin)
	_many(pier, spots)


func _strip(line: PackedVector3Array, side: PackedVector3Array, a: int, b: int, rows: Array, lift: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0 if lift else -1)
	for i in range(a, b):
		var step := line[i].distance_to(line[i + 1])
		for r in rows.size() - 1:
			var p: Vector2 = rows[r]
			var q: Vector2 = rows[r + 1]
			var corners := [_point(line, side, i, p), _point(line, side, i, q), _point(line, side, i + 1, p), _point(line, side, i + 1, q)]
			var uv := [Vector2(p.x if lift else p.y + p.x, i * 2.0), Vector2(q.x if lift else q.y + q.x, i * 2.0), Vector2(p.x if lift else p.y + p.x, i * 2.0 + step), Vector2(q.x if lift else q.y + q.x, i * 2.0 + step)]
			for k: int in [0, 2, 1, 1, 2, 3] if lift else [0, 1, 2, 1, 3, 2]:
				tool.set_uv(uv[k])
				tool.add_vertex(corners[k])
	tool.index()
	tool.generate_normals()
	tool.generate_tangents()
	return tool.commit()


func _point(line: PackedVector3Array, side: PackedVector3Array, i: int, p: Vector2) -> Vector3:
	return line[i] + side[i] * p.x + Vector3.UP * p.y


func _place(mesh: ArrayMesh, material: Material, solid: bool, surface: String) -> void:
	if material:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = material
		add_child(node)
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		body.set_meta("surface", surface)
		var holder := CollisionShape3D.new()
		var shape := mesh.create_trimesh_shape()
		shape.backface_collision = true
		holder.shape = shape
		body.add_child(holder)
		add_child(body)


func _pier_collision(at: Vector3) -> void:
	var body := StaticBody3D.new()
	var holder := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.68
	shape.height = 14.0
	holder.shape = shape
	body.position = at
	body.set_meta("surface", "concrete")
	body.add_child(holder)
	add_child(body)


func _many(mesh: Mesh, spots: Array[Transform3D]) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	add_child(node)
