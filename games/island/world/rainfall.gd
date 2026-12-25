class_name Rainfall
extends Node3D
## Falling rain around the camera. Roofs and trees stop the drops: a height map of what is above the player catches them.

const FALL := 17.0   # metres a second

var _strength := -1.0
var _crowd := -1.0

@onready var _roofs: Node3D = $Roofs
@onready var _drops: GPUParticles3D = $Drops
@onready var _daylight: Daylight = get_parent()


func _ready() -> void:
	top_level = true
	Graphics.changed.connect(_update)


func _process(_delta: float) -> void:
	_update()
	if not visible:
		return
	var camera := get_viewport().get_camera_3d()
	if camera:
		global_position = (camera.global_position - camera.global_basis.z * 6.0).snapped(Vector3.ONE * 2.0)


func _update() -> void:
	var strength := _daylight.rain
	var crowd := minf(Graphics.now.crowd, 1.0)
	if strength == _strength and crowd == _crowd:
		return
	_strength = strength
	_crowd = crowd
	visible = strength > 0.05
	_drops.emitting = visible
	_roofs.visible = visible
	_drops.amount_ratio = clampf(strength * crowd, 0.05, 1.0)
