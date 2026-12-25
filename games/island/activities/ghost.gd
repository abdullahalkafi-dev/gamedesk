class_name Ghost
extends Node3D
## How a ghost looks, built from a person: grey skin, black eyes, long wet hair and torn white cloth.
## "onryo" wears the hair over her face; "nishi" has a dark red border on her drape and shows one side of her face.

const CRAWL_REACH := 4.5

var kind := "onryo"
var human: Human
var listening := false               # stands and turns her head
var reaching := false                # bends towards a hiding place
var _crawl := false
var _twitch := 0.0

static var _made := {}


func _init(ghost_kind := "onryo") -> void:
	kind = ghost_kind


func _ready() -> void:
	human = load("res://characters/human.tscn").instantiate()
	add_child(human)
	human.set_look({"body": "f", "face": 1, "hair": 0, "skin": 0, "outfit": "bangla", "hair_color": Color(0.01, 0.01, 0.012),
			"top_color": Color(0.6, 0.62, 0.6), "bottom_color": Color(0.45, 0.45, 0.44), "team_color": Color.WHITE})
	_dress()
	var neck := Neck.new()
	neck.ghost = self
	human.find_children("*", "Skeleton3D", true, false)[0].add_child(neck)


## Moves it. `speed` is how fast it goes, for the legs.
func pose(at: Vector3, yaw: float, speed: float, crawling: bool, delta: float) -> void:
	var ceiling := Vector3.INF
	if crawling and is_inside_tree():
		var ask := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.UP * CRAWL_REACH, Layers.WORLD)
		var roof := get_world_3d().direct_space_state.intersect_ray(ask)
		if roof:
			ceiling = roof.position
	_crawl = ceiling != Vector3.INF
	var turn := Basis(Vector3.UP, yaw + PI)
	if _crawl:       # upside down under the ceiling, on hands and knees
		human.global_transform = Transform3D(turn * Basis(Vector3.BACK, PI), ceiling + Vector3.DOWN * 0.02)
		human.set_motion(&"prone", Vector2(0, maxf(speed, 0.4)))
	else:
		_twitch -= delta
		if _twitch < -0.12:
			_twitch = randf_range(1.5, 5.0)
		var jerk := 0.09 if _twitch < 0.0 else 0.0
		human.global_transform = Transform3D(turn * Basis(Vector3.BACK, jerk), at)
		human.set_motion(&"ground", Vector2(0, speed))


## Moves the head after the walk has posed the body: she searches the dark, tilts it and listens.
class Neck extends SkeletonModifier3D:
	const TURN := 0.95
	const TILT := 0.38
	const BEND := 0.45
	var ghost: Ghost
	var _turn := 0.0
	var _tilt := 0.0
	var _bend := 0.0
	var _time := 0.0

	func _process_modification_with_delta(delta: float) -> void:
		_time += delta
		var k := 1.0 - exp(-3.0 * delta)
		_turn = lerpf(_turn, TURN * sin(_time * 1.3) if ghost.listening else 0.0, k)
		_tilt = lerpf(_tilt, TILT if ghost.listening or ghost.reaching else 0.0, k * 0.6)
		_bend = lerpf(_bend, BEND if ghost.reaching else 0.0, k)
		var skeleton := get_skeleton()
		for part: Array in [["Head", Basis.from_euler(Vector3(0, _turn, _tilt))], ["Spine", Basis(Vector3.RIGHT, _bend)]]:
			var bone := skeleton.find_bone(part[0])
			if bone < 0:
				continue
			# Turned about the model's own axes, whatever way the bone lies.
			var rest := skeleton.get_bone_global_pose(bone)
			rest.basis = part[1] * rest.basis
			skeleton.set_bone_global_pose(bone, rest)


func _dress() -> void:
	var cloth := _cloth(kind == "nishi", true)
	var worn := _cloth(kind == "nishi", false)       # the clothes on the body keep their shape
	for mesh: MeshInstance3D in human.find_children("*", "MeshInstance3D", true, false):
		var part := String(mesh.name)
		for i in mesh.mesh.get_surface_count():
			var id := mesh.mesh.surface_get_material(i).resource_name
			if id == "SKIN":
				mesh.set_surface_override_material(i, _flat("skin", Color(0.50, 0.55, 0.55), 0.42))
			elif id == "EYE":
				mesh.set_surface_override_material(i, _flat("eye", Color(0.004, 0.004, 0.004), 0.05))
			elif id in ["TOP", "BOTTOM", "ORNA"]:
				mesh.set_surface_override_material(i, worn)
		if part.begins_with("HAIR"):
			mesh.set_surface_override_material(0, _flat("hair", Color(0.008, 0.008, 0.01), 0.3))
	var skeleton: Skeleton3D = human.find_children("*", "Skeleton3D", true, false)[0]
	var head := skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin
	_attach(skeleton, "Head", _hair(head), _flat("strand", Color(0.006, 0.006, 0.008), 0.26))
	var hips := skeleton.get_bone_global_rest(skeleton.find_bone("Hips")).origin
	_attach(skeleton, "Hips", _sheet(hips.y + 0.22, 0.06, Vector2(0.17, 0.13), Vector2(0.31, 0.27), 0), cloth)
	_attach(skeleton, "Chest", _sheet(head.y - 0.1, hips.y + 0.1, Vector2(0.15, 0.11), Vector2(0.21, 0.16), 1), cloth)
	for side: String in ["Left", "Right"]:
		var bone := skeleton.find_bone(side + "LowerArm")
		var elbow := skeleton.get_bone_global_rest(bone).origin
		var hand := skeleton.get_bone_global_rest(skeleton.find_bone(side + "Hand")).origin
		_attach(skeleton, side + "LowerArm", _sleeve(elbow, hand), cloth)


