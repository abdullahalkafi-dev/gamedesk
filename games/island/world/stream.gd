class_name Stream
extends Node3D
## The mountain stream, the waterfall at its end, its spray and its sound.

const MATERIAL := preload("res://world/stream.tres")
const HALF_WIDTH := 3.4
const FALL_STEPS := 24


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/terrain/roads.json"))
	var line: Array[Vector3] = []
	for p: Array in data.stream:
		line.append(Vector3(p[0], p[1], p[2]))
	var lip := line[-1]
	var ahead := (lip - line[-6]) * Vector3(1, 0, 1)
	ahead = ahead.normalized()
	var drop := lip.y - Water.LEVEL + 1.0
	# the water leaves the lip in an arc
	for i in range(1, FALL_STEPS + 1):
		var t := i / float(FALL_STEPS)
		line.append(lip + ahead * 5.5 * sqrt(t) + Vector3.DOWN * drop * t)
	add_child(_ribbon(line, line.size() - FALL_STEPS))
	var foot := lip + ahead * 6.0
	foot.y = Water.LEVEL
	$Spray.position = foot
	$Sound.position = foot + Vector3.UP * 3.0
	Graphics.changed.connect(_apply_graphics)
	_apply_graphics()


func _apply_graphics() -> void:
	$Spray.amount_ratio = clampf(Graphics.now.crowd, 0.2, 1.0)


## uv2.x is how steep the water falls there; the shader turns it into foam.
func _ribbon(line: Array[Vector3], fall_from: int) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := 0.0
	const ACROSS := 6
	for i in line.size():
		var before := line[maxi(i - 1, 0)]
		var after := line[mini(i + 1, line.size() - 1)]
		var along := (after - before).normalized()
		var flat := (along * Vector3(1, 0, 1)).normalized()
		var side := flat.cross(Vector3.UP).normalized()
		var steep := clampf(-along.y * 1.6, 0.0, 1.0)
		length += line[i].distance_to(before)
		var widen := 1.0 + 0.45 * maxf(i - fall_from, 0) / FALL_STEPS
		for k in ACROSS + 1:
			var s := k / float(ACROSS) * 2.0 - 1.0
			surface.set_uv(Vector2(s * HALF_WIDTH * widen, length))
			surface.set_uv2(Vector2(steep, absf(s)))
			surface.set_normal(side.cross(along).normalized())
			var bulge := flat * (1.0 - s * s) * steep * 0.8
			surface.add_vertex(line[i] + side * s * HALF_WIDTH * widen + bulge)
	for i in line.size() - 1:
		for k in ACROSS:
			var a := i * (ACROSS + 1) + k
			for n: int in [a, a + ACROSS + 1, a + 1, a + 1, a + ACROSS + 1, a + ACROSS + 2]:
				surface.add_index(n)
	var ribbon := MeshInstance3D.new()
	ribbon.mesh = surface.commit()
	ribbon.material_override = MATERIAL
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ribbon
