extends Object
## The beep of a noise maker, made from a tone.

const RATE := 22050
const SECONDS := 0.5

static var _beep: AudioStreamWAV


static func beep() -> AudioStreamWAV:
	if _beep:
		return _beep
	var data := PackedByteArray()
	data.resize(int(SECONDS * RATE) * 2)
	for i in data.size() / 2:
		var t := float(i) / RATE
		data.encode_s16(i * 2, int(sin(TAU * 1760.0 * t) * float(fmod(t, 0.25) < 0.09) * 22000.0))
	_beep = AudioStreamWAV.new()
	_beep.format = AudioStreamWAV.FORMAT_16_BITS
	_beep.mix_rate = RATE
	_beep.data = data
	return _beep