## A mesh made in the body's standing pose follows one bone.
func _attach(skeleton: Skeleton3D, bone: String, mesh: Mesh, material: Material) -> void:
	var hold := BoneAttachment3D.new()
	skeleton.add_child(hold)
	hold.bone_name = bone
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.transform = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse()
	node.extra_cull_margin = 2.0
	hold.add_child(node)


## Strands from the crown: they hang past the shoulders, clumped and wet, over the face too.
func _hair(head: Vector3) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown := head + Vector3(0, 0.17, 0.0)
	for i in 260:
		var around := rng.randf() * TAU              # 0 is the face side (+z)
		var front := absf(wrapf(around, -PI, PI)) < 0.85
		if front and kind == "nishi" and sin(around) > -0.15:
			continue
		if kind == "onryo" and around > 0.12 and around < 0.42:    # a parting, so that one eye looks through
			continue
		var out := Vector3(sin(around), 0, cos(around))
		var length := rng.randf_range(0.42, 0.75) if front else rng.randf_range(0.55, 0.95)
		var root := crown + out * rng.randf_range(0.01, 0.05)
		var middle := head + Vector3(0, 0.07, 0.01) + out * rng.randf_range(0.105, 0.13)
		var low := head + out * rng.randf_range(0.11, 0.16) + Vector3(rng.randf_range(-0.03, 0.03), 0.07 - length, 0.02 if front else 0.0)
		low.z = maxf(low.z, head.z + 0.14) if front else minf(low.z, head.z - 0.09)
		var side := out.cross(Vector3.UP).normalized() * rng.randf_range(0.0035, 0.009)
		var last := root
		for step in range(1, 8):
			var t := step / 7.0
			var point := root.lerp(middle, minf(t * 2.0, 1.0)) if t < 0.5 else middle.lerp(low, t * 2.0 - 1.0)
			var thin := side * (1.0 - t * 0.8)
			var before := side * (1.0 - (t - 1.0 / 7.0) * 0.8)
			for v: Vector3 in [last - before, point - thin, point + thin, last - before, point + thin, last + before]:
				tool.set_normal(out)
				tool.add_vertex(v)
			last = point
	return tool.commit()


## A tube of cloth round the body from `top` down to `bottom`, in folds. `side` 1 leaves the neck open in front.
func _sheet(top: float, bottom: float, top_radius: Vector2, low_radius: Vector2, side: int) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 40
	var down := 10
	var point := func(i: int, j: int) -> Array:
		var a := TAU * i / around
		var t := float(j) / down
		var radius := top_radius.lerp(low_radius, pow(t, 0.8))
		var fold := 1.0 + 0.13 * sin(a * 9.0 + t * 2.0) * (0.2 + t) + 0.07 * sin(a * 4.0 - t * 5.0)
		var y := lerpf(top, bottom, t)
		if side == 1 and j == 0 and absf(wrapf(a, -PI, PI)) < 0.6:
			y -= 0.13
		var at := Vector3(sin(a) * radius.x * fold, y, cos(a) * radius.y * fold)
		return [at, Vector2(float(i) / around, t * (1.0 if side == 0 else 0.75)), Vector3(sin(a), 0.1, cos(a)).normalized()]
	for i in around:
		for j in down:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var p: Array = point.call(i + corner.x, j + corner.y)
				tool.set_uv(p[1])
				tool.set_normal(p[2])
				tool.add_vertex(p[0])
	return tool.commit()


## A wide hanging sleeve along the forearm.
func _sleeve(elbow: Vector3, hand: Vector3) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var way := hand - elbow
	var side := way.cross(Vector3.BACK).normalized()
	var other := way.cross(side).normalized()
	var around := 16
	for i in around:
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var a := TAU * (i + corner.x) / around
			var t := float(corner.y)
			var out := side * cos(a) + other * sin(a)
			var hang := Vector3.DOWN * 0.22 * t * maxf(-sin(a) * signf(other.y), 0.0)
			tool.set_uv(Vector2(float(i + corner.x) / around, 0.25 + t * 0.6))
			tool.set_normal(out)
			tool.add_vertex(elbow + way * t * 0.82 + out * lerpf(0.055, 0.085, t) + hang)
	return tool.commit()


static func _flat(id: String, colour: Color, roughness: float) -> StandardMaterial3D:
	if not _made.has(id):
		var material := StandardMaterial3D.new()
		material.albedo_color = colour
		material.roughness = roughness
		material.metallic_specular = 0.35
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_made[id] = material
	return _made[id]


static func _cloth(red_edge: bool, loose: bool) -> ShaderMaterial:
	var id := "cloth %s %s" % [red_edge, loose]
	if not _made.has(id):
		var material := ShaderMaterial.new()
		material.shader = load("res://activities/ghost_cloth.gdshader")
		material.set_shader_parameter("noise_tex", load("res://textures/fx/noise.png"))
		material.set_shader_parameter("loose", 1.0 if loose else 0.0)
		if red_edge:
			material.set_shader_parameter("colour", Color(0.66, 0.64, 0.58))
			material.set_shader_parameter("stain", Color(0.24, 0.045, 0.035))
		_made[id] = material
	return _made[id]
