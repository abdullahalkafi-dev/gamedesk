extends Interactable
## A bell to ring. The sound is made here from a few decaying partial tones.

const PARTIALS: Array[Vector3] = [Vector3(523.0, 0.5, 1.6), Vector3(784.0, 0.22, 2.4), Vector3(1388.0, 0.16, 3.4), Vector3(2093.0, 0.08, 6.0)]
const RATE := 22050
const SECONDS := 2.6

var _voice := AudioStreamPlayer3D.new()


func _ready() -> void:
	super()
	_voice.stream = _tone()
	_voice.unit_size = 14.0
	_voice.max_distance = 140.0
	_voice.max_polyphony = 3
	add_child(_voice)
	used.connect(func(_peer: int) -> void: _voice.play())


func _tone() -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(int(RATE * SECONDS) * 2)
	for i in data.size() / 2:
		var t := float(i) / RATE
		var value := 0.0
		for p in PARTIALS:
			value += sin(TAU * p.x * t + sin(t * 31.0) * 0.4) * p.y * exp(-p.z * t)
		data.encode_s16(i * 2, int(clampf(value * minf(t * 400.0, 1.0), -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
