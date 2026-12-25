extends SceneTree
## Checks the speech codec: quality, size and speed. The network part is in net_test.gd.
## godot --headless --path games/island -s tests/voice_test.gd

func _initialize() -> void:
	var codec := SpeechCodec.new()
	var signal_power := 0.0
	var error_power := 0.0
	var bytes := 0
	var started := Time.get_ticks_usec()
	for packet in 25:                                             # one second of a voice-like sound
		var samples := PackedFloat32Array()
		for i in 640:
			var t := (packet * 640 + i) / 16000.0
			var tone := sin(TAU * 140 * t) * 0.35 + sin(TAU * 700 * t) * 0.18 + sin(TAU * 2300 * t) * 0.06
			samples.append(tone * (0.5 + 0.5 * sin(TAU * 4 * t)))
		var data := codec.pack(samples)
		bytes += data.size()
		var back := SpeechCodec.unpack(data)
		for i in 640:
			signal_power += samples[i] * samples[i]
			error_power += pow(samples[i] - back[i], 2)
	var ms := (Time.get_ticks_usec() - started) / 1000.0
	var quality := 10.0 * log(signal_power / error_power) / log(10.0)
	print("quality %.1f dB, %.0f kbit/s, %.1f ms of work per second of speech" % [quality, bytes * 8 / 1000.0, ms])
	var ok := quality > 20.0 and bytes * 8 < 70000
	print("ALL PASSED" if ok else "FAILED")
	quit(int(not ok))
