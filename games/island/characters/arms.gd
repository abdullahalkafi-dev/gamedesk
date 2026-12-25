class_name GunArms
extends Node3D
## The first-person arms that hold the gun: they are dressed like the player, take the gun's grip places,
## close the fingers round them and do the reloading, bolt, pump and grenade moves.
## A child of the gun; it keeps itself in the camera's space.

# Camera space: where elbows and shoulders are drawn towards. Right, then left.
const ELBOWS: Array[Vector3] = [Vector3(0.42, -0.62, -0.02), Vector3(-0.40, -0.60, -0.30)]
const SHOULDERS: Array[Vector3] = [Vector3(0.24, -0.34, 0.16), Vector3(-0.26, -0.34, 0.08)]
const SIDES := ["Right", "Left"]
const THROW_TIME := 0.6
## Where the left elbow goes while it changes a magazine on top of the gun, so the arm passes over it.
const OVER_ELBOW := Vector3(-0.5, -0.3, -0.4)

var thrower: GrenadeThrower:
	set(value):
		thrower = value
		thrower.thrown.connect(func(_kind: StringName, _from: Vector3, _velocity: Vector3, _fuse: float) -> void: _thrown = 0.0)

var _look := {}
var _body := ""
var _model: Node3D
var _skeleton: Skeleton3D
var _to_skeleton := Transform3D.IDENTITY
var _rest := {}                       # bone name: rest transform in this node's space
var _hands: Array[Hand] = []
var _materials := {}

var _rig: GunRig
var _poses := {}                      # name: HandPose in gun space
var _held := 0.0                      # how far the left hand is at the grenade
var _thrown := THROW_TIME
var _over := 0.0                      # how far the left arm reaches over the gun
var _loading := 0.0                   # how far the left hand is at the shotgun's shells
var _shell: Node3D
var _grenade: Node3D
var _grenade_kind := &""
var _carried: Node3D
var _carry_kind := &""


func _ready() -> void:
	set_process(_carried != null)
	if _model == null:
		setup(_look if not _look.is_empty() else HumanLooks.random_look(1))


## Skin, sleeves and body of the arms, from the look of a person (see Human.set_look).
func setup(look: Dictionary) -> void:
	_look = HumanLooks.random_look(1).merged(look, true)
	if _body != _look.body:
		_build(_look.body)
		if _rig:
			hold(_rig)
	var wanted := HumanLooks.wardrobe(_look)
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		var part := String(mesh.name).replace("SLEEVE_", "TOP_")
		mesh.visible = part == "ARM" or wanted.has(part)
		if not mesh.visible:
			continue
		var skin := part == "ARM"
		if part == "GLOVES":
			for surface in mesh.mesh.get_surface_count():
				mesh.set_surface_override_material(surface, _material(String(mesh.mesh.surface_get_material(surface).resource_name), part))
		else:
			mesh.set_surface_override_material(0, _material("SKIN" if skin else "TOP", "BODY_arms" if skin else part))
		var colours: Array = wanted.get(part, [])
		if not colours.is_empty():
			mesh.set_instance_shader_parameter("tint", colours[0])
			mesh.set_instance_shader_parameter("trim", colours[1])
		mesh.set_instance_shader_parameter("skin", HumanLooks.SKINS[int(_look.skin) % HumanLooks.SKINS.size()])


## Finds the hand places on a gun that was just taken out.
func hold(rig: GunRig) -> void:
	_rig = rig
	if _model == null:
		return
	var data := rig.data
	var gun := _solid(rig)
	_poses = {"right": _grip(_hands[0], gun, data.right_hand, data.right_turn, data.trigger, data.thumb)}
	var left := _hands[1]
	match data.left_pose:
		&"fore":
			_poses.support = _grip(left, gun, data.left_hand, data.left_turn)
		&"cup":
			_poses.support = _cup(left, gun, data)
		_:
			_poses.support = _under(left, gun, data.left_hand, data.left_turn)
	_poses.magazine = _magazine(left, gun, rig)
	# reaching over the gun to pull the charging handle
	_poses.charge = left.curl(left.put(data.charge + Vector3(-0.012, 0.008, 0), Vector3(0.7, -0.35, -0.6), Vector3(-0.15, 1, 0)), 40.0)
	_poses.knob = _hands[0].curl(_hands[0].put(data.charge + Vector3(0.03, 0.0, 0.028), Vector3(-0.55, 0.1, -0.83), Vector3(1, 0.35, 0)), 55.0, 30.0)
	_poses.shell_left = left.curl(left.put(Vector3.ZERO, Vector3(0.7, 0.25, -0.65), Vector3(-0.35, -0.94, 0)), 28.0, 10.0)
	_poses.shell_right = _hands[0].curl(_hands[0].put(Vector3.ZERO, Vector3(-0.7, -0.1, -0.7), Vector3(0.6, 0.8, 0)), 30.0, 12.0)


