extends CanvasLayer
## A panel of the raid that takes the mouse: Esc or its Close button puts it away.

var raid: CampRaid
var _root: Control


func _ready() -> void:
	layer = 12
	_root = Control.new()
	_root.theme = IslandUI.THEME
	add_child(_root)
	IslandUI.fill(_root)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	build()
	IslandUI.appear(_root)


func build() -> void:
	pass


func close() -> void:
	if not Controls.without_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		close()
