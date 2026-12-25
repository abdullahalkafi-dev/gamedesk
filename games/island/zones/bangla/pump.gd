extends Node3D
## A village tube well: using it works the handle and lets water run for a few seconds.

const STROKES := 5
const STROKE_TIME := 0.35
const LIFT := 0.5  # radians

@onready var _handle: Node3D = $Handle
@onready var _water: Node3D = $Water
@onready var _use: Interactable = $Use

var _tween: Tween


func _ready() -> void:
	_water.visible = false
	_use.used.connect(_on_used)


func _on_used(_peer: int) -> void:
	if _tween and _tween.is_running():
		return
	_tween = create_tween()
	for i in STROKES:
		_tween.tween_property(_handle, "rotation:x", LIFT, STROKE_TIME).set_trans(Tween.TRANS_SINE)
		_tween.tween_callback(_water.set_visible.bind(true))
		_tween.tween_property(_handle, "rotation:x", 0.0, STROKE_TIME).set_trans(Tween.TRANS_SINE)
	_tween.tween_interval(0.8)
	_tween.tween_callback(_water.set_visible.bind(false))
