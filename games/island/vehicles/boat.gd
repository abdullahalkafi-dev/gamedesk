class_name Boat
extends Vehicle
## A wooden river boat supported by eight buoyancy points.

const FLOAT_POINTS: Array[Vector3] = [
	Vector3(-0.6, -0.23, -1.9), Vector3(0.6, -0.23, -1.9),
	Vector3(-0.83, -0.25, -0.65), Vector3(0.83, -0.25, -0.65),
	Vector3(-0.83, -0.25, 0.65), Vector3(0.83, -0.25, 0.65),
	Vector3(-0.6, -0.23, 1.9), Vector3(0.6, -0.23, 1.9)]
const FLOAT_SPRING := 6100.0
const FLOAT_DAMP := 1250.0
const WOOD_TEXTURE := "res://textures/wooden_military_crate_"

var _oar: Node3D
var _oar_home := Basis.IDENTITY
var _wake: CPUParticles3D
var _spray: CPUParticles3D
var _motor := false
var _spec := {}
var _rowing := 0.0


func _init() -> void:
	kind = "nouka"


func _build() -> void:
	_spec = VehicleList.ALL[kind]
	_motor = _spec.motor
	mass = _spec.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.18, 0)
	angular_damp = 1.6
	linear_damp = 0.15
	can_sleep = false
	var model: Node3D = load(_spec.model).instantiate()
	add_child(model)
	_wood_materials(model)
	var hull := CollisionShape3D.new()
	var shape_ := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for end: float in [-1.0, 1.0]:
		points.append(Vector3(0, -0.13, end * (2.8 if _motor else 3.25)))
		points.append(Vector3(0, 0.75, end * (2.8 if _motor else 3.25)))
		for side: float in [-1.0, 1.0]:
			points.append(Vector3(side * 0.98, 0.55, end * 1.8))
			points.append(Vector3(side * 0.55, -0.35, end * 1.8))
	shape_.points = points
	hull.shape = shape_
	add_child(hull)
	var helm := 0.0 if _motor else -1.95
	add_seat(Vector3(0, 0.15, helm), Vector3(1.05, 0.45, helm), 0.95)
	add_seat(Vector3(0.43, 0.15, -0.9), Vector3(1.05, 0.45, -0.9), 0.95)
	var rear := -1.9 if _motor else 0.0
	add_seat(Vector3(-0.43, 0.15, rear), Vector3(-1.05, 0.45, rear), 0.95)
	add_seat(Vector3(0.43, 0.15, 1.1), Vector3(1.05, 0.45, 1.1), 0.95)
	if not _motor:
		add_seat(Vector3(-0.43, 0.15, 2.05), Vector3(-1.05, 0.45, 2.05), 0.95)
		_oar = model.find_child("Oar", true, false)
		if _oar:
			_oar_home = _oar.basis
	_wake = _particles(Vector3(0, -0.03, -2.5), 38, 1.7, 0.22, Vector3(0, 0.2, -1))
	_spray = _particles(Vector3(0, 0.05, 2.5), 25, 0.6, 0.055, Vector3(0, 1, -0.5))


