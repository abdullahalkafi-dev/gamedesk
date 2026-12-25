extends Node
## Automatic driver. --test=drive checks the physics, --test=shots saves day pictures,
## --test=lap drives one lap of a track, --test=leaves checks that the car
## moves the loose leaves, --test=tour saves pictures of a track (add --track=name).
## --test=driver measures hands and feet and saves pictures of the driver. --test=switch tries the keys V, T and H. --test=night saves night pictures and measures the headlights.

var game: Node
var kind := ""
var out := ""
var failures := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	game.car.player_control = false
	_run.call_deferred()


func check(name_: String, ok: bool, value: Variant) -> void:
	print("TEST ", "ok   " if ok else "FAIL ", name_, ": ", value)
	if not ok:
		failures += 1


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _road_light() -> float:
	# average brightness of the road 12 to 22 m in front of the car
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var cam: Camera3D = get_viewport().get_camera_3d()
	var scale := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
	var sum := 0.0
	var n := 0
	for z in range(12, 23):
		for x: float in [-3.0, -2.5, 2.5, 3.0]:
			var p := Vector2i(cam.unproject_position(game.car.global_transform * Vector3(x, 0.0, z)) * scale)
			if Rect2i(Vector2i.ZERO, img.get_size()).has_point(p):
				sum += img.get_pixelv(p).get_luminance()
				n += 1
	return sum / maxi(n, 1)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func pilot(top: float) -> void:
	var car: Car = game.car
	var track: Track = game.track
	var n := track.line.size()
	var i := track.nearest(car.global_position)
	var ahead := int(clampf(5.0 + absf(car.speed) * 0.42, 5, 30) / Track.STEP)
	var local := car.global_transform.affine_inverse() * track.line[(i + ahead) % n]
	car.steer_input = clampf(atan2(local.x, local.z) * 3.2, -1, 1)
	var limit := top
	for k in range(0, 45, 2):                        # slow down in time for the next bends
		var r := 1.0 / maxf(absf(track.bend[(i + k) % n]), 0.001)
		limit = minf(limit, sqrt(car.spec.corner * r + 2.0 * 6.5 * maxf(0, k * Track.STEP - 4.0)))
	car.throttle = clampf((limit - car.speed) * 0.5, -1, 1)


func _run() -> void:
	if kind == "drive":
		await _drive()
	elif kind == "night":
		await _night()
	elif kind == "lap":
		await _lap()
	elif kind == "switch":
		await _switch()
	elif kind == "leaves":
		await _leaves()
	elif kind == "driver":
		await _driver()
	elif kind == "tour":
		await _tour()
	else:
		await _shots()
	print("TEST finished with ", failures, " failures")
	get_tree().quit(1 if failures else 0)


