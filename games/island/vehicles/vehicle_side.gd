class_name VehicleSide
extends Interactable
## The whole vehicle as one thing to use: F works from every side of it, however it lies, and takes
## the best seat that is free.

const ROOM := 1.0                      # metres round the body from which it is offered

var vehicle: Vehicle
var blocked := ""                      # why nobody can get in now, shown in the prompt
var box := AABB()


func _ready() -> void:
	super()
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = box.size + Vector3.ONE * ROOM * 2.0
	shape.shape = solid
	position = box.get_center()
	add_child(shape)


func use() -> void:
	var seat := vehicle.free_seat()
	if seat >= 0:
		vehicle.ask_board(seat)
	else:
		Hud.say(blocked)
