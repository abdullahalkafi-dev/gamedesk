class_name Driver
extends Node3D
## A person at the wheel of any vehicle. The clip gives the sitting pose, breathing and blinking.
## Arms and legs are then solved live, so the hands follow the steering wheel and the feet the pedals.
## What a vehicle must tell (entry "driver" in vehicles.gd): hips, scale, rim radius, upright, feet.

const MODEL := "res://assets/characters/human_01.glb"
# the clips were made for this wheel; hand poses are taken from there
const CLIP_WHEEL := Transform3D(Basis(Quaternion(0, 0.809017, -0.587785, 0)), Vector3(0.315, 0.745, 0.12))
const CLIP_HIPS := Vector3(0.315, 0.553, -0.155)
const CLIP_SCALE := 0.80
const CLIP_RIM := 0.155
const OUTFITS := [["Racing suit", ["OPTION_racing_suit", "OPTION_gloves", "HAIR_short"]],
	["Racing suit and helmet", ["OPTION_racing_suit", "OPTION_gloves", "OPTION_helmet"]],
	["T-shirt and trousers", ["OUTFIT_shirt", "OUTFIT_trousers", "BODY_arms", "HAIR_short"]]]
const HIPS_REST := Vector3(0, 0.96, -0.005)
const LOWEST := 38.0                     # degrees a hand may go down before it touches the lap; the rim slides on
const HIGHEST := 66.0

var car: Car
var skeleton: Skeleton3D
var outfit := 0                          # an entry of OUTFITS
var inside := false                      # the camera sits in the driver's head
var wheel_frame: Transform3D             # steering wheel, in the skeleton's space
var grip_spot := {}                      # where the rim lies in each hand, in hand space
var solved := {}                         # hands and toes as drawn; the skeleton itself only shows the clip
var _hand := {}                          # hand poses in the wheel's space
var _pedal := {}
var _foot := {}
var _parts := {}
var _last_v := Vector3.ZERO
var _pull := Vector2.ZERO                # smoothed sideways and forward push, m/s2
var _eye := Vector3.ZERO
var _gas := 0.0
var _stop := 0.0


class Solve extends SkeletonModifier3D:
	var driver: Driver
	func _process_modification_with_delta(_delta: float) -> void:
		driver.pose()


func _ready() -> void:
	var seat: Dictionary = car.spec.driver
	scale = Vector3.ONE * seat.scale
	position = seat.hips - HIPS_REST * seat.scale
	var model: Node3D = load(MODEL).instantiate()
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.layers = Car.CAR_LAYER
		_parts[String(m.name)] = m
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	player.play("turn_wheel")                       # its first moment holds the wheel straight
	player.seek(0.0, true)
	var clip_wheel := (Transform3D(Basis.from_scale(Vector3.ONE * CLIP_SCALE), CLIP_HIPS - HIPS_REST * CLIP_SCALE).affine_inverse() * CLIP_WHEEL).orthonormalized()
	var axis: Node3D = car.model.find_child("CABIN_steering_axis", true, false)
	wheel_frame = (_inside_skeleton(axis)).orthonormalized()
	for side: String in ["Left", "Right"]:
		var a := deg_to_rad(12.0 if side == "Left" else 168.0)
		var out := Vector3(-cos(a), 0, -sin(a))
		var pose_: Transform3D = clip_wheel.affine_inverse() * skeleton.get_bone_global_pose(skeleton.find_bone(side + "Hand"))
		grip_spot[side] = pose_.affine_inverse() * (out * CLIP_RIM / CLIP_SCALE)
		pose_.origin += out * (seat.rim / seat.scale - CLIP_RIM / CLIP_SCALE)
		_hand[side] = pose_
		_foot[side] = skeleton.get_bone_global_pose(skeleton.find_bone(side + "Foot"))
		if seat.feet.size() > 0:
			var node: Node3D = car.model.find_child(seat.feet[0 if side == "Left" else 1], true, false)
			_pedal[side] = _inside_skeleton(node).origin
	player.get_animation("sit_drive").loop_mode = Animation.LOOP_LINEAR
	player.play("sit_drive")
	player.seek(0.0, true)
	pose()
	_eye = (skeleton.get_bone_global_pose(skeleton.find_bone("LeftEye")).origin + skeleton.get_bone_global_pose(skeleton.find_bone("RightEye")).origin) / 2.0
	_eye = global_transform.affine_inverse() * skeleton.global_transform * _eye
	var solve := Solve.new()
	solve.driver = self
	skeleton.add_child(solve)
	set_outfit(outfit)


