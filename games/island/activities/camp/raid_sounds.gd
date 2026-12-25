extends Object
## The few sounds of the raid, made here from tones and noise.

const RATE := 22050

static var _made := {}


static func stream(name: String) -> AudioStreamWAV:
	if not _made.has(name):
		_made[name] = _make(name)
	return _made[name]


static func _make(name: String) -> AudioStreamWAV:
	var seconds: float = {"beep": 0.5, "crackle": 1.3, "huh": 0.22, "spot": 0.35, "boot": 0.12}[name]
	var random := RandomNumberGenerator.new()
	random.seed = name.hash()
	var data := PackedByteArray()
	data.resize(int(seconds * RATE) * 2)
	var low := 0.0
	var burst := 0.0
	for i in data.size() / 2:
		var t := float(i) / RATE
		var share := t / seconds
		var value := 0.0
		match name:
			"beep":
				value = sin(TAU * 1760.0 * t) * float(fmod(t, 0.25) < 0.09) * 0.7
			"crackle":
				if random.randf() < 0.002:
					burst = random.randf_range(0.3, 1.0)
				burst *= 0.997
				value = random.randf_range(-1, 1) * (0.08 + burst) * sin(PI * share) * 0.8
			"huh":
				value = sin(TAU * lerpf(300.0, 520.0, share) * t) * sin(PI * share) * 0.45
			"spot":
				value = signf(sin(TAU * lerpf(720.0, 960.0, share) * t)) * sin(PI * share) * 0.35
			"boot":
				low = lerpf(low, random.randf_range(-1, 1), 0.12)
				value = low * exp(-t * 45.0) * 2.4
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
