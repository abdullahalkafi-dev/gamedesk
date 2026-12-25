extends Interactable
## Something in a house that a player can use with F: a bed, a wardrobe, a telescope.

@export var size := Vector3(0.6, 0.6, 0.6)


func _ready() -> void:
	super()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	add_child(shape)


## A glowing part that the thing shows when it is on.
func _glowing(mesh: Mesh, colour: Color, energy: float, at: Vector3) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.emission_enabled = true
	material.emission = colour
	material.emission_energy_multiplier = energy
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = material
	view.position = at
	view.visibility_range_end = 120.0
	add_child(view)
	return view


func _light(colour: Color, reach: float, at: Vector3) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = colour
	light.omni_range = reach
	light.omni_attenuation = 1.4
	light.position = at
	light.distance_fade_enabled = true
	light.distance_fade_begin = 35.0
	light.distance_fade_length = 15.0
	add_child(light)
	return light