## Carries a torch, a cup or a rod without any gun: add this node to the camera, setup() it, then hold().
## "" puts the arms away.
func hold_thing(kind: StringName) -> void:
	if _carried:
		_carried.queue_free()
		_carried = null
	_carry_kind = kind
	visible = kind != &""
	if kind != &"":
		_carried = Held.prop(kind, GunRig.VIEW_FOV, GunRig.CLIP_SCALE)
		add_child(_carried)
	set_process(_carried != null)


func _process(_delta: float) -> void:
	var want: Dictionary = Held.KINDS[_carry_kind]
	var hand := _hands[0]
	# a torch points ahead, so its hand hangs from the knuckles; the others stand upright in the fist
	var torch := _carry_kind == &"torch"
	var way := Vector3(-0.2, -0.9, -0.38) if torch else Vector3(-0.55, 0.05, -0.82)
	var out := Vector3(1.0, -0.2, -0.1) if torch else Vector3(0.9, 0.1, -0.35)
	var right := hand.curl(hand.put(Vector3(0.17, -0.17, -0.40), way, out), want.curl, want.thumb)
	_solve(0, right)
	_solve(1, _hands[1].put(Vector3(-0.3, -0.9, 0.1), Vector3(0, 0, -1), Vector3(-1, 0, 0)))
	var thumb := (right.turn * hand.back.cross(hand.along)).normalized()
	_carried.transform = Transform3D(Basis(Quaternion(Vector3.UP, thumb)), _palm(right, hand))


## Call after the gun has moved, every frame.
func pose(delta: float, gun: Gun) -> void:
	if _rig == null or _model == null:
		return
	var space := gun.transform
	transform = space.affine_inverse()
	visible = _rig.visible
	if not visible:
		return
	var right: HandPose = _poses.right
	var left: HandPose = _poses.support
	var shell_hand := -1
	if _rig.parts.has(&"pump"):
		left = left.moved(Vector3(0, 0, _rig.parts[&"pump"].position.z))
	var reload := gun.reload_progress() if gun.reloading else -1.0
	if gun.data.action == &"bolt":
		if gun.reloading:
			right = _bolt_reload(reload)
			shell_hand = 0 if reload > 0.27 and reload < 0.58 and fposmod(reload - 0.27, 0.18) < 0.14 else -1
		elif gun.cycle < 1.0:
			var knob := _knob()
			right = _poses.right.blend(knob, smoothstep(0.0, 0.12, gun.cycle)).blend(_poses.right, smoothstep(0.88, 1.0, gun.cycle))
	elif gun.data.single_shells:
		_loading = move_toward(_loading, float(gun.reloading), delta * 5.0)
		if _loading > 0.0:
			var p := gun.reload_progress()
			left = left.blend(_feed(p), smoothstep(0.0, 1.0, _loading))
			shell_hand = 1 if gun.reloading and p < 0.72 else -1
	elif gun.reloading:
		left = _swap_magazine(reload, gun.reload_empty)
	var over := gun.reloading and gun.data.magazine_exit.y > 0.0
	_over = smoothstep(0.02, 0.17, reload) * (1.0 - smoothstep(0.82, 0.98, reload)) if over else 0.0
	var right_now := right.placed(space)
	var left_now := _throwing(delta, left.placed(space))
	_solve(0, right_now)
	_solve(1, left_now)
	_show_shell(shell_hand, [right_now, left_now], space)
	_show_grenade(left_now)


# --- Places on the gun ---

