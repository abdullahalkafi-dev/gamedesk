class_name Ambience
extends Node
## The sound of where you are: birds, wind, sea, river, rain, insects, frogs, bamboo and the haunted wood.
## The places have their own sound, under a roof and under water everything changes, and now and then an animal calls.
## Also brings the thunder of a storm, the echo of a room and the music.

const FOLDER := "res://audio/ambience/%s"
const LOUDNESS := {"birds": -15.0, "wind": -21.0, "sea": -9.0, "river": -13.0, "rain": -9.0, "night": -17.0, "dread": -13.0, "cicadas": -27.0, "frogs": -17.0, "bamboo": -14.0,
		"bazaar": -13.0, "harbor": -14.0, "village": -16.0, "camp": -15.0, "indoor": -17.0, "underwater": -7.0}
const SYNTHESIZED: Array[String] = ["birds", "wind", "sea", "river", "rain", "night", "dread"]     # the loops kept as .wav
## place in layout.json -> its loop
const PLACE_LOOPS := {"bazaar": "bazaar", "port": "harbor", "bangla": "village", "camp": "camp"}
## Animals and things that are heard now and then: what, where it lives, and when.
const VOICES: Array[Array] = [["gulls", "port", "day"], ["dog", "bangla", "any"], ["goat", "bangla", "day"], ["duck", "bangla", "day"], ["cow", "bangla", "day"],
		["cat", "bazaar", "any"], ["dog", "bazaar", "night"], ["dog", "japan", "night"], ["chimes", "japan", "any"], ["chimes", "shrine", "any"],
		["owl", "forest", "night"], ["fish_jump", "pond", "day"]]
const VOICE_EVERY := Vector2(7.0, 22.0)
const ROOF := 9.0            # metres above the ears that still count as a roof
const THUNDER_EVERY := Vector2(18.0, 55.0)
const STORM := 0.6           # rain from which there is thunder
const ECHOES := {"room": [0.35, 0.6, 0.22], "tunnel": [0.85, 0.3, 0.4], "forest": [0.65, 0.85, 0.07]}   # size, damping, how much
const MUFFLED: Array[StringName] = [&"Effects", &"Ambience", &"Music", &"Voices"]
const CALLS: Array[String] = ["koel", "crow", "rooster"]
const CALL_EVERY := Vector2(18.0, 60.0)
const CHECK_EVERY := 0.5
const FADE := 0.45          # share of the way to the wanted loudness per second
const SEA_RINGS: Array[float] = [15.0, 40.0, 80.0, 130.0]

var _players: Dictionary[String, AudioStreamPlayer] = {}
var _wanted: Dictionary[String, float] = {}
var _rivers: Array[PackedVector3Array] = []
var _wait := 0.0
var _next_call := CALL_EVERY.x
var _caller: AudioStreamPlayer3D
var _daylight: Daylight
var indoor := false
var underwater := false
var echo := ""               # a key of ECHOES, or "" in the open

var _animal: AudioStreamPlayer3D
var _next_voice := VOICE_EVERY.x
var _next_thunder := THUNDER_EVERY.x
var _thunder: AudioStreamPlayer
var _flash: DirectionalLight3D


func _ready() -> void:
	if OS.has_feature("dedicated_server"):
		set_process(false)
		return
	_daylight = get_parent().get_node("Daylight")
	for id: String in LOUDNESS:
		var player := AudioStreamPlayer.new()
		player.stream = load(FOLDER % id + (".wav" if id in SYNTHESIZED else ".ogg"))
		if player.stream is AudioStreamOggVorbis:
			player.stream.loop = true
		player.bus = &"Ambience"
		player.volume_linear = 0.0
		add_child(player)
		_players[id] = player
		_wanted[id] = 0.0
	_caller = AudioStreamPlayer3D.new()
	_caller.bus = &"Ambience"
	_caller.volume_db = -8.0
	_caller.unit_size = 22.0
	add_child(_caller)
	_animal = _caller.duplicate()
	add_child(_animal)
	_thunder = AudioStreamPlayer.new()
	_thunder.bus = &"Ambience"
	add_child(_thunder)
	_flash = DirectionalLight3D.new()
	_flash.rotation_degrees = Vector3(-55, 30, 0)
	_flash.light_color = Color(0.8, 0.85, 1.0)
	_flash.shadow_enabled = true                        # no lightning under a roof
	_flash.visible = false
	add_child(_flash)
	add_child(Music.new())
	for river: Dictionary in Places.layout.rivers:
		var line := PackedVector3Array()
		for p: Array in river.points:
			line.append(Vector3(p[0], p[2], p[1]))
		_rivers.append(line)


