class_name DriverPose
extends RefCounted
## Steering rim and pedal targets in the seated person's space, with a two-bone limb solver.

const LOWEST := 38.0
const HIGHEST := 66.0


static func hand_angle(turn: float, left: bool) -> float:
	var down := turn > 0.0 if left else turn < 0.0
	var most := LOWEST if down else HIGHEST
	var soft := most * 0.6
	var a := absf(turn)
	if a > soft:
		a = soft + (most - soft) * (1.0 - exp(-(a - soft) / (most - soft)))
	return deg_to_rad(a * signf(turn))


static func targets(car: Car, place: VehicleSeat) -> Dictionary:
	var result := {}
	var axis: Node3D = car.model.find_child("CABIN_steering_axis", true, false)
	var frame := place.global_transform.affine_inverse() * axis.global_transform
	var turn := rad_to_deg(car.steering * car.spec.wheel_turn)
	for side: String in ["Left", "Right"]:
		var left := side == "Left"
		var angle := deg_to_rad(12.0 if left else 168.0)
		var rim := Vector3(-cos(angle), 0, -sin(angle)) * float(car.spec.driver.rim)
		var hand := frame * Transform3D(Basis(Vector3.UP, hand_angle(turn, left)), Vector3.ZERO)
		hand.origin += hand.basis * rim
		result[side + "Hand"] = hand
		var foot := Vector3(0.15 if left else -0.15, -0.15, 0.45)
		var pedals: Array = car.spec.driver.feet
		if not pedals.is_empty():
			var pedal: Node3D = car.model.find_child(pedals[0 if left else 1], true, false)
			foot = place.to_local(pedal.global_position)
		result[side + "Foot"] = Transform3D(Basis(Vector3.RIGHT, 0.15 * absf(car.throttle)), foot)
	return result


static func solve_limb(skeleton: Skeleton3D, upper: String, lower: String, end: String, goal: Transform3D, pole: Vector3) -> void:
	Limb.solve(skeleton, upper, lower, end, goal, pole)
