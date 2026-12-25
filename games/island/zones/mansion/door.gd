extends Interactable
## A hinged door shares its open state and signals a sound when it moves.

signal creak(position: Vector3)

const OPEN_ANGLE := -1.75
const SWING_TIME := 0.72

var _swing: Tween


func _ready() -> void:
	super._ready()
	state_changed.connect(_move)
	keep_clear($Leaf.find_children("*", "CollisionShape3D", true, false))


func _move(value: int, instant: bool) -> void:
	if _swing:
		_swing.kill()
	var angle := OPEN_ANGLE if value == 1 else 0.0
	prompt = "Close door" if value == 1 else "Open door"
	if instant:
		$Leaf.rotation.y = angle
	else:
		creak.emit(global_position)
		_swing = create_tween()
		_swing.tween_property($Leaf, "rotation:y", angle, SWING_TIME)
