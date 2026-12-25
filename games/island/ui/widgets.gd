class_name IslandUI
extends RefCounted
## The island's one style: colours, spacing, controls and menu sounds that every screen is built from.

const THEME := preload("res://ui/theme.tres")
const PINK := Color("f2a0b8")
const TEAL := Color("7fc8b4")
const GOLD := Color("e8b04b")
const CREAM := Color("f3ead8")
const MUTED := Color("aab2cb")
const INK := Color("141b2b")
const MOTION := 0.15
const ROW := 50.0
const MARGIN := 34
const HEADING := 42
const SMALL := 19
const LOUDNESS := -14.0                # menu sounds, in dB

static var _voice: AudioStreamPlayer


static func fill(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## A stitched panel. In the middle it darkens the island behind it; on the left it leaves the view alone.
## A height of 0 makes it as tall as what is in it.
static func sheet(parent: Control, width: float, height: float, left := false) -> VBoxContainer:
	if not left:
		var shade := ColorRect.new()
		shade.color = Color(0.03, 0.05, 0.1, 0.45)
		parent.add_child(shade)
		fill(shade)
	var panel := PanelContainer.new()
	parent.add_child(panel)
	panel.custom_minimum_size = Vector2(width, height)
	panel.set_anchors_preset(Control.PRESET_CENTER_LEFT if left else Control.PRESET_CENTER)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.offset_left = 72.0 if left else -width / 2.0
	panel.offset_right = panel.offset_left + width
	panel.offset_top = -height / 2.0
	panel.offset_bottom = height / 2.0
	panel.add_child(IslandMotif.new())
	return padded(panel)


static func padded(parent: Control, space := MARGIN) -> VBoxContainer:
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, space)
	parent.add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	return box


static func label(parent: Node, content: String, points := 22, tint := CREAM) -> Label:
	var item := Label.new()
	item.text = content
	item.add_theme_font_size_override("font_size", points)
	item.add_theme_color_override("font_color", tint)
	parent.add_child(item)
	return item


## A smaller line that wraps: explanations and hints.
static func note(parent: Node, content: String, tint := MUTED) -> Label:
	var item := label(parent, content, SMALL, tint)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return item


## A line of text in the middle of the screen, readable on any background.
static func headline(root: Control, points: int, top: float) -> Label:
	var item := label(root, "", points)
	item.anchor_left = 0.5
	item.anchor_right = 0.5
	item.offset_left = 0.0
	item.offset_right = 0.0
	item.offset_top = top
	item.grow_horizontal = Control.GROW_DIRECTION_BOTH
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.add_theme_constant_override("outline_size", 10)
	item.add_theme_color_override("font_outline_color", INK)
	item.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	item.add_theme_constant_override("shadow_offset_y", 3)
	item.add_theme_constant_override("shadow_outline_size", 10)
	return item


static func title(parent: Node, text: String, subtitle: String, points := HEADING) -> void:
	label(parent, text, points, PINK).theme_type_variation = &"TitleLabel"
	label(parent, subtitle, SMALL, MUTED)
	parent.add_child(IslandMotif.new(IslandMotif.Kind.DIVIDER))


static func row(parent: Node) -> HBoxContainer:
	var box := HBoxContainer.new()
	parent.add_child(box)
	return box


static func button(parent: Node, text: String, action: Callable, accent := false) -> Button:
	var item := Button.new()
	item.text = text
	item.custom_minimum_size.y = ROW
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if accent:
		item.theme_type_variation = &"PrimaryButton"
	item.pressed.connect(action)
	clicks(item)
	parent.add_child(item)
	return item


static func edit(parent: Node, hint: String, limit: int) -> LineEdit:
	var item := LineEdit.new()
	item.placeholder_text = hint
	item.max_length = limit
	item.custom_minimum_size.y = ROW
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(item)
	return item


static func spacer(parent: Node) -> void:
	var item := Control.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(item)


static func icon(parent: Node, id: String, tint := Color.WHITE) -> TextureRect:
	var item := TextureRect.new()
	item.texture = load("res://ui/icons/%s.svg" % id)
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.custom_minimum_size = Vector2(32, 32)
	item.modulate = tint
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item


static func appear(control: Control) -> void:
	control.modulate.a = 0.0
	control.create_tween().tween_property(control, "modulate:a", 1.0, MOTION)


## So that a screen works with the keyboard alone: `first` holds the focus whenever the screen is shown.
static func focus_on(screen: Control, first: Control) -> void:
	var take := func() -> void:
		if screen.is_visible_in_tree():
			first.grab_focus.call_deferred()
	screen.visibility_changed.connect(take)
	take.call()


## Makes a control that is not from button() sound like one. Moving the mouse over things stays silent.
static func clicks(item: BaseButton) -> void:
	item.pressed.connect(func() -> void: sound("click"))


## "click", "open" or "message".
static func sound(id: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if not is_instance_valid(_voice):
		_voice = AudioStreamPlayer.new()
		_voice.bus = &"Effects"
		_voice.volume_db = LOUDNESS
		_voice.max_polyphony = 4
		tree.root.add_child(_voice)
	_voice.stream = load("res://audio/ui/%s.ogg" % id)
	_voice.play()


## The addresses of this PC, home networks first.
static func addresses() -> String:
	var local: Array[String] = []
	for address: String in IP.get_local_addresses():
		if address.is_valid_ip_address() and ":" not in address and not address.begins_with("127.") and not address.begins_with("169.254."):
			local.append(address)
	local.sort_custom(func(a: String, b: String) -> bool: return _rank(a) < _rank(b))
	return "\n".join(local) if not local.is_empty() else "127.0.0.1"


static func _rank(address: String) -> int:
	return 0 if address.begins_with("192.168.") else 1 if address.begins_with("10.") else 2