## All faces of the gun in its own space, to feel for with the fingers.
func _solid(rig: GunRig) -> TriangleMesh:
	var faces := PackedVector3Array()
	for mesh: MeshInstance3D in rig.parts.values():
		var space := mesh.transform
		var above := mesh.get_parent()
		while above != rig:
			space = (above as Node3D).transform * space
			above = above.get_parent()
		faces.append_array(space * mesh.mesh.get_faces())
	var solid := TriangleMesh.new()
	solid.create_from_faces(faces)
	return solid


## Where a line first meets the gun, else its far end.
func _surface(gun: TriangleMesh, from: Vector3, to: Vector3) -> Vector3:
	var hit := gun.intersect_segment(from, to)
	return hit.position if hit else to


## A hand round an upright grip: the pistol grip, or a foregrip for the left hand.
## `rake` x is how far the grip leans, y how far the wrist stands out to the side, z rolls the hand; in degrees.
func _grip(hand: Hand, gun: TriangleMesh, at: Vector3, rake: Vector3, trigger := Vector3.ZERO, thumb := Vector3.ZERO) -> HandPose:
	var side := 1.0 if hand.side == "Right" else -1.0
	var lean := deg_to_rad(rake.x)
	var up := Vector3(0, cos(lean), -sin(lean))
	var front := Vector3(0, -sin(lean), -cos(lean))
	var out := Vector3(side, 0, 0)
	var half := absf(_surface(gun, at + out * 0.08, at).x)
	half = clampf(half, 0.008, 0.028)
	var yaw := deg_to_rad(20.0 + rake.y)
	var way := (front * cos(yaw) - out * sin(yaw)).rotated(out, deg_to_rad(rake.z))
	var pose := hand.put(at + out * (half + 0.001) - front * 0.008, way, out * cos(yaw) + front * sin(yaw))
	var around := hand.wrap(pose, gun, [2, 3, 4] if trigger != Vector3.ZERO else [1, 2, 3, 4])
	if trigger != Vector3.ZERO:
		hand.reach(around, 1, [trigger + out * 0.022 - front * 0.02, trigger + out * 0.012 + front * 0.004, trigger - out * 0.008 + front * 0.006], gun)
		if thumb != Vector3.ZERO:
			return hand.reach(around, 0, [at.lerp(thumb, 0.4) + up * 0.02 + out * 0.012, thumb + out * 0.012, thumb - out * 0.008])
		# the thumb goes behind the grip and lies along its other side
		return hand.reach(around, 0, [at + up * 0.04 - front * 0.02 + out * 0.004, at + up * 0.048 + front * 0.004 - out * (half + 0.012),
				at + up * 0.042 + front * 0.034 - out * (half + 0.012)])
	return hand.reach(around, 0, [at + up * 0.036 - front * 0.02, at + up * 0.048 + front * 0.006 - out * (half + 0.012),
			at + up * 0.044 + front * 0.038 - out * (half + 0.012)])


## The left hand carrying the handguard from below; `turn` rolls the hand round the barrel (z) or swings it (y).
func _under(hand: Hand, gun: TriangleMesh, at: Vector3, turn: Vector3) -> HandPose:
	var bottom := _surface(gun, at + Vector3(0, -0.12, 0), at + Vector3(0, 0.06, 0))
	var spin := Basis.from_euler(turn * PI / 180.0)
	var half := clampf(absf(_surface(gun, bottom + Vector3(-0.1, 0.025, 0), bottom + Vector3(0, 0.025, 0)).x), 0.012, 0.035)
	var pose := hand.put(bottom + Vector3(half - 0.022, 0.001, 0), spin * Vector3(0.74, 0.06, -0.66), spin * Vector3(-0.45, -0.9, 0))
	hand.wrap(pose, gun)
	var low := bottom.y
	return hand.reach(pose, 0, [Vector3(-half - 0.028, low - 0.004, at.z - 0.0), Vector3(-half - 0.016, low + 0.022, at.z - 0.035),
			Vector3(-half - 0.01, low + 0.032, at.z - 0.07)], gun)


