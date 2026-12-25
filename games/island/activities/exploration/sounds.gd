class_name ExplorationSounds
extends RefCounted
## The sounds of the search: the recorded chime, find melody and bells, and a clay pot's knock made here.

const FOLDER := "res://audio/things/%s.ogg"
const PITCH: Array[float] = [1.0, 1.26, 1.5]
const RATE := 22050
const KNOCK := 260.0

static var _pot: AudioStreamWAV


static func stream(id: String) -> AudioStream:
	return load(FOLDER % id)


## `kind` is "bell", "pot" or "gong"; `index` picks the note.
static func strike(parent: Node3D, kind: String, index: int, at: Vector3) -> void:
	var sound: AudioStream = _knock() if kind == "pot" else stream("shrine_bell" if kind == "bell" else "temple_bell")
	play(parent, sound, at, PITCH[index % PITCH.size()])


static func play(parent: Node3D, sound: AudioStream, at: Vector3, pitch := 1.0) -> void:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = sound
	voice.pitch_scale = pitch
	voice.unit_size = 9.0
	voice.max_distance = 90.0
	parent.add_child(voice)
	voice.global_position = at
	voice.finished.connect(voice.queue_free)
	voice.play()


static func _knock() -> AudioStreamWAV:
	if _pot == null:
		var data := PackedByteArray()
		data.resize(RATE * 2)
		for i in RATE:
			var t := float(i) / RATE
			var value := (sin(TAU * KNOCK * t) + sin(TAU * KNOCK * 2.76 * t) * 0.5) * exp(-7.0 * t) * minf(t * 300.0, 1.0)
			data.encode_s16(i * 2, int(value / 1.5 * 26000.0))
		_pot = AudioStreamWAV.new()
		_pot.format = AudioStreamWAV.FORMAT_16_BITS
		_pot.mix_rate = RATE
		_pot.data = data
	return _pot
