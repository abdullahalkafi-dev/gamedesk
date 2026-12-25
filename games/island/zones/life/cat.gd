extends Node3D
## A cat asleep: it breathes, and complains softly when someone comes close.

const NEAR := 1.8
const QUIET := 12.0                    # seconds before it complains again

var _body: Node3D
var _voice := AudioStreamPlayer3D.new()
var _wait := 0.0
var _time := 0.0


func _ready() -> void:
	_body = preload("res://zones/life/cat.glb").instantiate()
	_body.scale = Vector3.ONE * 1.15
	add_child(_body)
	_voice.stream = preload("res://audio/ambience/cat.ogg")
	_voice.bus = &"Effects"
	_voice.volume_db = -10.0
	_voice.max_distance = 15.0
	add_child(_voice)


func _process(delta: float) -> void:
	_time += delta
	_body.scale.y = 1.15 * (1.0 + 0.035 * sin(_time * 2.1))
	_wait -= delta
	if _wait <= 0.0 and Player.mine and Player.mine.global_position.distance_to(global_position) < NEAR:
		_wait = QUIET
		_voice.play()