## Both hands on a pistol: the left one wraps over the right one.
func _cup(hand: Hand, gun: TriangleMesh, data: GunData) -> HandPose:
	var at := data.right_hand
	var half := clampf(absf(_surface(gun, at + Vector3(-0.08, 0, 0), at).x), 0.008, 0.028)
	var pose := hand.put(at + Vector3(-half - 0.012, -0.024, -0.03), Vector3(0.62, -0.2, -0.76), Vector3(-0.78, -0.3, -0.55))
	hand.curl(pose, 58.0)
	return hand.reach(pose, 0, [Vector3(-half - 0.02, at.y - 0.006, at.z), Vector3(-half - 0.017, at.y + 0.004, at.z - 0.035),
			Vector3(-half - 0.015, at.y + 0.008, at.z - 0.07)])


## The left hand on the magazine as it sits in the gun.
func _magazine(hand: Hand, gun: TriangleMesh, rig: GunRig) -> HandPose:
	var data := rig.data
	if not rig.parts.has(&"mag"):
		var foot := data.right_hand + Vector3(0, -0.075, 0.012)
		return hand.curl(hand.put(foot, Vector3(0.75, 0.05, -0.65), Vector3(-0.2, -1, 0)), 22.0, 15.0)
	var mesh: Mesh = (rig.parts[&"mag"] as MeshInstance3D).mesh
	var box := mesh.get_aabb()
	if data.magazine_exit.y > 0.0:      # on top of the gun
		var top := Vector3(0, box.end.y, box.position.z + 0.07)
		return hand.curl(hand.put(top, Vector3(0.55, -0.12, -0.82), Vector3(0, 1, 0)), 40.0)
	if data.kind == &"pistol":          # it comes out of the grip
		var end := Vector3(0, box.position.y, box.get_center().z)
		return hand.curl(hand.put(end, Vector3(0.78, 0.08, -0.62), Vector3(-0.2, -1, 0)), 26.0, 15.0)
	var height := box.position.y + box.size.y * (0.35 if box.size.y > box.size.z * 0.6 else 0.05)
	var sum := 0.0
	var count := 0
	for point in mesh.get_faces():
		if absf(point.y - height) < 0.025:
			sum += point.z
			count += 1
	var at := Vector3(box.get_center().x, height, sum / count if count else box.get_center().z)
	at = _surface(gun, at + Vector3(-0.1, 0, 0), at)
	var pose := hand.put(at + Vector3(-0.002, 0, 0.012), Vector3(0.42, 0.12, -0.9), Vector3(-1, 0, -0.35))
	hand.wrap(pose, gun)
	return hand.reach(pose, 0, [at + Vector3(-0.012, 0.03, 0.022), at + Vector3(0.004, 0.038, 0.03), at + Vector3(0.028, 0.042, 0.028)], gun)


# --- Moves ---

## Out of the gun, away, a new one in, a slap, and the charging handle when the gun was empty.
func _swap_magazine(t: float, empty: bool) -> HandPose:
	var exit := _rig.data.magazine_exit
	var held: HandPose = _poses.magazine
	if t < 0.18:
		return _poses.support.blend(held, smoothstep(0.02, 0.17, t))
	var away := smoothstep(0.18, 0.36, t) * (1.0 - smoothstep(0.44, 0.63, t))
	var offset := exit * (away + 0.5 * _bump(t, 0.3, 0.5)) - exit.normalized() * 0.018 * _bump(t, 0.63, 0.7)
	held = held.moved(offset)
	if not empty:
		return held.blend(_poses.support, smoothstep(0.68, 0.9, t))
	var charge: HandPose = _poses.charge.moved(Vector3(0, 0, 0.07 * _bump(t, 0.72, 0.84)))
	return held.blend(charge, smoothstep(0.64, 0.73, t)).blend(_poses.support, smoothstep(0.85, 0.98, t))


## One shell: up from the belt into the port; `p` runs from 0 to 1 for each shell.
func _feed(p: float) -> HandPose:
	var port := _rig.data.charge
	var low := port + Vector3(-0.07, -0.15, 0.07)
	var under := port + Vector3(-0.004, -0.028, 0.025)
	var at := low.lerp(under, smoothstep(0.0, 0.5, p)).lerp(port + Vector3(0, -0.006, -0.015), smoothstep(0.5, 0.68, p))
	return _poses.shell_left.moved(at.lerp(low, smoothstep(0.76, 1.0, p)))


