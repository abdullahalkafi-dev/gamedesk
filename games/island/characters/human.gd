class_name Human
extends Node3D
## One person: builds the chosen look and plays movement, weapons, gestures and the face.
## The model faces +Z of this node, so whoever moves it turns it that way. local_velocity is in this node's
## own axes: x to the person's left, y forward (the x and z of a velocity in this node's space).

const LOOPS := ["idle", "walk", "run", "sprint", "walk_back", "strafe_left", "strafe_right", "talk", "sit_drive", "turn_wheel", "fall",
		"crouch_idle", "crouch_walk", "prone_idle", "prone_crawl", "slide", "swim_idle", "swim_forward", "sit_ground", "sit_chair",
		"rifle_idle", "rifle_aim", "rifle_run", "pistol_aim"]
const STATES := ["ground", "crouch", "prone", "air", "swim", "sit", "sit_ground", "slide", "drive", "dead_back", "dead_front"]
## Gestures that only take the upper body, so the person can keep walking.
const UPPER := ["wave", "clap", "laugh", "salam", "point", "cheer", "reload", "throw", "hit", "talk"]
const UPPER_BONES := ["Spine", "Chest", "UpperChest", "Neck", "Head", "Shoulder", "UpperArm", "LowerArm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little"]
const VISEMES := ["viseme_A", "viseme_E", "viseme_I", "viseme_O", "viseme_U", "viseme_MBP", "viseme_FV", "viseme_L"]
const BLEND := 8.0
## Where a held gun's pistol grip sits in the right hand.
const HOLD := Vector3(-0.004, 0.05, -0.052)

@export var look: Dictionary = {}:
	set(value):
		set_look(value)
	get:
		return _look
## Whether a held weapon is raised to the eye or only carried.
@export var aiming := true

var _look := {}
var _model: Node3D
var _body := ""
var _skeleton: Skeleton3D
var _head: MeshInstance3D
var _parts := {}
var _player: AnimationPlayer
var _tree: AnimationTree
var _pose: SkeletonModifier3D
var _socket: Node3D
var _speeds: Dictionary = preload("res://characters/speeds.json").data
var _rng := RandomNumberGenerator.new()

var _state := "ground"
var _velocity := Vector2.ZERO
var _speed_scale := 1.0
var _blend_at := Vector2(0, 1.6)
var _moving := 0.0
var _weapon := "none"
var _support := Vector3.ZERO
var _weapon_blend := 0.0
var _weapon_clip := ""
var _steer := 0.0
var _gesture := ""
var _talk := 0.0
var _mouth := 0.0
var _viseme := 0
var _viseme_left := 0.0
var _blink_in := 2.0
var _blink := 1.0
var _saccade_in := 1.0
var _smile := 0.0
var _first_person := false
var _face := {}
var _head_bone: BoneAttachment3D
var _hat: Node3D
var _hat_id := ""


static func random_look(seed_value: int) -> Dictionary:
	return HumanLooks.random_look(seed_value)


func _init() -> void:
	_rng.randomize()


func _ready() -> void:
	if _model == null:
		set_look(_look if not _look.is_empty() else HumanLooks.random_look(1))


## Keys: body "m"/"f", face 0-5, hair 0-3, skin 0-4, hair_color, outfit (HumanLooks.OUTFITS), top_color, bottom_color, team_color,
## hat ("" or one of HumanLooks.HATS).
## Missing keys keep their last value.
func set_look(value: Dictionary) -> void:
	if value.is_empty():
		return
	var base: Dictionary = _look if not _look.is_empty() else HumanLooks.random_look(1)
	_look = base.merged(value, true)
	if _body != _look.body:
		_build(_look.body)
	var wanted := HumanLooks.wardrobe(_look)
	for part: String in _parts:
		var mesh: MeshInstance3D = _parts[part]
		mesh.visible = wanted.has(part)
		if not mesh.visible:
			continue
		var colours: Array = wanted[part]
		if not colours.is_empty():
			mesh.set_instance_shader_parameter("tint", colours[0])
			mesh.set_instance_shader_parameter("trim", colours[1])
		mesh.set_instance_shader_parameter("skin", HumanLooks.SKINS[int(_look.skin) % HumanLooks.SKINS.size()])
		mesh.set_instance_shader_parameter("hair", _look.hair_color)
	_apply_face_identity()
	_put_on_hat(str(_look.get("hat", "")))
	set_first_person(_first_person)


