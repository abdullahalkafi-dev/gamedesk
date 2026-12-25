extends "res://life/thing.gd"
## A box of rockets that may be lit after dark. Everybody sees and hears them.

const SHOTS := 6
const COLOURS: Array[Color] = [Color(1.0, 0.35, 0.3), Color(1.0, 0.8, 0.3), Color(0.4, 0.9, 0.6), Color(0.5, 0.6, 1.0), Color(1.0, 0.5, 0.85)]
const REST := 12.0                     # seconds until the next box

var _sky: Daylight
var _lit := 0
var _busy := 0.0


func _ready() -> void:
	prompt = "Light fireworks"
	super()
	box(self, Vector3(0.7, 0.3, 0.5), Vector3(0, 0.15, 0), RED)
	for i in 9:
		rod(self, 0.045, 0.42, Vector3((i % 3 - 1) * 0.18, 0.42, (i / 3 - 1) * 0.12), [PAPER, DARK, RED][i % 3])
	reach(Vector3(0, 0.45, 0), 0.55)
	_sky = get_tree().root.find_child("Daylight", true, false) as Daylight
	used.connect(_light_up)


func _process(delta: float) -> void:
	_busy -= delta
	var dark := _sky != null and _sky.night > 0.5
	enabled = _busy <= 0.0
	prompt = "Light fireworks" if dark else "Fireworks: wait for the night"


func _light_up(_peer: int) -> void:
	if _sky == null or _sky.night <= 0.5 or _busy > 0.0:
		return
	_busy = REST
	_lit += 1
	var random := RandomNumberGenerator.new()
	random.seed = _lit
	for i in SHOTS:
		var at := Vector3(random.randf_range(-9.0, 9.0), random.randf_range(20.0, 30.0), random.randf_range(-9.0, 9.0))
		var colour := COLOURS[random.randi() % COLOURS.size()]
		get_tree().create_timer(0.3 + i * 0.8).timeout.connect(_rocket.bind(at, colour))


func _rocket(to: Vector3, colour: Color) -> void:
	var head := part(self, SphereMesh.new(), Vector3.UP * 0.6, colour)
	head.scale = Vector3.ONE * 0.18
	head.material_override = paint(colour, 6.0)
	head.visibility_range_end = 0.0
	Synth.play(self, "rise", -4.0, Vector3.UP, 150.0)
	var tween := create_tween()
	tween.tween_property(head, "position", to, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(head.queue_free)
	tween.tween_callback(_burst.bind(to, colour))


func _burst(at: Vector3, colour: Color) -> void:
	var spark := QuadMesh.new()
	spark.size = Vector2.ONE * 0.32
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.vertex_color_use_as_albedo = true
	spark.material = material
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(2.5, 2.5, 2.5, 1.0), Color(1, 1, 1, 0)])
	var sparks := CPUParticles3D.new()
	sparks.mesh = spark
	sparks.position = at
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 160
	sparks.lifetime = 2.0
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.3
	sparks.spread = 180.0
	sparks.initial_velocity_min = 5.0
	sparks.initial_velocity_max = 8.5
	sparks.damping_min = 2.0
	sparks.damping_max = 3.0
	sparks.gravity = Vector3(0, -2.5, 0)
	sparks.color = colour
	sparks.color_ramp = fade
	sparks.finished.connect(sparks.queue_free)
	add_child(sparks)
	var flash := OmniLight3D.new()
	flash.position = at
	flash.light_color = colour
	flash.omni_range = 45.0
	flash.light_energy = 6.0
	add_child(flash)
	var tween := create_tween()
	tween.tween_property(flash, "light_energy", 0.0, 0.9)
	tween.tween_callback(flash.queue_free)
	Synth.play(self, "boom", 2.0, at, 220.0)
