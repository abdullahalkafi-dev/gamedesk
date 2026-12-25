class_name Ghost
extends Node3D
## How a ghost looks: a dead woman made from the game's own person, so that she walks with the same skeleton.
## "onryo" wears her hair over her face and a long white robe; "nishi" an old white sari with a red border.

const CRAWL_REACH := 4.5
## Over this pace she goes without stopping.
const STALKING := 2.4
## How far each level of detail is seen, metres: its models carry the ending of the name.
const LEVELS := {"_mid": Vector2(7.0, 17.0), "_far": Vector2(17.0, 0.0), "": Vector2(0.0, 7.0)}
const SHADERS := {"SKIN": "ghost_skin", "HAIR": "ghost_hair", "CLOTH": "ghost_cloth"}
## Surfaces of one colour: the colour and the roughness.
const PLAIN := {"EYE": [Color(0.003, 0.003, 0.003), 0.04], "TEETH": [Color(0.30, 0.23, 0.11), 0.3], "TONGUE": [Color(0.035, 0.008, 0.012), 0.25],
		"SHAKHA": [Color(0.55, 0.52, 0.42), 0.35], "POLA": [Color(0.24, 0.012, 0.01), 0.3], "PUPIL": [Color(0.75, 0.77, 0.72), 0.2]}

var kind := "onryo"
var human: Human
var listening := false               # stands and turns her head
var reaching := false                # bends towards a hiding place
var _head: MeshInstance3D
var _hair: MeshInstance3D
var _skeleton: Skeleton3D
var _walk: AnimationTree
var _crawl := false
var _shown := Vector3.INF            # where she is seen, a little behind where she is
var _held := false                   # between two steps, stock still
var _step_left := 0.0

static var _made := {}


func _init(ghost_kind := "onryo") -> void:
	kind = ghost_kind


func _ready() -> void:
	human = load("res://characters/human.tscn").instantiate()
	add_child(human)
	human.set_look({"body": "f", "hair": 0, "outfit": "bangla"})
	_skeleton = human.find_children("*", "Skeleton3D", true, false)[0]
	for mesh: MeshInstance3D in human.find_children("*", "MeshInstance3D", true, false):
		mesh.visible = false
	_dress(_skeleton)
	_walk = human.find_children("*", "AnimationTree", true, false)[0]
	var neck := Neck.new()
	neck.ghost = self
	_skeleton.add_child(neck)


## Her own body, hair and clothes, hung on the person's skeleton.
func _dress(skeleton: Skeleton3D) -> void:
	var made: Node = load("res://activities/horror_models/ghost_%s.glb" % kind).instantiate()
	for mesh: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		var skin := Skin.new()
		for i in mesh.skin.get_bind_count():
			var bone := mesh.skin.get_bind_name(i)
			skin.add_named_bind(bone, skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse())
		if mesh.name == &"BODY_head":      # asked before it shares a parent with the hidden one
			_head = mesh
		elif mesh.name == &"HAIR":
			_hair = mesh
		mesh.get_parent().remove_child(mesh)
		mesh.owner = null
		skeleton.add_child(mesh)
		mesh.skin = skin
		mesh.skeleton = NodePath("..")
		mesh.extra_cull_margin = 2.0
		for level: String in LEVELS:
			if String(mesh.name).ends_with(level):      # the near ones have no ending and match last
				var seen: Vector2 = LEVELS[level]
				mesh.visibility_range_begin = seen.x
				mesh.visibility_range_end = seen.y
				break
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, _surface(mesh.mesh.surface_get_material(i).resource_name))
	made.free()


## Opens the mouth, from shut (0) to far too wide (1), and throws the hair off it.
func scream(amount: float) -> void:
	for mesh: MeshInstance3D in [_head, _hair]:
		mesh.set_blend_shape_value(mesh.find_blend_shape_by_name("scream"), amount)


