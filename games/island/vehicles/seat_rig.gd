class_name SeatRig
extends SkeletonModifier3D
## Puts a person's hips on a seat and reaches with hands and feet for the places the seat names.

const CHAIR_HIPS := Vector2(0.63, -0.43)   # the seated clip: hips height and place, per metre of standing hips
const LIMBS := {"LeftHand": ["LeftUpperArm", "LeftLowerArm"], "RightHand": ["RightUpperArm", "RightLowerArm"],
		"LeftFoot": ["LeftUpperLeg", "LeftLowerLeg"], "RightFoot": ["RightUpperLeg", "RightLowerLeg"]}

var seat: Node3D
var targets := {}                          # limb end -> Transform3D in the seat's space; only the place is used
var lean := 0.0                            # radians the back bends forward, as on a cycle

var _standing := Vector3.ZERO              # where this body's hips are when it stands
var _bones := {}                           # bone name -> index


## `hips` is where the hips belong, in the seat's space. `wheel` is true for the driving clip.
static func place(human: Human, on: Node3D, hips: Vector3, wheel: bool, size := 1.0, reach := {}, bend := 0.0) -> void:
	var kept: Variant = human.get_meta(&"seat_rig", null)   # freed with the body it was made for
	if not is_instance_valid(kept):
		kept = _fit(human)
		if kept == null:
			return
		human.set_meta(&"seat_rig", kept)
	var rig: SeatRig = kept
	var standing := rig._standing
	var model := standing if wheel else Vector3(0, CHAIR_HIPS.x, CHAIR_HIPS.y) * standing.y
	var frame := on.get_global_transform_interpolated()
	human.global_transform = frame * Transform3D(Basis.from_scale(Vector3.ONE * size), hips - model * size)
	rig.seat = on
	rig.targets = reach
	rig.lean = bend


static func _fit(human: Human) -> SeatRig:
	var skeletons := human.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return null
	var skeleton: Skeleton3D = skeletons[0]
	var rig := SeatRig.new()
	rig.name = "SeatRig"
	rig._standing = human.to_local(skeleton.to_global(skeleton.get_bone_global_rest(skeleton.find_bone("Hips")).origin))
	for end: String in LIMBS:
		for bone: String in [end, LIMBS[end][0]]:
			rig._bones[bone] = skeleton.find_bone(bone)
	rig._bones["Spine"] = skeleton.find_bone("Spine")
	skeleton.add_child(rig)
	return rig


static func release(human: Human) -> void:
	for rig: Node in human.find_children("SeatRig", "SkeletonModifier3D", true, false):
		rig.free()


func _process_modification_with_delta(_delta: float) -> void:
	if not is_instance_valid(seat):
		return
	var skeleton := get_skeleton()
	if lean != 0.0:
		var spine: int = _bones["Spine"]
		var pose := skeleton.get_bone_global_pose(spine)
		pose.basis = Basis(Vector3.RIGHT, lean) * pose.basis
		skeleton.set_bone_global_pose(spine, pose)
	var to_skeleton := skeleton.global_transform.affine_inverse() * seat.get_global_transform_interpolated()
	for end: String in targets:
		var bones: Array = LIMBS[end]
		var side := 1.0 if end.begins_with("Left") else -1.0
		var root := skeleton.get_bone_global_pose(_bones[bones[0]]).origin
		var bend := Vector3(side * 0.6, -0.5, -0.4) if end.ends_with("Hand") else Vector3(side * 0.15, 0.4, 1.0)
		var goal := skeleton.get_bone_global_pose(_bones[end])
		goal.origin = to_skeleton * (targets[end] as Transform3D).origin
		if end.ends_with("Hand") and targets.has("LeftHand") and targets.has("RightHand"):
			_grip(skeleton, end, goal, to_skeleton, root + bend)
		else:
			DriverPose.solve_limb(skeleton, bones[0], bones[1], end, goal, root + bend)


## Closes a hand round the bar or oar that runs from one hand's place to the other's.
func _grip(skeleton: Skeleton3D, end: String, goal: Transform3D, to_skeleton: Transform3D, pole: Vector3) -> void:
	var across := to_skeleton.basis * ((targets.LeftHand as Transform3D).origin - (targets.RightHand as Transform3D).origin)
	var way := Vector3(0, -0.35, 0.94).slide(across.normalized()).normalized()
	var out := Vector3.UP.slide(across.normalized()).slide(way).normalized()
	var side := end.trim_suffix("Hand")
	var grip := Held.shape(skeleton, side, way, out)
	goal.basis = grip.turn * skeleton.get_bone_global_rest(_bones[end]).basis
	goal.origin += grip.wrist
	DriverPose.solve_limb(skeleton, LIMBS[end][0], LIMBS[end][1], end, goal, pole)
	Held.close(skeleton, side, grip)
