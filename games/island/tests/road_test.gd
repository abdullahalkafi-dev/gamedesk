extends SceneTree
## Cars on every road of the island: along each one in both directions, and across the asphalt from the grass.
## No car may get under a road or into the ground, and none may stay stuck.
## godot --headless --path games/island -s tests/road_test.gd -- part=along      (also part=dirt, part=across, part=play)
## part=play drives like a player: flat out, weaving over the edges, reversing and landing from above.

const TOP := 20.0                      # metres a second, the pace of somebody who is in a hurry
const SPEED_UP := 3.0
const SUNK := 0.12                     # metres the ground may stand above a wheel's lowest point
const STILL := 5.0                     # seconds without getting on that count as stuck

var _failed := 0
var _main: Node
var _terrain: Node3D
var _roads: Node3D
var _runs: Array[Dictionary] = []
var _faults := {}                      # what -> places


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = load("res://core/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	_terrain = _main.get_node("Island/Terrain")
	_roads = _main.get_node("Island/Roads")
	root.get_node("Controls").without_mouse = true
	root.get_node("Net").play_alone()
	await create_timer(2.0).timeout
	for place: Node in _main.get_node("Island/Places").get_children():
		if "near_distance" in place:
			place.near_distance = 1e9
	Engine.time_scale = SPEED_UP
	Engine.physics_ticks_per_second = int(120 * SPEED_UP)
	Engine.max_physics_steps_per_frame = 32
	var part := "along"
	for a in OS.get_cmdline_user_args():
		part = a.trim_prefix("part=")
	var asphalt: Array[String] = []
	var dirt: Array[String] = []
	for road: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://world/terrain/roads.json")).roads:
		if road.kind == "asphalt":
			asphalt.append(road.id)
		elif road.kind == "dirt":
			dirt.append(road.id)
	if part == "across":
		await _across(asphalt)
	elif part == "play":
		await _play(asphalt)
	else:
		await _along(asphalt if part == "along" else dirt)
	for what: String in _faults:
		print("    %s: %d places, %s" % [what, _faults[what].size(), ", ".join(_faults[what].slice(0, 12))])
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _along(ids: Array[String]) -> void:
	for id in ids:
		for back: bool in [false, true]:
			var line: PackedVector3Array = _roads.lines[id].duplicate()
			if back:
				line.reverse()
			var car := _car("sedan" if back else "coupe", line, 2)
			_runs.append({"car": car, "line": line, "at": 2, "name": "%s %s" % [id, "back" if back else "out"], "still": 0.0, "best": 2, "done": false, "top": 0.0, "stuck": 0})
			car.pilot = _drive.bind(_runs[-1])
	var left := 240.0
	while left > 0.0 and _runs.any(func(run: Dictionary) -> bool: return not run.done):
		for i in 12:
			await physics_frame
		left -= 0.1
		for run in _runs:
			if not run.done:
				_look(run, 0.1)
	for run in _runs:
		_check(run.done and run.stuck == 0, "%s: %d of %d points, stuck %d times, top %d km/h" % [run.name, run.best, run.line.size(), run.stuck, roundi(run.top * 3.6)])
	_check(_faults.is_empty(), "no car under a road or in the ground")


## A new car on the right half of the road.
func _car(kind: String, line: PackedVector3Array, i: int) -> RigidBody3D:
	var car: RigidBody3D = load("res://vehicles/car.gd").new()
	car.kind = kind
	car.name = "Test%d" % _runs.size()
	_main.get_node("Island/Parking").add_child(car)
	car.contact_monitor = true
	car.max_contacts_reported = 4
	_set_down(car, line, i)
	return car


func _set_down(car: RigidBody3D, line: PackedVector3Array, i: int) -> void:
	var way := (line[mini(i + 1, line.size() - 1)] - line[i]) * Vector3(1, 0, 1)
	var right := way.normalized().cross(Vector3.UP)
	car.place(Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), line[i] + right * 1.7 + Vector3.UP * 0.6))


func _drive(run: Dictionary) -> Vector3:
	var car: RigidBody3D = run.car
	var line: PackedVector3Array = run.line
	if run.done:
		return Vector3(0, 0, 1)
	while run.at < line.size() - 1 and _flat(line[run.at + 1], car.global_position) < _flat(line[run.at], car.global_position):
		run.at += 1
	var i := mini(run.at + 3 + int(car.speed * 0.25), line.size() - 1)
	var way := (line[i] - line[i - 1]) * Vector3(1, 0, 1)
	var aim := line[i] + way.normalized().cross(Vector3.UP) * 1.7
	var error: float = (car.global_basis.z * Vector3(1, 0, 1)).signed_angle_to((aim - car.global_position) * Vector3(1, 0, 1), Vector3.UP)
	var limit := lerpf(TOP, 5.0, clampf(absf(error) / 0.8, 0.0, 1.0))
	return Vector3(1.0 if car.speed < limit else -0.6 if car.speed > limit + 3.0 else 0.0, clampf(error * 2.4, -1.0, 1.0), 0.0)


