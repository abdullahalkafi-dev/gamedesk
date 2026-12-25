class_name HorrorHud
extends CanvasLayer
## The screen of the horror night: what is in the hands and still needed, how the ghost is held back, breath, short
## messages, results, how to play, and what a friend who is the ghost sees and can do.

const BREATH_REACH := 7.0
const PULSE := 1.5                   # seconds of one breath
const ZONE := 0.7                    # the calm part of the breath meter starts here
const RING_LIFE := 1.8
const MESSAGE_LONGEST := 7.0
const HELP_REACH := 5.0              # walking off the board closes the page
const CAPTURE_DARK := Vector3(0.8, 2.1, 3.0)   # seconds: the screen starts to go black, starts to clear, is clear
const DEATH_SHOWN := 9.0             # seconds the card about a catch stays
const PANEL_WIDTH := 320.0
const SALT_HINT := 10.0              # so near, the hand with salt is worth a word
const HUNT_HINT := 24.0
const RED := Color(1.0, 0.45, 0.38)
## {name} stands for the key of that action.
const HELP := ["""HOW TO PLAY: THE FRIENDS

Get out before dawn. There are two ways.
  Front gate: bring 5 lost things to the altar.
  Back gate: put in the fuse, cut the chain, open the lock.

{use}: use things. Things lie in chests and drawers. Some rooms and chests
are shut: planks need the crowbar, chains the bolt cutter, locks the old keys.
You hold one tool. {reload} drops it. {torch}: torch. {crouch}: walk quietly.
Running, doors, creaking boards and dropped tools bring her.

She can be held back:
  Torch in her face: slower. Two torches: she stands for 3 s.
  Salt or iron nails: click to throw. At her: stunned. At a doorway: she cannot pass.
  Prayer bell at the altar: throws her back. She knows who rang.

Hide in cupboards. When she is near, press {jump} while the mark is in the green.
If she saw you go in, get out and run.

{use}: turn the page""", """HOW TO PLAY: THE GHOST

Stop the friends until dawn. You are blind for the first 25 s.

Hold the left mouse button for a moment with somebody near and in front of you.
A grab at nothing costs you 2 s.
{grenade}: unseen for a while. {slot_1}: slam a door. {slot_2}: call somebody's name.
Sounds show as rings. Somebody who walks crouched makes none.

What holds you back:
  A torch in your face slows you, two stop you.
  Salt or iron nails stun you, or shut a doorway.
  The prayer bell throws you back to your start.
  After a catch you must rest.
  Stay away from the altar and the gates: there you grow weak.

{use}: close"""]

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
var _state: Label
var _help_page: PanelContainer
var _help_text: Label
var _page := -1
var _blind: ColorRect
var _message_left := 0.0
var _pulse := 0.0
var _next_step: Label
var _dark: ColorRect
var _near: TextureRect
var _capture := CAPTURE_DARK.z
var _hands: Label
var _hint: Label
var _death: PanelContainer
var _death_title: Label
var _death_why: Label
var _death_next: Label
var _death_left := 0.0
var _beat := 0.0
var _bare := false