func _inside_skeleton(node: Node3D) -> Transform3D:
	return skeleton.global_transform.affine_inverse() * node.global_transform


func set_outfit(i: int) -> void:
	outfit = i % OUTFITS.size()
	_show()


func set_inside(on: bool) -> void:
	if inside != on:
		inside = on
		_show()


func _show() -> void:
	for n: String in _parts:
		var head := n in ["BODY_head", "HAIR_short", "OPTION_helmet"]
		_parts[n].visible = (n in OUTFITS[outfit][1] or n in ["BODY_head", "OUTFIT_shoes"]) and not (head and inside)


func eye() -> Vector3:
	## Between the eyes, in the vehicle's space, without the small head movements.
	return transform * _eye


func _physics_process(delta: float) -> void:
	var a := (car.linear_velocity - _last_v) / delta
	_last_v = car.linear_velocity
	if a.length() > 60.0:                               # put back on the track
		return
	var k := 1.0 - exp(-delta * 5.0)
	_pull = _pull.lerp(Vector2(a.dot(car.global_basis.x), a.dot(car.global_basis.z)).limit_length(12.0), k)
	var forward := car.speed >= -0.5
	_gas = move_toward(_gas, clampf(car.throttle if forward else -car.throttle, 0, 1), delta * 6.0)
	_stop = move_toward(_stop, clampf(-car.throttle if forward else car.throttle, 0, 1), delta * 6.0)


func hand_angle(side: String) -> float:
	## How far a hand goes round with the wheel; beyond that the rim slides through it.
	var turn := rad_to_deg(car.steering * car.spec.wheel_turn)
	var down := turn > 0.0 if side == "Left" else turn < 0.0
	var most := LOWEST if down else HIGHEST
	var soft := most * 0.6
	var a := absf(turn)
	if a > soft:
		a = soft + (most - soft) * (1.0 - exp(-(a - soft) / (most - soft)))
	return deg_to_rad(a * signf(turn))


func pose() -> void:
	var turn := clampf(rad_to_deg(car.steering * car.spec.wheel_turn), -70, 70)
	# the body: sits as the seat asks, twists with the wheel, sways and nods with the push of the car
	_turn("Hips", Vector3.RIGHT, car.spec.driver.upright)
	_turn("Spine", Vector3.BACK, _pull.x * 0.12)
	_turn("UpperChest", Vector3.UP, turn * 0.10)
	_turn("UpperChest", Vector3.RIGHT, -_pull.y * 0.10)
	_turn("Neck", Vector3.RIGHT, -car.spec.driver.upright * 0.8 - _pull.y * 0.35)
	_turn("Head", Vector3.UP, turn * 0.16)               # looks into the bend
	_turn("Head", Vector3.BACK, _pull.x * 0.45)
	for side: String in ["Left", "Right"]:
		var s := 1.0 if side == "Left" else -1.0
		var hand: Transform3D = wheel_frame * Transform3D(Basis(Vector3.UP, hand_angle(side)), Vector3.ZERO) * _hand[side]
		_stretch_shoulder(side, hand.origin)
		_limb(side + "UpperArm", side + "LowerArm", side + "Hand", hand, hand.origin + Vector3(s * 0.42, -0.55, -0.42))
		_share_twist(side)
		var press := _gas if side == "Right" else 0.0
		if side == "Right" and _stop > _gas:
			press = _stop
		var foot: Transform3D = _foot[side]
		foot.basis = Basis(Vector3.RIGHT, deg_to_rad(9.0 * press)) * foot.basis
		if _pedal.has(side):                            # the ball of the foot rests on the pedal
			foot.origin = _pedal[side] + Vector3(0, 0.03, -0.05 + 0.03 * press) - foot.basis.y * 0.143
		_limb(side + "UpperLeg", side + "LowerLeg", side + "Foot", foot, Vector3(s * 0.75, 1.9, 0.45))
		for end: String in ["Hand", "Toes"]:
			solved[side + end] = skeleton.get_bone_global_pose(skeleton.find_bone(side + end))
		solved[side + "Wanted"] = foot.origin + foot.basis.y * 0.143


