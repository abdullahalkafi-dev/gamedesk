extends SceneTree
## How long the game stands still when the graphics quality is changed in the settings. Needs a window.
##
## godot --path games/island --windowed --resolution 1600x900 -s tests/preset_test.gd [-- parts]
## With "parts" it also calls every listener of Graphics.changed by itself and prints the slow ones.

const ORDER := ["Low", "High", "Ultra", "High"]
const WATCH := 3.0                   # seconds looked at after each change
const LIMIT := 250.0                 # milliseconds one frame may take
const ULTRA_LIMIT := 1500.0          # the engine prepares the bounced light the first time it is used


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("Settings").testing = true
	var graphics := root.get_node("Graphics")
	var island: Node = load("res://world/island.tscn").instantiate()
	root.add_child(island)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(Vector3(-24, 6, 14), Vector3(-50, 5, -20))
	camera.current = true
	graphics.apply("High")
	await create_timer(6.0).timeout
	var failed := 0
	for preset: String in ORDER:
		if "parts" in OS.get_cmdline_user_args():
			_parts(graphics, preset)
		var start := Time.get_ticks_usec()
		graphics.apply(preset)
		var call_time := (Time.get_ticks_usec() - start) / 1000.0
		var worst := 0.0
		var slow := 0.0
		var last := start
		while Time.get_ticks_usec() - start < WATCH * 1e6:
			await process_frame
			var frame := (Time.get_ticks_usec() - last) / 1000.0
			last = Time.get_ticks_usec()
			worst = maxf(worst, frame)
			slow += frame if frame > 50.0 else 0.0
		var good := worst <= (ULTRA_LIMIT if preset == "Ultra" else LIMIT)
		failed += int(not good)
		print("%s  to %-6s  call %4.0f ms, longest frame %4.0f ms, slow frames together %5.0f ms" % ["ok  " if good else "FAIL", preset, call_time, worst, slow])
	print("ALL PASSED" if failed == 0 else "%d FAILED" % failed)
	quit(failed)


func _parts(graphics: Node, preset: String) -> void:
	graphics.now = graphics.PRESETS[preset]
	var times := {}
	for connection: Dictionary in graphics.changed.get_connections():
		var start := Time.get_ticks_usec()
		connection.callable.call()
		var name: String = connection.callable.get_object().get_script().resource_path.get_file()
		times[name] = times.get(name, 0.0) + (Time.get_ticks_usec() - start) / 1000.0
	var start := Time.get_ticks_usec()
	graphics.fit_textures()
	times["fit_textures"] = (Time.get_ticks_usec() - start) / 1000.0
	for name: String in times:
		if times[name] > 5.0:
			print("      %s: %.0f ms" % [name, times[name]])
