class_name Hud
extends Control

const ORANGE := Color(1.0, 0.45, 0.08)
const PINK := Color(1.0, 0.12, 0.42)
const CYAN := Color(0.15, 0.85, 1.0)
var car: Car
var lap := 0.0
var best := 0.0
var laps := 0
var camera_name := ""
var track_name := ""
var car_name := ""
var show_help := true
var _shown := 0.0
var _note := ""
var _note_time := 0.0
var _font := ThemeDB.fallback_font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func note(text: String) -> void:
	_note = text
	_note_time = 2.6


func _process(delta: float) -> void:
	_shown = lerpf(_shown, absf(car.speed) * 3.6, minf(1, delta * 12))
	_note_time -= delta
	queue_redraw()


func _text(at: Vector2, text: String, size_: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string_outline(_font, at, text, align, width, size_, 6, Color(0, 0, 0, 0.45))
	draw_string(_font, at, text, align, width, size_, color)


func _time(t: float) -> String:
	return "%d:%05.2f" % [int(t / 60), fmod(t, 60)] if t > 0 else "-:--.--"


func _draw() -> void:
	var c := size - Vector2(170, 160)
	var r := 118.0
	draw_circle(c, r + 24, Color(0.02, 0.02, 0.05, 0.62))
	var a0 := deg_to_rad(140)
	var a1 := deg_to_rad(400)
	draw_arc(c, r, a0, a1, 80, Color(1, 1, 1, 0.12), 14, true)
	var part := clampf(_shown / 260.0, 0, 1)
	var n := int(60 * part)
	for i in n:
		var f := i / 60.0
		draw_arc(c, r, lerpf(a0, a1, f), lerpf(a0, a1, f + 1.15 / 60), 3, CYAN.lerp(PINK, minf(1, f * 1.7)).lerp(ORANGE, maxf(0, f * 2 - 1)), 14, true)
	for i in 14:
		var d := Vector2.from_angle(lerpf(a0, a1, i / 13.0))
		draw_line(c + d * (r - 16), c + d * (r - (28 if i % 2 == 0 else 22)), Color(1, 1, 1, 0.6), 2, true)
	_text(c + Vector2(-100, 20), "%d" % roundi(_shown), 64, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 200)
	_text(c + Vector2(-100, 46), "km/h", 18, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, 200)
	_text(c + Vector2(-100, 98), car.gear, 36, ORANGE, HORIZONTAL_ALIGNMENT_CENTER, 200)

	draw_style_box(_panel(), Rect2(24, 22, 250, 104))
	_text(Vector2(42, 54), "LAP %d" % (laps + 1), 20, CYAN)
	_text(Vector2(42, 88), _time(lap), 32, Color.WHITE)
	_text(Vector2(42, 114), "Best  " + _time(best), 17, ORANGE)
	_text(Vector2(size.x - 324, 48), "Camera: " + camera_name, 18, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 300)

	_text(Vector2(size.x - 724, 76), track_name, 18, CYAN, HORIZONTAL_ALIGNMENT_RIGHT, 700)
	_text(Vector2(size.x - 724, 104), car_name, 18, ORANGE, HORIZONTAL_ALIGNMENT_RIGHT, 700)

	if show_help:
		var rows := [["V", "Next vehicle"], ["T", "Next track"], ["W A S D / arrows", "Drive"], ["Space", "Handbrake"], ["C", "Camera"], ["P", "Paint color"],
			["K", "Body kit / flames"], ["G", "Rear wing"], ["H", "Driver's clothes"], ["Q  E", "Left / right door"], ["L", "Lights"], ["N", "Day / night"],
			["R", "Back on track"], ["F1", "Hide this list"], ["Esc", "Quit"]]
		var top := size.y - 40 - rows.size() * 25
		draw_style_box(_panel(), Rect2(24, top - 14, 330, rows.size() * 25 + 22))
		for i in rows.size():
			_text(Vector2(42, top + 12 + i * 25), rows[i][0], 17, CYAN)
			_text(Vector2(205, top + 12 + i * 25), rows[i][1], 17, Color.WHITE)
	if _note_time > 0:
		_text(Vector2(0, 150), _note, 34, Color(1, 1, 1, clampf(_note_time * 2, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _panel() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.02, 0.02, 0.05, 0.62)
	s.set_corner_radius_all(14)
	s.border_color = Color(1.0, 0.12, 0.42, 0.8)
	s.border_width_left = 4
	return s
