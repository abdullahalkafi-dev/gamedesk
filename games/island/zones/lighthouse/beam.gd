extends Node3D
## The turning beam of the lighthouse: two soft cones of light that show only after dark.

const Shade := preload("res://zones/lighthouse/beam.gdshader")
const LENGTH := 260.0
const WIDTH := 11.0
const SECONDS_PER_TURN := 14.0

var _sky: Node
var _wait := 0.0
var _spot := SpotLight3D.new()


func _ready() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.35
	cone.bottom_radius = WIDTH
	cone.height = LENGTH
	cone.radial_segments = 24
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var material := ShaderMaterial.new()
	material.shader = Shade
	material.set_shader_parameter("reach", LENGTH)
	for side in [-1.0, 1.0]:
		var view := MeshInstance3D.new()
		view.mesh = cone
		view.material_override = material
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.rotation.x = -side * PI / 2.0
		view.position.z = side * LENGTH / 2.0
		add_child(view)
	_spot.light_color = Color(1.0, 0.93, 0.75)
	_spot.spot_range = 110.0
	_spot.spot_angle = 7.0
	_spot.light_energy = 9.0
	_spot.spot_attenuation = 0.6
	_spot.rotation.x = -0.14
	add_child(_spot)
	add_child(_glint())


## The bright point that sailors see: the same small size on screen however far away, gone close up.
func _glint() -> MeshInstance3D:
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color(1.0, 0.9, 0.66), Color(0.0, 0.0, 0.0)])
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.fixed_size = true
	material.disable_fog = true
	material.albedo_texture = soft
	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	quad.material = material
	var view := MeshInstance3D.new()
	view.mesh = quad
	view.visibility_range_begin = 70.0
	return view


func _process(delta: float) -> void:
	rotate_y(TAU * delta / SECONDS_PER_TURN)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.7
	if not is_instance_valid(_sky):
		var found := get_tree().root.find_children("*", "Daylight", true, false)
		_sky = found[0] if found else null
	visible = _sky != null and _sky.night > 0.05
