class_name Held
extends SkeletonModifier3D
## A torch, a cup or a fishing rod in the right hand: the thing itself, the arm that carries it and the fingers
## round it. The thing lies along +Y of the hand socket, the way the thumb points.

## Per kind: the wrist from the shoulder, where the fingers and the back of the hand point (the person's own
## axes: x to the left, y up, z forward), and how far fingers and thumb are bent in degrees.
const KINDS := {
	&"torch": {"wrist": Vector3(-0.09, -0.42, 0.24), "way": Vector3(0.05, -0.93, 0.36), "out": Vector3(-1, 0, 0), "curl": 68.0, "thumb": 26.0},
	&"cup": {"wrist": Vector3(0.02, -0.30, 0.22), "way": Vector3(0.45, 0.0, 0.9), "out": Vector3(-1, 0, 0.45), "curl": 42.0, "thumb": 14.0},
	&"rod": {"wrist": Vector3(-0.04, -0.34, 0.24), "way": Vector3(0.4, -0.45, 0.8), "out": Vector3(-1, 0, 0.4), "curl": 70.0, "thumb": 30.0},
}

var kind := &"torch"
## 0 to 1: how much the arm carries it; gestures and guns take the arm back.
var carry := 1.0


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	var places := {}
	for i in skeleton.get_bone_count():
		places[skeleton.get_bone_name(i)] = skeleton.get_bone_global_rest(i).origin
	var hand := Hand.new("Right", places)
	var want: Dictionary = KINDS[kind]
	var shape := hand.curl(hand.put(Vector3.ZERO, want.way, want.out), want.curl, want.thumb)
	var wrist := skeleton.find_bone("RightHand")
	var rest := skeleton.get_bone_global_rest(wrist).basis
	if carry > 0.01:
		var shoulder := skeleton.get_bone_global_pose(skeleton.find_bone("RightUpperArm")).origin
		var goal := skeleton.get_bone_global_pose(wrist).interpolate_with(Transform3D(shape.turn * rest, shoulder + want.wrist), carry)
		Limb.solve(skeleton, "RightUpperArm", "RightLowerArm", "RightHand", goal, shoulder + Vector3(-0.5, -0.5, -0.4))
	var turned := skeleton.get_bone_global_pose(wrist).basis * rest.inverse()
	for i in hand.bones.size():
		var bone := skeleton.find_bone(hand.bones[i])
		var pose := skeleton.get_bone_global_pose(bone)
		pose.basis = turned * shape.fingers[i] * skeleton.get_bone_global_rest(bone).basis
		skeleton.set_bone_global_pose(bone, pose)


## The thing itself, standing on +Y with the hand round its origin. With a view angle it is drawn like the gun
## in first person.
static func prop(of: StringName, view_fov := 0.0, clip_scale := 1.0) -> Node3D:
	var root := Node3D.new()
	match of:
		&"torch":
			_tube(root, Color(0.06, 0.06, 0.07), 0.016, 0.016, -0.075, 0.07, view_fov, clip_scale)
			_tube(root, Color(0.10, 0.10, 0.11), 0.019, 0.027, 0.07, 0.115, view_fov, clip_scale)
			_tube(root, Color(1.0, 0.93, 0.75), 0.022, 0.022, 0.115, 0.118, view_fov, clip_scale, 2.5)
		&"cup":
			_tube(root, Color(0.72, 0.40, 0.17), 0.026, 0.033, -0.04, 0.045, view_fov, clip_scale)
		&"rod":
			_tube(root, Color(0.30, 0.19, 0.09), 0.014, 0.014, -0.16, 0.12, view_fov, clip_scale)
			_tube(root, Color(0.11, 0.12, 0.13), 0.009, 0.0025, 0.12, 1.7, view_fov, clip_scale)
			_tube(root, Color(0.55, 0.56, 0.58), 0.028, 0.028, -0.045, -0.03, view_fov, clip_scale)
	return root


static func _tube(root: Node3D, colour: Color, low: float, high: float, from: float, to: float, view_fov: float, clip_scale: float, glow := 0.0) -> void:
	var shape := CylinderMesh.new()
	shape.bottom_radius = low
	shape.top_radius = high
	shape.height = to - from
	shape.radial_segments = 16
	shape.rings = 1
	var look := StandardMaterial3D.new()
	look.albedo_color = colour
	look.roughness = 0.35
	if glow > 0.0:
		look.emission_enabled = true
		look.emission = colour
		look.emission_energy_multiplier = glow
	if view_fov > 0.0:
		look.use_fov_override = true
		look.fov_override = view_fov
		look.use_z_clip_scale = true
		look.z_clip_scale = clip_scale
	shape.material = look
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.position.y = (from + to) * 0.5
	if view_fov > 0.0:
		mesh.layers = Layers.RENDER_GUN
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
