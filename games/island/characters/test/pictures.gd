extends SceneTree
## Takes the review pictures of the people.
##
## godot --path games/island --windowed --resolution 900x900 -s characters/test/pictures.gd -- mode=faces out=C:/folder
## mode: faces (close-ups), line (eight people), clips (three moments of every clip), outfits, seated.
## clips=walk,run limits mode=clips; body=m or f limits faces, clips and outfits.

var _args := {"mode": "line", "clips": "", "body": "m,f", "hour": "15.0"}
var _camera: Camera3D
var _people: Array[Human] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	_run.call_deferred()


func _run() -> void:
	root.get_node("Graphics").apply("High")
	var light: Node = load("res://world/daylight.tscn").instantiate()
	root.add_child(light)
	light.minutes_per_day = 0.0
	light.hour = float(_args.hour)
	light._apply_graphics()
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(200, 200)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.42, 0.42, 0.38)
	ground.material_override = material
	root.add_child(ground)
	_camera = Camera3D.new()
	_camera.near = 0.05
	root.add_child(_camera)
	_camera.make_current()
	await call("_" + _args.mode)
	quit()


func _person(look: Dictionary, at: Vector3, turn := 0.0) -> Human:
	var person := Human.new()
	person.set_look(look)
	root.add_child(person)
	person.position = at
	person.rotation.y = turn
	_people.append(person)
	return person


func _clear() -> void:
	for person in _people:
		person.free()
	_people.clear()


func _look(body: String, face: int, hair: int, skin: int, outfit: String, top := 0, bottom := 0, colour := 0) -> Dictionary:
	return {"body": body, "face": face, "hair": hair, "skin": skin, "outfit": outfit, "top_color": HumanLooks.TOP_COLORS[top],
			"bottom_color": HumanLooks.BOTTOM_COLORS[bottom], "hair_color": HumanLooks.HAIR_COLORS[colour], "team_color": Color(0.75, 0.14, 0.12)}


func _shot(name: String, from: Vector3, to: Vector3, fov: float, frames := 30) -> void:
	_camera.fov = fov
	_camera.position = from
	_camera.look_at(to)
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_args.out, name])
	print("%s  draw calls %d  triangles %d" % [name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


func _faces() -> void:
	var views := {"front": 0.0, "quarter": -0.7, "side": -PI / 2}
	for body: String in _args.body.split(","):
		for face in 3:
			var person := _person(_look(body, face, face, [1, 2, 3][face], "casual", face, 0, face % 3), Vector3.ZERO)
			await process_frame
			await process_frame
			var eyes := person.eye_position()
			for view: String in views:
				person.rotation.y = views[view]
				await _shot("face_%s%d_%s" % [body, face, view], eyes + Vector3(0, 0.0, 0.95), eyes + Vector3(0, -0.035, 0), 24.0)
			_clear()


func _line() -> void:
	var looks := [_look("m", 0, 0, 1, "casual", 0, 0, 0), _look("f", 0, 0, 1, "bangla", 1, 4, 0), _look("m", 1, 1, 3, "bangla", 2, 0, 0),
			_look("f", 1, 2, 0, "japan", 7, 0, 1), _look("m", 2, 2, 0, "japan", 6, 1, 2), _look("f", 2, 1, 4, "casual", 4, 3, 0),
			_look("m", 0, 1, 4, "port", 0, 0, 0), _look("f", 0, 1, 2, "swim", 2, 2, 1)]
	for i in looks.size():
		_person(looks[i], Vector3((i - 3.5) * 0.78, 0, 0))
	await _shot("lineup", Vector3(0, 1.45, 5.6), Vector3(0, 0.92, 0), 36.0, 60)
	await _shot("lineup_side", Vector3(4.4, 1.6, 3.4), Vector3(0, 0.9, 0), 40.0)
	await _shot("lineup_far", Vector3(0, 4.0, 22.0), Vector3(0, 0.9, 0), 20.0)


func _outfits() -> void:
	for body: String in _args.body.split(","):
		for i in HumanLooks.OUTFITS.size():
			_person(_look(body, i % 3, i % 3, i % 5, HumanLooks.OUTFITS[i], [0, 1, 6, 0, 2][i], 0), Vector3((i - 2) * 0.82, 0, 0))
		await _shot("outfits_%s_front" % body, Vector3(0, 1.35, 4.4), Vector3(0, 0.9, 0), 36.0, 40)
		for person in _people:
			person.rotation.y = PI * 0.8
		await _shot("outfits_%s_back" % body, Vector3(0, 1.35, 4.4), Vector3(0, 0.9, 0), 36.0)
		_clear()


func _clips() -> void:
	for body: String in _args.body.split(","):
		var at: Array[Human] = []
		for i in 3:
			var person := _person(_look(body, 0, 0, 1, "casual", 1 if body == "f" else 0, 0), Vector3((i - 1) * 1.9, 0, 0), 1.05)
			person.set_process(false)
			(person.find_children("*", "AnimationTree", true, false)[0] as AnimationTree).active = false
			at.append(person)
		var player: AnimationPlayer = at[0].find_children("*", "AnimationPlayer", true, false)[0]
		var names := player.get_animation_list() if _args.clips == "" else PackedStringArray(_args.clips.split(","))
		for clip in names:
			if clip == "RESET":
				continue
			var length := player.get_animation(clip).length
			for i in 3:
				var p: AnimationPlayer = at[i].find_children("*", "AnimationPlayer", true, false)[0]
				p.play(clip)
				p.seek(length * [0.1, 0.4, 0.72][i], true)
				p.pause()
			await _shot("clip_%s_%s" % [body, clip], Vector3(0, 1.7, 5.6), Vector3(0, 0.75, 0), 36.0, 6)
		_clear()


func _seated() -> void:
	var seat := MeshInstance3D.new()
	seat.mesh = BoxMesh.new()
	seat.mesh.size = Vector3(2.2, 0.46, 0.45)
	seat.position = Vector3(0, 0.23, -0.15)
	root.add_child(seat)
	for i in 2:
		var person := _person(_look("m" if i == 0 else "f", 0, 0, 1 + i, "casual", i, 0), Vector3(i * 1.0 - 0.5, 0, 0))
		person.set_motion("sit", Vector2.ZERO)
	await _shot("seated_front", Vector3(0.4, 1.3, 2.8), Vector3(0, 0.75, 0), 40.0, 60)
	await _shot("seated_side", Vector3(3.0, 1.1, 0.5), Vector3(0, 0.7, 0), 40.0)
	for person in _people:
		person.set_motion("drive", Vector2.ZERO)
	await _shot("driving", Vector3(1.8, 1.4, 2.4), Vector3(0, 0.75, 0), 40.0, 60)
