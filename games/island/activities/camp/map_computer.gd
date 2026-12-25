extends "res://activities/camp/camp_screen.gd"
## The map computer: a plan of the camp with the friends on it, and whoever the radar finds.

const SIDE := 760.0
const SCALE := 4.4                   # pixels a metre
const NAMES := {"hq": "Headquarters", "barracks_a": "Barracks", "barracks_b": "Barracks", "mess": "Mess", "armoury": "Armoury",
	"comms": "Signals", "radar": "Radar", "power": "Power house", "hangar": "Hangar", "fuel": "Fuel", "guard_house": "Guard house",
	"bunker": "Bunker", "rail_yard": "Rail", "tower": "Tower", "drain": "Drain", "cliff_climb": "Climb"}
const EVERY := 0.5

var _plan: Control
var _legend: Label
var _data: Dictionary
var _wait := 0.0


func build() -> void:
	_data = JSON.parse_string(FileAccess.get_file_as_string("res://zones/camp/camp.json"))
	var box := IslandUI.sheet(_root, SIDE + 80, SIDE + 190)
	var header := IslandUI.row(box)
	IslandUI.label(header, "Camp plan", 34, IslandUI.PINK)
	IslandUI.spacer(header)
	var back := IslandUI.button(header, "Close", close)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	_plan = Control.new()
	_plan.custom_minimum_size = Vector2(SIDE, SIDE - 40)
	_plan.clip_contents = true
	_plan.draw.connect(_draw_plan)
	box.add_child(_plan)
	_legend = IslandUI.label(box, _explanation(), 19, IslandUI.MUTED)


func _explanation() -> String:
	return "Green: your side.   " + ("Red: seen by the radar (only while it works, outdoors)." if raid.state.radar else "The radar is down.")


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		_plan.queue_redraw()
		_legend.text = _explanation()


func _point(at: Vector3) -> Vector2:
	return _plan.size / 2.0 + Vector2(at.x, at.z + 4.0) * SCALE


func _draw_plan() -> void:
	_plan.draw_rect(Rect2(Vector2.ZERO, _plan.size), Color(0.05, 0.10, 0.08))
	for x in range(0, int(_plan.size.x), 44):
		_plan.draw_line(Vector2(x, 0), Vector2(x, _plan.size.y), Color(0.3, 0.6, 0.45, 0.14))
	for y in range(0, int(_plan.size.y), 44):
		_plan.draw_line(Vector2(0, y), Vector2(_plan.size.x, y), Color(0.3, 0.6, 0.45, 0.14))
	for panel: Array in _data.fence:
		var along := Vector3(1.5 * panel[4], 0, 0).rotated(Vector3.UP, deg_to_rad(panel[3]))
		var middle := Vector3(panel[0], 0, panel[2])
		_plan.draw_line(_point(middle - along), _point(middle + along), Color(0.55, 0.8, 0.65, 0.8), 2.0)
	var font := _root.get_theme_default_font()
	for piece: Array in _data.pieces:
		if NAMES.has(piece[0]):
			var at := _point(Vector3(piece[1], 0, piece[3]))
			_plan.draw_rect(Rect2(at - Vector2(9, 9), Vector2(18, 18)), Color(0.55, 0.8, 0.65, 0.35))
			_plan.draw_string(font, at + Vector2(-45, 24), NAMES[piece[0]], HORIZONTAL_ALIGNMENT_CENTER, 90, 15, Color(0.8, 0.95, 0.85))
	_draw_people()


func _draw_people() -> void:
	var mine := raid.my_side()
	for id: int in raid.members:
		var person := Activity.person_of(id)
		if person == null or person.health <= 0 or mine < 0 or not raid.running():
			continue
		var friend := raid.team_of(id) == mine
		var at := raid.to_local(person.global_position)
		if not friend and (not raid.state.radar or _indoors(person)):
			continue
		var color := Color(0.4, 1.0, 0.55) if friend else Color(1.0, 0.35, 0.3)
		_plan.draw_circle(_point(at), 6.0 if id == Net.my_id() else 4.5, Color.WHITE if id == Net.my_id() else color)


func _indoors(person: Node3D) -> bool:
	var from := person.global_position + Vector3.UP * 2.0
	return not raid.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 12.0, Layers.WORLD)).is_empty()
