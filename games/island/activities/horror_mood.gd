class_name HorrorMood
extends Node
## What the night looks and sounds like on the own PC: darkness and fog only here and only for those who play,
## torches, the ghost, stuttering lamps, heartbeat and breath by distance, the capture and the glimpses.

const BREATH_REACH := 9.0
const FLICKER_REACH := 8.0
const CAPTURE := 2.4                 # seconds: she comes at the eyes, then it is black
const LUNGE := 0.3
const GLIMPSE_SECONDS := 1.3
const MOON := 0.16
const SIGHT := 100.0                 # the fog hides what is further; the ghost sees further
const GHOST_SIGHT := 160.0
const ROOF := 8.0
const QUIET := Vector2(35.0, 75.0)   # seconds between the small noises of an empty house
const HUM := Vector2(18.0, 35.0)

var night: HorrorNight
var active := false
var chosen_view := false             # whether the player was in first person before the night, to give it back
var ghost: Ghost

var _environment: Environment
var _moon: DirectionalLight3D
var _daylight: Daylight
var _lamps := {}                     # lamp -> its usual energy
var _torches := {}                   # peer -> SpotLight3D
var _wisps := {}                     # peer -> Node3D
var _holding := {}                   # peer -> whether their hand holds the torch
var _arms: GunArms                   # the own hand with the torch, in first person
var _bodiless := false               # the own body is only a shadow
var _loops := {}                     # name -> AudioStreamPlayer
var _hum: AudioStreamPlayer3D
var _hum_in := 6.0
var _crawl_in := 0.0
var _chasing := false
var _noise_in := 40.0
var _indoors := false
var _roof_wait := 0.0
var _far := 0.0                      # how far the camera saw before
var _hush := 0.0
var _flickers: Array[Array] = []     # [place, seconds left]
var _face: Ghost
var _scare := 0.0
var _far_figure: Ghost
var _far_left := 0.0
var _last_ghost := Vector3.ZERO
var _ghost_speed := 0.0


func _ready() -> void:
	process_priority = 10            # after the daylight, so the night wins
	for id: String in ["heart", "scared_breath", "dark_drone", "chase_music"]:
		var player := AudioStreamPlayer.new()
		var stream: AudioStreamOggVorbis = HauntedHouse.sound(id).duplicate()
		stream.loop = true
		player.stream = stream
		player.bus = &"Music" if id == "chase_music" else &"Effects"
		player.volume_linear = 0.0
		add_child(player)
		_loops[id] = player


## The short scene for the caught one: her face, and then the dark. Nothing bloody.
func capture() -> void:
	if not active or _face:
		return
	var camera := Player.mine.view.camera
	_scare = CAPTURE
	_face = Ghost.new(night.house.ghost_kind)
	camera.add_child(_face)
	var light := OmniLight3D.new()
	light.position = Vector3(0.15, -0.35, -0.25)
	light.light_color = Color(0.7, 0.8, 1.0)
	light.light_energy = 0.5
	light.omni_range = 1.4
	_face.add_child(light)
	Player.mine.view.shake = 1.0
	_once("shock", 4.0)


func capturing() -> bool:
	return _scare > 0.0


## She stands far off for a moment, and is gone when the lamps stutter.
func glimpse(at: Vector3) -> void:
	if not active or _far_figure:
		return
	_far_figure = Ghost.new(night.house.ghost_kind)
	add_child(_far_figure)
	_far_left = GLIMPSE_SECONDS
	var to := Player.mine.global_position - at
	_far_figure.pose(at, atan2(-to.x, -to.z), 0.0, false, 0.0)
	_once("whisper", -8.0)


func hush(seconds: float) -> void:
	_hush = seconds


func flicker(at: Vector3) -> void:
	_flickers.append([at, 2.2])


func _once(id: String, volume: float) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = HauntedHouse.sound(id)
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
	_glimpse_step(delta)
	if active:
		_dark(delta)
		_lamp_step(delta)
	_sound_step(delta)


