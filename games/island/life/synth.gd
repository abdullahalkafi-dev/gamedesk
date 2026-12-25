extends RefCounted
## Short sounds worked out from numbers: a drum, a firework, a splash, a crunch and a purr.

const RATE := 22050

static var _made := {}


## Plays one at a node and frees the player when it is over.
static func play(at: Node3D, id: String, loudness := -6.0, offset := Vector3.ZERO, reach := 60.0) -> void:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = stream(id)
	voice.bus = &"Effects"
	voice.volume_db = loudness
	voice.unit_size = reach / 8.0
	voice.max_distance = reach
	voice.pitch_scale = randf_range(0.95, 1.05)
	voice.position = offset
	voice.autoplay = true
	voice.finished.connect(voice.queue_free)
	at.add_child(voice)


static func stream(id: String) -> AudioStreamWAV:
	if _made.has(id):
		return _made[id]
	var seconds: float = {"drum": 0.9, "boom": 1.8, "rise": 1.0, "plop": 0.45, "crunch": 0.25, "purr": 1.6}[id]
	var random := RandomNumberGenerator.new()
	random.seed = id.hash()
	var data := PackedByteArray()
	data.resize(int(seconds * RATE) * 2)
	var rough := 0.0
	for i in data.size() / 2:
		var t := float(i) / RATE
		var noise := random.randf_range(-1.0, 1.0)
		var value := 0.0
		match id:
			"drum":
				value = sin(TAU * (78.0 * t + 4.0 * (1.0 - exp(-18.0 * t)))) * exp(-5.0 * t) + noise * exp(-60.0 * t) * 0.4
			"boom":
				rough = lerpf(rough, noise, 0.08)
				value = rough * 2.6 * exp(-3.0 * t) + (noise if random.randf() < 0.012 * (1.0 - t / seconds) else 0.0)
			"rise":
				value = sin(TAU * (500.0 * t + 500.0 * t * t)) * 0.18 * (1.0 - t / seconds) + noise * 0.05
			"plop":
				value = sin(TAU * (240.0 * t + 700.0 * t * t)) * exp(-14.0 * t) + noise * exp(-35.0 * t) * 0.3
			"crunch":
				value = noise * exp(-22.0 * t) * (0.5 + 0.5 * signf(sin(TAU * 43.0 * t)))
			"purr":
				rough = lerpf(rough, noise, 0.05)
				value = rough * 2.0 * (0.55 + 0.45 * sin(TAU * 24.0 * t)) * sin(PI * t / seconds)
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	_made[id] = wav
	return wav