func _ready() -> void:
	layer = 9                        # under the island's own screen, so prompts and menus stay clear
	_grain = ColorRect.new()
	_grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://ui/horror_grain.gdshader")
	_grain.material = material
	add_child(_grain)
	IslandUI.fill(_grain)
	_blind = ColorRect.new()
	_blind.color = Color(0.0, 0.0, 0.0, 0.98)
	_blind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blind.hide()
	add_child(_blind)
	IslandUI.fill(_blind)
	_near = TextureRect.new()           # a red edge that beats like the heart when she is close
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.45, 1.0])
	fade.gradient.colors = PackedColorArray([Color(0.35, 0.0, 0.0, 0.0), Color(0.35, 0.0, 0.0, 0.75)])
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.05, 0.5)
	_near.texture = fade
	_near.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_near.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_near.modulate.a = 0.0
	add_child(_near)
	IslandUI.fill(_near)
	_dark = ColorRect.new()
	_dark.color = Color(0, 0, 0)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.modulate.a = 0.0
	add_child(_dark)
	IslandUI.fill(_dark)
	var top := CanvasLayer.new()
	top.layer = 11
	add_child(top)
	_root = Control.new()
	_root.theme = IslandUI.THEME
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_root)
	IslandUI.fill(_root)
	_panel = PanelContainer.new()
	_panel.position = Vector2(24, 92)          # below the frame rate
	_panel.add_theme_stylebox_override("panel", _shade(0.5, 0))
	_root.add_child(_panel)
	var box := IslandUI.padded(_panel, 12)
	_found = IslandUI.label(box, "", 24)
	_next_step = _wrapped(box, 20, IslandUI.CREAM)
	_battery_name = IslandUI.label(box, "Torch battery", 17, IslandUI.MUTED)
	_battery = ProgressBar.new()
	_battery.max_value = 1.0
	_battery.show_percentage = false
	_battery.custom_minimum_size = Vector2(PANEL_WIDTH, 7)
	box.add_child(_battery)
	_hands = _wrapped(box, 18, IslandUI.MUTED)
	_help = _wrapped(box, 18, IslandUI.MUTED)
	_help_page = PanelContainer.new()
	_help_page.set_anchors_preset(Control.PRESET_CENTER)
	_help_page.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_help_page.grow_vertical = Control.GROW_DIRECTION_BOTH
	_help_page.hide()
	var page_holder := CanvasLayer.new()
	page_holder.layer = 12
	add_child(page_holder)
	var page_root := Control.new()
	page_root.theme = IslandUI.THEME
	page_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_holder.add_child(page_root)
	IslandUI.fill(page_root)
	page_root.add_child(_help_page)
	_help_text = IslandUI.label(IslandUI.padded(_help_page, 26), "", 20)
	_state = _centred(24, 70)
	_big = _centred(30, 200)
	_big.add_theme_stylebox_override("normal", _shade(0.72, 28))
	_hint = _centred(19, 0)
	_hint.anchor_top = 0.9
	_hint.anchor_bottom = 0.9
	_death = PanelContainer.new()
	_death.add_theme_stylebox_override("panel", _shade(0.82, 0))
	_death.set_anchors_preset(Control.PRESET_CENTER)
	_death.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_death.grow_vertical = Control.GROW_DIRECTION_BOTH
	_death.hide()
	_root.add_child(_death)
	var card := IslandUI.padded(_death, 26)
	_death_title = IslandUI.label(card, "", 34, RED)
	_death_why = IslandUI.label(card, "", 22)
	_death_next = IslandUI.label(card, "", 19, IslandUI.MUTED)
	for line: Label in [_death_title, _death_why, _death_next]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message = _centred(22, 0)      # low down, so that it never stands over her face
	_message.anchor_top = 0.74
	_message.anchor_bottom = 0.74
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
		_message_left = minf(seconds, MESSAGE_LONGEST))
	night.ring_heard.connect(func(at: Vector3, strength: float) -> void: _rings.append([at, strength, 0.0]))
	night.died.connect(func(title: String, why: String, then: String) -> void:
		_death_title.text = title
		_death_why.text = why
		_death_next.text = then
		_death_left = DEATH_SHOWN)


static func _shade(alpha: float, margin: int) -> StyleBoxFlat:
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color(0.02, 0.02, 0.035, alpha)
	shade.set_corner_radius_all(8)
	shade.set_content_margin_all(margin)
	return shade


func _wrapped(parent: Node, points: int, tint: Color) -> Label:
	var line := IslandUI.label(parent, "", points, tint)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	return line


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


## The board's page on how to play: the friends, the ghost, closed.
func help_pressed() -> void:
	_page = _page + 1 if _page < HELP.size() - 1 else -1
	_help_page.visible = _page >= 0
	if _page >= 0:
		var keys := {}
		for action: String in Controls.KEYS:
			keys[action] = Controls.key_name(action)
		_help_text.text = HELP[_page].format(keys)


## The capture: the screen goes black after her face, and clears where one wakes.
func capture() -> void:
	_capture = 0.0


## The red edge beats faster and stronger the closer she is.
func _feel(delta: float, playing: bool) -> void:
	_capture = minf(_capture + delta, CAPTURE_DARK.z)
	var dark := clampf((_capture - CAPTURE_DARK.x) / 0.4, 0.0, 1.0) * clampf((CAPTURE_DARK.z - _capture) / (CAPTURE_DARK.z - CAPTURE_DARK.y), 0.0, 1.0)
	_dark.modulate.a = dark
	var close := 0.0
	var mine := Player.mine
	if playing and not night.is_ghost(mine.peer) and night.state_of(mine.peer) != "spirit" \
			and (night.ghost_flags & GhostMind.SEEN or night.board.mode == "friend"):
		close = clampf(1.0 - mine.global_position.distance_to(night.ghost_at) / HorrorRules.HEART_REACH, 0.0, 1.0)
	_beat = fmod(_beat + delta * (1.1 + close), 1.0)
	_near.modulate.a = move_toward(_near.modulate.a, close * close * (0.6 + 0.4 * pow(1.0 - _beat, 3.0)), delta * 2.0)


