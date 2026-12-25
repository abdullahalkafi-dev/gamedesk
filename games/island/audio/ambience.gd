class_name Ambience
extends Node
## The sound of where you are: birds, wind, sea, river, rain, insects, frogs, bamboo and the haunted wood.
## Now and then a single bird or a rooster calls from somewhere around.

const FOLDER := "res://audio/ambience/%s"
const LOUDNESS := {"birds": -15.0, "wind": -21.0, "sea": -9.0, "river": -13.0, "rain": -9.0, "night": -17.0, "dread": -13.0, "cicadas": -27.0, "frogs": -17.0, "bamboo": -14.0}
const RECORDED: Array[String] = ["cicadas", "frogs", "bamboo"]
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


func _ready() -> void:
	_daylight = get_parent().get_node("Daylight")
	for id: String in LOUDNESS:
		var player := AudioStreamPlayer.new()
		player.stream = load(FOLDER % id + (".ogg" if id in RECORDED else ".wav"))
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
