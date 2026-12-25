extends Object
## The signals of the raid that are made here from tones.

const RATE := 22050

static var _made := {}


static func stream(name: String) -> AudioStreamWAV:
	if not _made.has(name):
		_made[name] = _make(name)
	return _made[name]


static func _make(name: String) -> AudioStreamWAV:
	var seconds: float = {"beep": 0.5, "huh": 0.22, "spot": 0.35}[name]
	var data := PackedByteArray()
	data.resize(int(seconds * RATE) * 2)
	for i in data.size() / 2:
		var t := float(i) / RATE
		var share := t / seconds
		var value := 0.0
		match name:
			"beep":
				value = sin(TAU * 1760.0 * t) * float(fmod(t, 0.25) < 0.09) * 0.7
			"huh":
				value = sin(TAU * lerpf(300.0, 520.0, share) * t) * sin(PI * share) * 0.45
			"spot":
				value = signf(sin(TAU * lerpf(720.0, 960.0, share) * t)) * sin(PI * share) * 0.35
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
