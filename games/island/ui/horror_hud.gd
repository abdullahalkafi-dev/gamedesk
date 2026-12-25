class_name HorrorHud
extends CanvasLayer
## The screen of the horror night: torch, found things, breath, short messages, results, and what the ghost hears.

const BREATH_REACH := 7.0
const PULSE := 1.5                   # seconds of one breath
const ZONE := 0.7                    # the calm part of the breath meter starts here
const RING_LIFE := 1.8

var night: HorrorNight
var breath := 1.0

var _root: Control
var _grain: ColorRect
var _panel: PanelContainer
var _found: Label
var _battery: ProgressBar
var _battery_name: Label
var _help: Label
var _big: Label
var _message: Label
var _meter: Control
var _rings_view: Control
var _rings: Array[Array] = []        # [place, strength, age]
var _message_left := 0.0
var _pulse := 0.0


func _ready() -> void:
	layer = 9                        # under the island's own screen, so prompts and menus stay clear
	_grain = ColorRect.new()
	_grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://ui/horror_grain.gdshader")
	_grain.material = material
	add_child(_grain)
	IslandUI.fill(_grain)
	var top := CanvasLayer.new()
	top.layer = 11
	add_child(top)
	_root = Control.new()
	_root.theme = IslandUI.THEME
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_root)
	IslandUI.fill(_root)
	_panel = PanelContainer.new()
	_panel.position = Vector2(32, 150)
	_panel.custom_minimum_size = Vector2(330, 0)
	_root.add_child(_panel)
	var box := IslandUI.padded(_panel, 16)
	_found = IslandUI.label(box, "", 24)
	_battery_name = IslandUI.label(box, "Torch battery", 18, IslandUI.MUTED)
	_battery = ProgressBar.new()
	_battery.max_value = 1.0
	_battery.show_percentage = false
	_battery.custom_minimum_size = Vector2(290, 14)
	box.add_child(_battery)
	_help = IslandUI.label(box, "", 18, IslandUI.MUTED)
	_big = _centred(40, 250)
	_message = _centred(30, 620)
	_meter = Control.new()
	_meter.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_meter.position = Vector2(-220, -230)
	_meter.custom_minimum_size = Vector2(440, 70)
	_meter.draw.connect(_draw_meter)
	_root.add_child(_meter)
	_rings_view = Control.new()
	_rings_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rings_view.draw.connect(_draw_rings)
	_root.add_child(_rings_view)
	IslandUI.fill(_rings_view)
	night.told.connect(func(text: String, seconds: float) -> void:
		_message.text = text
		_message_left = seconds)
	night.ring_heard.connect(func(at: Vector3, strength: float) -> void: _rings.append([at, strength, 0.0]))


func _centred(font_size: int, top: float) -> Label:
	var label := IslandUI.label(_root, "", font_size)
	label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.offset_left = 0.0
	label.offset_right = 0.0
	label.offset_top = top
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	return label


func _process(delta: float) -> void:
	var mine := Player.mine
	var inside := mine != null and night.members.has(mine.peer) and night.phase != &"open"
	_root.visible = inside
	var playing := inside and night.phase == &"running"
	_grain.visible = playing and night.house.holds(mine.global_position)
	_message_left -= delta
	if _message_left <= 0.0:
		_message.text = ""
	if not inside:
		_rings.clear()
		return
	var hidden := playing and night.state_of(mine.peer) == "hidden"
	(_grain.material as ShaderMaterial).set_shader_parameter("hidden", 1.0 if hidden else 0.0)
	_panel.visible = playing
	if playing:
		_fill_panel(mine.peer)
	_breathe(delta, hidden)
	for ring: Array in _rings:
		ring[2] += delta
	_rings = _rings.filter(func(r: Array) -> bool: return r[2] < RING_LIFE)
	_rings_view.queue_redraw()
	_big.text = _headline(mine.peer)


