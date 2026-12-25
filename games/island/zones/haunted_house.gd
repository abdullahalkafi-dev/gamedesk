class_name HauntedHouse
extends Zone
## A house for the horror night: it tells the rules where to hide, search and walk, it creaks, and it has the board at its gate.

signal creak(position: Vector3)

const QUIET_SPEED := 2.2             # crouching is slower than this, so it never makes a board creak
const BOARD_REACH := 0.6
const CREAK_PAUSE := 0.9

## Which ghost lives here: "onryo" or "nishi".
var ghost_kind := "onryo"

var _boards: Array[Marker3D] = []
var _rest := {}                      # peer -> seconds until that person can creak again


func _ready() -> void:
	_boards = _poses("Board_")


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
	if not is_inside_tree():
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = sound(id)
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