## state: ground, crouch, prone, air, swim, sit, sit_ground, slide, drive or dead.
func set_motion(state: StringName, local_velocity: Vector2, speed_scale := 1.0) -> void:
	var next := String(state)
	if next == "dead":
		next = _state if _state.begins_with("dead") else ("dead_front" if local_velocity.y < -0.1 else "dead_back")
	_velocity = local_velocity
	_speed_scale = speed_scale
	if next == _state or _tree == null:
		return
	var was := _state
	_state = next
	_tree["parameters/state/transition_request"] = next
	if next == "air":
		_play_full("jump_start")
	elif was == "air" and next == "ground":
		_play_full("land")
	elif _gesture != "":
		_stop_gestures()


## kind: none, rifle or pistol. With `gun` the left hand goes to that gun's fore end.
func set_weapon(kind: StringName, gun: GunData = null) -> void:
	_weapon = String(kind)
	_support = gun.support_wrist() if gun else Vector3.ZERO
	if _pose:
		_pose.support = _socket.transform * _support if _support != Vector3.ZERO else Vector3.ZERO


## pitch in radians, positive looks up.
func set_aim(pitch: float) -> void:
	_pose.aim = clampf(pitch, -1.2, 1.2)


## Turning the wheel while driving, -1 right to 1 left.
func set_steer(amount: float) -> void:
	_steer = clampf(amount, -1.0, 1.0)


