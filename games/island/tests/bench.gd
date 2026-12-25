extends SceneTree
## Flies a fixed route through every place of the island and prints what each place costs.
##
## python tools/gpu.py --alone -- godot --path games/island --windowed --resolution 1920x1080
##     -s tests/bench.gd -- [preset=High] [res=1920x1080] [scale=] [hour=15.5] [only=bazaar,port] [out=C:/folder]
##     [off=plants,grass,near,shadow,cars]
## "off" stops plant sorting, grass filling, the places' "Near" switching or the sun's shadow, or takes away the
## cars that are parked for everybody, to find what costs.
## "out" also saves one picture from the middle of every part and every frame time (frames.csv).

## name, seconds, from, to, look at. Points are [x, height above the ground, z].
## "ahead" looks along the way, "spin" turns once around.
const ROUTE: Array[Array] = [
	["bazaar", 4.0, [-75, 1.7, 40], [-20, 1.7, 15], [30, 3, 0]],
	["bazaar turn", 3.0, [-40, 1.7, 25], [-40, 1.7, 25], "spin"],
	["drive north", 6.0, [-232, 1.6, -90], [-322, 1.6, -235], "ahead"],
	["japan village", 6.0, [-330, 1.7, -300], [-290, 1.7, -420], [-300, 3, -480]],
	["japan turn", 3.0, [-300, 1.7, -380], [-300, 1.7, -380], "spin"],
	["bamboo", 4.0, [-520, 1.7, -400], [-475, 1.7, -440], "ahead"],
	["waterfall", 4.0, [-50, 3.0, -555], [-62, 3.0, -580], [-60, 18, -640]],
	["sakura river", 5.0, [95, 2.2, -90], [88, 2.2, 10], [120, 1, 90]],
	["pine forest", 4.0, [20, 1.7, -770], [80, 1.7, -790], "ahead"],
	["port", 5.0, [520, 2.0, 120], [640, 6.0, 140], [700, 2, 130]],
	["beach", 4.0, [640, 2.0, 700], [700, 2.0, 700], [800, 0, 760]],
	["drive south", 7.0, [-172, 1.6, 510], [0, 1.6, 545], "ahead"],
	["bangla street", 6.0, [-350, 1.7, 520], [-300, 1.7, 470], "ahead"],
	["bangla worst", 4.0, [-335, 1.8, 538], [-335, 1.8, 538], [-300, 1.7, 470]],
	["camp yard", 4.0, [735, 1.7, -470], [690, 1.7, -440], [560, 42, -452]],
	["camp west", 3.0, [752, 9.0, -452], [752, 9.0, -452], [500, 42, -450]],
	["mansion", 4.0, [-690, 1.7, 75], [-720, 1.7, 65], [-745, 5, 58]],
]
const WARM_SECONDS := 3.0
const HITCH_MS := 25.0

var _args := {"preset": "High", "res": "1920x1080", "scale": "", "hour": "15.5", "only": "", "out": "", "off": ""}
var _marks := {"process": 0, "tick": 0}
var _sums := {"process": 0.0, "physics": 0.0}
var _camera: Camera3D
var _terrain: Node
var _viewport: RID
var _frames: Array[String] = ["place,frame_ms,gpu_ms,process_ms,physics_ms,render_ms,draws,triangles"]


class Stamp extends Node:
	var on_process: Callable
	var on_physics: Callable

	func _process(_delta: float) -> void:
		if on_process:
			on_process.call()

	func _physics_process(_delta: float) -> void:
		if on_physics:
			on_physics.call()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	_run.call_deferred()


func _run() -> void:
	var size: PackedFloat64Array = String(_args.res).split_floats("x")
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(Vector2i(int(size[0]), int(size[1])))
	DisplayServer.window_set_position(DisplayServer.screen_get_position())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.get_node("Settings").set_value("preset", _args.preset)
	if _args.scale != "":
		root.get_node("Settings").set_value("render_scale", float(_args.scale))

	var began := Time.get_ticks_msec()
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await RenderingServer.frame_post_draw
	while main.get("loading") == true:
		await process_frame
	var load_seconds := (Time.get_ticks_msec() - began) / 1000.0
	root.get_node("Net").play_alone()
	var daylight: Node = main.get_node("Island/Daylight")
	daylight.hour = float(_args.hour)
	_terrain = main.get_node("Island/Terrain")

	_camera = Camera3D.new()
	_camera.fov = 74.0
	_camera.far = 4000.0
	_camera.near = 0.1
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(_camera)
	_viewport = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_viewport, true)
	_add_stamps()

	_pose(ROUTE[0], 0.0)
	await _wait(WARM_SECONDS)
	while main.get_node("Island/Places").loading:
		await process_frame
	_switch_off(main, String(_args.off).split(",", false))
	var only: PackedStringArray = String(_args.only).split(",", false)
	var rows: Array[String] = []
	var all: Array[float] = []
	for part: Array in ROUTE:
		if only.is_empty() or part[0] in only:
			rows.append(await _fly(part, all))
	print("\npreset %s, %s window, 3D scale %.2f, hour %s, %s" % [_args.preset, _args.res, root.scaling_3d_scale, _args.hour, RenderingServer.get_video_adapter_name()])
	print("load %.1f s, video memory %.0f MB (textures %.0f MB, buffers %.0f MB)" % [load_seconds,
		_mb(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED), _mb(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED), _mb(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)])
	print("| place | GPU ms | GPU worst | process | physics | render | frame avg | 95 % | worst | >25 ms | draws | triangles M |")
	print("|---|---|---|---|---|---|---|---|---|---|---|---|")
	for row in rows:
		print(row)
	all.sort()
	print("whole route: %d frames, average %.1f ms, 99 %% %.1f ms, worst %.1f ms, %d above %.0f ms" % [all.size(), _average(all),
		all[int(all.size() * 0.99)], all[-1], all.filter(func(ms: float) -> bool: return ms > HITCH_MS).size(), HITCH_MS])
	if _args.out != "":
		FileAccess.open(String(_args.out).path_join("frames.csv"), FileAccess.WRITE).store_string("\n".join(_frames))
	quit()