# ---------------------------------------------------------------- light
func _switch(on: bool) -> void:
	active = on
	Music.mood(&"silent" if on else &"")          # the night has its own sounds
	if _daylight == null:
		var found := get_tree().root.find_children("*", "Daylight", true, false)
		_daylight = found[0] if found else null
	if on:
		chosen_view = Player.mine.view.first_person
		_make_night()
		Player.mine.view.camera.environment = _environment
		_far = Player.mine.view.camera.far
		Player.mine.view.camera.far = GHOST_SIGHT if night.is_ghost(Player.mine.peer) else SIGHT
		if not night.is_ghost(Player.mine.peer):
			Player.mine.view.set_first_person(true)
		for lamp: OmniLight3D in night.house.find_children("*", "OmniLight3D", true, false):
			_lamps[lamp] = lamp.light_energy
		return
	if Player.mine:
		Player.mine.view.camera.environment = null
		Player.mine.view.camera.far = _far
		Player.mine.view.set_first_person(chosen_view)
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
	e.ambient_light_energy = 0.9 if seeing else 0.45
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
	_moon.light_energy = MOON
	_moon.shadow_enabled = true
	_moon.directional_shadow_max_distance = 60.0
	add_child(_moon)


func _dark(delta: float) -> void:
	_roof_wait -= delta
	if _roof_wait <= 0.0:
		_roof_wait = 0.3
		var from := Player.mine.global_position + Vector3.UP * 1.7
		var ask := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * ROOF, Layers.WORLD)
		_indoors = not Player.mine.get_world_3d().direct_space_state.intersect_ray(ask).is_empty()
	# Under a roof the moon is not seen, and its shadows cost as much as the house.
	_moon.light_energy = move_toward(_moon.light_energy, 0.0 if _indoors else MOON, delta * 0.4)
	_moon.visible = _moon.light_energy > 0.0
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
		_hold_torch(peer, player, lit)
		if _torches.has(peer):
			var torch: SpotLight3D = _torches[peer]
			torch.visible = lit
			var turn := Basis.from_euler(Vector3(player.pitch, player.yaw, 0))
			# The own beam starts ahead of the own hand, or the hand would be the brightest thing in the house.
			var from := Vector3.UP * player.eye_height() + turn * Vector3(0.03, -0.03, -0.3) if player.is_mine() and player.view.first_person \
					else Vector3.UP * (player.eye_height() - 0.22) + turn * Vector3(0.22, 0, -0.15)
			torch.global_transform = Transform3D(turn, player.get_global_transform_interpolated().origin + from)
			# A weak battery stutters before it dies.
			var weak: bool = player.is_mine() and night.battery < 0.15 and randf() < 0.2
			torch.light_energy = 0.4 if weak else 3.2
		var spirit: bool = night.phase == &"running" and night.state_of(peer) == "spirit" and not player.is_mine()
		if spirit and not _wisps.has(peer):
			_wisps[peer] = _wisp()
		if _wisps.has(peer):
			_wisps[peer].visible = spirit
			_wisps[peer].global_position = player.global_position + Vector3.UP * (1.35 + 0.12 * sin(Time.get_ticks_msec() * 0.003 + peer))