func _knob() -> HandPose:
	var knob: HandPose = _poses.knob
	if not _rig.parts.has(&"bolt"):
		return knob
	var bolt: Transform3D = _rig.parts[&"bolt"].transform
	return knob.moved(bolt * _rig.data.charge - _rig.data.charge)


## The right hand opens the bolt, puts two rounds in from above and closes it again.
func _bolt_reload(t: float) -> HandPose:
	var port := _rig.data.ejection + Vector3(0.008, 0.012, 0.02)
	var high: HandPose = _poses.shell_right.moved(port + Vector3(0.07, 0.03, 0.08))
	var fed: HandPose = _poses.shell_right.moved(port)
	var pose: HandPose = _poses.right.blend(_knob(), smoothstep(0.0, 0.08, t))
	pose = pose.blend(high, smoothstep(0.22, 0.3, t))
	pose = pose.blend(fed, smoothstep(0.32, 0.4, t) - smoothstep(0.42, 0.48, t) + smoothstep(0.5, 0.58, t))
	pose = pose.blend(_knob(), smoothstep(0.64, 0.76, t))
	return pose.blend(_poses.right, smoothstep(0.9, 1.0, t))


## The left hand lifts the grenade, throws it and comes back.
func _throwing(delta: float, resting: HandPose) -> HandPose:
	_held = move_toward(_held, float(thrower != null and thrower.holding), delta / 0.22)
	if _held <= 0.0 and _thrown >= THROW_TIME:
		return resting
	var hand := _hands[1]
	var ready := hand.curl(hand.put(Vector3(-0.17, -0.12, -0.38), Vector3(0.35, 0.55, -0.76), Vector3(-0.85, 0.1, -0.5)), 42.0, 30.0)
	if _thrown >= THROW_TIME:
		return resting.blend(ready, smoothstep(0.0, 1.0, _held))
	_thrown += delta
	_held = 0.0
	var far := hand.curl(hand.put(Vector3(-0.03, -0.02, -0.56), Vector3(0.3, 0.1, -0.95), Vector3(-0.5, 0.85, 0)), 6.0, 0.0)
	var low := hand.curl(hand.put(Vector3(-0.2, -0.4, -0.42), Vector3(0.4, -0.5, -0.75), Vector3(-0.4, 0.85, 0.3)), 25.0)
	var pose := ready.blend(far, smoothstep(0.0, 0.16, _thrown))
	return pose.blend(low, smoothstep(0.18, 0.36, _thrown)).blend(resting, smoothstep(0.36, THROW_TIME, _thrown))


func _bump(t: float, from: float, to: float) -> float:
	return sin(PI * clampf(inverse_lerp(from, to, t), 0.0, 1.0))


# --- Things in the hands ---

func _palm(pose: HandPose, hand: Hand) -> Vector3:
	return pose.wrist + pose.turn * (hand.along * 0.072 - hand.back * 0.036)


func _show_shell(which: int, poses: Array, space: Transform3D) -> void:
	if which >= 0 and _shell == null:
		_shell = GunRig.prop("res://gear/shell.glb")
		add_child(_shell)
	if _shell == null:
		return
	_shell.visible = which >= 0
	if which >= 0:
		_shell.transform = Transform3D(space.basis, _palm(poses[which], _hands[which]))


func _show_grenade(left: HandPose) -> void:
	var shown := (thrower != null and thrower.holding and _held > 0.5) or _thrown < 0.12
	if shown and thrower.kind != _grenade_kind:
		if _grenade:
			_grenade.queue_free()
		_grenade_kind = thrower.kind
		_grenade = GunRig.prop(Grenade.model_path(_grenade_kind))
		add_child(_grenade)
	if _grenade:
		_grenade.visible = shown
		_grenade.position = _palm(left, _hands[1])


# --- Body ---

