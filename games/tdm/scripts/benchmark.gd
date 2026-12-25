class_name Benchmark
extends Node
## Flies the camera along a fixed route once per preset and records frame times.

const WARMUP := 1.5
const DURATION := 8.0
## Camera position and look target, in metres.
const ROUTE: Array[Array] = [
	[Vector3(-0.6, 1.7, 13), Vector3(0.6, 1.8, -6)], [Vector3(1.5, 1.7, 5), Vector3(3, 1.5, -10)],
	[Vector3(7.2, 1.7, 1), Vector3(12, 1.4, -4)], [Vector3(6, 1.7, -9.5), Vector3(-2, 2.2, -16)],
	[Vector3(-1, 1.7, -14), Vector3(-8, 1.4, -4)], [Vector3(-7, 1.7, -2), Vector3(8, 2.4, 3)],
]

signal finished(report: String)


func run(presets: Array[String], apply: Callable, camera: Camera3D) -> void:
	var lines: Array[String] = [
		"GameDesk look test, %s" % ProjectSettings.get_setting("application/config/version"),
		"GPU: %s" % RenderingServer.get_video_adapter_name(), "CPU: %s" % OS.get_processor_name(),
		"Renderer: %s, window %s" % [RenderingServer.get_current_rendering_method(), get_window().size], "",
		"%-8s %8s %8s %9s" % ["Preset", "avg FPS", "1% low", "GPU ms"],
	]
	var viewport := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	for preset in presets:
		apply.call(preset)
		_place(camera, 0.0)
		await get_tree().create_timer(WARMUP).timeout
		var frames := PackedFloat64Array()
		var gpu := 0.0
		var elapsed := 0.0
		while elapsed < DURATION:
			await get_tree().process_frame
			var dt := get_process_delta_time()
			elapsed += dt
			frames.append(dt)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
			_place(camera, elapsed / DURATION)
		frames.sort()
		var slowest := frames.slice(int(frames.size() * 0.99))
		var slow_sum := 0.0
		for f in slowest:
			slow_sum += f
		lines.append("%-8s %8.0f %8.0f %9.2f" % [preset, frames.size() / elapsed, slowest.size() / slow_sum, gpu / frames.size()])
	RenderingServer.viewport_set_measure_render_time(viewport, false)
	var report := "\n".join(lines)
	var path := OS.get_executable_path().get_base_dir().path_join("benchmark.txt")
	if OS.has_feature("editor"):
		path = "user://benchmark.txt"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(report)
	finished.emit(report)


func _place(camera: Camera3D, t: float) -> void:
	var s := clampf(t, 0.0, 0.9999) * (ROUTE.size() - 1)
	var i := int(s)
	var f := smoothstep(0.0, 1.0, s - i)
	camera.global_position = ROUTE[i][0].lerp(ROUTE[i + 1][0], f)
	camera.look_at(ROUTE[i][1].lerp(ROUTE[i + 1][1], f))
