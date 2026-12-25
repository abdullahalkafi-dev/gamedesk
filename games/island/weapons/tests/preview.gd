extends SceneTree
## Lines up every gun in first person, from the hip and aimed, and saves a picture of each.
## godot --path games/island --windowed --resolution 960x540 -s weapons/tests/preview.gd -- out=C:/folder
##     [guns=m416,akm] [views=hip,aim] [sights=1] [skins=1]

var _args := {"guns": "", "views": "hip,aim", "sights": "0", "skins": "0", "hour": "13"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	_run.call_deferred()


func _run() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	current_scene = scene
	var light: Node = load("res://world/daylight.tscn").instantiate()
	scene.add_child(light)
	light.minutes_per_day = 0.0
	light.hour = float(_args.hour)
	light._apply_graphics()
	scene.add_child(_floor())
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.65, 0)
	camera.near = 0.05
	camera.fov = 78.0
	scene.add_child(camera)
	camera.make_current()
	var gun: Node3D = load("res://weapons/gun.gd").new()
	camera.add_child(gun)
	await _frames(3)
	var wanted: Array = _args.guns.split(",", false)
	for i in gun.guns.size():
		var data: Resource = gun.guns[i]
		if not wanted.is_empty() and not wanted.has(String(data.id)):
			continue
		gun.select(i)
		await _settle(gun, {}, 60)
		for s in (data.sights.size() if _args.sights == "1" else 1):
			for view: String in _args.views.split(","):
				await _settle(gun, {"aim": view == "aim"}, 45)
				await _save("%s_%s%s" % [data.id, view, "_" + data.sights[s] if _args.sights == "1" else ""])
			if _args.sights == "1":
				gun.next_sight()
		if _args.skins == "1":
			await _settle(gun, {}, 45)
			for k in data.skins.size():
				await _save("%s_skin_%d" % [data.id, k])
				gun.next_skin()
				await _frames(4)
	quit()


func _settle(gun: Node3D, input: Dictionary, frames: int) -> void:
	for f in frames:
		gun.update(1.0 / 60.0, input)
		await process_frame


func _frames(count: int) -> void:
	for f in count:
		await process_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_args.out, file])


## Ground and a few far things, so the sights have something to stand against.
func _floor() -> Node3D:
	var node := Node3D.new()
	for box: Array in [[Vector3(200, 0.1, 200), Vector3(0, -0.05, 0), Color(0.42, 0.4, 0.34)],
			[Vector3(1, 1.8, 1), Vector3(0, 0.9, -25), Color(0.75, 0.72, 0.65)],
			[Vector3(8, 4, 1), Vector3(-9, 2, -30), Color(0.5, 0.3, 0.24)],
			[Vector3(6, 3, 6), Vector3(10, 1.5, -18), Color(0.3, 0.38, 0.45)]]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		mesh.mesh.size = box[0]
		mesh.position = box[1]
		var material := StandardMaterial3D.new()
		material.albedo_color = box[2]
		mesh.material_override = material
		node.add_child(mesh)
	return node
