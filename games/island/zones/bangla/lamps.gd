extends Node3D
## Lights the OmniLights under this node: indoor ones stay on and grow at night, outdoor ones are only on at night.
## A lamp is outdoors when its name begins with "Street".

const DAY_SHARE := 0.45
const CHECK_EVERY := 0.5

var _wait := 0.0
var _daylight: Node
var _energy := {}


func _ready() -> void:
	for lamp: OmniLight3D in get_children():
		_energy[lamp] = lamp.light_energy


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHECK_EVERY
	if not is_instance_valid(_daylight):
		var found := get_tree().root.find_children("*", "Daylight", true, false)
		_daylight = found[0] if found else null
	var night: float = _daylight.night if _daylight else 0.0
	for lamp: OmniLight3D in _energy:
		var outdoor := lamp.name.begins_with("Street")
		lamp.visible = night > 0.05 or not outdoor
		lamp.light_energy = _energy[lamp] * lerpf(0.0 if outdoor else DAY_SHARE, 1.0, night)
