class_name HudKey
extends Control
## A key cap as it looks on the keyboard, or a little mouse with the button to press filled in.

const MOUSE: Array[String] = ["lmb", "rmb", "wheel", "mouse"]
const SHORT := {"Escape": "Esc", "Space": "Space", "Shift": "Shift", "Enter": "Enter", "Backspace": "Bksp"}
const LIP := 3.0                       # the darker edge under the cap
const RING := 6.0                      # how far outside the cap the hold ring runs

var what := ""
var points := 22
## 0 to 1 while a key has to be held; the ring is drawn above 0.
var progress := 0.0: set = set_progress
var dimmed := false: set = set_dimmed
var _words := ""


## `id` is an action, "lmb", "rmb", "wheel", "mouse", or the words on the cap.
func _init(id := "", size_ := 22) -> void:
	points = size_
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	set_key(id)


func set_key(id: String) -> void:
	what = id
	_words = ""
	if id in MOUSE:
		custom_minimum_size = Vector2(points * 1.2, points * 1.6)
	else:
		var name_ := Settings.key_name(id) if InputMap.has_action(id) else id
		_words = SHORT.get(name_, name_)
		var wide := IslandUI.THEME.default_font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		custom_minimum_size = Vector2(maxf(points * 1.55, wide + points * 0.8), points * 1.55 + LIP)
	queue_redraw()


func set_progress(value: float) -> void:
	if value != progress:
		progress = value
		queue_redraw()


func set_dimmed(on: bool) -> void:
	if on != dimmed:
		dimmed = on
		modulate = Color(0.62, 0.65, 0.75, 0.75) if on else Color.WHITE


func _draw() -> void:
	var area := Rect2((size - custom_minimum_size) / 2.0, custom_minimum_size)
	if what in MOUSE:
		_draw_mouse(area)
	else:
		var cap := StyleBoxFlat.new()
		cap.bg_color = IslandUI.CREAM
		cap.set_corner_radius_all(int(points * 0.32))
		cap.border_width_bottom = int(LIP)
		cap.border_color = Color(0.62, 0.53, 0.38)
		draw_style_box(cap, area)
		var font := IslandUI.THEME.default_font
		var middle := area.position.y + (area.size.y - LIP) / 2.0 + (font.get_ascent(points) - font.get_descent(points)) / 2.0
		var at := Vector2(area.position.x, middle)
		draw_string(font, at, _words, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, points, IslandUI.INK)
		draw_string(font, at + Vector2(0.6, 0), _words, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, points, IslandUI.INK)     # bolder
	if progress > 0.0:
		var centre := area.get_center()
		var radius := maxf(area.size.x, area.size.y) / 2.0 + RING
		draw_arc(centre, radius, 0.0, TAU, 40, Color(0, 0, 0, 0.6), 7.0, true)
		draw_arc(centre, radius, -PI / 2.0, -PI / 2.0 + TAU * minf(progress, 1.0), 40, IslandUI.PINK, 5.0, true)


func _draw_mouse(area: Rect2) -> void:
	var body := StyleBoxFlat.new()
	body.bg_color = Color(0.16, 0.2, 0.3)
	body.border_color = IslandUI.CREAM
	body.set_border_width_all(2)
	body.set_corner_radius_all(int(area.size.x / 2.0))
	draw_style_box(body, area)
	var half := area.size.x / 2.0
	var top := area.position + Vector2(3, 3)
	if what == "lmb":
		draw_rect(Rect2(top + Vector2(1, 2), Vector2(half - 5, area.size.y * 0.34)), IslandUI.PINK)
	elif what == "rmb":
		draw_rect(Rect2(top + Vector2(half - 2, 2), Vector2(half - 5, area.size.y * 0.34)), IslandUI.PINK)
	var wheel := Rect2(area.position + Vector2(half - 2.0, area.size.y * 0.14), Vector2(4, area.size.y * 0.26))
	draw_rect(wheel, IslandUI.PINK if what == "wheel" else IslandUI.CREAM)


## Key caps followed by what they do, close together. "move" is the four walking keys.
static func add(line: Container, ids: Array, words: String, points := 22, tint := IslandUI.CREAM) -> void:
	var group := HBoxContainer.new()
	group.add_theme_constant_override("separation", 5)
	line.add_child(group)
	for id: String in ids:
		for one: String in ["forward", "left", "back", "right"] if id == "move" else [id]:
			group.add_child(HudKey.new(one, points - 2))
	if words:
		IslandUI.label(group, " " + words, points, tint)