func _turn(bone: String, axis: Vector3, degrees: float) -> void:
	## Turns a bone and all that hangs on it about a direction of the body.
	var i := skeleton.find_bone(bone)
	var p := skeleton.get_bone_global_pose(i)
	p.basis = Basis(axis, deg_to_rad(degrees)) * p.basis
	skeleton.set_bone_global_pose(i, p)


func _limb(upper: String, lower: String, end: String, goal: Transform3D, pole: Vector3) -> void:
	## Bends an arm or leg so that its end reaches the goal, with the elbow or knee towards the pole.
	var iu := skeleton.find_bone(upper)
	var il := skeleton.find_bone(lower)
	var ie := skeleton.find_bone(end)
	var u := skeleton.get_bone_global_pose(iu)
	var l := skeleton.get_bone_global_pose(il)
	var e := skeleton.get_bone_global_pose(ie)
	var a := u.origin.distance_to(l.origin)
	var b := l.origin.distance_to(e.origin)
	var reach := goal.origin - u.origin
	var d := clampf(reach.length(), absf(a - b) + 0.001, (a + b) * 0.9995)
	var along := reach.normalized()
	var side := (pole - u.origin).slide(along).normalized()
	var c := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1, 1)
	var joint := u.origin + along * a * c + side * a * sqrt(1.0 - c * c)
	var tip := u.origin + along * d
	u.basis = Basis(Quaternion((l.origin - u.origin).normalized(), (joint - u.origin).normalized())) * u.basis
	skeleton.set_bone_global_pose(iu, u)
	l = skeleton.get_bone_global_pose(il)
	e = skeleton.get_bone_global_pose(ie)
	l.basis = Basis(Quaternion((e.origin - l.origin).normalized(), (tip - joint).normalized())) * l.basis
	skeleton.set_bone_global_pose(il, l)
	skeleton.set_bone_global_pose(ie, Transform3D(goal.basis, tip))


func _stretch_shoulder(side: String, goal: Vector3) -> void:
	## When the arm is too short, the shoulder comes forward, up to 32 degrees.
	var i := skeleton.find_bone(side + "Shoulder")
	var p := skeleton.get_bone_global_pose(i)
	var tip := skeleton.get_bone_global_pose(skeleton.find_bone(side + "UpperArm")).origin - p.origin
	var arm := skeleton.get_bone_rest(skeleton.find_bone(side + "LowerArm")).origin.length() + skeleton.get_bone_rest(skeleton.find_bone(side + "Hand")).origin.length()
	var full := tip.angle_to(goal - p.origin)
	if full < 0.01:
		return
	var axis := tip.cross(goal - p.origin).normalized()
	var turn := 0.0
	while turn < minf(full, deg_to_rad(32.0)) and (p.origin + tip.rotated(axis, turn)).distance_to(goal) > arm * 0.985:
		turn += deg_to_rad(1.0)
	p.basis = Basis(axis, turn) * p.basis
	skeleton.set_bone_global_pose(i, p)


func _share_twist(side: String) -> void:
	## Half of the hand's roll goes into the forearm, so the wrist does not wring.
	var ih := skeleton.find_bone(side + "Hand")
	var it := skeleton.find_bone(side + "LowerArmTwist")
	var q := skeleton.get_bone_rest(ih).basis.get_rotation_quaternion().inverse() * skeleton.get_bone_pose_rotation(ih)
	var roll := wrapf(2.0 * atan2(q.y, q.w), -PI, PI)
	skeleton.set_bone_pose_rotation(it, skeleton.get_bone_rest(it).basis.get_rotation_quaternion() * Quaternion(Vector3.UP, roll * 0.5))
