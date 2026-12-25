class_name HorrorMood
extends Node
## What the night looks and sounds like on the own PC: darkness and fog only here and only for those who play,
## torches, the ghost, stuttering lamps, heartbeat and breath by distance, and the one scare.

const SOUNDS := "res://audio/horror/%s.wav"
const HEART_REACH := 18.0
const BREATH_REACH := 9.0
const FLICKER_REACH := 8.0
const SCARE_SECONDS := 0.9

var night: HorrorNight
var active := false
var ghost: Ghost

var _environment: Environment
var _moon: DirectionalLight3D
var _daylight: Daylight
var _lamps := {}                     # lamp -> its usual energy
var _torches := {}                   # peer -> SpotLight3D
var _wisps := {}                     # peer -> Node3D
var _loops := {}                     # name -> AudioStreamPlayer
var _moan: AudioStreamPlayer3D
var _moan_in := 6.0
var _hush := 0.0
var _flickers: Array[Array] = []     # [place, seconds left]
var _face: Ghost
var _scare := 0.0
var _last_ghost := Vector3.ZERO
var _ghost_speed := 0.0


func _ready() -> void:
	process_priority = 10            # after the daylight, so the night wins
	for id: String in ["heartbeat", "breath", "drone", "chase"]:
		var player := AudioStreamPlayer.new()
		var stream: AudioStreamWAV = load(SOUNDS % id).duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
		player.stream = stream
		player.bus = &"Music" if id == "chase" else &"Effects"
		player.volume_linear = 0.0
		add_child(player)
		_loops[id] = player


func jump_scare() -> void:
	if not active:
		return
	var camera := Player.mine.view.camera
	_scare = SCARE_SECONDS
	_face = Ghost.new(night.house.ghost_kind)
	camera.add_child(_face)
	var light := OmniLight3D.new()
	light.position = Vector3(0.15, -0.35, -0.25)
	light.light_color = Color(0.7, 0.8, 1.0)
	light.light_energy = 0.5
	light.omni_range = 1.4
	_face.add_child(light)
	Player.mine.view.shake = 1.0
	_once("sting", 0.0)


func hush(seconds: float) -> void:
	_hush = seconds


func flicker(at: Vector3) -> void:
	_flickers.append([at, 2.2])


func _once(id: String, volume: float) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = load(SOUNDS % id)
	player.bus = &"Effects"
	player.volume_db = volume
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _process(delta: float) -> void:
	var mine := Player.mine
	var wanted := mine != null and night.members.has(mine.peer) and night.phase == &"running" and night.house.holds(mine.global_position)
	if wanted != active:
		_switch(wanted)
	_hush = maxf(_hush - delta, 0.0)
	_show_ghost(delta)
	_show_others()
	_scare_step(delta)
	if active:
		_dark()
		_lamp_step(delta)
	_sound_step(delta)


# ---------------------------------------------------------------- light
func _switch(on: bool) -> void:
	active = on
	if _daylight == null:
		var found := get_tree().root.find_children("*", "Daylight", true, false)
		_daylight = found[0] if found else null
	if on:
		_make_night()
		Player.mine.view.camera.environment = _environment
		if not night.is_ghost(Player.mine.peer):
			Player.mine.view.set_first_person(true)
		for lamp: OmniLight3D in night.house.find_children("*", "OmniLight3D", true, false):
			_lamps[lamp] = lamp.light_energy
		return
	if Player.mine:
		Player.mine.view.camera.environment = null
		Player.mine.view.set_first_person(false)
	if _moon:
		_moon.queue_free()
		_moon = null
	for lamp: OmniLight3D in _lamps:
		lamp.light_energy = _lamps[lamp]
	_lamps.clear()
	if _daylight:
		_daylight._apply_graphics()      # gives the sun and the shared `night` value back


