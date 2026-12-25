extends Node3D
## Look test: walk the yard, switch graphics presets, run the benchmark.
## Command line (after --): --shots=<folder>  --presets=High,Low  --bench

const SHOTS: Array[Array] = [
	[Vector3(-0.6, 1.7, 13), Vector3(0.6, 1.8, -6)], [Vector3(6.4, 1.65, 9.4), Vector3(-6, 1.9, -8)],
	[Vector3(-1.5, 1.6, -12.2), Vector3(9, 2.6, -17)], [Vector3(-7.6, 1.6, 0.5), Vector3(12, 1.3, -1)],
]

var _preset := ""
var _busy := false

@onready var environment: Environment = $Yard/WorldEnvironment.environment
@onready var sun: DirectionalLight3D = $Yard/Sun
@onready var player: Player = $Player
@onready var stats: Label = $UI/Stats
@onready var help: Label = $UI/Help
@onready var report: Label = $UI/Report


func _ready() -> void:
	var renderer_chosen := OS.get_cmdline_args().has("--rendering-method")
	if not GraphicsQuality.has_graphics_card() and not GraphicsQuality.is_light_renderer() and not renderer_chosen:
		GraphicsQuality.restart_with("mobile", get_tree())
		return
	_apply(GraphicsQuality.suggested())
	var presets: Array[String] = GraphicsQuality.NAMES.duplicate()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--presets="):
			presets.assign(arg.trim_prefix("--presets=").split(","))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_take_shots(arg.trim_prefix("--shots="), presets)
		elif arg == "--bench":
			_benchmark(true, presets)


func _apply(preset: String) -> void:
	_preset = preset
	GraphicsQuality.apply(preset, get_viewport(), environment, sun)


func _process(_delta: float) -> void:
	stats.text = "%d FPS   %s%s" % [Engine.get_frames_per_second(), _preset, ", light renderer" if GraphicsQuality.is_light_renderer() else ""]


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.is_echo() or _busy:
		return
	match event.physical_keycode:
		KEY_F1, KEY_F2, KEY_F3, KEY_F4:
			_apply(GraphicsQuality.NAMES[event.physical_keycode - KEY_F1])
		KEY_F5:
			GraphicsQuality.restart_with("forward_plus" if GraphicsQuality.is_light_renderer() else "mobile", get_tree())
		KEY_1, KEY_2:
			player.gun.select(event.physical_keycode - KEY_1)
		KEY_B:
			_benchmark(false, GraphicsQuality.NAMES)
		KEY_H:
			help.visible = not help.visible
		KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			else:
				get_tree().quit()


func _set_free_camera(enabled: bool) -> void:
	_busy = enabled
	player.process_mode = Node.PROCESS_MODE_DISABLED if enabled else Node.PROCESS_MODE_INHERIT
	player.camera.top_level = enabled
	if not enabled:
		player.camera.transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.65, 0))


func _benchmark(quit_after: bool, presets: Array[String]) -> void:
	var before := _preset
	_set_free_camera(true)
	report.hide()
	help.hide()
	var bench := Benchmark.new()
	add_child(bench)
	bench.run(presets, _apply, player.camera)
	var text: String = await bench.finished
	bench.queue_free()
	print(text)
	if quit_after:
		get_tree().quit()
		return
	report.text = text + "\n\nSaved as benchmark.txt next to the game."
	report.show()
	_apply(before)
	_set_free_camera(false)


func _take_shots(folder: String, presets: Array[String]) -> void:
	_set_free_camera(true)
	$UI.hide()
	for preset in presets:
		_apply(preset)
		for i in SHOTS.size():
			player.camera.fov = Gun.HIP_FOV
			player.camera.global_position = SHOTS[i][0]
			player.camera.look_at(SHOTS[i][1])
			for frame in 40:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [folder, preset.to_lower(), i])
	get_tree().quit()
