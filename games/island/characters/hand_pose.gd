class_name HandPose
extends RefCounted
## Where one hand is and how its fingers are bent: the wrist's place, its turn away from the rest pose,
## and the same for every finger bone relative to the hand.

var wrist := Vector3.ZERO
var turn := Basis.IDENTITY
var fingers: Array[Basis] = []


func _init(at := Vector3.ZERO, hand := Basis.IDENTITY, bends: Array[Basis] = []) -> void:
	wrist = at
	turn = hand
	fingers = bends
	while fingers.size() < 15:
		fingers.append(Basis.IDENTITY)


func blend(to: HandPose, weight: float) -> HandPose:
	if weight <= 0.0:
		return self
	if weight >= 1.0:
		return to
	var bends: Array[Basis] = []
	for i in fingers.size():
		bends.append(fingers[i].slerp(to.fingers[i], weight))
	return HandPose.new(wrist.lerp(to.wrist, weight), turn.slerp(to.turn, weight), bends)


func moved(offset: Vector3) -> HandPose:
	return HandPose.new(wrist + offset, turn, fingers)


## The same pose seen from another space.
func placed(space: Transform3D) -> HandPose:
	return HandPose.new(space * wrist, space.basis.orthonormalized() * turn, fingers)
