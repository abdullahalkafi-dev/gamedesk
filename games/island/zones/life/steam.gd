extends CPUParticles3D
## Steam rising from a kettle or a pot.

const SEEN := 45.0


func _ready() -> void:
	var puff := QuadMesh.new()
	puff.size = Vector2(0.2, 0.2)
	var fade := Gradient.new()
	fade.colors = [Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)]
	fade.offsets = [0.2, 1.0]
	var soft := GradientTexture2D.new()
	soft.gradient = fade
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.albedo_texture = soft
	look.vertex_color_use_as_albedo = true
	puff.material = look
	mesh = puff
	amount = 14
	lifetime = 2.4
	preprocess = 2.4
	direction = Vector3.UP
	spread = 10.0
	gravity = Vector3(0.03, 0.05, 0)
	initial_velocity_min = 0.16
	initial_velocity_max = 0.28
	emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emission_sphere_radius = 0.04
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 1.7))
	scale_amount_curve = grow
	var thin := Gradient.new()
	thin.colors = [Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.0)]
	thin.offsets = [0.0, 0.25, 1.0]
	color_ramp = thin
	visibility_range_end = SEEN
