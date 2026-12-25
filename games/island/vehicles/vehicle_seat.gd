class_name VehicleSeat
extends Interactable
## A host-assigned place in a vehicle, with its own boarding point.

var vehicle: Vehicle
var index := 0
var occupant := 0
var eye := Vector3(0, 1.1, 0)
var entry := Vector3.ZERO
var hips := Vector3.ZERO            # where the sitter's hips belong, in the vehicle's space
var size := 1.0                     # the sitter's size: the small coupe shrinks them
var lean := 0.0                     # how far the sitter bends forward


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


## Sits the person here: the driver holds the wheel or oar, the others sit as on a chair.
func pose(human: Human) -> void:
	var wheel := index == 0
	human.set_steer(vehicle.steer_amount() if wheel else 0.0)
	SeatRig.place(human, self, hips - position, wheel, size, vehicle.limb_targets(self), lean)