func _build(body: String) -> void:
	if _model:
		_model.free()
	_body = body
	_model = (load("res://characters/models/arms_%s.glb" % body) as PackedScene).instantiate()
	_model.transform = Transform3D(Basis(Vector3.UP, PI) * Basis.from_scale(Vector3.ONE * float(HumanLooks.HEIGHT[body])), Vector3.ZERO)
	add_child(_model)
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	var space := _skeleton.transform
	var above := _skeleton.get_parent()
	while above != self:
		space = (above as Node3D).transform * space
		above = above.get_parent()
	_to_skeleton = space.affine_inverse()
	_rest.clear()
	var places := {}
	for i in _skeleton.get_bone_count():
		var bone := _skeleton.get_bone_name(i)
		_rest[bone] = space * _skeleton.get_bone_global_rest(i)
		places[bone] = _rest[bone].origin
	_hands = [Hand.new(SIDES[0], places), Hand.new(SIDES[1], places)]
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = Layers.RENDER_GUN
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.extra_cull_margin = 3.0


## The people's own materials, drawn like the gun: its view angle and pulled towards the eye.
func _material(name: String, part: String) -> Material:
	var key := name + part + _body
	if not _materials.has(key):
		var material: Material = HumanLooks.material(name, part, _body).duplicate()
		if material is ShaderMaterial:
			material.set_shader_parameter("view_fov", GunRig.VIEW_FOV)
			material.set_shader_parameter("clip_scale", GunRig.CLIP_SCALE)
		else:    # the gloves are plain materials, which have the same two settings built in
			var plain := material as BaseMaterial3D
			plain.use_fov_override = true
			plain.fov_override = GunRig.VIEW_FOV
			plain.use_z_clip_scale = true
			plain.z_clip_scale = GunRig.CLIP_SCALE
		_materials[key] = material
	return _materials[key]


## Bends one arm so that its wrist gets to the hand's place, then sets the fingers.
func _solve(which: int, pose: HandPose) -> void:
	var hand := _hands[which]
	var side: String = SIDES[which]
	var shoulder_rest: Vector3 = _rest[side + "UpperArm"].origin
	var elbow_rest: Vector3 = _rest[side + "LowerArm"].origin
	var wrist := pose.wrist
	var hint := ELBOWS[which].lerp(OVER_ELBOW, _over) if which == 1 else ELBOWS[which]
	var elbow := wrist + (hint - wrist).normalized() * elbow_rest.distance_to(hand.wrist)
	var shoulder := elbow + (SHOULDERS[which] - elbow).normalized() * shoulder_rest.distance_to(elbow_rest)
	var lower_from := (hand.wrist - elbow_rest).normalized()
	var lower_to := (wrist - elbow).normalized()
	var half := _bend(lower_from, lower_to, hand.back, pose.turn * hand.back, 0.45)
	var twist := _bend(lower_from, lower_to, hand.back, pose.turn * hand.back, 0.85)
	var upper := _bend((elbow_rest - shoulder_rest).normalized(), (elbow - shoulder).normalized(), hand.back, half * hand.back, 0.5)
	_place(side + "UpperArm", upper, shoulder)
	_place(side + "LowerArm", half, elbow)
	_place(side + "LowerArmTwist", twist, elbow + twist * (_rest[side + "LowerArmTwist"].origin - elbow_rest))
	_place(side + "Hand", pose.turn, wrist)
	for finger in 5:
		var turn := pose.turn
		var at := wrist + pose.turn * (hand.joints[finger * 3] - hand.wrist)
		for i in 3:
			var bone := finger * 3 + i
			if i > 0:
				at += turn * (hand.joints[bone] - hand.joints[bone - 1])
			turn = pose.turn * pose.fingers[bone]
			_place(hand.bones[bone], turn, at)


## The turn that takes a limb from `from` to `to`, rolled `share` of the way so its back follows the hand.
func _bend(from: Vector3, to: Vector3, back_from: Vector3, back_to: Vector3, share: float) -> Basis:
	var swing := Quaternion(from, to)
	var rolled := _along(to, back_to) * _along(from, back_from).transposed()
	return Basis(swing.slerp(rolled.get_rotation_quaternion(), share))


func _along(way: Vector3, back: Vector3) -> Basis:
	var y := (back - way * back.dot(way)).normalized()
	return Basis(way, y, way.cross(y))


func _place(bone: String, turn: Basis, at: Vector3) -> void:
	var rest: Transform3D = _rest[bone]
	_skeleton.set_bone_global_pose(_skeleton.find_bone(bone), _to_skeleton * Transform3D(turn * rest.basis, at))