func _process(delta: float) -> void:
	_wait -= delta
	var camera := get_viewport().get_camera_3d()
	if camera and _wait <= 0.0:
		_wait = CHECK_EVERY
		_listen(camera.global_position)
	_next_call -= delta
	if camera and _next_call <= 0.0:
		_next_call = randf_range(CALL_EVERY.x, CALL_EVERY.y)
		_call(camera.global_position)
	_next_voice -= delta
	if camera and _next_voice <= 0.0:
		_next_voice = randf_range(VOICE_EVERY.x, VOICE_EVERY.y)
		_voice(camera.global_position)
	_next_thunder -= delta
	if camera and _next_thunder <= 0.0:
		_next_thunder = randf_range(THUNDER_EVERY.x, THUNDER_EVERY.y)
		if _daylight.rain > STORM and not underwater:
			_strike()
	for id in _players:
		var player := _players[id]
		var volume := lerpf(player.volume_linear, _wanted[id] * db_to_linear(LOUDNESS[id]), 1.0 - pow(1.0 - FADE, delta))
		player.volume_linear = volume
		if volume > 0.002 and not player.playing:
			player.play(randf() * player.stream.get_length())
		elif volume < 0.001 and player.playing:
			player.stop()


func _listen(ear: Vector3) -> void:
	var night := _daylight.night
	var rain := _daylight.rain
	var above := 1.0 if ear.y > Water.LEVEL else 0.15
	var forest := Terrain.current.mask_at(ear.x, ear.z).b
	var haunted := 0.0
	for spot: Array in Places.layout.forests.haunted:
		haunted = maxf(haunted, 1.0 - smoothstep(spot[2] * 0.6, spot[2] * 1.05, Vector2(ear.x - spot[0], ear.z - spot[1]).length()))
	var height := smoothstep(20.0, 110.0, ear.y)
	_wanted.birds = (0.35 + 0.65 * forest) * (1.0 - night) * (1.0 - rain) * (1.0 - haunted) * above
	_wanted.night = night * (1.0 - rain * 0.8) * (1.0 - haunted * 0.7) * (1.0 - height * 0.6) * above
	_wanted.wind = (0.25 + 0.75 * height + 0.35 * rain) * above
	_wanted.rain = rain * above
	_wanted.dread = haunted * lerpf(0.35, 1.0, night) * above
	_wanted.sea = _sea(ear) * above
	_wanted.cicadas = _wanted.birds * forest
	_wanted.frogs = _wanted.night * _inside(ear, Places.layout.ponds + Places.layout.forests.palm, 1.5)
	_wanted.bamboo = _inside(ear, Places.layout.forests.bamboo, 1.0) * above
	_wanted.river = _river(ear) * above
	for id: String in PLACE_LOOPS:
		_wanted[PLACE_LOOPS[id]] = _near(ear, id) * above
	_wanted.bazaar *= 1.0 - night * 0.65
	_look_around(ear)
	_wanted.indoor = 1.0 if indoor else 0.0
	_wanted.underwater = 1.0 if underwater else 0.0
	if indoor:                                          # walls keep most of the outside out
		for id: String in LOUDNESS:
			if id != "indoor" and id != "dread":
				_wanted[id] *= 0.55 if id == "rain" else 0.3


## Under a roof or under water, and which echo belongs to it.
func _look_around(ear: Vector3) -> void:
	underwater = ear.y < Water.height_at(ear.x, ear.z) and Water.depth_at(ear.x, ear.z) > 0.0
	var camera := get_viewport().get_camera_3d()
	var up := PhysicsRayQueryParameters3D.create(ear, ear + Vector3.UP * ROOF, Layers.WORLD)
	up.hit_back_faces = true
	indoor = not underwater and not camera.get_world_3d().direct_space_state.intersect_ray(up).is_empty()
	echo = ""
	if indoor:
		echo = "tunnel" if Terrain.current.height_at(ear.x, ear.z) > ear.y + 1.0 else "room"
	elif Terrain.current.mask_at(ear.x, ear.z).b > 0.5:
		echo = "forest"
	for bus in MUFFLED:
		_switch(bus, AudioEffectLowPassFilter, underwater)
	var reverb := _switch(&"Effects", AudioEffectReverb, echo != "") as AudioEffectReverb
	if echo != "" and reverb:
		reverb.room_size = ECHOES[echo][0]
		reverb.damping = ECHOES[echo][1]
		reverb.wet = ECHOES[echo][2]


