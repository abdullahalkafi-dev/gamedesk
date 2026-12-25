class_name Voice
extends Node3D
## Voice chat. Sits at the mouth of every Player. The own one records and sends, the others play what arrives.
## "near": friends hear you by distance. "radio": everybody hears you clearly, wherever they are.

const PACKET := 640                    # samples, 40 ms
const RANGE := 45.0                    # metres a near voice carries
const HOLD := 0.35                     # seconds the gate stays open after the last sound
const LATE := 0.09                     # seconds kept in reserve against uneven arrival

static var radio := true
static var gate := 0.012               # quieter than this is background noise
static var muted := false

var level := 0.0                       # 0-1, moves the lips and the indicator

var _codec := SpeechCodec.new()
var _capture: AudioEffectCapture
var _waiting := PackedFloat32Array()
var _step := 3.0
var _at := 0.0
var _open := 0.0
var _playback: AudioStreamGeneratorPlayback
var _speaker: AudioStreamPlayer3D
var _radio_speaker: AudioStreamPlayer
var _by_radio := false
var _room := 0                         # free space of the playback buffer when nothing waits

@onready var player: Player = get_parent()


func _ready() -> void:
	position = Vector3.UP * 1.6
	set_process(true)
	if player.is_mine():
		_open_microphone()
	else:
		_speaker = AudioStreamPlayer3D.new()
		_speaker.max_distance = RANGE
		_speaker.unit_size = 9.0
		_speaker.attenuation_filter_cutoff_hz = 9000.0
		_radio_speaker = AudioStreamPlayer.new()
		for s: Node in [_speaker, _radio_speaker]:
			s.stream = AudioStreamGenerator.new()
			s.stream.mix_rate = SpeechCodec.RATE
			s.stream.buffer_length = 0.4
			s.bus = &"Voice"
			add_child(s)


func _open_microphone() -> void:
	# Alone there is nobody to talk to, so the microphone stays closed.
	if DisplayServer.get_name() == "headless" or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	var bus := AudioServer.get_bus_index(&"Microphone")
	_capture = AudioServer.get_bus_effect(bus, 0) as AudioEffectCapture
	_step = AudioServer.get_mix_rate() / SpeechCodec.RATE
	var source := AudioStreamPlayer.new()
	source.stream = AudioStreamMicrophone.new()
	source.bus = &"Microphone"
	add_child(source)
	source.play()


func _process(delta: float) -> void:
	if _capture:
		_record(delta)
	level = maxf(level - delta * 5.0, 0.0)
	player.talking = level if player.is_mine() else maxf(player.talking, level)


func _record(delta: float) -> void:
	var frames := _capture.get_buffer(_capture.get_frames_available())
	while _at < frames.size():                                # average down to 16000 samples a second
		var from := int(_at)
		var to := mini(int(_at + _step), frames.size())
		var sum := 0.0
		for i in range(from, maxi(to, from + 1)):
			sum += frames[i].x + frames[i].y
		_waiting.append(sum * 0.5 / maxi(to - from, 1))
		_at += _step
	_at -= frames.size()
	_open = maxf(_open - delta, 0.0)
	var allowed := not muted and (_open_mic() or Input.is_action_pressed("talk"))
	while _waiting.size() >= PACKET:
		var part := _waiting.slice(0, PACKET)
		_waiting = _waiting.slice(PACKET)
		send(part, allowed)


## Sends one packet if it is loud enough. Tests call this with made-up sound.
func send(part: PackedFloat32Array, allowed := true) -> void:
	var power := 0.0
	for s in part:
		power += s * s
	power = sqrt(power / part.size())
	if power > gate and allowed:
		_open = HOLD
	if _open <= 0.0 or not allowed:
		return
	level = maxf(level, clampf(power * 9.0, 0.0, 1.0))
	if multiplayer.get_peers().is_empty():
		return
	var data := _codec.pack(part)
	for id: int in Player.all:
		if id != player.peer and (not player.ghost or Player.all[id].ghost) and (radio or Player.all[id].global_position.distance_to(player.global_position) < RANGE):
			hear.rpc_id(id, data, radio)


@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func hear(data: PackedByteArray, by_radio: bool) -> void:
	if multiplayer.get_remote_sender_id() != player.peer:
		return
	var samples := SpeechCodec.unpack(data)
	if samples.is_empty():
		return
	var speaker: Node = _radio_speaker if by_radio else _speaker
	speaker.bus = &"Ghosts" if player.ghost else &"Voice"
	if not speaker.playing or by_radio != _by_radio:
		_speaker.stop()
		_radio_speaker.stop()
		speaker.play()
		_by_radio = by_radio
		_playback = speaker.get_stream_playback()
		_room = _playback.get_frames_available()
	if _playback.get_frames_available() >= _room:    # it ran empty: keep a reserve again
		for i in int(LATE * SpeechCodec.RATE):
			_playback.push_frame(Vector2.ZERO)
	var frames := PackedVector2Array()
	frames.resize(samples.size())
	var power := 0.0
	for i in samples.size():
		frames[i] = Vector2(samples[i], samples[i])
		power += samples[i] * samples[i]
	if _playback.can_push_buffer(frames.size()):
		_playback.push_buffer(frames)
	level = maxf(level, clampf(sqrt(power / samples.size()) * 9.0, 0.0, 1.0))


func _open_mic() -> bool:
	return Settings.values.voice_mode == "Open mic"