func _drive() -> void:
	var car: Car = game.car
	var track: Track = game.track
	await ticks(240)
	check("rests on its wheels, height m", absf(car.global_position.y) < 0.03, snappedf(car.global_position.y, 0.001))
	check("all wheels touch the road", car.wheels.values().all(func(w): return w.is_in_contact()), 4)
	check("stays still", car.linear_velocity.length() < 0.05, snappedf(car.linear_velocity.length(), 0.001))
	# acceleration and braking on the open grass, far from the rails
	var free := Transform3D(Basis(), Vector3(-500, 0.05, -500))
	car.place(free)
	await ticks(60)
	car.steer_input = 0
	car.throttle = 1
	var t := 0
	while car.speed < 100 / 3.6 and t < 120 * 20:
		await ticks(1)
		t += 1
	check("0-100 km/h seconds", t / 120.0 > 3.0 and t / 120.0 < 7.5, snappedf(t / 120.0, 0.01))
	check("drives forward and straight", car.global_position.z > -480 and absf(car.global_position.x + 500) < 0.6, car.global_position.snappedf(0.01))
	check("wheels roll forward", car.wheels["FL"].get_rpm() > 0, roundi(car.wheels["FL"].get_rpm()))
	var from := car.global_position
	car.throttle = -1
	while car.speed > 1.0 and t < 120 * 60:
		await ticks(1)
		t += 1
	var dist := from.distance_to(car.global_position)
	check("100-0 km/h metres", dist > 25 and dist < 70, snappedf(dist, 0.1))
	car.throttle = 1
	car.place(free)
	await ticks(120 * 2)
	var before := car.global_basis.z
	car.throttle = 0.4
	car.steer_input = 1
	await ticks(90)
	check("left input turns left, degrees", before.signed_angle_to(car.global_basis.z, Vector3.UP) > 0.1, roundi(rad_to_deg(before.signed_angle_to(car.global_basis.z, Vector3.UP))))
	car.place(free)
	car.throttle = -1
	car.steer_input = 0
	await ticks(240)
	check("reverses, km/h", car.speed < -3, snappedf(car.speed * 3.6, 0.1))
	# hard steering at speed must not flip the car
	car.place(free)
	car.throttle = 1
	await ticks(120 * 7)
	var fast := car.speed * 3.6
	var lean := 1.0
	for i in 360:
		car.steer_input = 1.0 if i < 120 else -1.0
		car.handbrake = i > 200 and i < 280
		await ticks(1)
		lean = minf(lean, car.global_basis.y.y)
	car.handbrake = false
	check("does not roll over at %d km/h, upright" % fast, lean > 0.9, snappedf(lean, 0.001))
	# suspension: the axles and rods must follow the wheels
	if car._node.has("AXLE_F"):
		car.throttle = 0
		car.steer_input = 0
		car.place(Transform3D(Basis(), Vector3(-500, 1.6, -500)))         # drop it from 1.6 m
		var deep := 0.0
		var rod := 0.0
		var hit := 0.0
		for i in 420:
			await ticks(1)
			deep = maxf(deep, car._node["AXLE_F"].position.y - 0.83)
			hit = minf(hit, car.global_position.y)
			for a: Array in car._aims:
				rod = maxf(rod, rad_to_deg(a[0].global_basis.y.normalized().angle_to((a[1].global_position - a[0].global_position).normalized())))
		check("springs take a 1.6 m drop, axle moves up m", deep > 0.08, snappedf(deep, 0.01))
		check("stands again after the drop, height m", absf(car.global_position.y) < 0.05, snappedf(car.global_position.y, 0.001))
		check("rods point at their other end, worst degrees", car._aims.size() == 40 and car._stretch.size() == 20 and rod < 0.5, "%.3f, %d halves, %d stretching" % [rod, car._aims.size(), car._stretch.size()])
	# doors and options
	car.throttle = 0
	car.place(track.start_transform())
	await ticks(200)
	car.toggle_door("L")
	await get_tree().create_timer(1.2).timeout
	var hinge: Node3D = car.model.find_child("HINGE_door_L", true, false)
	check("door opens, degrees", absf(rad_to_deg(hinge.rotation.y) + 62) < 1, roundi(rad_to_deg(hinge.rotation.y)))
	car.throttle = 1
	await ticks(120)
	check("will not drive with a door open", absf(car.speed) < 0.5, snappedf(car.speed, 0.01))
	car.throttle = 0
	car.toggle_door("L")
	await get_tree().create_timer(1.2).timeout
	check("door closes", absf(hinge.rotation.y) < 0.01, snappedf(hinge.rotation.y, 0.001))
	car.set_kit(false)
	car.set_wing(true)
	check("kit off and wing on", not car.has_kit() and car.has_wing() == not car.spec.wing.is_empty(), true)
	# the real keyboard keys
	car.set_kit(true)
	car.set_wing(false)
	car.place(free)
	await ticks(60)
	car.player_control = true
	_key(KEY_W, true)
	_key(KEY_A, true)
	await ticks(150)
	check("W drives and A steers left", car.speed > 5 and car.steering > 0.05, "%.1f km/h, %.0f degrees" % [car.speed * 3.6, rad_to_deg(car.steering)])
	_key(KEY_W, false)
	_key(KEY_A, false)
	for k: Key in [KEY_K, KEY_G, KEY_P, KEY_C, KEY_N]:
		_key(k, true)
		await ticks(3)
		_key(k, false)
	check("K G P C N switch kit, wing, paint, camera, night", not car.has_kit() and car.has_wing() == not car.spec.wing.is_empty() and car.paint_index == car.spec.paint + 1 and game.camera.mode == 1 and game.night and car.lights_on, true)
	_key(KEY_R, true)
	await ticks(10)
	_key(KEY_R, false)
	var home: Vector3 = track.line[track.nearest(car.global_position)]
	check("R puts the car back on the road", home.distance_to(car.global_position) < 1.0, snappedf(home.distance_to(car.global_position), 0.01))
	car.player_control = false
	# one full lap
	car.place(track.start_transform())
	game.hud.lap = 0
	game._halfway = false
	await ticks(60)
	var off := 0.0
	var top := 0.0
	t = 0
	while game.hud.laps < 1 and t < 120 * 120:
		pilot(60)
		await ticks(1)
		t += 1
		var i: int = track.nearest(car.global_position)
		off = maxf(off, absf((car.global_position - track.line[i]).dot(track.side[i])))
		top = maxf(top, car.speed * 3.6)
	check("finishes a lap, seconds", game.hud.laps == 1, snappedf(game.hud.best, 0.01))
	check("stays on the road, max metres from centre", off < Track.WIDTH / 2, snappedf(off, 0.01))
	print("TEST info lap length m ", roundi(track.length), ", top speed km/h ", roundi(top))


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name_ + ".png")
	print("SHOT ", name_, " fps ", Engine.get_frames_per_second(), " speed ", roundi(game.car.speed * 3.6))