func _make_night() -> void:
	var seeing := night.is_ghost(Player.mine.peer)      # the ghost sees in the dark
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.008, 0.012, 0.022)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.20, 0.29, 0.46)
	e.ambient_light_energy = 0.9 if seeing else 0.30
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = Color(0.030, 0.045, 0.072)
	e.fog_density = 0.016 if seeing else 0.030
	e.fog_sky_affect = 1.0
	e.glow_enabled = true
	e.glow_intensity = 0.5
	e.ssao_enabled = Graphics.now.ssao
	e.ssao_intensity = 3.0
	e.volumetric_fog_enabled = Graphics.now.volumetric
	e.volumetric_fog_density = 0.012
	e.volumetric_fog_albedo = Color(0.65, 0.72, 0.85)
	e.volumetric_fog_length = 40.0
	_environment = e
	_moon = DirectionalLight3D.new()
	_moon.rotation_degrees = Vector3(-42, 55, 0)
	_moon.light_color = Color(0.48, 0.62, 1.0)
	_moon.light_energy = 0.16
	_moon.shadow_enabled = true
	_moon.directional_shadow_max_distance = 60.0
	add_child(_moon)


func _dark() -> void:
	if _daylight:
		_daylight.sun.visible = false
	RenderingServer.global_shader_parameter_set("night", 1.0)


func _lamp_step(delta: float) -> void:
	for flicker_: Array in _flickers:
		flicker_[1] -= delta
	_flickers = _flickers.filter(func(f: Array) -> bool: return f[1] > 0.0)
	var haunting := night.ghost_flags & GhostMind.SEEN
	for lamp: OmniLight3D in _lamps:
		var at := lamp.global_position
		var bad: bool = haunting and at.distance_to(night.ghost_at) < FLICKER_REACH \
				or _flickers.any(func(f: Array) -> bool: return at.distance_to(f[0]) < FLICKER_REACH)
		lamp.light_energy = _lamps[lamp] * 0.6 * ((0.05 if randf() < 0.35 else randf_range(0.5, 1.0)) if bad else 1.0)


## Torches of the seekers and the pale lights that spirits are.
func _show_others() -> void:
	for peer: int in Player.all:
		var player: Player = Player.all[peer]
		var lit: bool = night.phase == &"running" and night.members.has(peer) and night.torches.get(peer, false) and night.state_of(peer) == "free"
		if night.phase == &"running" and player.is_mine():
			lit = lit or night.torch_on
		if lit and not _torches.has(peer):
			_torches[peer] = _torch()
		if _torches.has(peer):
			var torch: SpotLight3D = _torches[peer]
			torch.visible = lit
			var turn := Basis.from_euler(Vector3(player.pitch, player.yaw, 0))
			torch.global_transform = Transform3D(turn, player.get_global_transform_interpolated().origin + Vector3.UP * (player.eye_height() - 0.22) + turn * Vector3(0.22, 0, -0.15))
			# A weak battery stutters before it dies.
			var weak: bool = player.is_mine() and night.battery < 0.15 and randf() < 0.2
			torch.light_energy = 0.4 if weak else 3.2
		var spirit: bool = night.phase == &"running" and night.state_of(peer) == "spirit" and not player.is_mine()
		if spirit and not _wisps.has(peer):
			_wisps[peer] = _wisp()
		if _wisps.has(peer):
			_wisps[peer].visible = spirit
			_wisps[peer].global_position = player.global_position + Vector3.UP * (1.35 + 0.12 * sin(Time.get_ticks_msec() * 0.003 + peer))


func _torch() -> SpotLight3D:
	var torch := SpotLight3D.new()
	torch.light_color = Color(1.0, 0.86, 0.62)
	torch.spot_range = 17.0
	torch.spot_angle = 27.0
	torch.spot_angle_attenuation = 0.7
	torch.spot_attenuation = 0.9
	torch.shadow_enabled = Graphics.now.local_shadows
	torch.light_volumetric_fog_energy = 1.6
	add_child(torch)
	return torch


func _wisp() -> Node3D:
	var light := OmniLight3D.new()
	light.light_color = Color(0.45, 0.65, 1.0)
	light.light_energy = 0.25
	light.omni_range = 2.2
	add_child(light)
	return light