func _switch_off(main: Node, parts: PackedStringArray) -> void:
	var stopped: Array[Node] = []
	for field in main.get_node("Island/Planting").get_children():
		if ("grass" if String(field.name).begins_with("grass_") else "plants") in parts:
			stopped.append(field)
	if "near" in parts:
		stopped.append_array(main.get_node("Island/Places").get_children())
	for node in stopped:
		node.set_process(false)
	if "cars" in parts:
		var parking := main.get_node("Island/Parking")
		for spot: Array in parking.CARS:
			parking.get_node(String(spot[0])).queue_free()
	if "shadow" in parts:
		main.get_node("Island/Daylight").find_children("*", "DirectionalLight3D", true, false).map(func(sun: DirectionalLight3D) -> void:
			sun.shadow_enabled = false)


func _add_stamps() -> void:
	var first := Stamp.new()
	first.process_priority = -1000000
	first.process_physics_priority = -1000000
	first.on_physics = func() -> void:
		_close_tick()
		_marks.tick = Time.get_ticks_usec()
	first.on_process = func() -> void:
		_close_tick()
		_marks.process = Time.get_ticks_usec()
	root.add_child(first)
	var last := Stamp.new()
	last.process_priority = 1000000
	last.on_process = func() -> void:
		_sums.process += (Time.get_ticks_usec() - _marks.process) / 1000.0
	root.add_child(last)


## A tick lasts until the next tick or the frame's process step, so it includes the physics engine's step.
func _close_tick() -> void:
	if _marks.tick > 0:
		_sums.physics += (Time.get_ticks_usec() - _marks.tick) / 1000.0
		_marks.tick = 0


func _fly(part: Array, all: Array[float]) -> String:
	var times: Array[float] = []
	var sum := {"gpu": 0.0, "process": 0.0, "physics": 0.0, "render": 0.0}
	var gpu_worst := 0.0
	var draws := 0
	var triangles := 0
	var seconds: float = part[1]
	_pose(part, 0.0)
	# The jump from the last place is not part of walking or driving.
	await _wait(0.5)
	var start := Time.get_ticks_usec()
	var before := start
	var pictured := false
	_sums = {"process": 0.0, "physics": 0.0}
	while before - start < seconds * 1e6:
		_pose(part, (before - start) / (seconds * 1e6))
		await process_frame
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var ms := (now - before) / 1000.0
		before = now
		var gpu := RenderingServer.viewport_get_measured_render_time_gpu(_viewport)
		var render := RenderingServer.viewport_get_measured_render_time_cpu(_viewport) + RenderingServer.get_frame_setup_time_cpu()
		var drawn := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var shapes := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		times.append(ms)
		sum.gpu += gpu
		sum.render += render
		sum.process += _sums.process
		sum.physics += _sums.physics
		gpu_worst = maxf(gpu_worst, gpu)
		draws = maxi(draws, drawn)
		triangles = maxi(triangles, shapes)
		_frames.append("%s,%.2f,%.2f,%.2f,%.2f,%.2f,%d,%d" % [part[0], ms, gpu, _sums.process, _sums.physics, render, drawn, shapes])
		_sums = {"process": 0.0, "physics": 0.0}
		if _args.out != "" and not pictured and now - start > seconds * 5e5:
			pictured = true
			root.get_texture().get_image().save_png("%s/%s.png" % [_args.out, String(part[0]).replace(" ", "_")])
			before = Time.get_ticks_usec()
	all.append_array(times)
	var n := times.size()
	times.sort()
	return "| %s | %.1f | %.1f | %.2f | %.2f | %.2f | %.1f | %.1f | %.1f | %d | %d | %.2f |" % [part[0], sum.gpu / n, gpu_worst,
		sum.process / n, sum.physics / n, sum.render / n, _average(times), times[int(n * 0.95)], times[-1],
		times.filter(func(ms: float) -> bool: return ms > HITCH_MS).size(), draws, triangles / 1e6]


func _pose(part: Array, share: float) -> void:
	var from := _point(part[2])
	var to := _point(part[3])
	var at := from.lerp(to, share)
	at.y = _ground(at.x, at.z) + lerpf(part[2][1], part[3][1], share)
	_camera.global_position = at
	if part[4] is Array:
		_camera.look_at(_point(part[4]))
	elif part[4] == "spin":
		_camera.rotation = Vector3(0, share * TAU, 0)
	else:
		_camera.look_at(at + (to - from).normalized() * 10.0)
	_camera.make_current()


func _point(p: Array) -> Vector3:
	return Vector3(p[0], _ground(p[0], p[2]) + p[1], p[2])


func _ground(x: float, z: float) -> float:
	return maxf(_terrain.height_at(x, z), 0.0)


func _wait(seconds: float) -> void:
	var until := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < until:
		_camera.make_current()
		await process_frame


func _mb(kind: RenderingServer.RenderingInfo) -> float:
	return RenderingServer.get_rendering_info(kind) / 1048576.0


func _average(values: Array[float]) -> float:
	var sum := 0.0
	for v in values:
		sum += v
	return sum / values.size()