func _wood_materials(model: Node3D) -> void:
	var mats := {}
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var old := part.mesh.surface_get_material(i) as StandardMaterial3D
			if not old:
				continue
			var name_ := String(old.resource_name).get_slice(".", 0)
			if name_ not in ["Wood", "Mat"]:
				continue
			if not mats.has(name_):
				var mat := ShaderMaterial.new()
				mat.shader = preload("res://shaders/building.gdshader")
				mat.set_shader_parameter("albedo_tex", load(WOOD_TEXTURE + "diff_2k.jpg"))
				mat.set_shader_parameter("normal_tex", load(WOOD_TEXTURE + "nor_gl_2k.jpg"))
				mat.set_shader_parameter("orm_tex", load(WOOD_TEXTURE + "arm_2k.jpg"))
				mat.set_shader_parameter("noise_tex", load("res://textures/ground_albedo.jpg"))
				mat.set_shader_parameter("tint", Vector3(0.57, 0.37, 0.23) if name_ == "Wood" else Vector3(1.0, 0.8, 0.45))
				mat.set_shader_parameter("uv_scale", 1.0)
				mats[name_] = mat
			part.set_surface_override_material(i, mats[name_])
		if String(part.name).begins_with("Near_"):
			part.visibility_range_end = 55.0
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _particles(at: Vector3, count: int, life: float, radius: float, direction_: Vector3) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.position = at
	particles.amount = count
	particles.lifetime = life
	particles.direction = direction_
	particles.spread = 45.0
	particles.initial_velocity_min = 0.45
	particles.initial_velocity_max = 1.6
	particles.gravity = Vector3(0, -2.0 if radius < 0.1 else 0.0, 0)
	particles.local_coords = false
	particles.emitting = false
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 0.8
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.94, 0.94, 0.48)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.8
	mesh.material = mat
	particles.mesh = mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
	return particles


func _simulate(_delta: float) -> void:
	var wet := 0
	for point in FLOAT_POINTS:
		var offset := global_basis * point
		var at := global_position + offset
		var depth := Water.height_at(at.x, at.z) - at.y
		if depth <= 0.0 or (Terrain.current and Terrain.current.height_at(at.x, at.z) > Water.LEVEL):
			continue
		wet += 1
		var v := linear_velocity + angular_velocity.cross(offset)
		var lift := clampf(depth * FLOAT_SPRING - v.y * FLOAT_DAMP, 0.0, mass * 9.8 * 0.6)
		apply_force(Vector3.UP * lift, offset)
	if wet == 0:
		return
	var forward := global_basis.z
	var side := global_basis.x
	var ahead := linear_velocity.dot(forward)
	var across := linear_velocity.dot(side)
	var force: float = _spec.force
	var drag: float = _spec.drag
	apply_central_force(forward * (throttle * force - ahead * (70.0 + absf(ahead) * drag)))
	apply_central_force(-side * across * (800.0 + absf(across) * 250.0))
	apply_torque(Vector3.UP * (steer_input * (500.0 + absf(ahead) * 360.0) - angular_velocity.y * 1000.0))
	apply_torque(forward * -steer_input * absf(ahead) * 95.0)
	if handbrake:
		apply_central_force(-linear_velocity * 450.0)


func _process(delta: float) -> void:
	super._process(delta)
	var near_camera := get_viewport().get_camera_3d()
	var near := not near_camera or near_camera.global_position.distance_to(global_position) < 90.0
	_wake.emitting = near and absf(speed) > 0.7
	_spray.emitting = near and absf(speed) > 3.0
	if _oar and near:
		_rowing += delta * absf(throttle) * 3.0
		_oar.basis = _oar_home * Basis(Vector3.UP, sin(_rowing) * 0.42) * Basis(Vector3.RIGHT, cos(_rowing) * 0.19)


func camera_view(place_: VehicleSeat) -> Dictionary:
	var result := super.camera_view(place_)
	result.distance = 7.0
	result.height = 2.1
	return result


func exit_width() -> float:
	return 1.75


func drive_targets(place_: VehicleSeat) -> Dictionary:
	if place_.index != 0:
		return {}
	var left := Vector3(0.16, 0.87, 0.43)
	var right := Vector3(-0.16, 0.87, 0.43)
	if _oar:
		left = place_.to_local(_oar.to_global(Vector3(-0.22, 0, 0)))
		right = place_.to_local(_oar.to_global(Vector3(0.18, 0, 0.14)))
	return {"LeftHand": Transform3D(Basis.IDENTITY, left),
		"RightHand": Transform3D(Basis.IDENTITY, right),
		"LeftFoot": Transform3D(Basis.IDENTITY, Vector3(0.16, 0.1, 0.35)),
		"RightFoot": Transform3D(Basis.IDENTITY, Vector3(-0.16, 0.1, 0.35))}
