class_name ChaseCamera
extends Camera3D

const NAMES := ["Chase", "Low chase", "Hood", "Wheel", "Trackside", "Driver"]
var car: Car
var track: Track
var mode := 0
var _spot := -1


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func next() -> void:
	mode = (mode + 1) % NAMES.size()
	snap()


func snap() -> void:
	_spot = -1
	_follow(1000.0)


func _process(delta: float) -> void:
	_follow(delta)


func _follow(delta: float) -> void:
	var t := car.get_global_transform_interpolated() if delta < 100.0 else car.global_transform
	var v := car.linear_velocity
	var view: Dictionary = car.spec.view
	car.driver.set_inside(mode == 5)
	near = 0.03 if mode == 5 else 0.05
	match mode:
		0, 1:
			var back: float = view.back if mode == 0 else view.low_back
			var height: float = view.high if mode == 0 else view.low_high
			var ahead := t.basis.z
			if v.length() > 4.0 and car.speed > 0:
				ahead = ahead.slerp(v.normalized(), 0.45)
			ahead = Vector3(ahead.x, ahead.y * 0.7, ahead.z).normalized()
			var want := t.origin - ahead * back + Vector3.UP * height
			var k := 1.0 - exp(-delta * 9.0)
			global_position = global_position.lerp(want + v * 0.085, k)
			global_position.y = maxf(global_position.y, track.height_at(global_position.x, global_position.z) + 0.4)
			look_at(t.origin + Vector3.UP * (view.look if mode == 0 else view.low_look) + ahead * 1.5)
			fov = lerpf(fov, 58.0 + clampf(car.speed, 0, 60) * 0.33, minf(1.0, k))
		2:
			global_transform = Transform3D(t.basis.rotated(t.basis.y, PI), t * view.hood)
			rotate_object_local(Vector3.RIGHT, deg_to_rad(-3.5))
			fov = 70
		3:
			global_position = t * view.wheel
			look_at(t * view.wheel_look, t.basis.y)
			fov = 62
		4:
			var n := track.line.size()
			var i := track.nearest(t.origin)
			if _spot < 0 or global_position.distance_to(t.origin) > 75.0:
				_spot = (i + 22) % n
				var s := -signf(track.bend[_spot]) if absf(track.bend[_spot]) > 0.004 else 1.0
				global_position = track.line[_spot] + track.side[_spot] * s * 8.6 + Vector3.UP * 1.5
			look_at(t.origin + Vector3.UP * view.size * 0.17)
			fov = clampf(rad_to_deg(2.0 * atan(view.size / maxf(global_position.distance_to(t.origin), 3.0))), 9, 65)
		5:
			global_transform = Transform3D(t.basis.rotated(t.basis.y, PI), t * car.driver.eye())
			rotate_object_local(Vector3.UP, car.steering * 0.35)
			rotate_object_local(Vector3.RIGHT, deg_to_rad(-9))
			fov = 76
