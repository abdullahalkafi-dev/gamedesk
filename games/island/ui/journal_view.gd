class_name RelicView
extends SubViewportContainer
## One relic on a dark stage of its own. Drag it to turn it.

const SIZE := Vector2i(700, 740)
const IDLE_TURN := 0.35

var relic := ""

var _turn := Node3D.new()
var _dragging := false


func _ready() -> void:
	stretch = false
	custom_minimum_size = SIZE
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.62, 0.64, 0.72)
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	viewport.add_child(world)
	for light: Array in [[Vector3(-40, -35, 0), 2.2, Color(1.0, 0.93, 0.82)], [Vector3(-20, 130, 0), 1.2, Color(0.75, 0.83, 1.0)]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = light[0]
		sun.light_energy = light[1]
		sun.light_color = light[2]
		viewport.add_child(sun)
	viewport.add_child(_turn)
	var model := Relics.make(relic)
	_turn.add_child(model)
	var box := HiddenRelic.bounds(model)
	model.position = -box.get_center()
	var camera := Camera3D.new()
	camera.fov = 30.0
	camera.near = 0.02
	viewport.add_child(camera)
	var reach := box.size.length() * 0.62 / tan(deg_to_rad(15.0))
	camera.position = Vector3(0, sin(0.3), cos(0.3)) * reach
	camera.look_at(Vector3.ZERO)


func _process(delta: float) -> void:
	if not _dragging:
		_turn.rotate_y(delta * IDLE_TURN)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_turn.rotate_y(event.relative.x * 0.01)
		_turn.rotation.x = clampf(_turn.rotation.x + event.relative.y * 0.01, -1.0, 1.0)
		accept_event()
