class_name HudCard
extends Control
## A dark plate that hangs from a point of the screen. It grows away from that point as its words change,
## and fades and slides in and out.

const MOTION := 0.18
const SLIDE := 10.0

var plate: PanelContainer
var line: HBoxContainer
var box: VBoxContainer
var _pivot := Vector2.ZERO
var _shift := SLIDE
var _on := false
var _tween: Tween


## `anchor` is the point on the screen from 0 to 1, `offset` is pixels from it, and `pivot` is the point
## of the plate that stays there.
func _init(anchor := Vector2.ZERO, offset := Vector2.ZERO, pivot := Vector2.ZERO) -> void:
	_pivot = pivot
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = anchor.x
	anchor_right = anchor.x
	anchor_top = anchor.y
	anchor_bottom = anchor.y
	offset_left = offset.x
	offset_right = offset.x
	offset_top = offset.y
	offset_bottom = offset.y
	plate = PanelContainer.new()
	plate.theme_type_variation = &"HudPlate"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	plate.add_child(box)
	line = HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(line)
	plate.minimum_size_changed.connect(func() -> void: plate.reset_size())
	plate.resized.connect(_place)
	modulate.a = 0.0
	hide()


func set_shown(on: bool) -> void:
	if on == _on:
		return
	_on = on
	if _tween:
		_tween.kill()
	if on:
		show()
		plate.reset_size()
		_place()
	_tween = create_tween().set_parallel()
	_tween.tween_property(self, "modulate:a", 1.0 if on else 0.0, MOTION)
	_tween.tween_method(_slide, _shift, 0.0 if on else SLIDE, MOTION).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	if not on:
		_tween.chain().tween_callback(hide)


func clear() -> void:
	for child: Node in line.get_children():
		line.remove_child(child)
		child.queue_free()


func _slide(value: float) -> void:
	_shift = value
	_place()


func _place() -> void:
	plate.position = (-plate.size * _pivot + Vector2(0, _shift)).round()
