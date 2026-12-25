extends Node3D
## A cat asleep: it breathes, complains softly when someone comes close, and purrs when petted.

const Synth := preload("res://life/synth.gd")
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
	var pet := Interactable.new()
	pet.name = "Pet"
	pet.prompt = "Pet the cat"
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.4
	pet.add_child(shape)
	add_child(pet)
	pet.used.connect(_petted)


## It purrs, stretches and lets small hearts rise.
func _petted(_peer: int) -> void:
	_wait = QUIET
	Synth.play(self, "purr", -4.0, Vector3.ZERO, 15.0)
	var tween := create_tween()
	tween.tween_property(_body, "scale:z", 1.35, 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_body, "scale:z", 1.15, 0.7).set_trans(Tween.TRANS_SINE)
	for i in 3:
		var heart := Label3D.new()
		heart.text = "\u2665"
		heart.font_size = 40
		heart.pixel_size = 0.004
		heart.modulate = Color(0.95, 0.45, 0.55)
		heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		heart.position = Vector3((i - 1) * 0.18, 0.35, 0)
		add_child(heart)
		var rise := create_tween()
		rise.tween_property(heart, "position:y", 1.0, 1.2 + i * 0.25)
		rise.parallel().tween_property(heart, "modulate:a", 0.0, 1.2 + i * 0.25)
		rise.tween_callback(heart.queue_free)


func _process(delta: float) -> void:
	_time += delta
	_body.scale.y = 1.15 * (1.0 + 0.035 * sin(_time * 2.1))
	_wait -= delta
	if _wait <= 0.0 and Player.mine and Player.mine.global_position.distance_to(global_position) < NEAR:
		_wait = QUIET
		_voice.play()
