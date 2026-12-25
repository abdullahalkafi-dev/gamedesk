class_name ThingSound
## One short sound from a thing in the world, such as a door, a cup or a bell.

const FILE := "res://audio/things/%s.ogg"


static func play(at: Node3D, id: String, loudness := -6.0, offset := Vector3.ZERO) -> AudioStreamPlayer3D:
	if not at.is_inside_tree():
		return null
	var voice := AudioStreamPlayer3D.new()
	voice.stream = load(FILE % id)
	voice.bus = &"Effects"
	voice.volume_db = loudness
	voice.unit_size = 6.0
	voice.max_distance = 60.0
	voice.position = offset
	voice.autoplay = true
	voice.finished.connect(voice.queue_free)
	at.add_child(voice)
	return voice