# ---------------------------------------------------------------- the ghost
func _show_ghost(delta: float) -> void:
	var mine := Player.mine
	var there: bool = night.phase == &"running" and (night.board.mode == "house" or night.ghost_player() > 0)
	if not there:
		if ghost:
			ghost.queue_free()
			ghost = null
		return
	if ghost == null:
		ghost = Ghost.new(night.house.ghost_kind)
		add_child(ghost)
		_moan = AudioStreamPlayer3D.new()
		_moan.stream = load(SOUNDS % "moan")
		_moan.bus = &"Effects"
		_moan.max_distance = 22.0
		_moan.unit_size = 4.0
		ghost.add_child(_moan)
		_last_ghost = night.ghost_at
	var seen := bool(night.ghost_flags & GhostMind.SEEN) and not (mine and night.ghost_player() == mine.peer)
	ghost.visible = seen
	var moved := Vector2(night.ghost_at.x - _last_ghost.x, night.ghost_at.z - _last_ghost.z).length() / maxf(delta, 0.001)
	_ghost_speed = lerpf(_ghost_speed, minf(moved, 5.0), 1.0 - exp(-4.0 * delta))
	_last_ghost = night.ghost_at
	var still := bool(night.ghost_flags & GhostMind.STILL)
	ghost.pose(night.ghost_at, night.ghost_yaw, 0.0 if still else _ghost_speed, bool(night.ghost_flags & GhostMind.CRAWLING), delta)
	_moan.position = night.ghost_at + Vector3.UP * 1.4 - ghost.global_position
	_moan_in -= delta
	if _moan_in <= 0.0 and seen and _hush <= 0.0:
		_moan_in = randf_range(9.0, 18.0)
		_moan.play()


func _scare_step(delta: float) -> void:
	if _face == null:
		return
	_scare -= delta
	var camera := _face.get_parent() as Camera3D
	var near := lerpf(0.42, 0.75, maxf(_scare - 0.6, 0.0) / 0.3)
	var forward := -camera.global_basis.z
	var at := camera.global_position + forward * near - camera.global_basis.y * 1.45
	_face.pose(at, atan2(forward.x, forward.z), 0.0, false, delta)
	if _scare <= 0.0:
		_face.queue_free()
		_face = null


# ---------------------------------------------------------------- sound
func _sound_step(delta: float) -> void:
	var mine := Player.mine
	var living := active and not night.is_ghost(mine.peer) and night.state_of(mine.peer) != "spirit"
	var seen := bool(night.ghost_flags & GhostMind.SEEN)
	var distance := mine.global_position.distance_to(night.ghost_at) if living and seen else INF
	var chased := bool(night.ghost_flags & GhostMind.CHASING) and distance < 22.0
	var near := clampf(1.0 - distance / HEART_REACH, 0.0, 1.0) if living else 0.0
	var quiet := 0.0 if _hush > 0.0 else 1.0
	_fade("heartbeat", clampf(near * 1.6, 0.0, 1.0), delta)
	_loops.heartbeat.pitch_scale = 1.0 + near * 0.7
	_fade("breath", 0.7 * clampf(1.0 - distance / BREATH_REACH, 0.0, 1.0) * quiet if living else 0.0, delta)
	_fade("drone", 0.22 * quiet if active else 0.0, delta)
	_fade("chase", 0.75 * quiet if chased else 0.0, delta)
	var ambience := AudioServer.get_bus_index(&"Ambience")
	AudioServer.set_bus_mute(ambience, active and (_hush > 0.0 or chased))


func _fade(id: String, to: float, delta: float) -> void:
	var player: AudioStreamPlayer = _loops[id]
	player.volume_linear = to if _hush > 0.0 and to == 0.0 else move_toward(player.volume_linear, to, delta * 1.5)
	if player.volume_linear > 0.002 and not player.playing:
		player.play()
	elif player.volume_linear <= 0.002 and player.playing:
		player.stop()


func _exit_tree() -> void:
	if active:
		active = false
		AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Ambience"), false)