## Turns the effect of a kind on a bus on or off, and returns it.
func _switch(bus: StringName, kind: Variant, on: bool) -> AudioEffect:
	var index := AudioServer.get_bus_index(bus)
	for i in AudioServer.get_bus_effect_count(index):
		if is_instance_of(AudioServer.get_bus_effect(index, i), kind):
			AudioServer.set_bus_effect_enabled(index, i, on)
			return AudioServer.get_bus_effect(index, i)
	return null


func _exit_tree() -> void:
	for bus in MUFFLED:
		_switch(bus, AudioEffectLowPassFilter, false)
	_switch(&"Effects", AudioEffectReverb, false)


## 1 inside a place of the layout, fading out around it.
func _near(ear: Vector3, id: String) -> float:
	var zone: Dictionary = Places.layout.zones[id]
	var far := Vector2(ear.x - zone.pos[0], ear.z - zone.pos[1]).length()
	return 1.0 - smoothstep(zone.radius * 0.6, zone.radius * 1.15, far)


func _voice(ear: Vector3) -> void:
	if underwater or indoor or _animal.playing or _daylight.rain > STORM:
		return
	var here := VOICES.filter(_lives.bind(ear))
	if here.is_empty():
		return
	var what: String = here.pick_random()[0]
	_animal.stream = load(FOLDER % what + ".ogg")
	var side := Vector2.from_angle(randf() * TAU) * randf_range(12.0, 40.0)
	_animal.global_position = ear + Vector3(side.x, 1.0, side.y)
	_animal.pitch_scale = randf_range(0.94, 1.06)
	_animal.play()


## Whether an entry of VOICES can be heard here and now.
func _lives(entry: Array, ear: Vector3) -> bool:
	if entry[2] != "any" and (entry[2] == "night") != (_daylight.night > 0.5):
		return false
	match entry[1]:
		"forest":
			return Terrain.current.mask_at(ear.x, ear.z).b > 0.4
		"pond":
			return _inside(ear, Places.layout.ponds, 1.6) > 0.3
	return _near(ear, entry[1]) > 0.3


## Lightning first, then the thunder a moment later.
func _strike() -> void:
	_flash.visible = true
	var light := create_tween()
	for energy: float in [2.6, 0.3, 1.8, 0.0]:
		light.tween_property(_flash, "light_energy", energy, 0.07)
	light.tween_callback(_flash.hide)
	light.tween_interval(randf_range(0.4, 2.2))
	light.tween_callback(func() -> void:
		_thunder.stream = load(FOLDER % ("thunder_%d" % (randi() % 2)) + ".ogg")
		_thunder.volume_db = -9.0 if indoor else -3.0
		_thunder.play())


## 1 in the middle of one of the circles (x, z, radius), 0 outside.
func _inside(ear: Vector3, circles: Array, wider: float) -> float:
	var most := 0.0
	for spot: Array in circles:
		most = maxf(most, 1.0 - smoothstep(spot[2] * 0.5, spot[2] * wider, Vector2(ear.x - spot[0], ear.z - spot[1]).length()))
	return most


## By day a bird calls from a tree; the rooster only in the early morning.
func _call(ear: Vector3) -> void:
	if _wanted.birds < 0.2 or _caller.playing:
		return
	var early := _daylight.hour > 5.0 and _daylight.hour < 8.0
	_caller.stream = load(FOLDER % (CALLS[2] if early else CALLS[randi() % 2]) + ".ogg")
	var side := Vector2.from_angle(randf() * TAU) * randf_range(25.0, 60.0)
	_caller.global_position = ear + Vector3(side.x, 6.0, side.y)
	_caller.play()


func _sea(ear: Vector3) -> float:
	var loud := 0.0
	for ring in SEA_RINGS:
		for i in 8:
			var at := Vector2(ear.x, ear.z) + Vector2.from_angle(TAU * i / 8.0) * ring
			if maxf(absf(at.x), absf(at.y)) > 700.0 and Terrain.current.height_at(at.x, at.y) < -5.0:
				loud = maxf(loud, 1.0 - ring / 170.0)
	return loud * (1.0 - smoothstep(20.0, 80.0, ear.y))


func _river(ear: Vector3) -> float:
	var nearest := INF
	for line in _rivers:
		for i in line.size() - 1:
			var a := Vector3(line[i].x, 0, line[i].z)
			var b := Vector3(line[i + 1].x, 0, line[i + 1].z)
			var on := Geometry3D.get_closest_point_to_segment(ear, a, b)
			nearest = minf(nearest, on.distance_to(ear) - line[i].y)
	return 1.0 - smoothstep(0.0, 55.0, nearest)
