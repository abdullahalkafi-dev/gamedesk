extends Zone
## Provides activity positions, area bounds and lighting for the river port.

const MARKERS := {
	"red": "Spawn_red_", "blue": "Spawn_blue_", "free": "Free_",
	"cover": "Bot_", "gate": "Gate_", "tower": "Tower_",
	"boat": "Boat_", "truck": "Truck_",
}
const Swarm := preload("res://zones/life/swarm.gd")
## How far the small things inside the yard walls and the painted words are drawn.
const YARD_PROPS_SEEN := 65.0
const WORDS_SEEN := 90.0
const LAMPS_FROM := 17.0
const LAMPS_TO := 6.5
## Gulls over the water: middle, how wide they circle, how many.
const GULLS: Array[Array] = [[Vector3(4, 9, 158), 14.0, 7], [Vector3(60, 14, 168), 22.0, 6]]
const ARENA: Array[AABB] = [
	AABB(Vector3(-44, -0.5, -40), Vector3(120, 16, 140)),
	AABB(Vector3(-38, -0.5, 100), Vector3(118, 36, 52)),
	AABB(Vector3(-27, -2.0, 152), Vector3(80, 15, 22)),
]

var area: Array[AABB]:
	get:
		var bounds: Array[AABB] = []
		for box: AABB in ARENA:
			bounds.append(global_transform * box)
		return bounds

var _daylight: Daylight
var _lamps: Array[OmniLight3D] = []


func _ready() -> void:
	for child: Node in $Structures.get_children():
		if child.name.begins_with("Near_"):
			child.reparent($Near)
	for child: Node in $Near.get_children():
		if child is OmniLight3D:
			_lamps.append(child)
	for node: Node in $Yard.find_children("props*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).visibility_range_end = YARD_PROPS_SEEN
	for node: Node in find_children("*", "Label3D", false, false):
		var words := node as Label3D
		words.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		words.visibility_range_end = WORDS_SEEN
	# Flat marks on the ground and the walls throw no shadow worth drawing.
	for flat: String in ["Puddles", "Stains", "Wear", "Markings", "Signs"]:
		($Structures.get_node(flat) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_update_lamps.call_deferred()
	for spot: Array in GULLS:
		var gulls := Swarm.new()
		gulls.bird = true
		gulls.count = spot[2]
		gulls.radius = spot[1]
		gulls.position = spot[0]
		add_child(gulls)


func _process(delta: float) -> void:
	super._process(delta)
	if _daylight:
		_set_lamps(_daylight.night)


func _update_lamps() -> void:
	for node: Node in get_tree().root.find_children("*", "Daylight", true, false):
		_daylight = node as Daylight
		break
	if _daylight:
		_set_lamps(_daylight.night)


func _set_lamps(darkness: float) -> void:
	for light: OmniLight3D in _lamps:
		if not light.has_meta("day_energy"):
			light.set_meta("day_energy", light.light_energy)
		# Lamps come on at dusk, before the sky is black: the low sun leaves the yard behind walls dim.
		var amount := clampf(darkness * 2.5, 0.0, 1.0)
		if _daylight.hour >= LAMPS_FROM or _daylight.hour < LAMPS_TO:
			amount = maxf(amount, 0.7)
		if light.name.begins_with("Interior"):
			amount = maxf(amount, 0.62)
		light.visible = amount > 0.02
		light.light_energy = float(light.get_meta("day_energy")) * amount


func spawns(team: String) -> Array[Marker3D]:
	return _places(team.to_lower() if team.to_lower() in ["red", "blue"] else "free")


func covers() -> Array[Marker3D]:
	return _places("cover")


func gate_places() -> Array[Marker3D]:
	return _places("gate")


func tower_places() -> Array[Marker3D]:
	return _places("tower")


func boat_places() -> Array[Marker3D]:
	return _places("boat")


func truck_places() -> Array[Marker3D]:
	return _places("truck")


func _places(kind: String) -> Array[Marker3D]:
	var result: Array[Marker3D] = []
	var i := 1
	while has_node("Markers/%s%d" % [MARKERS[kind], i]):
		result.append(get_node("Markers/%s%d" % [MARKERS[kind], i]) as Marker3D)
		i += 1
	return result
