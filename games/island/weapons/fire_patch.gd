class_name FirePatch
extends Node3D
## Burning ground left by a fire grenade: hurts whoever stands in it, until it burns out or smoke covers it.
## Like a blast, only the PC of whoever threw it deals the harm.

const LIFE := 8.0
const RADIUS := 3.0
const DAMAGE := 14.0                 # each tick in the middle
const TICK := 0.5
const CRACKLE := 2.4

static var _template: PackedScene

var live := true
var report := Callable()
var _time := 0.0
var _tick := 0.0
var _crackle := 0.0
var _flames: CPUParticles3D
var _light: OmniLight3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	prepare()
	_flames = _template.instantiate()
	_flames.amount = maxi(int(110 * Graphics.now.crowd), 40)
	add_child(_flames)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.5, 0.18)
	_light.omni_range = RADIUS * 2.5
	_light.position.y = 0.8
	add_child(_light)


func _physics_process(delta: float) -> void:
	_time += delta
	_crackle -= delta
	if SmokeCloud.covers(get_tree(), global_position):
		_time = maxf(_time, LIFE)
	if _time >= LIFE:
		_flames.emitting = false
		_light.visible = false
		if _time >= LIFE + 1.0:
			queue_free()
		return
	if _crackle <= 0.0:
		_crackle = CRACKLE
		Effects.of(self).sound("burn", global_position, 0.0)
	_light.light_energy = randf_range(1.6, 2.6) * clampf(LIFE - _time, 0.0, 1.0)
	_tick -= delta
	if live and _tick <= 0.0:
		_tick = TICK
		Grenade.blast(get_world_3d(), global_position + Vector3.UP * 0.2, RADIUS, DAMAGE, [], report)


static func prepare() -> void:
	if _template != null:
		return
	var flames := _make_flames()
	_template = PackedScene.new()
	_template.pack(flames)
	flames.free()


static func _make_flames() -> CPUParticles3D:
	var flames := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.75)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = load("res://textures/fx/puff.png")
	quad.material = material
	flames.mesh = quad
	flames.lifetime = 0.8
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	flames.emission_ring_radius = RADIUS * 0.8
	flames.emission_ring_inner_radius = 0.0
	flames.emission_ring_height = 0.1
	flames.emission_ring_axis = Vector3.UP
	flames.direction = Vector3.UP
	flames.spread = 14.0
	flames.gravity = Vector3(0, 1.6, 0)
	flames.initial_velocity_min = 0.3
	flames.initial_velocity_max = 1.3
	flames.scale_amount_min = 0.5
	flames.scale_amount_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.6, 0.16, 0.75))
	ramp.set_color(1, Color(0.55, 0.08, 0.02, 0.0))
	flames.color_ramp = ramp
	flames.position.y = 0.3
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return flames