func _process(delta: float) -> void:
	var mine := Player.mine
	if _page >= 0 and (mine == null or mine.global_position.distance_to(night.global_position) > HELP_REACH or night.phase == &"running"):
		_page = -1
		_help_page.hide()
	var inside := mine != null and night.members.has(mine.peer) and night.phase != &"open"
	_root.visible = inside
	if inside != _bare and Hud.current:
		_bare = inside
		Hud.current.bare = inside
	var playing := inside and night.phase == &"running"
	_feel(delta, playing)
	_grain.visible = playing and night.house.holds(mine.global_position)
	_blind.visible = playing and night.is_ghost(mine.peer) and night.blind_left() > 0.0
	_state.text = _ghost_state(mine.peer) if playing else ""
	_message_left -= delta
	_message.modulate.a = clampf(_message_left, 0.0, 1.0)
	_message.visible = _capture >= CAPTURE_DARK.x      # no words over her face
	if _message_left <= 0.0:
		_message.text = ""
	_death_left = maxf(_death_left - delta, 0.0) if playing else 0.0
	_death.visible = _death_left > 0.0 and _capture >= CAPTURE_DARK.x
	_death.modulate.a = clampf(_death_left, 0.0, 1.0)
	if not inside:
		_rings.clear()
		return
	var hidden := playing and night.state_of(mine.peer) == "hidden"
	(_grain.material as ShaderMaterial).set_shader_parameter("hidden", 1.0 if hidden else 0.0)
	_panel.visible = playing
	if playing:
		_fill_panel(mine.peer)
	var hint := _hint_now(mine.peer) if playing and not _death.visible else ""
	_hint.text = hint
	_hint.visible = hint != ""
	_breathe(delta, hidden)
	for ring: Array in _rings:
		ring[2] += delta
	_rings = _rings.filter(func(r: Array) -> bool: return r[2] < RING_LIFE)
	_rings_view.queue_redraw()
	_big.text = _headline(mine.peer)
	_big.visible = _big.text != ""


func _fill_panel(peer: int) -> void:
	var time := "%d:%02d" % [int(night.left) / 60, int(night.left) % 60]
	var ghost := night.is_ghost(peer)
	_battery.visible = not ghost
	_battery_name.visible = not ghost
	_battery.value = night.battery
	_battery_name.text = "Torch battery, draining fast" if night.focusing else "Torch battery"
	_next_step.visible = not ghost
	_hands.visible = not ghost
	if ghost:
		_found.text = "You are the ghost   %s" % time
		var lines := PackedStringArray()
		if night.blind_left() > 0.0:
			lines.append("Blind for %d s more" % ceili(night.blind_left()))
		lines.append("Hold the left button: catch" if night.grab_wait <= 0.0 else "Your hand is empty (%d s)" % ceili(night.grab_wait))
		for pair: Array in [["grenade", "unseen", "Unseen"], ["slot_1", "door", "Slam a door"], ["slot_2", "call", "Call a name"]]:
			var wait: float = night.pauses[pair[1]]
			lines.append("%s: %s%s" % [Controls.key_name(pair[0]), pair[2], "  ready" if wait <= 0.0 else "  (%d s)" % ceili(wait)])
		_help.text = "\n".join(lines)
		return
	_found.text = "Lost things %d / %d     %s" % [night.on_altar(), HorrorRules.WANTED, time]
	var mine: Dictionary = night.members[peer]
	_next_step.text = _what_next(peer, mine)
	var hand: String = "nothing" if mine.tool == "" else "%s (%s drops)" % [HorrorRules.TOOL_NAMES[mine.tool], Controls.key_name("reload")]
	var carried := PackedStringArray(["Tool: %s" % hand, "%s: %d" % [night.house.ward_name().capitalize(), mine.salt]])
	if mine.lives > 0 or mine.day > 1:
		carried.append("Lives: %d" % (mine.lives + 1))
	_hands.text = "   ".join(carried)
	var done: Dictionary = night.board.back.get("done", {"fuse": false, "pliers": false, "key": false})
	_help.visible = done.values().has(true) or mine.tool != ""      # the back way matters once a tool is found
	_help.text = "Back gate: fuse %s, chain %s, lock %s" % ["in" if done.fuse else "-", "cut" if done.pliers else "-", "open" if done.key else "-"]


