extends SceneTree
## The worst case for shooting: smoke close by, two explosions and automatic fire. Prints frame costs.
## godot --path games/island --windowed --resolution 1920x1080 -s weapons/tests/bench.gd -- preset=High [out=C:/folder]

var _args := {"preset": "High", "out": ""}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	_run.call_deferred()


func _run() -> void:
	root.get_node("Graphics").apply(_args.preset)
	var range_scene: Node3D = load("res://weapons/range_test.tscn").instantiate()
	root.add_child(range_scene)
	current_scene = range_scene
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	for i in 10:
		await process_frame
	var walker: CharacterBody3D = range_scene.walker
	walker.set_process(false)
	walker.global_position = Vector3(5, 0, -3)
	walker.rotation.y = -0.2
	var gun: Node3D = walker.gun
	await _measure(gun, viewport, "quiet", 3.0, false)
	var grenade: GDScript = load("res://weapons/grenade.gd")
	grenade.throw(range_scene, &"smoke", Vector3(6, 0.3, -9), Vector3.ZERO)
	await _measure(gun, viewport, "smoke thrown", 5.0, false)
	for x: float in [5.0, 9.0]:
		grenade.throw(range_scene, &"frag", Vector3(x, 0.3, -13), Vector3.ZERO, false)
	await _measure(gun, viewport, "", 3.3, false)
	await _measure(gun, viewport, "smoke, 2 explosions, firing", 2.0, true)
	quit()


func _measure(gun: Node3D, viewport: RID, label: String, seconds: float, firing: bool) -> void:
	var times: Array[float] = []
	var frames: Array[float] = []
	var calls := 0
	var triangles := 0
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	var saved := false
	var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() < end:
		gun.refill()
		var now := Time.get_ticks_usec()
		gun.update((now - last) / 1e6, {"trigger": firing})
		frames.append((now - last) / 1000.0)
		last = now
		await process_frame
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		calls = maxi(calls, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		triangles = maxi(triangles, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if firing and not saved and _args.out != "" and Time.get_ticks_msec() > end - 1500:
			saved = true
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/bench_%s.png" % [_args.out, _args.preset])
	if label == "":
		return
	var count := times.size()
	var mean: float = times.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / count
	times.sort()
	frames.remove_at(0)
	var slowest: Array[float] = frames.duplicate()
	slowest.sort()
	print("%s %s [%s]: gpu mean %.2f ms, 95th %.2f ms; frame median %.2f ms, 95th %.2f ms, worst %.1f ms at frame %d; draw calls %d, triangles %.2f M, %.0f fps" % [
		_args.preset, RenderingServer.get_current_rendering_method(), label, mean, times[int(count * 0.95)], slowest[count / 2 - 1],
		slowest[int(count * 0.95) - 1], slowest[-1], frames.find(slowest[-1]), calls, triangles / 1e6, count / seconds])
