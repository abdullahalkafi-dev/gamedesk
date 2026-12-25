class_name Water
extends MeshInstance3D
## The one water surface of the island, at y = 0.

const LEVEL := 0.0
const MIRROR_STEPS := {"Low": 0, "Medium": 12, "High": 24, "Ultra": 48}

@onready var _material: ShaderMaterial = material_override


func _ready() -> void:
	Graphics.changed.connect(_apply_graphics)
	_apply_graphics()


func _apply_graphics() -> void:
	_material.set_shader_parameter("mirror_steps", MIRROR_STEPS[Graphics.preset])
	_material.set_shader_parameter("height_map", load("res://world/ground.tres").get_shader_parameter("height_map"))


## Height of the moving surface, for swimmers and boats.
static func height_at(x: float, z: float) -> float:
	var t := Time.get_ticks_msec() * 0.001
	return LEVEL + 0.035 * sin(x * 0.35 + t * 1.1) + 0.03 * sin(z * 0.41 - t * 0.9)


static func depth_at(x: float, z: float) -> float:
	return LEVEL - Terrain.current.height_at(x, z)
