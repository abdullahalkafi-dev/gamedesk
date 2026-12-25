class_name HauntedHouse
extends Zone
## A house for the horror night: it tells the rules where to hide, search and walk, it creaks, and it has the board at its gate.

signal creak(position: Vector3)

const QUIET_SPEED := 2.2             # crouching is slower than this, so it never makes a board creak
const BOARD_REACH := 0.6
const CREAK_PAUSE := 0.9
const FLAME_LIGHT := Color(1.0, 0.62, 0.28)
const TICK := 1.0                    # seconds between two strokes of the clock
const DRIP := 2.3
const CAW := Vector2(9.0, 26.0)      # seconds between two calls of a crow
const CREAK := Vector2(25.0, 60.0)   # seconds between two creaks of a door nobody touches
const ROCK := 0.11                   # how far the chair rocks, radians

## Which ghost lives here: "onryo" or "nishi".
var ghost_kind := "onryo"

var _boards: Array[Marker3D] = []
var _rest := {}                      # peer -> seconds until that person can creak again
var _flames: Array[OmniLight3D] = []
var _rockers: Array[Node3D] = []
var _clocked := {}                   # marker -> seconds until its next sound
var _time := 0.0


func _ready() -> void:
	_boards = _poses("Board_")
	_bring_to_life()


## Call after the markers and doors exist: adds the rules and the board where the friends start.
func open_for_play(gate: Transform3D) -> void:
	var night := HorrorNight.new()
	night.name = "Night"
	night.house = self
	night.transform = gate
	add_child(night)


## A sound of the night: a recorded one where there is one, else a computed one.
static func sound(id: String) -> AudioStream:
	var path := "res://audio/%s.ogg" % (id if "/" in id else "horror/" + id)
	return load(path if ResourceLoader.exists(path) else path.get_basename() + ".wav")


## Small things that move and sound, each where a marker of the model asks for it.
func _bring_to_life() -> void:
	for marker in _poses("Flame_"):
		_flames.append(_flame(marker.position))
	for marker in _poses("Dust_"):
		_add_near(_dust(), marker.position)
	for marker in _poses("Fog_"):
		_add_near(_fog(), marker.position)
	for marker in _poses("Rocker_"):
		var chair: Node3D = load("res://zones/mansion/models/rocker.glb").instantiate()
		chair.rotation = marker.rotation
		_add_near(chair, marker.position)
		_rockers.append(chair)
	for marker in _poses("Clock_") + _poses("Drip_") + _poses("Crow_") + _poses("Creak_"):
		_clocked[marker] = randf() * DRIP


func _add_near(node: Node3D, at: Vector3) -> void:
	node.position = at
	$Near.add_child(node)


func _flame(at: Vector3) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = FLAME_LIGHT
	light.light_energy = 0.55
	light.omni_range = 5.0
	light.omni_attenuation = 1.3
	light.distance_fade_enabled = true
	light.distance_fade_begin = 18.0
	light.distance_fade_length = 10.0
	_add_near(light, at)
	return light


## Dust that hangs in the air of one room and shows where light falls.
func _dust() -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	var mote := QuadMesh.new()
	mote.size = Vector2(0.008, 0.008)
	var material := StandardMaterial3D.new()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_color = Color(0.75, 0.72, 0.65)
	mote.material = material
	dust.mesh = mote
	dust.amount = 90
	dust.lifetime = 14.0
	dust.preprocess = 14.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(3.2, 1.4, 2.2)
	dust.gravity = Vector3(0, -0.004, 0)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.01
	dust.initial_velocity_max = 0.05
	dust.visibility_range_end = 25.0
	return dust


## Fog that lies low on the ground outside. Only presets with volumetric fog draw it.
func _fog() -> FogVolume:
	var fog := FogVolume.new()
	fog.size = Vector3(26, 1.6, 26)
	fog.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	var material := FogMaterial.new()
	material.density = 0.22
	material.albedo = Color(0.7, 0.76, 0.85)
	material.edge_fade = 0.6
	material.height_falloff = 1.4
	fog.material = material
	return fog