func _touching(car: RigidBody3D) -> Array:
	return car.get_colliding_bodies().map(func(body: Node) -> String: return str(_main.get_path_to(body)))


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _look(run: Dictionary, delta: float) -> void:
	var car: RigidBody3D = run.car
	run.top = maxf(run.top, car.speed)
	_look_above(car, run.name)
	if run.at > run.best:
		run.best = run.at
		run.still = 0.0
	run.still += delta
	if run.best >= run.line.size() - 6:
		run.done = true
	elif run.still > STILL:
		_note("stuck", car.global_position, "%s, touching %s" % [run.name, _touching(car)])
		run.stuck += 1
		run.still = 0.0
		run.at = mini(run.best + 8, run.line.size() - 2)
		_set_down(car, run.line, run.at)


## Ground or road above the car's own floor means it has gone under.
func _look_above(car: RigidBody3D, name_: String) -> void:
	var at := car.global_position
	var ground: float = _terrain.height_at(at.x, at.z)
	if car.global_basis.y.y > 0.8 and ground > at.y + SUNK and not _road_under(car, at, ground):
		_note("in the ground %.1f m" % (ground - at.y), at, name_)
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.6, at + Vector3.UP * 0.7, 1, [car.get_rid()])
	var hit := car.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit and _roads.is_ancestor_of(hit.collider) and hit.normal.y > 0.7:
		_note("under a road", at, name_)


## A slope can put the middle of the car lower than the ground; only a wheel in the ground counts then.
func _road_under(car: RigidBody3D, _at: Vector3, _ground: float) -> bool:
	return car.wheels.values().all(func(wheel: VehicleWheel3D) -> bool:
		var foot: Vector3 = wheel.global_position + Vector3.DOWN * wheel.wheel_radius
		return _terrain.height_at(foot.x, foot.z) < foot.y + SUNK)


func _note(what: String, at: Vector3, name_: String) -> void:
	var list: Array = _faults.get_or_add("in the ground" if what.begins_with("in the") else what, [])
	var text := "%s (%d, %.1f, %d) %s" % [name_, at.x, at.y, at.z, what.substr(13) if what.begins_with("in the") else ""]
	if list.is_empty() or list[-1].left(24) != text.left(24):
		list.append(text)


## Every asphalt road at once with a fast car, a truck and a three-wheeler. The test cars pass through each other.
func _play(ids: Array[String]) -> void:
	var widths := {}
	for road: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://world/terrain/roads.json")).roads:
		widths[road.id] = road.width
	for style: Array in [["coupe", "flat out", false], ["truck", "flat out", true], ["cng", "weaving", false], ["jeep", "weaving", true], ["kei", "reversing", false], ["coupe", "dropped", false]]:
		var runs: Array[Dictionary] = []
		for id in ids:
			var line: PackedVector3Array = _roads.lines[id].duplicate()
			if style[2]:
				line.reverse()
			var car := _car(style[0], line, 2)
			car.collision_layer = 0
			var run := {"car": car, "line": line, "at": 2, "half": widths[id] / 2.0, "style": style[1], "name": "%s %s %s" % [id, style[0], style[1]],
				"still": 0.0, "best": 2, "done": false, "stuck": 0, "top": 0.0, "was": Vector3.ZERO, "wait": 1.0}
			runs.append(run)
			car.pilot = _hurry.bind(run)
			if style[1] == "reversing":
				var way := (line[3] - line[2]) * Vector3(1, 0, 1)
				car.place(Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), line[2] + way.normalized().cross(Vector3.UP) * 1.7 + Vector3.UP * 0.6))
		var left := 100.0 if style[1] == "reversing" else 150.0
		while left > 0.0 and runs.any(func(run: Dictionary) -> bool: return not run.done):
			for i in 12:
				await physics_frame
			left -= 0.1
			for run in runs:
				if not run.done:
					_watch(run, 0.1)
		var stuck := 0
		var top := 0.0
		var far := 0
		var all := 0
		for run in runs:
			stuck += run.stuck
			top = maxf(top, run.top)
			far += run.best
			all += run.line.size()
			run.car.queue_free()
		_check(stuck == 0, "%s %s: %d of %d points, stuck %d times, top %d km/h" % [style[0], style[1], far, all, stuck, roundi(top * 3.6)])
		await physics_frame
	var bad := 0
	for what: String in ["under a road", "in the ground", "rolled over"]:
		bad += _faults.get(what, []).size()
	_check(bad == 0, "nothing under a road, in the ground or rolled over")