## Others hold it in their own hand; the own player sees an arm before the eyes.
func _hold_torch(peer: int, player: Player, lit: bool) -> void:
	if player.is_mine():
		var shown := lit and player.view.first_person
		# Looking down at a chest, the own shoulders would be all one sees.
		var bare: bool = active and player.view.first_person
		if bare != _bodiless:
			_bodiless = bare
			player.show_body(not bare)
		if shown and not is_instance_valid(_arms):
			_arms = GunArms.new()
			player.view.camera.add_child(_arms)
			_arms.setup(Net.people[peer].look)
			# The beam leaves the torch forwards: without this its black body and the hand are lost in the dark.
			var glow := OmniLight3D.new()
			glow.position = Vector3(0.02, 0.06, -0.3)
			glow.light_color = Color(1.0, 0.86, 0.66)
			glow.light_energy = 0.22
			glow.omni_range = 0.55
			_arms.add_child(glow)
		if is_instance_valid(_arms) and shown != _holding.get(peer, false):
			_arms.hold_thing(&"torch" if shown else &"")
			_holding[peer] = shown
	elif lit != _holding.get(peer, false):
		player.human.hold(&"torch" if lit else &"")
		_holding[peer] = lit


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
		_hum = AudioStreamPlayer3D.new()
		_hum.stream = HauntedHouse.sound("hum" if night.house.ghost_kind == "onryo" else "ghost_moan")
		_hum.bus = &"Effects"
		_hum.max_distance = 28.0
		_hum.unit_size = 4.0
		ghost.add_child(_hum)
		_last_ghost = night.ghost_at
	var seen := bool(night.ghost_flags & GhostMind.SEEN) and not (mine and night.ghost_player() == mine.peer)
	ghost.visible = seen
	var chasing := bool(night.ghost_flags & GhostMind.CHASING)
	if chasing and not _chasing:
		night.house.play_at(&"ghost_moan", night.ghost_at + Vector3.UP * 1.4, 2.0, 40.0)
	_chasing = chasing
	var moved := Vector2(night.ghost_at.x - _last_ghost.x, night.ghost_at.z - _last_ghost.z).length() / maxf(delta, 0.001)
	_ghost_speed = lerpf(_ghost_speed, minf(moved, 5.0), 1.0 - exp(-4.0 * delta))
	_last_ghost = night.ghost_at
	var still := bool(night.ghost_flags & (GhostWeakness.STILL | GhostWeakness.STUNNED | GhostWeakness.RESTING))
	ghost.listening = bool(night.ghost_flags & GhostMind.LOOKING)
	ghost.reaching = bool(night.ghost_flags & GhostMind.SEARCHING)
	ghost.pose(night.ghost_at, night.ghost_yaw, 0.0 if still else _ghost_speed, bool(night.ghost_flags & GhostMind.CRAWLING), delta)
	_hum.position = night.ghost_at + Vector3.UP * 1.4 - ghost.global_position
	_hum_in -= delta
	if _hum_in <= 0.0 and seen and _hush <= 0.0 and not night.ghost_flags & GhostMind.CHASING:
		_hum_in = randf_range(HUM.x, HUM.y)
		_hum.play()
	elif _hum.playing and (_hush > 0.0 or night.ghost_flags & GhostMind.CHASING):
		_hum.stop()
	_crawl_in -= delta
	if _crawl_in <= 0.0 and seen and night.ghost_flags & GhostMind.CRAWLING:
		_crawl_in = 4.0
		night.house.play_at(&"crawl", night.ghost_at + Vector3.UP * 2.8, 0.0, 24.0)


func _scare_step(delta: float) -> void:
	_scare = maxf(_scare - delta, 0.0)
	if _face == null:
		return
	var camera := _face.get_parent() as Camera3D
	var near := lerpf(0.4, 1.3, clampf((_scare - CAPTURE + LUNGE) / LUNGE, 0.0, 1.0))
	Player.mine.view.shake = maxf(Player.mine.view.shake, 0.55)
	var forward := -camera.global_basis.z
	_face.scream(smoothstep(0.0, 0.45, CAPTURE - _scare))
	_face.pose(camera.global_position + forward * near, atan2(forward.x, forward.z), 0.0, false, delta)
	# her face in the middle of the view, wherever the head hangs and however the camera tilts
	_face.human.global_position += camera.global_position + forward * near + camera.global_basis.y * 0.14 - _face.face_point()
	if _scare <= CAPTURE * 0.5:          # the screen is black by now
		_face.queue_free()
		_face = null


