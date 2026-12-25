extends Node3D
## What burns after the charge went off: flames, a column of black smoke, a flickering light and the crackle.

const Flame := preload("res://zones/home/flame.gdshader")
const TONGUES := 6

var size := 1.0

var _lamp := OmniLight3D.new()
var _smoke := CPUParticles3D.new()
var _sound := AudioStreamPlayer3D.new()
var _time := 0.0


func _ready() -> void:
	for i in TONGUES:
		_tongue(i)
	_lamp.light_color = Color(1.0, 0.45, 0.14)
	_lamp.omni_range = 9.0 * size
	_lamp.position.y = size
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 120.0
	add_child(_lamp)
	_build_smoke()
	var stream: AudioStreamOggVorbis = load("res://audio/ambience/bonfire.ogg").duplicate()
	stream.loop = true
	_sound.stream = stream
	_sound.bus = &"Effects"
	_sound.unit_size = 6.0 * size
	_sound.max_distance = 70.0
	add_child(_sound)
	visibility_changed.connect(_on_shown)
	_on_shown()


func _on_shown() -> void:
	_smoke.emitting = visible
	_sound.playing = visible
	set_process(visible)


func _tongue(i: int) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.3 * size
	cone.height = 1.3 * size
	cone.radial_segments = 10
	cone.rings = 6
	var material := ShaderMaterial.new()
	material.shader = Flame
	material.set_shader_parameter("noise_tex", load("res://textures/fx/noise.png"))
	material.set_shader_parameter("phase", i * 1.7)
	var view := MeshInstance3D.new()
	view.mesh = cone
	view.material_override = material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var turn := TAU * i / TONGUES
	view.position = Vector3(cos(turn) * 0.45, 0.45 + 0.2 * (i % 3), sin(turn) * 0.45) * size
	view.scale.y = 0.7 + 0.2 * (i % 3)
	add_child(view)


func _build_smoke() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.6 * size
	var material := StandardMaterial3D.new()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = load("res://textures/fx/puff.png")
	quad.material = material
	_smoke.mesh = quad
	_smoke.amount = 40
	_smoke.lifetime = 7.0
	_smoke.preprocess = 3.0
	_smoke.direction = Vector3.UP
	_smoke.spread = 12.0
	_smoke.initial_velocity_min = 1.0
	_smoke.initial_velocity_max = 2.2
	_smoke.gravity = Vector3(0.35, 0.25, 0.1)
	_smoke.angle_min = -180.0
	_smoke.angle_max = 180.0
	_smoke.position.y = size
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 2.8))
	_smoke.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.09, 0.075, 0.065, 0.85))
	ramp.set_color(1, Color(0.22, 0.21, 0.2, 0.0))
	_smoke.color_ramp = ramp
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_smoke)


func _process(delta: float) -> void:
	_time += delta
	_lamp.light_energy = 2.2 + sin(_time * 12.0) * 0.5 + sin(_time * 29.0) * 0.3
