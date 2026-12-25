extends OmniLight3D
## A lantern that is lit only after dark.

var power := 1.0

var _sky: Node
var _wait := 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.7
	if not is_instance_valid(_sky):
		var found := get_tree().root.find_children("*", "Daylight", true, false)
		_sky = found[0] if found else null
	light_energy = power * (_sky.night if _sky else 0.0)
	visible = light_energy > 0.02
