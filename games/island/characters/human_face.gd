class_name HumanFace
extends RefCounted
## One person's face: blinking, where the eyes go, small expressions and lips that move with the voice.

const VISEMES := ["viseme_A", "viseme_E", "viseme_I", "viseme_O", "viseme_U", "viseme_MBP", "viseme_FV", "viseme_L"]
const HAPPY := ["wave", "cheer", "laugh", "dance_1", "dance_2", "clap", "salam", "bow"]
## Others further than this are not looked at, or only when they speak.
const SEE := 4.0
const HEAR := 9.0

var _rng := RandomNumberGenerator.new()
var _values := {}
var _head_id := 0
var _indices: Dictionary[String, int] = {}
var _mouth := 0.0
var _viseme := 0
var _viseme_left := 0.0
var _blink_in := 2.0
var _blink := 1.0
var _saccade_in := 1.0
var _mood_in := 4.0
var _mood := ""
var _choose_in := 0.0
var _watched: Human


func _init() -> void:
	_rng.randomize()


## Turns the eyes and head of `person` to whoever speaks or stands near.
func watch(person: Human, pose: SkeletonModifier3D, delta: float, awake: bool) -> void:
	_saccade_in -= delta
	if _saccade_in <= 0.0:
		_saccade_in = _rng.randf_range(0.6, 2.4)
		pose.eye_jitter = Vector2(_rng.randf_range(-0.09, 0.09), _rng.randf_range(-0.04, 0.04))
	if not awake:
		pose.looking = false
		return
	_choose_in -= delta
	if _choose_in <= 0.0:
		_choose_in = _rng.randf_range(0.3, 0.9)
		_watched = _choose(person)
	pose.looking = is_instance_valid(_watched) and _watched.is_inside_tree()
	if pose.looking:
		pose.target = _watched.eye_position()


func _choose(person: Human) -> Human:
	var best: Human = null
	var score := 0.0
	var from := person.eye_position()
	var front := person.global_basis.z.normalized()
	for other: Human in person.get_tree().get_nodes_in_group(&"people"):
		if other == person or not other.is_visible_in_tree():
			continue
		var to := other.eye_position() - from
		var far := to.length()
		var voice := other.talking()
		if far > (HEAR if voice > 0.05 else SEE) or front.angle_to(to) > 1.7:
			continue
		var worth := (1.0 + 6.0 * voice) / (far + 0.5)
		if worth > score:
			score = worth
			best = other
	# now and then the eyes wander off again
	return null if best and best.talking() < 0.05 and _rng.randf() < 0.2 else best


func update(head: MeshInstance3D, delta: float, talk: float, gesture: String, state: String, aiming: bool) -> void:
	var dead := state.begins_with("dead")
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink = 0.0
		_blink_in = _rng.randf_range(1.8, 5.5)
	_blink = minf(_blink + delta / 0.18, 1.0)
	_mouth = lerpf(_mouth, talk, 1.0 - exp(-14.0 * delta))
	_viseme_left -= delta
	if _viseme_left <= 0.0:
		_viseme_left = _rng.randf_range(0.07, 0.15)
		_viseme = _rng.randi() % VISEMES.size()
	_mood_in -= delta
	if _mood_in <= 0.0:
		_mood = "" if _mood != "" else ["brow", "smile", "brow_one"][_rng.randi() % 3]
		_mood_in = _rng.randf_range(0.8, 1.6) if _mood != "" else _rng.randf_range(3.0, 8.0)

	if _head_id != head.get_instance_id():
		_head_id = head.get_instance_id()
		_indices.clear()
	var want := _expression(gesture, state, aiming)
	var jaw: float = want.get("jawOpen", 0.0)
	want.jawOpen = jaw + _mouth * 0.04
	want.browInnerUp = float(want.get("browInnerUp", 0.0)) + _mouth * 0.25
	for i in VISEMES.size():
		# spread sounds are kept low, or talking looks like grinning
		want[VISEMES[i]] = _mouth * (0.35 if VISEMES[i] in ["viseme_E", "viseme_I", "viseme_FV"] else 0.6) if i == _viseme else 0.0
	for side: String in ["Left", "Right"]:
		want["eyeBlink" + side] = 1.0 if dead else sin(_blink * PI)
	for shape: String in ["eyeSquintLeft", "eyeSquintRight", "eyeWideLeft", "eyeWideRight", "browDownLeft", "browDownRight",
			"browOuterUpLeft", "browOuterUpRight", "mouthSmileLeft", "mouthSmileRight"]:
		if not want.has(shape):
			want[shape] = 0.0
	var speech_share := 1.0 - exp(-11.0 * delta)
	var face_share := 1.0 - exp(-18.0 * delta)
	for shape: String in want:
		if not _indices.has(shape):
			_indices[shape] = head.find_blend_shape_by_name(shape)
		var i: int = _indices[shape]
		if i >= 0:
			var now: float = _values.get(shape, 0.0)
			var next: float = want[shape] if shape.begins_with("eyeBlink") else lerpf(now, want[shape], speech_share if shape.begins_with("viseme") else face_share)
			_values[shape] = next
			head.set_blend_shape_value(i, next)


func _expression(gesture: String, state: String, aiming: bool) -> Dictionary:
	var want := {}
	var put := func(shape: String, value: float) -> void:
		want[shape + "Left"] = value
		want[shape + "Right"] = value
	put.call("mouthSmile", 0.75 if gesture in HAPPY else lerpf(0.12, 0.0, _mouth))
	if state.begins_with("dead"):
		put.call("mouthSmile", 0.0)
		want.jawOpen = 0.2
	elif gesture == "hit":
		put.call("browDown", 0.9)
		put.call("eyeSquint", 0.8)
		put.call("mouthSmile", 0.0)
		want.jawOpen = 0.25
	elif gesture == "laugh":
		put.call("eyeSquint", 0.7)
		want.jawOpen = 0.35 + 0.2 * sin(Time.get_ticks_msec() * 0.022)
	elif state == "air":
		put.call("eyeWide", 0.6)
		put.call("browOuterUp", 0.6)
		want.jawOpen = 0.15
	elif aiming:
		put.call("eyeSquint", 0.3)
		put.call("browDown", 0.25)
	elif _mood == "brow":
		put.call("browOuterUp", 0.35)
	elif _mood == "brow_one":
		want.browOuterUpLeft = 0.45
	elif _mood == "smile":
		put.call("mouthSmile", 0.35)
	return want
