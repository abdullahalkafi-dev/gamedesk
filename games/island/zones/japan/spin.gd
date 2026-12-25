extends "res://zones/japan/piece.gd"
## A model that turns about its own z axis: the water wheel.

@export var turns_per_minute := 5.0


func _process(delta: float) -> void:
	rotate_object_local(Vector3.BACK, delta * TAU * turns_per_minute / 60.0)
