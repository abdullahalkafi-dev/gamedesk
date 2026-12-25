extends SceneTree
## Takes pictures of any scene. If the scene has no sky, daylight and a grey floor are added.
##
## godot --path games/island --windowed --resolution 1600x900 -s tests/shot.gd -- scene=res://zones/japan/japan.tscn
##     out=C:/folder "cams=0,2,10>0,1,0;5,2,5>0,1,0" [preset=High] [hour=15.5] [rain=0] [fov=70] [frames=60] [floor=0]
## Each camera is "position>target" in metres. Files are named 0.png, 1.png and so on.
## Prints the GPU time and draw calls of every view.

var _args := {"preset": "High", "hour": "15.5", "rain": "0", "fov": "70", "frames": "60", "floor": "1", "cams": "4,2,6>0,1,0"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	_run.call_deferred()


func _run() -> void:
	var graphics := root.get_node("Graphics")
	graphics.apply(_args.preset)
	if _args.has("out"):
		DirAccess.make_dir_recursive_absolute(_args.out)
	var scene: Node = load(_args.scene).instantiate()
	root.add_child(scene)
	current_scene = scene
	if scene.find_children("*", "WorldEnvironment", true, false).is_empty() and not scene is WorldEnvironment:
		var light: Node = load("res://world/daylight.tscn").instantiate()
		root.add_child(light)
		if _args.floor == "1":
			root.add_child(_floor())
	for light in root.find_children("*", "Daylight", true, false):
		light.rain = float(_args.rain)
		light.hour = float(_args.hour)
		light._wet = light.rain
		light._apply_graphics()
	var camera := Camera3D.new()
	camera.fov = float(_args.fov)
	camera.far = 4000.0
	camera.near = 0.05
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(camera)
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var i := 0
	for view: String in _args.cams.split(";", false):
		camera.global_position = _vector(view.get_slice(">", 0))
		camera.look_at(_vector(view.get_slice(">", 1)))
		camera.make_current()
		var gpu := 0.0
		var frames := int(_args.frames)
		for f in frames:
			await process_frame
			camera.make_current()
			if f >= frames - 20:
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport) / 20.0
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%d.png" % [_args.out, i])
		print("view %d  gpu %.2f ms  draw calls %d  triangles %.2f M" % [i, gpu,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
		i += 1
	quit()


func _vector(text: String) -> Vector3:
	var p := text.split_floats(",")
	return Vector3(p[0], p[1], p[2])


func _floor() -> StaticBody3D:
	var body := StaticBody3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = PlaneMesh.new()
	mesh.mesh.size = Vector2(600, 600)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.32, 0.36, 0.26)
	material.roughness = 0.95
	mesh.material_override = material
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	body.add_child(shape)
	return body
