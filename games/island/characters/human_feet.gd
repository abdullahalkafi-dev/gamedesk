extends SkeletonModifier3D
## Keeps the feet on the ground: on slopes and stairs, left where they are while standing and turning, moved with
## small steps when the body has turned or slid too far from them, and a slow shift of weight from leg to leg.

const SIDES := ["Left", "Right"]
const STEP_TIME := 0.24
const STEP_LIFT := 0.07
const TOO_FAR := 0.17
const TOO_TURNED := 0.6
## The most the ground under a foot may be above or below the person's origin.
const MOST := 0.35
const SHIFT := 0.028
## The lowest an ankle of a standing person gets.
const ANKLE := 0.082

## On the ground at all, and near enough to be worth it.
var grounded := false
## Not walking, so the feet stay where they are.
var standing := false
## Sitting down: the feet only may not sink into the floor on the way.
var seated := false

var _planted: Array[Transform3D] = []
var _weight := 0.0
var _ground := [0.0, 0.0]
var _feet: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _query := PhysicsRayQueryParameters3D.new()
var _stepping := -1
var _step := 0.0
var _from := Transform3D.IDENTITY
var _shift := 0.0
var _shift_to := 0.0
var _shift_in := 3.0


func _process_modification_with_delta(delta: float) -> void:
	if not grounded:
		_planted.clear()
		_weight = 0.0
		_ground.fill(0.0)
		return
	var skeleton := get_skeleton()
	var world := skeleton.global_transform
	var share := 1.0 - exp(-12.0 * delta)
	for i in 2:
		_feet[i] = world * skeleton.get_bone_global_pose(skeleton.find_bone(SIDES[i] + "Foot"))
		_ground[i] = lerpf(_ground[i], 0.0 if seated else _height(_feet[i].origin, world.origin.y), share)
	_plant(delta, _feet)
	var shift := 0.0 if seated else _sway(delta)
	var drop := minf(minf(_ground[0], _ground[1]), 0.0) - absf(shift) * 0.35
	var hips := skeleton.find_bone("Hips")
	var pose := skeleton.get_bone_global_pose(hips)
	pose.origin += world.basis.inverse() * (Vector3.UP * drop + world.basis.x.normalized() * shift)
	skeleton.set_bone_global_pose(hips, pose)
	for i in 2:
		var goal := _feet[i]
		if _weight > 0.0:
			goal = goal.interpolate_with(_planted[i], _weight)
		goal.origin.y = _feet[i].origin.y + _ground[i] + (sin(PI * _step) * STEP_LIFT if i == _stepping else 0.0)
		goal.origin.y = maxf(goal.origin.y, world.origin.y + _ground[i] + ANKLE * world.basis.y.length())
		var side: String = SIDES[i]
		var knee := skeleton.get_bone_global_pose(skeleton.find_bone(side + "LowerLeg")).origin
		Limb.solve(skeleton, side + "UpperLeg", side + "LowerLeg", side + "Foot", world.affine_inverse() * goal, knee + Vector3(0, 0, 0.6))


func _plant(delta: float, feet: Array[Transform3D]) -> void:
	_weight = move_toward(_weight, float(standing), delta * 5.0)
	if _weight <= 0.0:
		_planted.clear()
		_stepping = -1
		return
	if _planted.is_empty():
		_planted.assign(feet)
	if _stepping >= 0:
		_step = minf(_step + delta / STEP_TIME, 1.0)
		_planted[_stepping] = _from.interpolate_with(feet[_stepping], smoothstep(0.0, 1.0, _step))
		if _step >= 1.0:
			_stepping = -1
		return
	var worst := 1.0
	for i in 2:
		var off := _planted[i].origin - feet[i].origin
		var turned := _planted[i].basis.get_rotation_quaternion().angle_to(feet[i].basis.get_rotation_quaternion())
		var error := maxf(Vector2(off.x, off.z).length() / TOO_FAR, turned / TOO_TURNED)
		if error > worst:
			worst = error
			_stepping = i
	if _stepping >= 0:
		_step = 0.0
		_from = _planted[_stepping]


## How far the ground under a foot is from where the person stands.
func _height(foot: Vector3, stands: float) -> float:
	var from := Vector3(foot.x, stands + 0.5, foot.z)
	_query.from = from
	_query.to = from + Vector3.DOWN * (0.5 + MOST)
	_query.collision_mask = Layers.WORLD
	var hit := get_skeleton().get_world_3d().direct_space_state.intersect_ray(_query)
	return clampf(float(hit.position.y) - stands, -MOST, MOST) if hit else 0.0


## The weight goes over to one leg, stays a while and comes back.
func _sway(delta: float) -> float:
	_shift_in -= delta
	if _shift_in <= 0.0:
		_shift_in = randf_range(3.0, 8.0)
		_shift_to = [-SHIFT, 0.0, SHIFT][randi() % 3]
	_shift = lerpf(_shift, _shift_to if standing else 0.0, 1.0 - exp(-2.0 * delta))
	return _shift