func _drive_for(seconds: float) -> void:
	for i in int(seconds * 120):
		pilot(60)
		await ticks(1)


func _lap() -> void:
	# one lap of any track: does the road carry the car, and does nothing stand on it
	var car: Car = game.car
	var track: Track = game.track
	await ticks(200)
	var height := (car.global_position - track.line[0]).dot(track.up[0])
	check("rests on the road, height m", absf(height) < 0.04, snappedf(height, 0.001))
	check("does not roll away on the slope", car.linear_velocity.length() < 0.06, snappedf(car.linear_velocity.length(), 0.001))
	var off := 0.0
	var top := 0.0
	var gap := 0.0
	var tilt := 1.0
	var air := 0
	var t := 0
	while game.hud.laps < 1 and t < 120 * 150:
		pilot(60)
		await ticks(1)
		t += 1
		var i: int = track.nearest(car.global_position)
		var d := car.global_position - track.line[i]
		off = maxf(off, absf(d.dot(track.side[i])))
		gap = maxf(gap, absf(d.dot(track.up[i])))
		tilt = minf(tilt, car.global_basis.y.dot(track.up[i]))
		top = maxf(top, car.speed * 3.6)
		if not car.wheels.values().any(func(w): return w.is_in_contact()):
			air += 1
	check("finishes a lap, seconds", game.hud.laps == 1, snappedf(game.hud.best, 0.01))
	check("stays on the road, max metres from centre", off < Track.WIDTH / 2, snappedf(off, 0.01))
	check("follows the hills, max gap to the road m", gap < 0.35, snappedf(gap, 0.01))
	check("stays upright", tilt > 0.95, snappedf(tilt, 0.001))
	check("wheels on the ground, seconds in the air", air < 60, snappedf(air / 120.0, 0.01))
	var worst := 0.0
	for i in track.line.size():                      # the land must not poke through the road
		for x: float in [-5.8, -3.0, 0.0, 3.0, 5.8]:
			var p := track.line[i] + track.side[i] * x
			worst = maxf(worst, absf(track.height_at(p.x, p.z) - p.y))
	check("ground map matches the road, max m", worst < 0.12, snappedf(worst, 0.001))
	print("TEST info ", track.theme_name, ": top speed km/h ", roundi(top))


func _switch() -> void:
	# key T goes through every track and keeps the look of the car
	reparent(get_tree().root)
	await ticks(30)
	game.car.set_paint(2)
	game.car.set_wing(true)
	_key(KEY_H, true)
	await ticks(4)
	_key(KEY_H, false)
	check("H changes the clothes", game.car.driver.outfit == 1, game.car.driver.OUTFITS[1][0])
	for k in Vehicles.ORDER.size():
		var before: String = game.ride
		game.car.place(game.track.start_transform(100))
		await ticks(20)
		_key(KEY_V, true)
		await ticks(4)
		_key(KEY_V, false)
		await ticks(120)
		game = get_tree().current_scene
		check("V changes the vehicle to " + game.ride, game.ride != before and game.car.kind == game.ride, game.car.spec.title)
		check("the driver keeps the clothes", game.car.driver.outfit == 1, true)
		check("it stands at the same place on its wheels", absi(game.track.nearest(game.car.global_position) - 100) < 3 and game.car.wheels.values().all(func(w): return w.is_in_contact()), true)
	game.car.set_paint(2)
	game.car.set_wing(true)
	for k in Themes.ORDER.size() + 1:
		var was: String = game.choice
		_key(KEY_T, true)
		await ticks(4)
		_key(KEY_T, false)
		await ticks(90)
		game = get_tree().current_scene
		check("T changes the track to " + game.track.theme_name, game.track.theme_name != was and Themes.ORDER.has(game.track.theme_name), game.track.theme.title)
		check("the car keeps its look and stands on the road", game.car.paint_index == 2 and game.car.has_wing() and game.car.driver.outfit == 1 and game.car.wheels.values().all(func(w): return w.is_in_contact()), true)


