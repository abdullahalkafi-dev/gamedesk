extends "res://zones/home/thing.gd"
## A paper lamp that players switch off and on. When on it is soft by day and bright after dark.

const WARM := Color(1.0, 0.66, 0.34)

@export var power := 1.0
@export var reach := 6.0

var _shade: MeshInstance3D
var _lamp: OmniLight3D
var _sky: Node
var _wait := 0.0


func _ready() -> void:
	states = 2
	prompt = "Turn lamp off"
	super()
	var paper := CylinderMesh.new()
	paper.top_radius = 0.11
	paper.bottom_radius = 0.13
	paper.height = 0.34
	paper.radial_segments = 8
	_shade = _glowing(paper, Color(0.9, 0.74, 0.5), 0.3, Vector3.ZERO)
	_lamp = _light(WARM, reach, Vector3(0, 0.25, 0))
	state_changed.connect(_switch)


func _switch(value: int, _instant: bool) -> void:
	prompt = "Turn lamp on" if value else "Turn lamp off"
	_wait = 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.7
	if not is_instance_valid(_sky):
		var found := get_tree().root.find_children("*", "Daylight", true, false)
		_sky = found[0] if found else null
	var night: float = _sky.night if _sky else 0.0
	_lamp.visible = state == 0
	_lamp.light_energy = power * lerpf(0.12, 1.0, night)
	var material := _shade.material_override as StandardMaterial3D
	material.emission_energy_multiplier = lerpf(0.3, 1.8, night) if state == 0 else 0.0
