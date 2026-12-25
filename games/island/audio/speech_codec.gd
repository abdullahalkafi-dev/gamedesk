class_name SpeechCodec
extends RefCounted
## Packs speech into 4 bits per sample (IMA ADPCM), so one voice needs about 65 kbit/s.
## Every packet carries its own start values: a lost packet never disturbs the next one.

const RATE := 16000
const STEPS: PackedInt32Array = [
	7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143,
	157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552,
	1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487,
	12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]
const SHIFTS: PackedInt32Array = [-1, -1, -1, -1, 2, 4, 6, 8]

var _index := 0


## Samples from -1 to 1, an even number of them.
func pack(samples: PackedFloat32Array) -> PackedByteArray:
	var guess := clampi(int(samples[0] * 32767.0), -32768, 32767)
	var out := PackedByteArray()
	out.resize(3 + samples.size() / 2)
	out.encode_s16(0, guess)
	out[2] = _index
	var low := 0
	for i in samples.size():
		var step := STEPS[_index]
		var gap := clampi(int(samples[i] * 32767.0), -32768, 32767) - guess
		var code := 0
		if gap < 0:
			code = 8
			gap = -gap
		var change := step >> 3
		if gap >= step:
			code |= 4
			gap -= step
			change += step
		if gap >= step >> 1:
			code |= 2
			gap -= step >> 1
			change += step >> 1
		if gap >= step >> 2:
			code |= 1
			change += step >> 2
		guess = clampi(guess - change if code & 8 else guess + change, -32768, 32767)
		_index = clampi(_index + SHIFTS[code & 7], 0, 88)
		if i & 1:
			out[3 + (i >> 1)] = low | code << 4
		else:
			low = code
	return out


static func unpack(data: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if data.size() < 4 or data[2] > 88:
		return out
	var guess := data.decode_s16(0)
	var index := data[2]
	out.resize((data.size() - 3) * 2)
	for i in out.size():
		var code := (data[3 + (i >> 1)] >> (4 if i & 1 else 0)) & 15
		var step := STEPS[index]
		var change := step >> 3
		if code & 4:
			change += step
		if code & 2:
			change += step >> 1
		if code & 1:
			change += step >> 2
		guess = clampi(guess - change if code & 8 else guess + change, -32768, 32767)
		index = clampi(index + SHIFTS[code & 7], 0, 88)
		out[i] = guess / 32768.0
	return out
