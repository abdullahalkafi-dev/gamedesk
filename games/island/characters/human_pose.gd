extends SkeletonModifier3D
## Bends the animated skeleton after the clips: aiming up and down, turning head and eyes towards a point,
## the hands onto a held gun and the cheek to its stock.

const HEAD_YAW := 1.2
const HEAD_PITCH := 0.6
const EYE_YAW := 0.35
const EYE_PITCH := 0.25
const SPINE := ["Spine", "Chest", "UpperChest"]
## How far the aiming clip's right hand is moved down and out, so a stock lies on the shoulder and not in the face.
const SHOULDERED := Vector3(-0.055, -0.095, 0.0)

var aim := 0.0
var looking := false
var target := Vector3.ZERO
var eye_jitter := Vector2.ZERO
## Where the left wrist holds the gun, in the right hand's space, and how much it is pulled there.
var support := Vector3.ZERO
var support_weight := 0.0
## How far a long gun is held to the shoulder, 0 to 1.
var shouldered := 0.0
var _head := Vector2.ZERO


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if absf(aim) > 0.001:
		for bone: String in SPINE:
			_turn(skeleton, bone, Basis(Vector3.RIGHT, -aim / SPINE.size()))
	if shouldered > 0.01:
		var wrist := skeleton.get_bone_global_pose(skeleton.find_bone("RightHand")).origin
		_reach(skeleton, "Right", wrist + Basis(Vector3.RIGHT, -aim) * SHOULDERED, shouldered)
	if support_weight > 0.01 and support != Vector3.ZERO:
		_reach(skeleton, "Left", skeleton.get_bone_global_pose(skeleton.find_bone("RightHand")) * support, support_weight)
	var want := Vector2.ZERO
	var rest := Vector2.ZERO
	if looking:
		var head := skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin + Vector3(0, 0.06, 0)
		var to := skeleton.global_transform.affine_inverse() * target - head
		var angles := Vector2(atan2(to.x, to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		if absf(angles.x) < 2.2:
			want = angles.clamp(Vector2(-HEAD_YAW, -HEAD_PITCH), Vector2(HEAD_YAW, HEAD_PITCH))
			rest = angles - want
	_head = _head.lerp(want, 1.0 - exp(-6.0 * delta))
	if shouldered > 0.01:
		_turn(skeleton, "Head", Basis(Vector3.BACK, 0.2 * shouldered) * Basis(Vector3.RIGHT, 0.07 * shouldered))
	if _head.length_squared() > 0.00001:
		_turn(skeleton, "Neck", _rotation(_head * 0.4))
		_turn(skeleton, "Head", _rotation(_head * 0.6))
	var eyes := (want - _head + rest + eye_jitter).clamp(Vector2(-EYE_YAW, -EYE_PITCH), Vector2(EYE_YAW, EYE_PITCH))
	_turn(skeleton, "LeftEye", _rotation(eyes))
	_turn(skeleton, "RightEye", _rotation(eyes))


## Bends an elbow and swings the arm so the wrist goes to `target`; the hand keeps its turn.
func _reach(skeleton: Skeleton3D, side: String, target: Vector3, weight: float) -> void:
	var shoulder := skeleton.get_bone_global_pose(skeleton.find_bone(side + "UpperArm")).origin
	var elbow := skeleton.get_bone_global_pose(skeleton.find_bone(side + "LowerArm")).origin
	var hand := skeleton.find_bone(side + "Hand")
	var wrist := skeleton.get_bone_global_pose(hand)
	var goal := wrist.origin.lerp(target, weight)
	var upper := shoulder.distance_to(elbow)
	var lower := elbow.distance_to(wrist.origin)
	var far := clampf(shoulder.distance_to(goal), absf(upper - lower) + 0.001, upper + lower - 0.001)
	var hinge := (shoulder - elbow).cross(wrist.origin - elbow).normalized()
	if hinge.is_zero_approx():
		return
	var wanted := acos(clampf((upper * upper + lower * lower - far * far) / (2.0 * upper * lower), -1.0, 1.0))
	_turn(skeleton, side + "LowerArm", Basis(hinge, wanted - (shoulder - elbow).angle_to(wrist.origin - elbow)))
	var now := skeleton.get_bone_global_pose(hand).origin
	_turn(skeleton, side + "UpperArm", Basis(Quaternion((now - shoulder).normalized(), (goal - shoulder).normalized())))
	var moved := skeleton.get_bone_global_pose(hand)
	moved.basis = wrist.basis
	skeleton.set_bone_global_pose(hand, moved)


func _rotation(angles: Vector2) -> Basis:
	return Basis(Vector3.UP, angles.x) * Basis(Vector3.RIGHT, -angles.y)


func _turn(skeleton: Skeleton3D, bone: String, by: Basis) -> void:
	var i := skeleton.find_bone(bone)
	var pose := skeleton.get_bone_global_pose(i)
	pose.basis = by * pose.basis
	skeleton.set_bone_global_pose(i, pose)
