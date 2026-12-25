extends Node3D
## Soft steam rising from the hot water.

const PUFFS := 34
const AREA := Vector3(3.0, 0.05, 2.5)


func _ready() -> void:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0.0)])
	var soft := GradientTexture2D.new()
	soft.gradient = fade
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = soft
	paint.albedo_color = Color(0.85, 0.87, 0.9, 0.3)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 1.0
	paint.proximity_fade_enabled = true
	paint.proximity_fade_distance = 0.6
	var card := QuadMesh.new()
	card.size = Vector2(1.6, 1.6)
	card.material = paint
	var life := Gradient.new()
	life.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	life.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = life
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = AREA
	motion.direction = Vector3.UP
	motion.spread = 15.0
	motion.initial_velocity_min = 0.15
	motion.initial_velocity_max = 0.4
	motion.gravity = Vector3(0.06, 0.02, 0.03)
	motion.scale_min = 0.5
	motion.scale_max = 1.3
	motion.angle_max = 360.0
	motion.color_ramp = ramp
	var steam := GPUParticles3D.new()
	steam.amount = maxi(4, int(PUFFS * Graphics.now.crowd))
	steam.lifetime = 7.0
	steam.preprocess = 7.0
	steam.randomness = 1.0
	steam.draw_pass_1 = card
	steam.process_material = motion
	steam.position.y = 0.45
	steam.visibility_range_end = 90.0
	steam.visibility_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 6, 10))
	add_child(steam)
