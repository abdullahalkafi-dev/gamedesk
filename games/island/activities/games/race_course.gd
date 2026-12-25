class_name RaceCourse
extends RefCounted
## The line a race follows, every few metres, and a driver that follows it for the computer's vehicles.

const STEP := 3.0

var points: Array[Vector3] = []


## Goes out along `line` on the right-hand side, turns round at its end and comes back on the other side.
static func there_and_back(line: Array[Vector3], side: float, turn: float) -> RaceCourse:
	var course := RaceCourse.new()
	var out := _resample(line)
	for i in out.size():
		course.points.append(out[i] + _right(out, i) * side)
	var end := out[-1]
	var ahead := ((end - out[-2]) * Vector3(1, 0, 1)).normalized()
	var right := ahead.cross(Vector3.UP)
	for i in range(1, 8):
		var angle := PI * i / 8.0
		course.points.append(end + right * cos(angle) * maxf(side, turn) + ahead * sin(angle) * turn)
	out.reverse()
	for i in out.size():
		course.points.append(out[i] + _right(out, i) * side)
	return course


static func _resample(line: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = [line[0]]
	for i in range(1, line.size()):
		var gap := out[-1].distance_to(line[i])
		while gap >= STEP:
			out.append(out[-1].move_toward(line[i], STEP))
			gap -= STEP
	if out[-1].distance_to(line[-1]) > 0.5:
		out.append(line[-1])
	return out


static func _right(line: Array[Vector3], i: int) -> Vector3:
	var ahead := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]) * Vector3(1, 0, 1)
	return ahead.normalized().cross(Vector3.UP)


## The nearest point to `at`, looking only a little back and ahead of `from`, so the way out and the way back stay apart.
func nearest(at: Vector3, from: int, back := 4, ahead := 14) -> int:
	var best := from
	var far := INF
	for i in range(maxi(from - back, 0), mini(from + ahead, points.size())):
		var distance := Vector2(at.x - points[i].x, at.z - points[i].z).length_squared()
		if distance < far:
			far = distance
			best = i
	return best


## The first point from `from` on where the course passes within `near` of `at`, at its closest.
func reach(at: Vector3, from: int, near: float) -> int:
	var far := func(i: int) -> float: return Vector2(at.x - points[i].x, at.z - points[i].z).length()
	var i := from
	while i < points.size() - 1 and far.call(i) > near:
		i += 1
	while i < points.size() - 1 and far.call(i + 1) < far.call(i):
		i += 1
	return i


func way_at(i: int) -> Vector3:
	i = clampi(i, 0, points.size() - 2)
	return ((points[i + 1] - points[i]) * Vector3(1, 0, 1)).normalized()


## One moment of driving: (throttle, steering, handbrake). `top` is the speed it aims for on a straight.
## `memory` keeps the place on the line and how long it has been backing out.
func drive(vehicle: Vehicle, memory: Dictionary, top: float, delta: float) -> Vector3:
	var at := vehicle.global_position
	var speed := vehicle.speed
	memory.at = nearest(at, memory.at)
	var here: int = memory.at
	var aim := points[mini(here + 3 + int(absf(speed) * 0.25), points.size() - 1)]
	var forward := (vehicle.global_basis.z * Vector3(1, 0, 1)).normalized()
	var error := forward.signed_angle_to((aim - at) * Vector3(1, 0, 1), Vector3.UP)
	var bend := 0.0
	for k in [3, 6, 10]:
		bend = maxf(bend, absf(way_at(here).signed_angle_to(way_at(here + k), Vector3.UP)))
	var limit := lerpf(top, 5.0, clampf(maxf(bend, absf(error)) / 1.3, 0.0, 1.0))
	memory.still = memory.still + delta if absf(speed) < 0.7 else 0.0
	if memory.still > 1.5:
		memory.back = 1.4
		memory.still = 0.0
	if memory.back > 0.0:
		memory.back -= delta
		return Vector3(-1.0, -signf(error), 0.0)
	var throttle := 1.0 if speed < limit else -0.6 if speed > limit + 4.0 else 0.0
	return Vector3(throttle, clampf(error * 2.4, -1.0, 1.0), 0.0)


static func new_memory() -> Dictionary:
	return {"at": 0, "still": 0.0, "back": 0.0}