func _fill_panel(peer: int) -> void:
	var time := "%d:%02d" % [int(night.left) / 60, int(night.left) % 60]
	var ghost := night.is_ghost(peer)
	_battery.visible = not ghost
	_battery_name.visible = not ghost
	_battery.value = night.battery
	if ghost:
		_found.text = "You are the ghost    %s" % time
		var lines := PackedStringArray(["Click: catch somebody near"])
		for pair: Array in [["grenade", "unseen", "Unseen for 6 s"], ["slot_1", "door", "Slam a door"], ["slot_2", "call", "Call somebody's name"]]:
			var wait: float = night.pauses[pair[1]]
			lines.append("%s: %s%s" % [Controls.key_name(pair[0]), pair[2], "" if wait <= 0.0 else "  (%d s)" % ceili(wait)])
		_help.text = "\n".join(lines)
		return
	var carried := night.carried_by(peer)
	_found.text = "Lost things home  %d / %d    %s" % [night.on_altar(), HorrorNight.WANTED, time]
	var spirit := night.state_of(peer) == "spirit"
	var tip := "%s: torch   %s: walk quietly" % [Controls.key_name("torch"), Controls.key_name("crouch")]
	if spirit:
		tip = "You are a spirit. %s: flicker lamps" % Controls.key_name("torch")
	elif night.board.exit_open:
		tip = "The way out is open!"
	elif carried > 0:
		tip = "You carry %d. Bring %s to the altar." % [carried, "it" if carried == 1 else "them"]
	_help.text = tip


func _headline(peer: int) -> String:
	match night.phase:
		&"countdown":
			return "%s\nstarts in %d    (%d joined)" % ["The house hunts you" if night.board.mode == "house" else "One of you is the ghost", ceili(night.left), night.members.size()]
		&"results":
			var lines := PackedStringArray(["The friends got away" if night.board.winner == "seekers" else "The ghost wins", ""])
			for id: int in night.members:
				var m: Dictionary = night.members[id]
				var end: String = "the ghost" if m.role == "ghost" else {"out": "got out", "spirit": "caught", "free": "still inside", "hidden": "still hiding"}[m.state]
				lines.append("%s    %s    %d brought home%s" % [m.name, end, m.found, "  (you)" if id == peer else ""])
			return "\n".join(lines)
	return ""


# ---------------------------------------------------------------- breath
func _breathe(delta: float, hidden: bool) -> void:
	var near := hidden and night.ghost_flags & GhostMind.SEEN and Player.mine.global_position.distance_to(night.ghost_at) < BREATH_REACH
	_meter.visible = near
	if not near:
		breath = minf(breath + delta * 0.3, 1.0)
		_pulse = 0.0
		return
	_pulse += delta
	breath -= delta * 0.09
	if Controls.active():
		if Input.is_action_just_pressed("jump"):
			breath = minf(breath + 0.22, 1.0) if _swell() >= ZONE else breath - 0.2
		for action: String in ["forward", "back", "left", "right"]:
			if Input.is_action_just_pressed(action):
				breath -= 0.25
	if breath <= 0.0:
		breath = 0.6
		night.gasp()
	_meter.queue_redraw()


## 0 to 1 and back, once for every breath.
func _swell() -> float:
	return 0.5 - 0.5 * cos(TAU * _pulse / PULSE)


func _draw_meter() -> void:
	_meter.draw_rect(Rect2(0, 0, 440, 16), Color(0, 0, 0, 0.7))
	_meter.draw_rect(Rect2(440 * ZONE, 0, 440 * (1.0 - ZONE), 16), Color(0.24, 0.55, 0.45, 0.85))
	_meter.draw_rect(Rect2(440 * _swell() - 4, -5, 8, 26), Color.WHITE)
	_meter.draw_rect(Rect2(0, 28, 440 * clampf(breath, 0.0, 1.0), 8), Color(0.75, 0.85, 1.0, 0.9))
	_meter.draw_string(_meter.get_theme_default_font(), Vector2(0, 62), "Hold still. Press %s when the mark is in the green." % Controls.key_name("jump"),
			HORIZONTAL_ALIGNMENT_CENTER, 440, 18, Color(0.9, 0.9, 0.9))


## The ghost sees sounds as rings where they were made.
func _draw_rings() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var size := _rings_view.size
	for ring: Array in _rings:
		var age: float = ring[2] / RING_LIFE
		var colour := Color(0.65, 0.85, 1.0, (1.0 - age) * 0.8)
		var at := Vector2(size.x / 2, size.y - 60)
		if not camera.is_position_behind(ring[0]):
			at = camera.unproject_position(ring[0]) * size / get_viewport().get_visible_rect().size
		at = at.clamp(Vector2(60, 60), size - Vector2(60, 60))
		var radius: float = 14.0 + age * ring[1] * 5.0
		_rings_view.draw_arc(at, radius, 0, TAU, 48, colour, 3.0, true)
		_rings_view.draw_arc(at, radius * 0.55, 0, TAU, 32, colour, 2.0, true)
