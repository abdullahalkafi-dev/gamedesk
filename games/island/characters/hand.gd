class_name Hand
extends RefCounted
## One hand of the first-person arms: its bones at rest, and poses that put it on a place of a gun and
## close the fingers until they touch it. Every place is in the gun's own space.

const PADS := 0.0085     # half the thickness of a finger
const STEP := 4.0        # degrees the fingers close at a time
const OPEN := -10.0      # degrees behind the rest pose where closing starts
const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Little"]
const MOST := [85.0, 100.0, 65.0]
const SHARE := [1.0, 1.15, 0.8]

var side := "Right"
var wrist := Vector3.ZERO             # rest, in the arms' space
var bones: Array[String] = []         # fifteen finger bones, parents first
var joints: Array[Vector3] = []       # their rest places
var tips: Array[Vector3] = []         # rest end of each finger
var along := Vector3.ZERO             # rest: wrist to knuckles
var back := Vector3.ZERO              # rest: out of the back of the hand


## `places` are the rest places of the bones by name.
func _init(which: String, places: Dictionary) -> void:
	side = which
	wrist = places[side + "Hand"]
	for finger: String in FINGERS:
		var names := ["Metacarpal", "Proximal", "Distal"] if finger == "Thumb" else ["Proximal", "Intermediate", "Distal"]
		for part: String in names:
			bones.append(side + finger + part)
			joints.append(places[bones.back()])
		tips.append(joints.back() + (joints.back() - joints[joints.size() - 2]) * 0.9)
	along = (places[side + "MiddleProximal"] - wrist).normalized()
	var across: Vector3 = places[side + "IndexProximal"] - places[side + "LittleProximal"]
	back = along.cross(across).normalized() * (1.0 if side == "Right" else -1.0)


## The hand with its palm on `palm`, fingers pointing along `way` and the back of the hand towards `out`.
func put(palm: Vector3, way: Vector3, out: Vector3) -> HandPose:
	var turn := _frame(way, out) * _frame(along, back).transposed()
	var rest_palm := along * 0.056 - back * 0.019
	return HandPose.new(palm - turn * rest_palm, turn)


## Bends the fingers by fixed degrees, for hands that hold nothing of the gun.
func curl(pose: HandPose, degrees: float, thumb := 20.0, fingers := [1, 2, 3, 4]) -> HandPose:
	for f: int in fingers:
		var total := Basis.IDENTITY
		for i in 3:
			total = total * Basis(_axis(f, i), deg_to_rad(degrees * SHARE[i]))
			pose.fingers[f * 3 + i] = total
	var bent := Basis.IDENTITY
	for i in 3:
		bent = bent * Basis(_axis(0, i), deg_to_rad(thumb * (0.4 if i == 0 else 1.0)))
		pose.fingers[i] = bent
	return pose


## Closes fingers round the gun: each joint turns until the finger beyond it touches.
func wrap(pose: HandPose, gun: TriangleMesh, fingers := [1, 2, 3, 4]) -> HandPose:
	for f: int in fingers:
		var bends := [OPEN, OPEN, OPEN]
		var free := 0                      # the joints before this one have touched and stay
		while free < 3:
			var next := bends.duplicate()
			var moved := false
			for i in range(free, 3):
				next[i] = minf(bends[i] + STEP * SHARE[i], MOST[i])
				moved = moved or next[i] > bends[i]
			if not moved:
				break
			var before := _chain(pose, f, bends)
			var after := _chain(pose, f, next)
			var hit := -1
			for i in range(free, 3):
				if _touches(gun, before, after, i):
					hit = i
			if hit >= 0:
				free = hit + 1
				continue
			bends = next
		_set_chain(pose, f, bends)
	return pose


## Points every bone of one finger at the next of `targets`, stopping short where it would enter the gun.
func reach(pose: HandPose, finger: int, targets: Array[Vector3], gun: TriangleMesh = null) -> HandPose:
	var total := Basis.IDENTITY
	var at := pose.wrist + pose.turn * (joints[finger * 3] - wrist)
	for i in 3:
		var rest := _rest_bone(finger, i)
		var now := (pose.turn * total * rest).normalized()
		var wanted := (targets[i] - at).normalized()
		if now.cross(wanted).length() > 0.001:
			var full := Quaternion(now, wanted)
			var share := 1.0
			while gun and share > 0.0:
				var end := at + Basis(Quaternion.IDENTITY.slerp(full, share)) * (now * rest.length())
				if gun.intersect_segment(at.lerp(end, 0.35), end).is_empty():
					break
				share -= 0.15
			var turned := Basis(Quaternion.IDENTITY.slerp(full, maxf(share, 0.0)))
			total = pose.turn.transposed() * turned * pose.turn * total
		pose.fingers[finger * 3 + i] = total
		at += pose.turn * total * rest
	return pose


func _frame(way: Vector3, out: Vector3) -> Basis:
	var x := way.normalized()
	var y := (out - x * out.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


func _rest_bone(finger: int, i: int) -> Vector3:
	var end := tips[finger] if i == 2 else joints[finger * 3 + i + 1]
	return end - joints[finger * 3 + i]


## The turn axis that bends a joint towards the palm.
func _axis(finger: int, i: int) -> Vector3:
	return _rest_bone(finger, i).cross(-back).normalized()


## The joints of one finger in gun space, pushed to the palm side by half its thickness.
func _chain(pose: HandPose, finger: int, bends: Array) -> Array[Vector3]:
	var total := Basis.IDENTITY
	var at := pose.wrist + pose.turn * (joints[finger * 3] - wrist)
	var out: Array[Vector3] = []
	for i in 3:
		total = total * Basis(_axis(finger, i), deg_to_rad(bends[i]))
		var bone := pose.turn * total * _rest_bone(finger, i)
		var pad := pose.turn * total * -back * PADS
		out.append(at + pad)
		at += bone
		out.append(at + pad)
	return out


## Whether the bone i, or one beyond it, meets the gun on its way from `before` to `after`.
func _touches(gun: TriangleMesh, before: Array[Vector3], after: Array[Vector3], i: int) -> bool:
	for k in range(i, 3):
		var a := after[k * 2]
		var b := after[k * 2 + 1]
		var middle := a.lerp(b, 0.5)
		if not gun.intersect_segment(before[k * 2 + 1], b).is_empty() or not gun.intersect_segment(before[k * 2].lerp(before[k * 2 + 1], 0.5), middle).is_empty():
			return true
		if (k > 0 and not gun.intersect_segment(a, b).is_empty()) or not gun.intersect_segment(middle, b).is_empty():
			return true
	return false


func _set_chain(pose: HandPose, finger: int, bends: Array) -> void:
	var total := Basis.IDENTITY
	for i in 3:
		total = total * Basis(_axis(finger, i), deg_to_rad(bends[i]))
		pose.fingers[finger * 3 + i] = total