func _hurry(run: Dictionary) -> Vector3:
	var car: RigidBody3D = run.car
	var line: PackedVector3Array = run.line
	if run.done:
		return Vector3(0, 0, 1)
	while run.at < line.size() - 1 and _flat(line[run.at + 1], car.global_position) < _flat(line[run.at], car.global_position):
		run.at += 1
	var back: bool = run.style == "reversing"
	var i := mini(run.at + 3 + int(absf(car.speed) * 0.3), line.size() - 1)
	var way := (line[i] - line[i - 1]) * Vector3(1, 0, 1)
	var side := 1.7
	if run.style == "weaving":
		side = sin(i * 0.22) * (run.half + 0.8)
	var aim := line[i] + way.normalized().cross(Vector3.UP) * side
	var nose := car.global_basis.z * Vector3(1, 0, 1) * (-1.0 if back else 1.0)
	var error := nose.signed_angle_to((aim - car.global_position) * Vector3(1, 0, 1), Vector3.UP)
	var limit := 6.0 if back else lerpf(40.0, 7.0, clampf(absf(error) / 0.6, 0.0, 1.0))
	var go := 1.0 if absf(car.speed) < limit else -0.6 if absf(car.speed) > limit + 3.0 else 0.0
	return Vector3(-go if back else go, clampf((-error if back else error) * 2.4, -1.0, 1.0), 0.0)


func _watch(run: Dictionary, delta: float) -> void:
	var car: RigidBody3D = run.car
	var line: PackedVector3Array = run.line
	var at := car.global_position
	run.top = maxf(run.top, absf(car.speed))
	_look_above(car, run.name)
	if car.global_basis.y.y < 0.3:
		_note("rolled over", at, run.name)
	var near: Vector3 = Geometry3D.get_closest_point_to_segment(at, line[maxi(run.at - 1, 0)], line[mini(run.at + 1, line.size() - 1)])
	if _flat(near, at) < run.half and at.y < near.y - 0.35:
		_note("under a road", at, run.name)
	var lost: float = ((run.was - car.linear_velocity) as Vector3).length()
	if lost > 5.0 and run.wait <= 0.0:
		_note("hit", at, "%s: %d m/s lost, %s" % [run.name, roundi(lost), _touching(car)])
	run.was = car.linear_velocity
	run.wait -= delta
	if run.at > run.best:
		run.best = run.at
		run.still = 0.0
	run.still += delta
	if run.best >= line.size() - 6:
		run.done = true
	elif run.still > STILL:
		_note("stuck", at, "%s, up %.1f, touching %s" % [run.name, car.global_basis.y.y, _touching(car)])
		run.stuck += 1
		run.still = 0.0
		run.at = mini(run.best + 8, line.size() - 2)
		run.wait = 1.0
		_set_down(car, line, run.at)
	elif run.style == "dropped" and run.wait <= 0.0:
		# thrown down at speed from a few metres up, as after a jump
		var way := (line[mini(run.at + 4, line.size() - 1)] - line[run.at]).normalized()
		car.place(Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), line[run.at] + way.cross(Vector3.UP) * 1.7 + Vector3.UP * 4.0))
		car.linear_velocity = way * 35.0 + Vector3.DOWN * 8.0
		run.was = car.linear_velocity
		run.wait = 3.0


## From both sides of the asphalt, straight across it, every 24 metres.
func _across(ids: Array[String]) -> void:
	var tries: Array = []
	for id in ids:
		var line: PackedVector3Array = _roads.lines[id]
		for i in range(4, line.size() - 4, 12):
			for side: float in [-1.0, 1.0]:
				tries.append([id, i, side])
	var bad := 0
	var done := 0
	for from in range(0, tries.size(), 16):
		var cars: Array = []
		for t: Array in tries.slice(from, from + 16):
			var line: PackedVector3Array = _roads.lines[t[0]]
			var out := (line[t[1] + 1] - line[t[1] - 1]).cross(Vector3.UP).normalized() * t[2] as Vector3
			var start := line[t[1]] + out * 10.0
			start.y = _terrain.height_at(start.x, start.z)
			if start.y < 0.4 or absf(start.y - line[t[1]].y) > 4.0:      # water, or a road on a bridge or in a cut
				continue
			var car: RigidBody3D = load("res://vehicles/car.gd").new()
			car.kind = "coupe"
			_main.get_node("Island/Parking").add_child(car)
			car.place(Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z)), start + Vector3.UP * 0.7))
			car.pilot = func() -> Vector3: return Vector3(1.0 if car.speed < 9.0 else 0.0, 0.0, 0.0)
			cars.append([car, t])
		for step in 30:
			for i in 12:
				await physics_frame
			for entry: Array in cars:
				_look_above(entry[0], "%s across" % entry[1][0])
		for entry: Array in cars:
			done += 1
			entry[0].queue_free()
		await physics_frame
	for what: String in _faults:
		bad += _faults[what].size()
	_check(bad == 0, "%d crossings, %d bad" % [done, bad])


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)
