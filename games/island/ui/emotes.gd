extends Control
## Lets the player select one of the available gestures by direction.

const RADIUS := 174.0
const DEAD_ZONE := 50.0

var social: IslandSocial
var _names: Array[StringName] = []
var _selected := -1


func _ready() -> void:
	_names = IslandSocial.gestures()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	IslandUI.appear(self)


func _process(_delta: float) -> void:
	var offset := get_local_mouse_position() - size / 2.0
	_selected = -1
	if offset.length() > DEAD_ZONE and not _names.is_empty():
		_selected = posmod(roundi((offset.angle() + PI / 2) / TAU * _names.size()), _names.size())
	queue_redraw()


func choose() -> void:
	if _selected >= 0:
		social.emote(_names[_selected])


func _draw() -> void:
	var centre := size / 2.0
	var font := get_theme_default_font()
	draw_circle(centre, RADIUS + 48, Color(0.07, 0.08, 0.1, 0.94))
	draw_arc(centre, RADIUS + 45, 0, TAU, 100, IslandUI.MUTED, 1.0, true)
	for i: int in _names.size():
		var angle := TAU * i / _names.size() - PI / 2
		var at := centre + Vector2.from_angle(angle) * RADIUS
		var tint := IslandUI.PINK if i == _selected else Color.WHITE
		draw_circle(at, 34, Color(0.22, 0.24, 0.27, 0.95))
		draw_string(font, at + Vector2(-80, 7), String(_names[i]).replace("_", " ").capitalize(), HORIZONTAL_ALIGNMENT_CENTER, 160, 18, tint)
	var hint := "No gestures available" if _names.is_empty() else "Release to select"
	draw_string(font, centre + Vector2(-125, 5), hint, HORIZONTAL_ALIGNMENT_CENTER, 250, 20, IslandUI.PINK)