func _leaf_share(img: Image, cam: Camera3D, frame: Transform3D, x0: float, x1: float) -> float:
	# share of the road spots, between x0 and x1 metres from the centre, covered by a colorful leaf
	var scale := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
	var found := 0
	var n := 0
	for zi in range(-140, 141):
		for xi in 60:
			for s: float in [-1.0, 1.0]:
				var p := Vector2i(cam.unproject_position(frame * Vector3(lerpf(x0, x1, xi / 59.0) * s, 0, zi * 0.02)) * scale)
				if Rect2i(Vector2i.ZERO, img.get_size()).has_point(p):
					n += 1
					var c := img.get_pixelv(p)
					if (c.v > 0.62) if game.track.theme.leaves.file == "petal" else (c.s > 0.72 and c.v > 0.35):
						found += 1
	return float(found) / maxi(n, 1)


func _leaves() -> void:
	# a fixed camera looks down on the road while the car passes
	var car: Car = game.car
	var track: Track = game.track
	var at := int(0.12 * track.line.size())
	var frame := track.start_transform(at)
	game.hud.visible = false
	game.camera.set_process(false)
	var cam: Camera3D = game.camera
	car.place(track.start_transform(at - 11))
	car.brake = 20
	await ticks(420)
	cam.fov = 50
	cam.look_at_from_position(frame * Vector3(0, 7.5, 0.01), frame.origin, frame.basis.z)
	await _shot("1_before")
	var before := get_viewport().get_texture().get_image()
	await ticks(60)
	await RenderingServer.frame_post_draw
	var still := get_viewport().get_texture().get_image()
	car.linear_velocity = frame.basis.z * 24.0
	for i in 170:
		car.linear_velocity = car.global_basis.z * 24.0
		car.throttle = 1
		pilot(24)
		await ticks(1)
		if i == 118:
			await _shot("2_passing")
	await _shot("3_after")
	var after := get_viewport().get_texture().get_image()
	var path0 := _leaf_share(before, cam, frame, 0.15, 1.3)
	var calm := _leaf_share(still, cam, frame, 0.15, 1.3)
	var path1 := _leaf_share(after, cam, frame, 0.15, 1.3)
	var edge1 := _leaf_share(after, cam, frame, 2.6, 5.4)
	check("leaves lie still without a car, share of road before and later", absf(path0 - calm) < path0 * 0.25, "%.4f / %.4f" % [path0, calm])
	check("the car sweeps its path, share before and after", path0 > 0.002 and path1 < path0 * 0.5, "%.4f / %.4f" % [path0, path1])
	check("leaves stay at the sides, share", edge1 > 0.002, "%.4f" % edge1)
	# behind the car, from the side
	car.place(track.start_transform(at))
	game.camera.set_process(true)
	game.camera.mode = 1
	game.camera.snap()
	car.linear_velocity = frame.basis.z * 22.0
	await _drive_for(0.8)
	game.camera.set_process(false)
	cam.fov = 60
	cam.look_at_from_position(car.global_transform * Vector3(2.6, 0.9, -7.5), car.global_transform * Vector3(-0.4, 0.5, 0))
	await _shot("4_wake")


func _place_at(part: float, mode: int) -> void:
	var n: int = game.track.line.size()
	var t: Transform3D = game.track.start_transform(int(part * n))
	game.car.place(t)
	game.car.linear_velocity = t.basis.z * 17.0
	game.camera.mode = mode
	game.hud.camera_name = game.camera.NAMES[mode]
	game.camera.snap()


func _tour() -> void:
	game.hud.show_help = false
	await ticks(60)
	for s: Array in [["1_start", 0.0, 0], ["2_low", 0.2, 1], ["3_side", 0.42, 4], ["4_chase", 0.62, 0], ["5_wheel", 0.8, 3]]:
		_place_at(s[1], s[2])
		await _drive_for(1.7)
		await _shot(s[0])
	# from above: the whole place
	var cam := Camera3D.new()
	game.add_child(cam)
	cam.far = 5000
	cam.fov = 55
	game.hud.visible = false
	cam.look_at_from_position(Vector3(-190, 150, -330), Vector3(150, 0, 40))
	cam.make_current()
	await ticks(20)
	await _shot("6_above")


