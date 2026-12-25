class_name TeaCup
extends Node
## A glass of tea in the right hand; the arm lifts it to the mouth three times, then it is finished.

const SIPS := 3
const WAIT := 1.6                      # seconds holding it before each sip
const LIFT := 0.6                      # seconds up, and again down
const DRINK := 0.9                     # seconds at the mouth

var _human: Human
var _skeleton: Skeleton3D
var _arm := Arm.new()
var _glass := MeshInstance3D.new()
var _time := 0.0
var _sips := 0


class Arm extends SkeletonModifier3D:
	var raise := 0.0                   # 0 holds the glass in front, 1 has it at the mouth

	func _process_modification_with_delta(_delta: float) -> void:
		var skeleton := get_skeleton()
		var head := skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
		var shoulder := skeleton.get_bone_global_pose(skeleton.find_bone("RightUpperArm")).origin
		var hand := skeleton.get_bone_global_pose(skeleton.find_bone("RightHand"))
		var held := shoulder + Vector3(0.05, -0.28, 0.26)
		var mouth := head + Vector3(-0.05, -0.04, 0.17)
		hand.origin = held.lerp(mouth, smoothstep(0.0, 1.0, raise))
		DriverPose.solve_limb(skeleton, "RightUpperArm", "RightLowerArm", "RightHand", hand, shoulder + Vector3(-0.5, -0.6, -0.2))


func _ready() -> void:
	_human = get_parent()
	_skeleton = _human.find_children("*", "Skeleton3D", true, false)[0]
	_skeleton.add_child(_arm)
	var shape := CylinderMesh.new()
	shape.top_radius = 0.032
	shape.bottom_radius = 0.025
	shape.height = 0.085
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.72, 0.4, 0.17)
	look.roughness = 0.15
	shape.material = look
	_glass.mesh = shape
	_glass.top_level = true
	add_child(_glass)


func _exit_tree() -> void:
	_arm.queue_free()


func _process(delta: float) -> void:
	_time += delta
	var after := _time - WAIT
	_arm.raise = clampf(minf(after / LIFT, (LIFT * 2.0 + DRINK - after) / LIFT), 0.0, 1.0)
	_glass.global_position = _human.hand_socket().global_position + _human.global_basis * Vector3(0.0, 0.015, 0.012)
	if after > LIFT and after - delta <= LIFT:
		_taste()
	if after > LIFT * 2.0 + DRINK:
		_time = 0.0
		_sips += 1
		if _sips == SIPS:
			queue_free()


## The sound at the mouth.
func _taste() -> void:
	ThingSound.play(_glass, "tea_sip", -8.0)
