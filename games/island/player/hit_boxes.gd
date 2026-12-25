class_name HitBoxes
extends Area3D
## The parts of a body that shots can hit. They follow the bones, so a leaning or crouching person is hit where one sees them.

## from bone, to bone, radius, part
const LIMBS: Array[Array] = [
	["Head", "", 0.125, &"head"],
	["Hips", "Neck", 0.175, &"body"],
	["LeftUpperArm", "LeftLowerArm", 0.062, &"limb"], ["RightUpperArm", "RightLowerArm", 0.062, &"limb"],
	["LeftLowerArm", "LeftHand", 0.05, &"limb"], ["RightLowerArm", "RightHand", 0.05, &"limb"],
	["LeftUpperLeg", "LeftLowerLeg", 0.088, &"limb"], ["RightUpperLeg", "RightLowerLeg", 0.088, &"limb"],
	["LeftLowerLeg", "LeftFoot", 0.066, &"limb"], ["RightLowerLeg", "RightFoot", 0.066, &"limb"],
]
const EVERY := 3   # physics steps between updates

var person: Node3D        # a Player or Bot: has peer, take_hit() and human
var _skeleton: Skeleton3D
var _shapes: Array[CollisionShape3D] = []
var _step := randi() % EVERY


static func attach(to: Node3D) -> HitBoxes:
	var boxes := HitBoxes.new()
	boxes.person = to
	to.add_child(boxes)
	return boxes


func _ready() -> void:
	top_level = true
	collision_layer = Layers.HIT
	collision_mask = 0
	monitoring = false
	set_meta("body_id", person.get_instance_id())
	for limb in LIMBS:
		var node := CollisionShape3D.new()
		node.shape = CapsuleShape3D.new()
		node.shape.radius = limb[2]
		node.set_meta("part", limb[3])
		add_child(node)
		_shapes.append(node)


func set_active(on: bool) -> void:
	collision_layer = Layers.HIT if on else 0
	set_physics_process(on)


func take_hit(damage: int, part: StringName, direction: Vector3) -> bool:
	return person.take_hit(damage, part, direction)


func _physics_process(_delta: float) -> void:
	_step = (_step + 1) % EVERY
	if _step != 0 or collision_layer == 0:
		return
	if not is_instance_valid(_skeleton):
		var found := person.human.find_children("*", "Skeleton3D", true, false) as Array[Node]
		if found.is_empty():
			return
		_skeleton = found[0]
	var space := _skeleton.global_transform
	for i in LIMBS.size():
		var limb := LIMBS[i]
		var from := space * _skeleton.get_bone_global_pose(_skeleton.find_bone(limb[0]))
		var a := from.origin
		var b := a + from.basis.y.normalized() * 0.17
		if limb[1] != "":
			b = space * _skeleton.get_bone_global_pose(_skeleton.find_bone(limb[1])).origin
		var along := b - a
		var length := along.length()
		if length < 0.01:
			continue
		(_shapes[i].shape as CapsuleShape3D).height = length + limb[2] * 1.4
		_shapes[i].global_transform = Transform3D(Basis(Quaternion(Vector3.UP, along / length)), (a + b) * 0.5)
