extends "res://zones/home/thing.gd"
## The fire in the garden. Players light it or put it out; while it burns it flickers and lights the seats.

const Flame := preload("res://zones/home/flame.gdshader")

var _fire := Node3D.new()
var _lamp: OmniLight3D
var _time := 0.0


func _ready() -> void:
	states = 2
	prompt = "Put out the fire"
	super()
	add_child(_fire)
	for i in 5:
		_tongue(i)
	_lamp = _light(Color(1.0, 0.5, 0.18), 11.0, Vector3(0, 1.1, 0))
	_lamp.shadow_enabled = Graphics.now.local_shadows
	_fire.add_child(_sparks())
	var crackle := _crackle()
	add_child(crackle)
	state_changed.connect(func(value: int, _instant: bool) -> void:
		set_process(value == 0)
		_fire.visible = value == 0
		_lamp.visible = value == 0
		crackle.playing = value == 0
		prompt = "Light the fire" if value else "Put out the fire")


func _tongue(i: int) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.24 if i == 0 else 0.15
	cone.height = 0.9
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
	view.visibility_range_end = 160.0
	var turn := TAU * i / 4.0
	view.position = Vector3(0, 0.55, 0) if i == 0 else Vector3(cos(turn) * 0.18, 0.4, sin(turn) * 0.18)
	view.scale.y = 1.0 if i == 0 else 0.65
	_fire.add_child(view)


func _crackle() -> AudioStreamPlayer3D:
	var sound: AudioStreamOggVorbis = load("res://audio/ambience/bonfire.ogg")
	sound.loop = true
	var player := AudioStreamPlayer3D.new()
	player.stream = sound
	player.bus = &"Effects"
	player.unit_size = 3.0
	player.max_distance = 30.0
	player.autoplay = true
	return player


func _sparks() -> CPUParticles3D:
	var sparks := CPUParticles3D.new()
	var dot := QuadMesh.new()
	dot.size = Vector2(0.018, 0.018)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_color = Color(1.0, 0.55, 0.15)
	dot.material = material
	sparks.mesh = dot
	sparks.amount = 24
	sparks.lifetime = 1.8
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.2
	sparks.direction = Vector3.UP
	sparks.spread = 20.0
	sparks.initial_velocity_min = 0.5
	sparks.initial_velocity_max = 1.4
	sparks.gravity = Vector3(0.15, 0.3, 0)
	sparks.position.y = 0.6
	sparks.visibility_range_end = 60.0
	return sparks


func _process(delta: float) -> void:
	_time += delta
	_lamp.light_energy = 1.7 + sin(_time * 11.0) * 0.18 + sin(_time * 27.0) * 0.1
