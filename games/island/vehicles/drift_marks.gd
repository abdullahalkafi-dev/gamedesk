class_name DriftMarks
extends MultiMeshInstance3D
## The black lines and the smoke of sliding rear tyres. Made at a car's first drift, then reused.

const MARKS := 120

var _next := 0
var _last := [Vector3.INF, Vector3.INF]
var _smoke: Array[CPUParticles3D] = []


func _init() -> void:
	top_level = true                    # the lines stay on the road
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var strip := PlaneMesh.new()
	strip.size = Vector2(0.2, 1.0)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.02, 0.02, 0.02, 0.55)
	black.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strip.material = black
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = strip
	multimesh.instance_count = MARKS
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-1024, -20, -1024), Vector3(2048, 300, 2048))


## `puff` is the car's own dust puff, drawn grey for the smoke.
func add_smoke(car: Node3D, at: Vector3, puff: Mesh) -> void:
	for side: float in [1.0, -1.0]:
		var smoke := CPUParticles3D.new()
		var mesh: QuadMesh = puff.duplicate()
		mesh.material = puff.surface_get_material(0).duplicate()
		mesh.material.albedo_color = Color(0.82, 0.82, 0.84)
		smoke.mesh = mesh
		smoke.position = at * Vector3(side, 1, 1)
		smoke.amount = 20
		smoke.lifetime = 0.9
		smoke.local_coords = false
		smoke.emitting = false
		smoke.direction = Vector3(0, 1, -0.4)
		smoke.spread = 25.0
		smoke.gravity = Vector3(0, 1.0, 0)
		smoke.initial_velocity_min = 0.4
		smoke.initial_velocity_max = 1.4
		smoke.scale_amount_min = 0.5
		smoke.scale_amount_max = 1.3
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		car.add_child(smoke)
		_smoke.append(smoke)


## Takes the lines and the smoke away, once the car stands.
func remove() -> void:
	for smoke in _smoke:
		smoke.queue_free()
	queue_free()


## `at` holds where the two rear tyres touch, or nothing when they do not slide.
func slide(at: Array) -> void:
	for smoke in _smoke:
		smoke.emitting = not at.is_empty()
	if at.is_empty():
		_last = [Vector3.INF, Vector3.INF]
		return
	for side in 2:
		var to: Vector3 = at[side]
		var from: Vector3 = _last[side]
		var length := from.distance_to(to) if from != Vector3.INF else INF
		if length < 0.25:
			continue
		_last[side] = to
		if length > 3.0:
			continue
		var along := (to - from) / length
		var across := Vector3.UP.cross(along).normalized()
		multimesh.set_instance_transform(_next % MARKS, Transform3D(Basis(across, along.cross(across), along * length), (from + to) / 2.0 + Vector3.UP * 0.03))
		_next += 1
		multimesh.visible_instance_count = mini(_next, MARKS)
