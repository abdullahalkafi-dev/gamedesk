extends Control
## Lets the player select one of the available gestures by direction.

const RADIUS := 174.0
const DEAD_ZONE := 50.0

var social: IslandSocial
var _names := IslandSocial.GESTURES
var _selected := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	IslandUI.appear(self)


func _process(_delta: float) -> void:
	var offset := get_local_mouse_position() - size / 2.0
	var selected := -1
	if offset.length() > DEAD_ZONE:
		selected = posmod(roundi((offset.angle() + PI / 2) / TAU * _names.size()), _names.size())
	if selected != _selected:
		_selected = selected
		queue_redraw()


func choose() -> void:
	if _selected >= 0:
		social.emote(_names[_selected])


func _draw() -> void:
	var centre := size / 2.0
	var font := get_theme_default_font()
	draw_circle(centre, RADIUS + 48, Color(IslandUI.INK, 0.94))
	for stitch in 90:                                      # a running stitch round the edge
		draw_arc(centre, RADIUS + 41, TAU * stitch / 90.0, TAU * (stitch + 0.55) / 90.0, 4, IslandMotif.THREAD, 2.0, true)
	for i: int in _names.size():
		var angle := TAU * i / _names.size() - PI / 2
		var at := centre + Vector2.from_angle(angle) * RADIUS
		var tint := IslandUI.INK if i == _selected else IslandUI.CREAM
		draw_circle(at, 36 if i == _selected else 34, IslandUI.PINK if i == _selected else Color(0.19, 0.24, 0.37, 0.95))
		draw_string(font, at + Vector2(-80, 7), String(_names[i]).capitalize(), HORIZONTAL_ALIGNMENT_CENTER, 160, 18, tint)
	draw_string(font, centre + Vector2(-125, 5), "Release to select", HORIZONTAL_ALIGNMENT_CENTER, 250, 20, IslandUI.PINK)
