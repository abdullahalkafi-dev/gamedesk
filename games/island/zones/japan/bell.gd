extends Interactable
## A bell to ring; everybody near hears it.

var _voice := AudioStreamPlayer3D.new()


func _ready() -> void:
	super()
	_voice.stream = preload("res://audio/things/shrine_bell.ogg")
	_voice.bus = &"Effects"
	_voice.unit_size = 14.0
	_voice.max_distance = 140.0
	_voice.max_polyphony = 3
	add_child(_voice)
	used.connect(func(_peer: int) -> void: _voice.play())
