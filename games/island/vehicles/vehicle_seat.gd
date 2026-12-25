class_name VehicleSeat
extends Interactable
## A host-assigned place in a vehicle, with its own boarding point.

var vehicle: Vehicle
var index := 0
var occupant := 0
var eye := Vector3(0, 1.1, 0)
var entry := Vector3.ZERO


func _ready() -> void:
	collision_layer = Layers.INTERACT
	collision_mask = 0
	monitoring = false
	prompt = "Drive" if index == 0 else "Get in"


func use() -> void:
	if enabled:
		vehicle.ask_board(index)


func leave() -> void:
	vehicle.ask_exit()


func camera_view() -> Dictionary:
	return vehicle.camera_view(self)


func drive_targets() -> Dictionary:
	return vehicle.drive_targets(self)
