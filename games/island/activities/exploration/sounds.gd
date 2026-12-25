class_name ExplorationSounds
extends RefCounted
## Small sounds made from a few fading tones: the chime near a relic, a find, bells, pots and gongs.

const RATE := 22050

static var _made := {}


static func chime() -> AudioStreamWAV:
	return _tones("chime", [[1319.0, 0.0], [1760.0, 0.18], [2093.0, 0.36]], 1.6, 3.5)


static func find() -> AudioStreamWAV:
	return _tones("find", [[659.0, 0.0], [831.0, 0.12], [988.0, 0.24], [1319.0, 0.36]], 2.2, 2.2)


## `kind` is "bell", "pot" or "gong"; `index` picks the note.
static func struck(kind: String, index: int) -> AudioStreamWAV:
	var base: float = {"bell": 660.0, "pot": 260.0, "gong": 130.0}[kind]
	var note: float = base * [1.0, 1.26, 1.5][index % 3]
	var fade: float = {"bell": 2.0, "pot": 6.0, "gong": 1.1}[kind]
	return _tones("%s%d" % [kind, index], [[note, 0.0], [note * 2.76, 0.0], [note * 5.4, 0.0]], 2.4, fade)


static func play(parent: Node3D, stream: AudioStreamWAV, at: Vector3) -> void:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.unit_size = 9.0
	voice.max_distance = 90.0
	parent.add_child(voice)
	voice.global_position = at
	voice.finished.connect(voice.queue_free)
	voice.play()


static func _tones(key: String, notes: Array, seconds: float, fade: float) -> AudioStreamWAV:
	if not _made.has(key):
		var data := PackedByteArray()
		data.resize(int(RATE * seconds) * 2)
		for i in data.size() / 2:
			var t := float(i) / RATE
			var value := 0.0
			for note: Array in notes:
				var since: float = t - note[1]
				if since > 0.0:
					value += sin(TAU * note[0] * since) * exp(-fade * since) * minf(since * 300.0, 1.0) / notes.size()
			data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 26000.0))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		wav.data = data
		_made[key] = wav
	return _made[key]
