class_name Gun
extends Node3D
## First-person gun: aiming, recoil, sway, muzzle flash and bullet holes.

const HIP_FOV := 78.0
const MODEL_FOV := 60.0  # the gun keeps its shape at any camera zoom
const GUN_LAYER := 2
const MAX_HOLES := 48
const RANGE := 120.0

@export var guns: Array[GunData]

var aiming := false
var data: GunData

var _cooldown := 0.0
var _trigger_held := false
var _aim := 0.0
var _kick := 0.0
var _climb := 0.0
var _sway := Vector2.ZERO
var _step := 0.0
var _flash_time := 0.0
var _holes: Array[Decal] = []
var _models: Array[Node3D] = []

@onready var camera: Camera3D = get_parent()
@onready var flash: MeshInstance3D = $Flash
@onready var flash_light: OmniLight3D = $FlashLight


func _ready() -> void:
	for g in guns:
		var model: Node3D = g.model.instantiate()
		var material := ORMMaterial3D.new()
		material.albedo_texture = g.albedo
		material.orm_texture = g.orm
		material.normal_enabled = true
		material.normal_texture = g.normal
		material.use_z_clip_scale = true  # keeps the barrel out of walls
		material.z_clip_scale = 0.3
		material.use_fov_override = true
		material.fov_override = MODEL_FOV
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
			mesh.material_override = material
			mesh.layers = GUN_LAYER
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(model)
		_models.append(model)
	select(0)


func select(index: int) -> void:
	data = guns[index]
	for i in _models.size():
		_models[i].visible = i == index
	position = data.hip_position
	flash.position = data.muzzle
	flash_light.position = data.muzzle


func add_sway(mouse: Vector2) -> void:
	_sway = (_sway - mouse * 0.00035).limit_length(0.03)


func update(delta: float, trigger: bool, aim: bool, speed: float) -> void:
	aiming = aim
	_aim = lerpf(_aim, float(aim), 1.0 - exp(-14.0 * delta))
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-13.0 * delta))
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-9.0 * delta))
	_step += delta * speed * 1.9
	_cooldown -= delta
	_flash_time -= delta

	if trigger and _cooldown <= 0.0 and (data.automatic or not _trigger_held):
		_fire()
	_trigger_held = trigger

	var climb := minf(_climb, _climb * 12.0 * delta)
	camera.rotation.x += climb
	_climb -= climb

	var steady := lerpf(1.0, 0.15, _aim)
	var bob := Vector3(cos(_step) * 0.006, -absf(sin(_step)) * 0.008, 0) * clampf(speed / 4.0, 0.0, 1.5) * steady
	position = data.hip_position.lerp(data.aim_position, _aim) + bob + Vector3(_sway.x * steady, -_sway.y * steady, _kick * 0.055)
	rotation = Vector3(_kick * 0.05 - _sway.y * steady, _sway.x * 1.5 * steady, 0)
	camera.fov = lerpf(HIP_FOV, data.aim_fov, _aim)
	flash.visible = _flash_time > 0.0
	flash_light.visible = flash.visible


func _fire() -> void:
	_cooldown = 60.0 / data.shots_per_minute
	_kick = minf(_kick + data.kick, 2.2)
	_climb += deg_to_rad(0.42 * data.kick)
	_flash_time = 0.035
	flash.rotation.z = randf() * TAU
	flash.scale = Vector3.ONE * randf_range(0.8, 1.25)
	for i in data.pellets:
		var spread := deg_to_rad(data.spread_degrees) * (1.0 if data.pellets > 1 else 1.0 - 0.8 * _aim)
		var offset := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * spread
		var direction := -camera.global_basis.z + camera.global_basis.x * offset.x + camera.global_basis.y * offset.y
		var from := camera.global_position
		var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, from + direction * RANGE))
		if hit:
			_add_hole(hit.position, hit.normal)


func _add_hole(at: Vector3, normal: Vector3) -> void:
	var hole: Decal
	if _holes.size() < MAX_HOLES:
		hole = Decal.new()
		hole.texture_albedo = preload("res://textures/fx/bullet_hole.png")
		hole.size = Vector3(0.09, 0.12, 0.09)
		get_tree().current_scene.add_child(hole)
	else:
		hole = _holes.pop_front()
	_holes.append(hole)
	var side := normal.cross(Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.UP).normalized()
	hole.global_transform = Transform3D(Basis(side, normal, side.cross(normal)), at)