## Where the middle of her face is, in the world.
func face_point() -> Vector3:
	var head := _skeleton.get_bone_global_pose(_skeleton.find_bone("Head")).origin
	return _skeleton.global_transform * (head + Vector3(0, 0.035, 0.08))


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
	var shown := _stalk(at, speed, delta)
	if _crawl:       # upside down under the ceiling, on hands and knees
		human.global_transform = Transform3D(turn * Basis(Vector3.BACK, PI), ceiling + Vector3.DOWN * 0.02)
		human.set_motion(&"prone", Vector2(0, maxf(speed, 0.4)))
	else:
		human.global_transform = Transform3D(turn, shown)
		human.set_motion(&"ground", Vector2(0, speed))


## Slowly she goes in jerks: stands dead still, then is suddenly further on.
func _stalk(at: Vector3, speed: float, delta: float) -> Vector3:
	var walking := speed > 0.2 and speed < STALKING and not _crawl and _shown.distance_to(at) < 1.5
	_step_left -= delta
	if _step_left <= 0.0:
		_held = walking and not _held
		_step_left = randf_range(0.15, 0.45) if _held else randf_range(0.4, 1.1)
	_held = _held and walking
	if not walking:
		_shown = at
	elif not _held:
		_shown = _shown.move_toward(at, speed * 2.2 * delta)
	_walk.process_mode = Node.PROCESS_MODE_DISABLED if _held else Node.PROCESS_MODE_INHERIT
	return _shown


## One material for each surface; the Nishi's border is red.
func _surface(id: String) -> Material:
	var key := id + (kind if id == "CLOTH" else "")
	if not _made.has(key):
		_made[key] = _new_surface(id)
		if key == "CLOTHnishi":
			_made[key].set_shader_parameter("colour", Color(0.55, 0.52, 0.43))
			_made[key].set_shader_parameter("border", Color(0.33, 0.025, 0.018))
	return _made[key]


static func _new_surface(id: String) -> Material:
	if SHADERS.has(id):
		var material := ShaderMaterial.new()
		material.shader = load("res://activities/%s.gdshader" % SHADERS[id])
		if id == "CLOTH":
			material.set_shader_parameter("noise_tex", load("res://textures/fx/noise.png"))
		return material
	var plain := StandardMaterial3D.new()
	plain.albedo_color = PLAIN[id][0]
	plain.roughness = PLAIN[id][1]
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	if id == "PUPIL":
		plain.emission_enabled = true
		plain.emission = PLAIN[id][0]
		plain.emission_energy_multiplier = 0.25
	return plain


## Moves the head after the walk has posed the body: it hangs, lies over to one side and jerks; she listens and bends.
class Neck extends SkeletonModifier3D:
	const TURN := 0.95
	const TILT := 0.42
	const HANG := 0.16
	const BEND := 0.45
	var ghost: Ghost
	var _turn := 0.0
	var _tilt := TILT * 0.6
	var _bend := 0.0
	var _time := 0.0
	var _jerk := 0.0
	var _next_jerk := 1.0

	func _process_modification_with_delta(delta: float) -> void:
		_time += delta
		_next_jerk -= delta
		if _next_jerk <= 0.0:       # the head snaps to a new angle
			_next_jerk = randf_range(0.8, 3.5)
			_jerk = randf_range(-TILT, TILT * 1.7)
		var k := 1.0 - exp(-3.0 * delta)
		_turn = lerpf(_turn, TURN * sin(_time * 1.3) if ghost.listening else 0.0, k)
		_tilt = lerpf(_tilt, TILT * 1.6 if ghost.listening else _jerk, 1.0 - exp(-22.0 * delta))
		_bend = lerpf(_bend, BEND if ghost.reaching else 0.0, k)
		var skeleton := get_skeleton()
		for part: Array in [["Spine", Basis(Vector3.RIGHT, _bend)], ["Neck", Basis.from_euler(Vector3(HANG, _turn * 0.4, _tilt * 0.4))],
				["Head", Basis.from_euler(Vector3(HANG * 0.3, _turn * 0.6, _tilt * 0.6))]]:
			var bone := skeleton.find_bone(part[0])
			# Turned about the model's own axes, whatever way the bone lies.
			var rest := skeleton.get_bone_global_pose(bone)
			rest.basis = part[1] * rest.basis
			skeleton.set_bone_global_pose(bone, rest)
