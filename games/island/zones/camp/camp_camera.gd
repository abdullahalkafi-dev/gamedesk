extends Node3D
## A security camera: its head sweeps from side to side while it is watching.

const SWEEP := 0.85     # radians to each side
const PERIOD := 9.0

var watching := true:
	set(value):
		watching = value
		if lamp:
			lamp.visible = value
var head: Node3D
var lamp: MeshInstance3D

var _time := 0.0


func _ready() -> void:
	_time = float(get_index()) * 1.7


func _process(delta: float) -> void:
	if not watching:
		return
	_time += delta
	# it rests at the end of each sweep
	head.rotation.y = clampf(sin(_time * TAU / PERIOD) * 1.4, -1.0, 1.0) * SWEEP


## Where the camera looks now.
func look_direction() -> Vector3:
	return head.global_basis.z
