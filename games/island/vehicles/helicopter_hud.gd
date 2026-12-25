class_name HelicopterHud
extends CanvasLayer
## What the people aboard read: height, speed, a small horizon, the state and help for landing.

const HORIZON := 58.0
const SKY := Color(0.36, 0.6, 0.78, 0.85)
const LAND := Color(0.46, 0.38, 0.26, 0.85)
const STEEPEST := 0.9                  # ground normal's upward part on the steepest safe place

var helicopter: Helicopter
var _panel: Control
var _numbers: Label
var _advice: Label
var _keys: Label
var _ball: Control


func _ready() -> void:
	layer = 9
	_panel = PanelContainer.new()
	_panel.theme = IslandUI.THEME
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var row := IslandUI.row(IslandUI.padded(_panel, 14))
	_ball = Control.new()
	_ball.custom_minimum_size = Vector2.ONE * HORIZON * 2.0
	_ball.clip_contents = true
	_ball.draw.connect(_draw_horizon)
	row.add_child(_ball)
	var text := VBoxContainer.new()
	text.custom_minimum_size.x = 440
	row.add_child(text)
	_numbers = IslandUI.label(text, "", 26)
	_advice = IslandUI.label(text, "", 22, IslandUI.TEAL)
	_keys = IslandUI.label(text, "", 17, IslandUI.MUTED)


func _process(_delta: float) -> void:
	_panel.visible = Controls.active() and Player.mine != null
	if not _panel.visible:
		return
	var height := helicopter.height_above_ground()
	var velocity := helicopter.current_velocity()
	_numbers.text = "Height %d m    %d km/h    %+d m/s" % [roundi(height), roundi(Vector2(velocity.x, velocity.z).length() * 3.6), roundi(velocity.y)]
	var advice := _advise(height, velocity)
	_advice.text = advice[0]
	_advice.add_theme_color_override("font_color", IslandUI.PINK if advice[1] else IslandUI.TEAL)
	_keys.text = "%s jump out    %s change seat" % [Settings.key_name("use"), Settings.key_name("next_seat")]
	if Player.mine.seat == helicopter.seats[0]:
		_keys.text = "%s up  %s down  %s/%s fly on and back  %s/%s turn  %s/%s slide\n%s doors  %s light  %s get out  %s seat" % [
			Settings.key_name("jump"), Settings.key_name("crouch"), Settings.key_name("forward"), Settings.key_name("back"),
			Settings.key_name("left"), Settings.key_name("right"), Settings.key_name("lean_left"), Settings.key_name("lean_right"),
			Settings.key_name("horn"), Settings.key_name("torch"), Settings.key_name("use"), Settings.key_name("next_seat")]
	_ball.queue_redraw()


## The line of advice and whether it is a warning.
func _advise(height: float, velocity: Vector3) -> Array:
	if helicopter.condition <= 0.0:
		return ["Wrecked", true]
	if helicopter.condition <= Helicopter.FAILING:
		return ["Engine out! Glide, then press %s just before the ground" % Settings.key_name("jump"), true]
	if helicopter.condition < Helicopter.SMOKING:
		return ["Damaged: condition %d %%" % roundi(helicopter.condition), true]
	if helicopter.pilot_id() != 0 and helicopter.rotor < 0.98:
		return ["Rotor starting %d %%" % roundi(helicopter.rotor * 100.0), false]
	if not helicopter.airborne:
		return ["Ready: hold %s to lift off" % Settings.key_name("jump") if helicopter.pilot_id() != 0 else "No pilot", false]
	if height > 30.0:
		return ["Flying" if helicopter.pilot_id() != 0 else "No pilot! Take the front seat", helicopter.pilot_id() == 0]
	var at := helicopter.global_position
	if Water.depth_at(at.x, at.z) > 0.0:
		return ["Water below: do not land", true]
	if Terrain.current.normal_at(at.x, at.z).y < STEEPEST:
		return ["Too steep to land", true]
	if velocity.y < -4.5 or Vector2(velocity.x, velocity.z).length() > 8.0:
		return ["Too fast to land", true]
	return ["Good ground: come down gently", false]


func _draw_horizon() -> void:
	var centre := Vector2.ONE * HORIZON
	var basis := helicopter.get_global_transform_interpolated().basis.orthonormalized()
	var pitch := asin(clampf(-basis.z.y, -1.0, 1.0))           # nose down is positive
	var roll := asin(clampf(basis.x.y, -1.0, 1.0))             # left side up is positive
	_ball.draw_circle(centre, HORIZON, SKY)
	var turn := Transform2D(roll, centre)
	var drop := clampf(-pitch * HORIZON * 1.8, -HORIZON, HORIZON)
	var far := HORIZON * 1.5
	var ground := PackedVector2Array([turn * Vector2(-far, drop), turn * Vector2(far, drop), turn * Vector2(far, far * 2.0), turn * Vector2(-far, far * 2.0)])
	var round_ := PackedVector2Array()
	for i in 32:
		round_.append(centre + Vector2.from_angle(i * TAU / 32.0) * HORIZON)
	for piece in Geometry2D.intersect_polygons(ground, round_):
		_ball.draw_colored_polygon(piece, LAND)
	_ball.draw_line(centre + Vector2(-26, 0), centre + Vector2(-9, 0), Color.WHITE, 3.0)
	_ball.draw_line(centre + Vector2(9, 0), centre + Vector2(26, 0), Color.WHITE, 3.0)
	_ball.draw_circle(centre, 2.5, Color.WHITE)
	_ball.draw_arc(centre, HORIZON - 1.0, 0, TAU, 48, Color.WHITE, 2.0, true)
