class_name SmokeCloud
extends MultiMeshInstance3D
## A dense cloud about 5 m wide: it grows, stays and fades. A few big soft cards, so weak PCs cope.

const LIFE := 17.0
const GROW_TIME := 3.0
const FADE_TIME := 3.5
const SIZE := Vector3(2.6, 1.7, 2.6)  # half widths of the cloud

static var _shader: Shader
static var _puff: Texture2D

var _time := 0.0
var _spots: Array[Vector3] = []
var _sizes: Array[float] = []
var _material: ShaderMaterial


## Whether a cloud hides `to` from `from`. It hides while it is thick: not in its first moment, not while it fades.
static func blocks(tree: SceneTree, from: Vector3, to: Vector3) -> bool:
	for cloud: SmokeCloud in tree.get_nodes_in_group("smoke"):
		var half := cloud._thick()
		if half == Vector3.ZERO:
			continue
		var middle := cloud.global_position + Vector3.UP * 1.1
		# In a space where the cloud is a ball of radius 1.
		var a := (from - middle) / half
		var b := (to - middle) / half
		if Geometry3D.get_closest_point_to_segment(Vector3.ZERO, a, b).length() < 1.0:
			return true
	return false


## Whether a point on the ground lies inside a cloud.
static func covers(tree: SceneTree, at: Vector3) -> bool:
	return blocks(tree, at + Vector3.UP * 0.5, at + Vector3.UP * 0.5)


func _thick() -> Vector3:
	if _time < 0.7 or _time > LIFE - FADE_TIME * 0.6:
		return Vector3.ZERO
	return SIZE * (1.0 - pow(1.0 - clampf(_time / GROW_TIME, 0.0, 1.0), 2.5)) * 1.1


static func prepare() -> void:
	if _shader == null:
		_shader = load("res://weapons/smoke.gdshader")
		_puff = load("res://textures/fx/puff.png")


func _ready() -> void:
	prepare()
	add_to_group("smoke")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var count := int(clampf(56.0 * Graphics.now.crowd, 24.0, 72.0))
	var card_size := 2.3 * sqrt(44.0 / count) if count < 44 else 2.3
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * card_size
	_material = ShaderMaterial.new()
	_material.shader = _shader
	_material.set_shader_parameter("puff", _puff)
	_material.set_shader_parameter("ground", global_position.y - 0.05)
	quad.material = _material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = count
	for i in count:
		var spot := Vector3.ZERO
		# Fill the shape evenly: points of a golden spiral at growing distance from the middle.
		var up := 1.0 - 2.0 * (i + 0.5) / count
		var angle := i * 2.39996
		var far := pow(fposmod(i * 0.618, 1.0), 0.4)
		spot = Vector3(cos(angle) * sqrt(1.0 - up * up), up, sin(angle) * sqrt(1.0 - up * up)) * far * SIZE
		spot.y = absf(spot.y) * 0.9 + 0.55
		_spots.append(spot)
		_sizes.append(randf_range(0.8, 1.25))
		multimesh.set_instance_custom_data(i, Color(randf(), randf(), randf(), 1))
	custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 7, 10))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Effects.of(self).sound("smoke_hiss", global_position, 2.0)
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	if _time > LIFE:
		queue_free()
		return
	var grown := 1.0 - pow(1.0 - clampf(_time / GROW_TIME, 0.0, 1.0), 2.5)
	for i in _spots.size():
		var drift := Vector3(sin(_time * 0.35 + i), sin(_time * 0.27 + i * 2.0) * 0.5, cos(_time * 0.31 + i)) * 0.16
		var size := _sizes[i] * lerpf(0.15, 1.0, grown) * (1.0 + 0.15 * _time / LIFE)
		multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size), (_spots[i] + drift) * grown + Vector3.UP * 0.2))
	_material.set_shader_parameter("fade", minf(_time / 0.4, 1.0) * clampf((LIFE - _time) / FADE_TIME, 0.0, 1.0))
