extends Node3D
## Swings a door leaf when its shared "Use" state changes.

const SWING_TIME := 0.6

@export var open_angle := 100.0

@onready var _hinge: Node3D = $Hinge
@onready var _use: Interactable = $Use


func _ready() -> void:
	_use.state_changed.connect(_on_state_changed)
	_use.keep_clear(_hinge.find_children("*", "CollisionShape3D", true, false))


func _on_state_changed(state: int, instant: bool) -> void:
	var angle := deg_to_rad(open_angle) if state == 1 else 0.0
	_use.prompt = "Close door" if state == 1 else "Open door"
	if instant:
		_hinge.rotation.y = angle
		return
	ThingSound.play(self, "door_open" if state == 1 else "door_close", -6.0, _use.position)
	create_tween().tween_property(_hinge, "rotation:y", angle, SWING_TIME).set_trans(Tween.TRANS_SINE)
