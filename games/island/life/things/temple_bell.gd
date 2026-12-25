extends "res://life/thing.gd"
## A bronze bell under its own little roof; the wooden beam swings and strikes it.

var _beam: Node3D
var _voice := AudioStreamPlayer3D.new()


func _ready() -> void:
	prompt = "Strike the bell"
	super()
	for x: float in [-0.9, 0.9]:
		rod(self, 0.09, 2.5, Vector3(x, 1.25, 0), RED)
		solid(Vector3(0.2, 2.5, 0.2), Vector3(x, 1.25, 0))
	box(self, Vector3(2.3, 0.14, 0.2), Vector3(0, 2.38, 0), RED)
	for side: float in [-1.0, 1.0]:
		box(self, Vector3(2.7, 0.07, 0.75), Vector3(0, 2.72, side * 0.32), DARK, Vector3(side * 0.45, 0, 0))
	var bronze := Color(0.3, 0.24, 0.12)
	rod(self, 0.36, 0.7, Vector3(0, 1.78, 0), bronze, Vector3.ZERO, 0.28)
	rod(self, 0.28, 0.16, Vector3(0, 2.2, 0), bronze, Vector3.ZERO, 0.06)
	rod(self, 0.385, 0.06, Vector3(0, 1.46, 0), bronze)
	_beam = Node3D.new()
	_beam.position = Vector3(0, 2.3, 0.85)
	add_child(_beam)
	rod(_beam, 0.07, 0.8, Vector3(0, -0.6, 0), WOOD, Vector3(PI / 2, 0, 0))
	rod(_beam, 0.012, 0.6, Vector3(0, -0.3, 0), DARK)
	reach(Vector3(0, 1.5, 0.9), 0.6)
	_voice.stream = preload("res://audio/things/temple_bell.ogg")
	_voice.bus = &"Effects"
	_voice.unit_size = 18.0
	_voice.max_distance = 220.0
	_voice.max_polyphony = 3
	_voice.position.y = 1.8
	add_child(_voice)
	used.connect(func(_peer: int) -> void:
		var tween := create_tween().set_trans(Tween.TRANS_SINE)
		tween.tween_property(_beam, "rotation:x", -0.35, 0.45)
		tween.tween_property(_beam, "rotation:x", 0.55, 0.3).set_ease(Tween.EASE_IN)
		tween.tween_callback(_voice.play)
		tween.tween_property(_beam, "rotation:x", 0.0, 0.9))
