class_name Limb
extends RefCounted
## A two-bone reach for an arm or a leg.


static func solve(skeleton: Skeleton3D, upper: String, lower: String, end: String, goal: Transform3D, pole: Vector3) -> void:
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
