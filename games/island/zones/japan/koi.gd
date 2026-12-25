extends Node3D
## Fish that circle slowly in a pond, each at its own pace and depth.

const SEEN_FROM := 40.0
const COLOURS: Array[Color] = [Color(0.95, 0.35, 0.05), Color(0.9, 0.88, 0.82), Color(0.9, 0.62, 0.1), Color(0.8, 0.12, 0.05), Color(0.12, 0.12, 0.14)]

@export var count := 9
@export var spread := Vector2(3.5, 2.2)

var _fish: Array[Node3D] = []
var _time := 0.0


func _ready() -> void:
	var body := SphereMesh.new()
	body.radius = 0.07
	body.height = 0.14
	body.radial_segments = 8
	body.rings = 4
	for i in count:
		var fish := Node3D.new()
		var paint := StandardMaterial3D.new()
		paint.albedo_color = COLOURS[i % COLOURS.size()]
		paint.roughness = 0.35
		for part: Array in [[Vector3(0, 0, 0), Vector3(1.0, 0.7, 2.8)], [Vector3(0, 0, -0.24), Vector3(0.9, 0.12, 0.9)]]:
			var view := MeshInstance3D.new()
			view.mesh = body
			view.material_override = paint
			view.position = part[0]
			view.scale = part[1]
			view.visibility_range_end = SEEN_FROM
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fish.add_child(view)
		add_child(fish)
		_fish.append(fish)


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_3d()
	var reach_from := SEEN_FROM + spread.length() + 2.0
	if camera and camera.global_position.distance_squared_to(global_position) > reach_from * reach_from:
		return
	for i in _fish.size():
		var way := 1.0 if i % 3 else -1.0
		var angle := way * _time * (0.16 + 0.025 * (i % 5)) + i * 2.4
		var reach := 0.35 + 0.65 * fposmod(i * 0.381, 1.0)
		var here := Vector3(cos(angle) * spread.x * reach, sin(_time * 0.7 + i) * 0.015, sin(angle) * spread.y * reach)
		var ahead := Vector3(-sin(angle) * spread.x * reach, 0, cos(angle) * spread.y * reach) * way
		_fish[i].position = here
		_fish[i].rotation.y = atan2(ahead.x, ahead.z) + sin(_time * 4.0 + i) * 0.14