func play_gesture(clip: StringName) -> void:
	var wanted := String(clip)
	if _tree == null or not _player.has_animation(wanted):
		return
	if wanted in UPPER:
		_tree["parameters/full/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT
		_gesture = wanted
		(_tree.tree_root as AnimationNodeBlendTree).get_node("upper_clip").animation = wanted
		_tree["parameters/upper/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE
	else:
		_play_full(wanted)


## 0 is silent, 1 is loud.
func set_talking(level: float) -> void:
	_talk = clampf(level, 0.0, 1.0)


func look_at_point(point: Vector3) -> void:
	_pose.looking = true
	_pose.target = point


func look_ahead() -> void:
	_pose.looking = false


func hand_socket() -> Node3D:
	return _socket


func eye_position() -> Vector3:
	var left := _skeleton.get_bone_global_pose(_skeleton.find_bone("LeftEye")).origin
	var right := _skeleton.get_bone_global_pose(_skeleton.find_bone("RightEye")).origin
	return _skeleton.global_transform * ((left + right) * 0.5)


## Hides head, hair and cap from the owner's camera; their shadows stay.
func set_first_person(on: bool) -> void:
	_first_person = on
	for part: String in _parts:
		if part == "BODY_head" or part == "CAP" or part.begins_with("HAIR"):
			(_parts[part] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on \
					else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _hat:
		for mesh: MeshInstance3D in _hat.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on \
					else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## A hat takes the place of the cap and sits on the top of the skull.
func _put_on_hat(id: String) -> void:
	if id != _hat_id:
		if _hat:
			_hat.free()
			_hat = null
		_hat_id = id
		if id in HumanLooks.HATS:
			_hat = Hats.make(id)
			var skull := (_parts["BODY_head"] as MeshInstance3D).get_aabb()
			var top := Vector3(0, skull.end.y + 0.004, skull.get_center().z)
			_hat.transform = _skeleton.get_bone_global_rest(_skeleton.find_bone("Head")).affine_inverse() * Transform3D(Basis.IDENTITY, top)
			_head_bone.add_child(_hat)
	if _hat and _parts.has("CAP"):
		(_parts["CAP"] as MeshInstance3D).visible = false


func _build(body: String) -> void:
	if _model:
		_model.free()
		_parts.clear()
	_body = body
	_model = (load("res://characters/models/human_%s.glb" % body) as PackedScene).instantiate()
	_model.scale = Vector3.ONE * float(HumanLooks.HEIGHT[body])
	add_child(_model)
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	_player = _model.find_children("*", "AnimationPlayer", true, false)[0]
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		_parts[String(mesh.name)] = mesh
		for i in mesh.mesh.get_surface_count():
			var imported := mesh.mesh.surface_get_material(i)
			mesh.set_surface_override_material(i, HumanLooks.material(imported.resource_name, mesh.name, body))
		mesh.extra_cull_margin = 1.0
	_head = _parts["BODY_head"]
	for clip in _player.get_animation_list():
		_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if clip in LOOPS else Animation.LOOP_NONE
	_head_bone = BoneAttachment3D.new()
	_skeleton.add_child(_head_bone)
	_head_bone.bone_name = "Head"
	_hat = null
	_hat_id = ""
	_pose = preload("res://characters/human_pose.gd").new()
	_skeleton.add_child(_pose)
	var attach := BoneAttachment3D.new()
	_skeleton.add_child(attach)
	attach.bone_name = "RightHand"
	_socket = Node3D.new()
	_socket.basis = Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))
	_socket.position = HOLD
	attach.add_child(_socket)
	_pose.support = _socket.transform * _support if _support != Vector3.ZERO else Vector3.ZERO
	_build_tree()


func _clip(name: String) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = name if _player.has_animation(name) else "idle"
	return node


## A blend space of walking clips that stay in step with each other.
func _gaits(points: Dictionary) -> AnimationNodeBlendSpace2D:
	var space := AnimationNodeBlendSpace2D.new()
	space.min_space = Vector2(-4, -4)
	space.max_space = Vector2(4, 7)
	space.sync_mode = AnimationNodeBlendSpace2D.SYNC_MODE_CYCLIC_MUTABLE
	for clip: String in points:
		space.add_blend_point(_clip(clip), points[clip], -1, clip)
	return space


## Standing clip and moving clip, mixed and sped up: state/idle, state/move, state/speed, state/mix.
func _mover(tree: AnimationNodeBlendTree, state: String, idle: String, move: AnimationNode) -> void:
	tree.add_node(state + "_idle", _clip(idle))
	tree.add_node(state + "_move", move)
	tree.add_node(state + "_speed", AnimationNodeTimeScale.new())
	tree.add_node(state, AnimationNodeBlend2.new())
	tree.connect_node(state + "_speed", 0, state + "_move")
	tree.connect_node(state, 0, state + "_idle")
	tree.connect_node(state, 1, state + "_speed")


func _build_tree() -> void:
	var tree := AnimationNodeBlendTree.new()
	var walk: float = _speeds.walk
	_mover(tree, "ground", "idle", _gaits({
		"walk": Vector2(0, walk), "run": Vector2(0, _speeds.run), "sprint": Vector2(0, _speeds.sprint),
		"walk_back": Vector2(0, -_speeds.walk_back), "strafe_left": Vector2(_speeds.strafe, 0), "strafe_right": Vector2(-_speeds.strafe, 0)}))
	_mover(tree, "crouch", "crouch_idle", _clip("crouch_walk"))
	_mover(tree, "prone", "prone_idle", _clip("prone_crawl"))
	_mover(tree, "swim", "swim_idle", _clip("swim_forward"))
	for pair: Array in [["air", "fall"], ["sit", "sit_chair"], ["sit_ground", "sit_ground"], ["slide", "slide"],
			["dead_back", "death_back"], ["dead_front", "death_front"]]:
		tree.add_node(pair[0], _clip(pair[1]))
	tree.add_node("drive_idle", _clip("sit_drive"))
	tree.add_node("drive_wheel", _clip("turn_wheel"))
	tree.add_node("drive_hold", AnimationNodeTimeScale.new())
	tree.add_node("drive_seek", AnimationNodeTimeSeek.new())
	tree.add_node("drive", AnimationNodeBlend2.new())
	tree.connect_node("drive_hold", 0, "drive_wheel")
	tree.connect_node("drive_seek", 0, "drive_hold")
	tree.connect_node("drive", 0, "drive_idle")
	tree.connect_node("drive", 1, "drive_seek")

	var state := AnimationNodeTransition.new()
	state.xfade_time = 0.22
	state.input_count = STATES.size()
	tree.add_node("state", state)
	for i in STATES.size():
		state.set_input_name(i, STATES[i])
		state.set_input_reset(i, STATES[i] in ["air", "slide", "dead_back", "dead_front"])
		tree.connect_node("state", i, STATES[i])

	tree.add_node("weapon_clip", _clip("rifle_aim"))
	tree.add_node("weapon", _filtered(AnimationNodeBlend2.new()))
	tree.connect_node("weapon", 0, "state")
	tree.connect_node("weapon", 1, "weapon_clip")

	var upper := _filtered(AnimationNodeOneShot.new()) as AnimationNodeOneShot
	upper.fadein_time = 0.2
	upper.fadeout_time = 0.3
	tree.add_node("upper_clip", _clip("wave"))
	tree.add_node("upper", upper)
	tree.connect_node("upper", 0, "weapon")
	tree.connect_node("upper", 1, "upper_clip")

	var full := AnimationNodeOneShot.new()
	full.fadein_time = 0.12
	full.fadeout_time = 0.25
	tree.add_node("full_clip", _clip("idle"))
	tree.add_node("full", full)
	tree.connect_node("full", 0, "upper")
	tree.connect_node("full", 1, "full_clip")
	tree.connect_node("output", 0, "full")

	_tree = AnimationTree.new()
	_tree.tree_root = tree
	_model.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(_player)
	_tree.active = true
	_tree["parameters/state/transition_request"] = _state
	_weapon_clip = ""


## Limits a mixing node to the spine, head and arms.
func _filtered(node: AnimationNode) -> AnimationNode:
	node.filter_enabled = true
	var any := _player.get_animation("idle")
	for track in any.get_track_count():
		var path := any.track_get_path(track)
		var bone := path.get_concatenated_subnames()
		if UPPER_BONES.any(func(part: String) -> bool: return bone.contains(part)):
			node.set_filter_path(path, true)
	return node


func _play_full(clip: String) -> void:
	if not _player.has_animation(clip):
		return
	_gesture = clip
	(_tree.tree_root as AnimationNodeBlendTree).get_node("full_clip").animation = clip
	_tree["parameters/full/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE


func _stop_gestures() -> void:
	_gesture = ""
	_tree["parameters/upper/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT
	_tree["parameters/full/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT


func _process(delta: float) -> void:
	if _tree == null:
		return
	_animate_body(delta)
	_animate_face(delta)


func _animate_body(delta: float) -> void:
	var velocity := _velocity / float(HumanLooks.HEIGHT[_body])
	var speed := velocity.length()
	var blend := 1.0 - exp(-BLEND * delta)
	_moving = lerpf(_moving, smoothstep(0.05, 0.7, speed), blend)
	# Slower than the slowest gait in a direction, that gait is played slower.
	var at := _blend_at
	if speed > 0.05:
		var gait: float = _speeds.walk if velocity.y >= 0.0 else _speeds.walk_back
		var reach := absf(velocity.x) / float(_speeds.strafe) + absf(velocity.y) / gait
		at = velocity / minf(reach, 1.0)
	_blend_at = _blend_at.lerp(at, blend)
	_tree["parameters/ground_move/blend_position"] = _blend_at
	_tree["parameters/ground_speed/scale"] = _speed_scale * clampf(speed / maxf(_blend_at.length(), 0.1), 0.35, 1.4)
	var backwards := -1.0 if velocity.y < -0.1 else 1.0
	_tree["parameters/crouch_speed/scale"] = backwards * _speed_scale * speed / float(_speeds.crouch_walk)
	_tree["parameters/prone_speed/scale"] = backwards * _speed_scale * speed / float(_speeds.prone_crawl)
	_tree["parameters/swim_speed/scale"] = _speed_scale * clampf(speed / float(_speeds.swim_forward), 0.6, 1.4)
	for state: String in ["ground", "crouch", "prone", "swim"]:
		_tree["parameters/%s/blend_amount" % state] = _moving

	_tree["parameters/drive/blend_amount"] = minf(absf(_steer) * 4.0, 1.0)
	# turn_wheel holds full left after one second and full right after three.
	var turn := asin(_steer) / TAU * 4.0
	_tree["parameters/drive_hold/scale"] = 0.0
	_tree["parameters/drive_seek/seek_request"] = fposmod(turn, 4.0)

	var armed := _weapon != "none" and _state in ["ground", "crouch", "air"] and not (_weapon == "pistol" and not aiming)
	if armed:
		var clip := "pistol_aim" if _weapon == "pistol" else ("rifle_run" if speed > 4.8 else ("rifle_aim" if aiming else "rifle_idle"))
		if clip != _weapon_clip and _player.has_animation(clip):
			_weapon_clip = clip
			(_tree.tree_root as AnimationNodeBlendTree).get_node("weapon_clip").animation = clip
	_weapon_blend = lerpf(_weapon_blend, 1.0 if armed else 0.0, blend)
	_tree["parameters/weapon/blend_amount"] = _weapon_blend
	# a gesture moves the left arm itself
	_pose.support_weight = lerpf(_pose.support_weight, _weapon_blend if armed and _gesture == "" else 0.0, blend)
	_pose.shouldered = _pose.support_weight if _weapon == "rifle" and _weapon_clip == "rifle_aim" else lerpf(_pose.shouldered, 0.0, blend)

	if _gesture != "" and not _tree["parameters/upper/active"] and not _tree["parameters/full/active"]:
		_gesture = ""
	elif _tree["parameters/full/active"] and speed > 0.4 and _state == "ground" and _gesture != "land":
		_stop_gestures()


func _apply_face_identity() -> void:
	var chosen := "id_%d" % (int(_look.face) % HumanLooks.FACES[_body].size())
	for part: String in _parts:
		var mesh: MeshInstance3D = _parts[part]
		for i in mesh.mesh.get_blend_shape_count():
			var shape := String((mesh.mesh as ArrayMesh).get_blend_shape_name(i))
			if shape.begins_with("id_"):
				mesh.set_blend_shape_value(i, 1.0 if shape == chosen else 0.0)


func _animate_face(delta: float) -> void:
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink = 0.0
		_blink_in = _rng.randf_range(1.8, 5.5)
	_blink = minf(_blink + delta / 0.18, 1.0)
	var closed := sin(_blink * PI)
	if _state.begins_with("dead"):
		closed = 1.0

	_saccade_in -= delta
	if _saccade_in <= 0.0:
		_saccade_in = _rng.randf_range(0.6, 2.4)
		_pose.eye_jitter = Vector2(_rng.randf_range(-0.09, 0.09), _rng.randf_range(-0.04, 0.04))

	_mouth = lerpf(_mouth, _talk, 1.0 - exp(-14.0 * delta))
	_viseme_left -= delta
	if _viseme_left <= 0.0:
		_viseme_left = _rng.randf_range(0.07, 0.15)
		_viseme = _rng.randi() % VISEMES.size()

	var happy := _gesture in ["wave", "cheer", "laugh", "dance_1", "dance_2", "clap", "salam", "bow"]
	_smile = lerpf(_smile, 0.75 if happy else 0.12, 1.0 - exp(-5.0 * delta))
	var laughing := 1.0 if _gesture == "laugh" else 0.0
	var values := {
		"eyeBlinkLeft": closed, "eyeBlinkRight": closed,
		"eyeSquintLeft": laughing * 0.7, "eyeSquintRight": laughing * 0.7,
		"mouthSmileLeft": _smile, "mouthSmileRight": _smile,
		"jawOpen": laughing * (0.35 + 0.2 * sin(Time.get_ticks_msec() * 0.022)) + (0.25 if _state.begins_with("dead") else 0.0),
		"browInnerUp": _mouth * 0.25,
	}
	for i in VISEMES.size():
		values[VISEMES[i]] = _mouth if i == _viseme else 0.0
	for shape: String in values:
		var i := _head.find_blend_shape_by_name(shape)
		if i >= 0:
			var now: float = _face.get(shape, 0.0)
			var next: float = values[shape] if shape.begins_with("eyeBlink") else lerpf(now, values[shape], 1.0 - exp(-22.0 * delta))
			_face[shape] = next
			_head.set_blend_shape_value(i, next)
