extends MultiMeshInstance3D
## Birds circling overhead or fish circling in a pond. The graphics card moves them.

const SHADER := preload("res://zones/life/swarm.gdshader")

var bird := false
var count := 6
var radius := 3.0


func _ready() -> void:
	var look := ShaderMaterial.new()
	look.shader = SHADER
	look.set_shader_parameter("speed", 5.0 if bird else 0.35)
	look.set_shader_parameter("flap", 0.45 if bird else 0.0)
	look.set_shader_parameter("wiggle", 0.0 if bird else 0.03)
	look.set_shader_parameter("bob", 1.2 if bird else 0.0)
	var shape := _bird() if bird else _fish()
	shape.surface_set_material(0, look)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = shape
	multimesh.instance_count = count
	var random := RandomNumberGenerator.new()
	random.seed = count
	for i in count:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		var around := TAU * i / count + random.randf_range(-0.3, 0.3)
		multimesh.set_instance_custom_data(i, Color(around, radius * random.randf_range(0.6, 1.0),
				random.randf_range(-1.5, 1.5) if bird else 0.0, random.randf_range(0.85, 1.15)))
		multimesh.set_instance_color(i, Color(0.1, 0.1, 0.12) if bird else [Color(0.9, 0.3, 0.04), Color(0.85, 0.82, 0.75), Color(0.75, 0.1, 0.03)][i % 3])
	custom_aabb = AABB(Vector3(-radius - 1.0, -3.0, -radius - 1.0), Vector3(radius * 2.0 + 2.0, 6.0, radius * 2.0 + 2.0))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 250.0 if bird else 50.0


## Flat shapes that point along +Z.
func _bird() -> ArrayMesh:
	return _flat([Vector2(0, 0.33), Vector2(0.08, 0.03), Vector2(0.85, -0.03), Vector2(0.08, -0.1), Vector2(0, -0.36),
			Vector2(-0.08, -0.1), Vector2(-0.85, -0.03), Vector2(-0.08, 0.03)])


func _fish() -> ArrayMesh:
	return _flat([Vector2(0, 0.14), Vector2(0.04, 0.08), Vector2(0.045, 0.0), Vector2(0.015, -0.09), Vector2(0.05, -0.16),
			Vector2(0, -0.13), Vector2(-0.05, -0.16), Vector2(-0.015, -0.09), Vector2(-0.045, 0.0), Vector2(-0.04, 0.08)])


func _flat(outline: Array) -> ArrayMesh:
	var points := PackedVector2Array(outline)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in Geometry2D.triangulate_polygon(points):
		tool.set_normal(Vector3.UP)
		tool.add_vertex(Vector3(points[i].x, 0, points[i].y))
	return tool.commit()