func _night() -> void:
	var car: Car = game.car
	car.set_paint(1)
	car.set_wing(true)
	game.set_night(true)
	car.set_lights(true)
	await ticks(60)
	await _drive_for(3.0)
	await _shot("7_night")
	await _drive_for(4.0)
	await _shot("7_night_corner")
	car.throttle = 0
	car.steer_input = 0
	car.place(game.track.start_transform(4))
	game.camera.mode = 2
	game.camera.snap()
	game.hud.visible = false
	await ticks(60)
	await _shot("7_night_hood")
	var lit := await _road_light()
	car.set_lights(false)
	var dark := await _road_light()
	check("headlights light the road ahead, brightness on / off", lit > dark * 1.8 and lit > 0.08, "%.3f / %.3f" % [lit, dark])


func _shots() -> void:
	var car: Car = game.car
	await ticks(150)
	await _shot("1_start")
	await _drive_for(4.5)
	await _shot("2_chase")
	game.camera.mode = 1
	await _drive_for(3.5)
	await _shot("3_low_corner")
	game.camera.mode = 4
	game.camera.snap()
	await _drive_for(2.2)
	await _shot("4_trackside")
	game.camera.mode = 3
	car.set_paint(1)
	car.set_wing(true)
	await _drive_for(2.0)
	await _shot("5_wheel")
	game.camera.mode = 2
	await _drive_for(1.5)
	await _shot("6_hood")
	car.throttle = 0
	car.steer_input = 0
	car.place(game.track.start_transform(4))
	await ticks(120)
	car.set_door(1.0, "L")
	car.set_door(1.0, "R")
	game.hud.show_help = false
	game.camera.set_process(false)
	game.camera.global_position = car.global_transform * Vector3(4.2, 1.7, 4.6)
	game.camera.look_at(car.global_transform * Vector3(0, 0.55, 0.1))
	game.camera.fov = 48
	await ticks(20)
	await _shot("8_doors")


func _driver() -> void:
	# do the hands stay on the wheel and the feet on the pedals, at every steering angle
	var car: Car = game.car
	var d: Driver = car.driver
	var size: float = car.spec.driver.scale
	game.hud.visible = false
	car.set_door(1.0, "L")
	await ticks(200)
	var cam: Camera3D = game.camera
	cam.set_process(false)
	var worst := 0.0
	var foot := 0.0
	for step: Array in [["straight", 0.0], ["left", 1.0], ["right", -1.0], ["slight_left", 0.12]]:
		car.steer_input = step[1]
		await ticks(130)
		await get_tree().process_frame
		for side: String in ["Left", "Right"]:
			var spot: Vector3 = d.wheel_frame.affine_inverse() * (d.solved[side + "Hand"] * d.grip_spot[side])
			worst = maxf(worst, Vector2(Vector2(spot.x, spot.z).length() - car.spec.driver.rim / size, spot.y).length() * size)
			foot = maxf(foot, d.solved[side + "Toes"].origin.distance_to(d.solved[side + "Wanted"]) * size)
		var at := car.global_transform
		var face := at * d.eye()
		cam.fov = 50
		cam.look_at_from_position(face + at.basis * (Vector3(1.55, 0.25, 0.75) * (1.0 + size) / 1.8), face + at.basis * (Vector3(0, -0.28, 0.12) * size))
		await _shot("1_side_" + step[0])
	check("hands stay on the steering wheel, worst cm", worst < 0.015, snappedf(worst * 100, 0.1))
	check("feet stay at the pedals, worst cm", foot < 0.015, snappedf(foot * 100, 0.1))
	car.steer_input = 0.12
	d.set_outfit(1)
	await ticks(60)
	await _shot("2_helmet")
	d.set_outfit(2)
	await ticks(10)
	await _shot("2_shirt")
	d.set_outfit(1)
	cam.look_at_from_position(car.global_transform * (d.eye() + Vector3(-0.3, 0.35, 2.3)), car.global_transform * (d.eye() + Vector3(0, -0.15, 0)))
	await _shot("3_front")
	car.set_door(0.0, "L")
	game.camera.mode = 5
	cam.set_process(true)
	game.camera.snap()
	await ticks(20)
	await _shot("4_inside")
	await _drive_for(5.0)
	await _shot("5_inside_driving")
	d.set_outfit(0)
	game.camera.mode = 4
	game.camera.snap()
	await _drive_for(1.5)
	await _shot("6_trackside")
