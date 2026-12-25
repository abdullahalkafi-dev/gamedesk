extends "res://life/thing.gd"
## The radio at the village tea stall: everybody hears the same music while it is on.

var _voice := AudioStreamPlayer3D.new()
var _dial: MeshInstance3D


func _ready() -> void:
	states = 2
	prompt = "Turn radio on"
	super()
	box(self, Vector3(0.42, 0.04, 0.32), Vector3(0, 0.6, 0), WOOD)
	for x: float in [-0.17, 0.17]:
		for z: float in [-0.12, 0.12]:
			box(self, Vector3(0.04, 0.6, 0.04), Vector3(x, 0.3, z), WOOD)
	box(self, Vector3(0.34, 0.2, 0.13), Vector3(0, 0.72, 0), Color(0.35, 0.1, 0.07))
	box(self, Vector3(0.16, 0.13, 0.01), Vector3(-0.07, 0.72, 0.066), DARK)
	_dial = box(self, Vector3(0.09, 0.04, 0.01), Vector3(0.1, 0.77, 0.066), PAPER)
	rod(self, 0.02, 0.02, Vector3(0.1, 0.69, 0.07), PAPER, Vector3(PI / 2, 0, 0))
	rod(self, 0.004, 0.36, Vector3(0.12, 0.98, 0), Color(0.7, 0.7, 0.72), Vector3(0, 0, -0.35))
	reach(Vector3(0, 0.75, 0), 0.4)
	var tune: AudioStreamOggVorbis = preload("res://audio/music/island.ogg").duplicate()
	tune.loop = true
	_voice.stream = tune
	_voice.bus = &"Effects"
	_voice.volume_db = -6.0
	_voice.unit_size = 3.0
	_voice.max_distance = 28.0
	_voice.position.y = 0.75
	add_child(_voice)
	state_changed.connect(func(value: int, _instant: bool) -> void:
		prompt = "Turn radio off" if value else "Turn radio on"
		_dial.material_override = paint(Color(1.0, 0.62, 0.2), 2.0 if value else 0.0)
		if value:
			_voice.play()
		else:
			_voice.stop())