## A word at the foot of the screen about what would help right now.
func _hint_now(peer: int) -> String:
	if night.is_ghost(peer) or night.state_of(peer) != "free":
		return ""
	var near := Player.mine.global_position.distance_to(night.ghost_at) if night.ghost_flags & GhostMind.SEEN else INF
	if night.ghost_flags & GhostMind.CHASING and near < HUNT_HINT:
		return "SHE IS HUNTING! Run, get out of her sight, then hide."
	if night.members[peer].salt > 0 and near < SALT_HINT:
		return "Click: throw %s at her" % night.house.ward_name()
	if night.torch_on:
		return ""
	if night.battery <= 0.0:
		return "Your torch is empty. Find a battery."
	return "%s: torch     %s: walk quietly, she hears running" % [Controls.key_name("torch"), Controls.key_name("crouch")]


## One line: the most useful thing to do now.
func _what_next(peer: int, mine: Dictionary) -> String:
	var state := night.state_of(peer)
	if state == "spirit":
		return "You are a spirit. %s: flicker lamps. A friend can call you back at the altar." % Controls.key_name("torch")
	if state == "out":
		return "You are out. Wait for the others."
	if state == "hidden":
		return "Stay quiet. %s: come out" % Controls.key_name("use")
	if night.board.exit_open:
		return "Run to the front gate!"
	if night.board.back_open:
		return "Run to the back gate!"
	var carried := night.carried_by(peer)
	if carried > 0:
		return "Bring %s to the altar." % ("it" if carried == 1 else "the %d things" % carried)
	if night.members.keys().any(func(id: int) -> bool: return night.state_of(id) == "spirit" and not night.members[id].freed):
		return "Light incense at the altar for your friend."
	match mine.tool:
		"crowbar":
			return "Break planks with the crowbar."
		"pliers":
			return "Cut a chain: on a door, a chest or the back gate."
		"key":
			return "Open a lock with the old keys."
		"fuse":
			return "Put the fuse in the box at the back gate."
	return "Search chests and drawers for lost things and tools."


## What holds the ghost back right now, for those near enough to use it, and for herself.
func _ghost_state(peer: int) -> String:
	var ghost := night.is_ghost(peer)
	var flags := night.ghost_flags
	if not ghost and (not flags & GhostMind.SEEN or Player.mine.global_position.distance_to(night.ghost_at) > 20.0):
		return ""
	for pair: Array in [[GhostWeakness.STUNNED, "stunned"], [GhostWeakness.STILL, "held by the light"], [GhostWeakness.RESTING, "resting"],
			[GhostWeakness.WEAK, "weak on holy ground"], [GhostWeakness.SLOWED, "slowed by the light"]]:
		if flags & pair[0]:
			return "You are %s" % pair[1] if ghost else "She is %s" % pair[1]
	return ""


func _headline(peer: int) -> String:
	match night.phase:
		&"countdown":
			return "%s\nstarts in %d    (%d joined)\nFriends join with %s at the board." % ["The house hunts you" if night.board.mode == "house" else "One of you is the ghost",
					ceili(night.left), night.members.size(), Controls.key_name("use")]
		&"results":
			var lines := PackedStringArray(["The friends got away" if night.board.winner == "seekers" else "The ghost wins", night.board.reason, ""])
			for id: int in night.members:
				var m: Dictionary = night.members[id]
				var end: String = "the ghost" if m.role == "ghost" else {"out": "got out", "spirit": "caught", "free": "still inside", "hidden": "still hiding"}[m.state]
				lines.append("%s    %s    %d brought home%s" % [m.name, end, m.found, "  (you)" if id == peer else ""])
			lines.append("")
			lines.append("This evening")
			for who: String in night.board.score:
				var score: Dictionary = night.board.score[who]
				lines.append("%s:  caught %d   freed %d   escaped %d" % [who, score.caught, score.freed, score.escaped])
			lines.append("")
			lines.append("Back to the gate in %d" % ceili(night.left))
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
	breath -= delta * 0.09 * night.level().breath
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
	if camera == null or Player.mine == null:
		return
	var size := _rings_view.size
	if night.phase == &"running" and night.is_ghost(Player.mine.peer):
		if night.grab > 0.0:           # the hand closing
			_rings_view.draw_arc(size / 2, 34.0, -PI / 2, -PI / 2 + TAU * night.grab / HorrorRules.GRAB_HOLD, 48, Color(1, 0.3, 0.25), 6.0, true)
		if night.ringer_left > 0.0 and Player.all.has(night.ringer):
			var spot: Vector3 = Player.all[night.ringer].global_position + Vector3.UP
			if not camera.is_position_behind(spot):
				var on := camera.unproject_position(spot) * size / get_viewport().get_visible_rect().size
				_rings_view.draw_circle(on.clamp(Vector2(40, 40), size - Vector2(40, 40)), 12.0, Color(1.0, 0.75, 0.3, 0.9))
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
