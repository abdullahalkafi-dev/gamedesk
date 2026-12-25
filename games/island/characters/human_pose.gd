extends SkeletonModifier3D
## Bends the animated skeleton after the clips: aiming up and down, turning head and eyes towards a point.

const HEAD_YAW := 1.2
const HEAD_PITCH := 0.6
const EYE_YAW := 0.35
const EYE_PITCH := 0.25
const SPINE := ["Spine", "Chest", "UpperChest"]

var aim := 0.0
var looking := false
var target := Vector3.ZERO
var eye_jitter := Vector2.ZERO
var _head := Vector2.ZERO


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if absf(aim) > 0.001:
		for bone: String in SPINE:
			_turn(skeleton, bone, Basis(Vector3.RIGHT, -aim / SPINE.size()))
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
	if _head.length_squared() > 0.00001:
		_turn(skeleton, "Neck", _rotation(_head * 0.4))
		_turn(skeleton, "Head", _rotation(_head * 0.6))
	var eyes := (want - _head + rest + eye_jitter).clamp(Vector2(-EYE_YAW, -EYE_PITCH), Vector2(EYE_YAW, EYE_PITCH))
	_turn(skeleton, "LeftEye", _rotation(eyes))
	_turn(skeleton, "RightEye", _rotation(eyes))


func _rotation(angles: Vector2) -> Basis:
	return Basis(Vector3.UP, angles.x) * Basis(Vector3.RIGHT, -angles.y)


func _turn(skeleton: Skeleton3D, bone: String, by: Basis) -> void:
	var i := skeleton.find_bone(bone)
	var pose := skeleton.get_bone_global_pose(i)
	pose.basis = by * pose.basis
	skeleton.set_bone_global_pose(i, pose)