func _glimpse_step(delta: float) -> void:
	if _far_figure == null:
		return
	_far_left -= delta
	if _far_left <= 0.0 or not active:
		flicker(_far_figure.human.global_position)
		_far_figure.queue_free()
		_far_figure = null


# ---------------------------------------------------------------- sound
func _sound_step(delta: float) -> void:
	var mine := Player.mine
	var living := active and not night.is_ghost(mine.peer) and night.state_of(mine.peer) != "spirit"
	var seen := bool(night.ghost_flags & GhostMind.SEEN)
	var distance := mine.global_position.distance_to(night.ghost_at) if living and seen else INF
	# The heart knows a friend who is the ghost even while she is unseen.
	var felt := mine.global_position.distance_to(night.ghost_at) if living and (seen or night.board.mode == "friend") else INF
	var chased := bool(night.ghost_flags & GhostMind.CHASING) and distance < 22.0
	var near := clampf(1.0 - felt / HorrorRules.HEART_REACH, 0.0, 1.0) if living else 0.0
	var quiet := 0.0 if _hush > 0.0 else 1.0
	var hidden := living and night.state_of(mine.peer) == "hidden"
	_fade("heart", clampf(near * 1.6 + (0.4 if hidden else 0.0), 0.0, 1.0), delta)
	_loops.heart.pitch_scale = 1.0 + near * 0.5
	var breathing := clampf(1.0 - distance / BREATH_REACH, 0.0, 1.0) * quiet if living else 0.0
	_fade("scared_breath", maxf(0.7 * breathing, 0.6 if hidden else 0.0), delta)
	_fade("dark_drone", 0.25 * quiet if active else 0.0, delta)
	_fade("chase_music", 0.8 * quiet if chased else 0.0, delta)
	var ambience := AudioServer.get_bus_index(&"Ambience")
	AudioServer.set_bus_mute(ambience, active and (_hush > 0.0 or chased))
	if living and not chased and _hush <= 0.0:
		_small_noises(delta)


## Now and then the empty house makes itself heard, from a place that fits. It does no harm.
func _small_noises(delta: float) -> void:
	_noise_in -= delta
	if _noise_in > 0.0:
		return
	_noise_in = randf_range(QUIET.x, QUIET.y)
	var mine := Player.mine
	var here := mine.global_position + Vector3.UP * 1.5
	var pick := randf()
	var box: Array = night.board.items.filter(func(t: Dictionary) -> bool: return t.id == "music_box" and t.by == 0)
	if pick < 0.2 and not box.is_empty() and box[0].at.distance_to(here) > 5.0:
		night.house.play_at(&"music_box", box[0].at, -4.0, 35.0)
	elif pick < 0.35 and _indoors:
		night.house.play_at(&"steps_above", here + Vector3(randf_range(-3.0, 3.0), 3.0, randf_range(-3.0, 3.0)), -3.0)
	elif pick < 0.65:
		var places := night.house.patrols().filter(func(p: Marker3D) -> bool: return p.global_position.distance_to(here) > 10.0)
		if not places.is_empty():
			places.sort_custom(func(a: Marker3D, b: Marker3D) -> bool: return a.global_position.distance_to(here) < b.global_position.distance_to(here))
			night.house.play_at(&"laugh", places[randi() % mini(4, places.size())].global_position + Vector3.UP, -4.0, 40.0)
	elif pick < 0.9:
		var doors := night.house.doors().filter(func(d: Node3D) -> bool: return d.global_position.distance_to(here) > 6.0 and d.global_position.distance_to(here) < 25.0)
		if not doors.is_empty():
			night.house.play_at(&"things/door_close", doors.pick_random().global_position)
	else:
		night.house.play_at(&"whisper", here + Vector3.BACK.rotated(Vector3.UP, mine.yaw), -8.0, 8.0)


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
