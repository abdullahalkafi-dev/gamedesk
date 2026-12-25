class_name IslandUI
extends RefCounted
## Builds shared controls with consistent spacing and sizing.

const THEME := preload("res://ui/theme.tres")
const PINK := Color("f2a0b8")
const TEAL := Color("58b8b0")
const MUTED := Color("b8b9bf")
const MOTION := 0.15
const ROW := 52.0
const MARGIN := 32
const HEADING := 42


static func fill(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func sheet(parent: Control, width: float, height: float, left := false) -> VBoxContainer:
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.035, 0.05, 0.4)
	parent.add_child(shade)
	fill(shade)
	var panel := PanelContainer.new()
	parent.add_child(panel)
	panel.custom_minimum_size = Vector2(width, height)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER if not left else Control.PRESET_CENTER_LEFT)
	panel.offset_left = -width / 2.0 if not left else 96.0
	panel.offset_right = width / 2.0 if not left else 96.0 + width
	panel.offset_top = -height / 2.0
	panel.offset_bottom = height / 2.0
	return padded(panel)


static func padded(parent: Control, space := MARGIN) -> VBoxContainer:
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, space)
	parent.add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	return box


static func label(parent: Node, content: String, points := 23, tint := Color.WHITE) -> Label:
	var item := Label.new()
	item.text = content
	item.add_theme_font_size_override("font_size", points)
	item.add_theme_color_override("font_color", tint)
	parent.add_child(item)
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
	item.add_theme_constant_override("outline_size", 8)
	item.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	return item


static func title(parent: Node, text: String, subtitle: String) -> void:
	label(parent, text, HEADING, PINK)
	label(parent, subtitle, 22, MUTED)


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


static func addresses() -> String:
	var local: PackedStringArray = []
	for address: String in IP.get_local_addresses():
		if address.is_valid_ip_address() and ":" not in address and not address.begins_with("127.") and not address.begins_with("169.254."):
			local.append(address)
	return "\n".join(local) if not local.is_empty() else "127.0.0.1"
