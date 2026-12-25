class_name QuickChat
extends CanvasLayer
## Eight things to say at once: hold the key, move the mouse towards one and let go.

const LINES: Array[Array] = [[&"hello", "Hello!"], [&"lets_go", "Let's go!"], [&"over_here", "Over here!"], [&"look", "Look at that!"],
		[&"thanks", "Thanks!"], [&"yes", "Yes"], [&"no", "No"], [&"help", "Help me!"]]
const RADIUS := 170.0
const DEAD_ZONE := 30.0

var chosen := -1

var _pick := Vector2.ZERO
var _ring: Control


func _ready() -> void:
	layer = 11
	visible = false
	_ring = Control.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.draw.connect(_draw_ring)
	add_child(_ring)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("quick_chat") and not event.is_echo() and Controls.active():
		_pick = Vector2.ZERO
		chosen = -1
		visible = true
		_ring.queue_redraw()
	elif visible and event.is_action_released("quick_chat"):
		visible = false
		if chosen >= 0:
			CharacterVoice.say(Player.mine, LINES[chosen][0], true)
	elif visible and event is InputEventMouseMotion:
		point(event.relative)
		get_viewport().set_input_as_handled()                   # the view stays still while choosing


## Moves the choice by a mouse movement.
func point(by: Vector2) -> void:
	_pick = (_pick + by).limit_length(RADIUS)
	chosen = posmod(roundi((_pick.angle() + PI / 2) / TAU * LINES.size()), LINES.size()) if _pick.length() > DEAD_ZONE else -1
	_ring.queue_redraw()


func _draw_ring() -> void:
	var centre := _ring.size / 2.0
	var font := IslandUI.THEME.default_font if IslandUI.THEME.default_font else ThemeDB.fallback_font
	_ring.draw_circle(centre, RADIUS + 60, Color(0.07, 0.08, 0.1, 0.85))
	for i in LINES.size():
		var at := centre + Vector2.from_angle(TAU * i / LINES.size() - PI / 2) * RADIUS
		_ring.draw_string(font, at + Vector2(-90, 7), LINES[i][1], HORIZONTAL_ALIGNMENT_CENTER, 180, 24, IslandUI.PINK if i == chosen else Color.WHITE)
	_ring.draw_string(font, centre + Vector2(-90, 7), "Say", HORIZONTAL_ALIGNMENT_CENTER, 180, 20, IslandUI.MUTED)