func _process(delta: float) -> void:
	super(delta)
	_time += delta
	for i in _flames.size():
		var flicker := 0.86 + 0.09 * sin(_time * 11.0 + i * 2.1) + 0.07 * sin(_time * 27.0 + i * 5.3) * sin(_time * 3.1 + i)
		_flames[i].light_color = FLAME_LIGHT * flicker       # the night owns the lamps' energy
	for chair in _rockers:
		chair.rotation.x = sin(_time * 1.9) * ROCK * (0.35 + 0.65 * absf(sin(_time * 0.11)))
	if not $Near.visible:
		return
	for marker: Marker3D in _clocked:
		_clocked[marker] -= delta
		if _clocked[marker] > 0.0:
			continue
		if marker.name.begins_with("Clock_"):
			_clocked[marker] = TICK
			play_stream(_blip(2600.0, 0.025), marker.global_position, -14.0, 9.0)
		elif marker.name.begins_with("Drip_"):
			_clocked[marker] = DRIP
			play_stream(_blip(950.0, 0.09), marker.global_position, -12.0, 11.0)
		elif marker.name.begins_with("Creak_"):
			_clocked[marker] = randf_range(CREAK.x, CREAK.y)
			play_at(&"door_creak", marker.global_position, -8.0, 18.0)
		else:
			_clocked[marker] = randf_range(CAW.x, CAW.y)
			play_stream(sound("ambience/crow"), marker.global_position, -6.0, 45.0)


## A short dry knock or a drop of water, made here so that no file is needed.
static func _blip(pitch: float, seconds: float) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	var bytes := PackedByteArray()
	var count := int(seconds * wave.mix_rate)
	bytes.resize(count * 2)
	for i in count:
		var t := float(i) / wave.mix_rate
		bytes.encode_s16(i * 2, int(sin(TAU * pitch * t * (1.0 + t * 3.0)) * pow(1.0 - float(i) / count, 3.0) * 14000.0))
	wave.data = bytes
	return wave


func _physics_process(delta: float) -> void:
	for peer: int in Player.all:
		var player: Player = Player.all[peer]
		_rest[peer] = maxf(_rest.get(peer, 0.0) - delta, 0.0)
		if _rest[peer] > 0.0 or player.has_meta("night_hidden") or Vector2(player.velocity.x, player.velocity.z).length() <= QUIET_SPEED:
			continue
		for board in _boards:
			var way := player.global_position - board.global_position
			if absf(way.y) < 0.6 and Vector2(way.x, way.z).length() < BOARD_REACH:
				_rest[peer] = CREAK_PAUSE
				play_at("boards_%d" % (randi() % 3), player.global_position, -4.0)
				creak.emit(player.global_position)
				break


## One sound at a place, gone when it ends.
func play_at(id: StringName, at: Vector3, volume := 0.0, reach := 30.0) -> void:
	play_stream(sound(id), at, volume, reach)


func play_stream(stream: AudioStream, at: Vector3, volume: float, reach: float) -> void:
	if not is_inside_tree():
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = &"Effects"
	player.volume_db = volume
	player.max_distance = reach
	player.unit_size = 5.0
	player.top_level = true
	add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()


func _poses(prefix: String) -> Array[Marker3D]:
	var result: Array[Marker3D] = []
	for marker: Marker3D in $Markers.get_children():
		if marker.name.begins_with(prefix):
			result.append(marker)
	return result


## What is thrown at the ghost of this house: iron keeps spirits off in Bengal.
func ward_name() -> String:
	return "salt" if ghost_kind == "onryo" else "iron nails"


## The doors that shut places off, as [{"door": path, "behind": [marker names]}] (written by check_navigation.gd).
func rooms() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(scene_file_path.get_base_dir() + "/rooms.json"))


func items() -> Array[Marker3D]:
	return _poses("Item_")


func hides() -> Array[Marker3D]:
	return _poses("Hide_")


func patrols() -> Array[Marker3D]:
	return _poses("Patrol_")


func ghost_spawns() -> Array[Marker3D]:
	return _poses("GhostSpawn_")


func starts() -> Array[Marker3D]:
	return _poses("Start_")


func exits() -> Array[Marker3D]:
	return _poses("Exit_")


func altar() -> Marker3D:
	return _poses("Altar_")[0]


func doors() -> Array:
	return find_children("*", "Area3D", true, false).filter(func(node: Node) -> bool: return node is Interactable and node.states == 2)


## The box the night covers: inside it the light is changed for the people who play.
func holds(at: Vector3) -> bool:
	return Vector2(at.x - global_position.x, at.z - global_position.z).length() < near_distance * 0.6
