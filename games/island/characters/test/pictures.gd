extends SceneTree
## Takes the review pictures of the people.
##
## godot --path games/island --windowed --resolution 900x900 -s characters/test/pictures.gd -- mode=faces out=C:/folder
## mode: faces (close-ups), line (eight people), clips (three moments of every clip), outfits, seated,
## weapons (held guns, aiming up and down), play (every movement state through Human's own blending),
## hats (the unlocked hats and clothes colours), covered (hair under them), uniforms, falls, feet, held, talk, poses, cloth, caps, motion, lods, fingers, cost, tactical (the ready-made tactical woman from all sides and in play poses), light (pale and dark skin, hair and T-shirt shoulders facing the sun and away from it; try hour=12 and 17.8).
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


func _tactical() -> void:
	var person := _person(_look("f", 0, 0, 0, "tactical"), Vector3.ZERO)
	person.set_look(HumanLooks.TACTICAL_WOMAN)
	person.look_ahead()
	for view: Array in [["front", 0.0], ["side", -PI / 2.0], ["back", PI], ["quarter", -0.6]]:
		person.rotation.y = view[1]
		await _shot("tac_%s" % view[0], Vector3(0, 1.0, 2.8), Vector3(0, 0.85, 0), 37.0)
	person.rotation.y = 0.0
	await _shot("tac_face", Vector3(0.12, 1.57, 0.85), Vector3(0, 1.55, 0), 30.0)
	person.rotation.y = -PI / 2.0
	await _shot("tac_face_side", Vector3(0, 1.57, 0.95), Vector3(0, 1.53, 0), 34.0)
	person.rotation.y = PI
	await _shot("tac_play", Vector3(0.3, 1.9, 4.0), Vector3(0, 1.0, 0), 40.0)
	for pose: Array in [["run", "ground", Vector2(0, 4.2), &"none"], ["crouch", "crouch", Vector2.ZERO, &"none"],
			["aim", "ground", Vector2.ZERO, &"rifle"], ["sit", "sit", Vector2.ZERO, &"none"], ["drive", "drive", Vector2.ZERO, &"none"]]:
		person.rotation.y = -1.0
		person.set_motion(pose[1], pose[2])
		var data: GunData = load("res://weapons/m416.tres") if pose[3] == &"rifle" else null
		person.set_weapon(pose[3], data)
		var gun: Node3D = null
		if data:
			gun = load("res://weapons/gun_view.gd").new()
			person.hand_socket().add_child(gun)
			gun.show_gun(&"m416", 0, &"iron")
		await _shot("tac_%s" % pose[0], Vector3(0, 1.15, 2.6), Vector3(0, 0.8, 0), 40.0, 70)
		if gun:
			gun.queue_free()


## Every hair style of both bodies under the cap and under the straw hat.
func _covered() -> void:
	for body: String in _args.body.split(","):
		for hat: String in ["", "hat_straw"]:
			for i in 4:
				var look := _look(body, i, i, 1, "port")
				look["hat"] = hat
				var person := _person(look, Vector3((i - 1.5) * 0.45, 0, 0))
				(person.find_children("CAP", "MeshInstance3D", true, false)[0] as MeshInstance3D).visible = hat == ""
				# the port outfit picks its own hair, so show each style in turn
				for part: MeshInstance3D in person.find_children("HAIR_*", "MeshInstance3D", true, false):
					part.visible = part.name == "HAIR_" + HumanLooks.HAIR[body][i]
			var name := "cap" if hat == "" else "straw"
			for view: Array in [["front", 0.0], ["side", PI / 2], ["back", PI * 0.85]]:
				for person in _people:
					person.rotation.y = view[1]
				await _shot("covered_%s_%s_%s" % [body, name, view[0]], Vector3(0, 1.75, 2.0), Vector3(0, 1.62, 0), 30.0, 30)
			_clear()


func _hats() -> void:
	var colours: Array = HumanLooks.REWARD_COLORS.values()
	for i in 4:
		var look := _look("m" if i < 2 else "f", i, i, i, "port" if i == 1 else "casual")
		look.merge({"hat": HumanLooks.HATS[i % 2], "top_color": colours[i % 3]}, true)
		_person(look, Vector3((i - 1.5) * 0.6, 0, 0))
	await _shot("hats_front", Vector3(0, 1.75, 2.4), Vector3(0, 1.5, 0), 34.0, 60)
	await _shot("hats_side", Vector3(2.4, 1.75, 1.7), Vector3(0, 1.45, 0), 34.0)


func _light() -> void:
	var skins := [0, 0, 1, 3]
	for i in skins.size():
		_person(_look("f" if i % 2 == 0 else "m", i, [1, 0, 0, 3][i], skins[i], "casual", [3, 1, 0, 2][i]), Vector3((i - 1.5) * 0.6, 0, 0))
	for side: Array in [["front", 0.0], ["turned", PI]]:
		var turn := Basis(Vector3.UP, side[1])
		for person in _people:
			person.position = turn * Vector3((_people.find(person) - 1.5) * 0.6, 0, 0)
			person.rotation.y = side[1]
		await _shot("light_%s_%s_heads" % [side[0], _args.hour], turn * Vector3(0, 1.62, 2.3), Vector3(0, 1.48, 0), 34.0, 60)
		await _shot("light_%s_%s_shoulders" % [side[0], _args.hour], turn * Vector3(1.6, 1.7, 1.8), Vector3(0, 1.3, 0), 36.0)


## Every face from the front, three quarters and the side at one metre, lit from two sides, and in full at three.
func _faces() -> void:
	var views := {"front": 0.0, "quarter": -0.7, "side": -PI / 2}
	for body: String in _args.body.split(","):
		for face: int in HumanLooks.FACES[body]:
			var person := _person(_look(body, face, face % 4, [1, 2, 2, 0, 3, 1][face % 6], "casual", face, face % 3, face % 2), Vector3.ZERO)
			await process_frame
			await process_frame
			var eyes := person.eye_position()
			for light: Array in [["a", 0.0], ["b", PI]]:
				var turn := Basis(Vector3.UP, light[1])
				for view: String in views:
					person.rotation.y = light[1] + views[view]
					await _shot("face_%s%d_%s_%s" % [body, face, light[0], view], turn * Vector3(0, eyes.y, 0.95),
							Vector3(0, eyes.y - 0.04, 0), 22.0, 14)
			person.rotation.y = -0.35
			await _shot("full_%s%d" % [body, face], Vector3(0, 1.4, 3.0), Vector3(0, 0.9, 0), 36.0, 14)
			_clear()


func _line() -> void:
	root.add_child((load("res://characters/test/lineup.tscn") as PackedScene).instantiate())
	await _shot("lineup", Vector3(0, 1.45, 5.6), Vector3(0, 0.92, 0), 36.0, 60)
	await _shot("lineup_side", Vector3(4.4, 1.6, 3.4), Vector3(0, 0.9, 0), 40.0)
	await _shot("lineup_far", Vector3(0, 4.0, 22.0), Vector3(0, 0.9, 0), 20.0)


func _outfits() -> void:
	for body: String in _args.body.split(","):
		for i in HumanLooks.OUTFITS.size():
			_person(_look(body, i, i % 4, i % 5, HumanLooks.OUTFITS[i], [0, 1, 6, 0, 2][i], 0), Vector3((i - 2) * 0.82, 0, 0))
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


## The ten guns as other players see them; guns=m416,akm limits it, views=front,side,up,down,left picks them.
func _weapons() -> void:
	var views := {"front": [Vector3(0.7, 1.55, 1.5), Vector3(0, 1.3, 0.2), 0.0], "side": [Vector3(-1.7, 1.45, 0.3), Vector3(0, 1.3, 0.3), 0.0],
			"left": [Vector3(1.6, 1.5, 0.6), Vector3(0, 1.3, 0.3), 0.0], "up": [Vector3(-1.9, 1.45, 0.3), Vector3(0, 1.4, 0.3), 0.7],
			"down": [Vector3(-1.9, 1.45, 0.3), Vector3(0, 1.2, 0.3), -0.7], "run": [Vector3(-1.7, 1.45, 0.6), Vector3(0, 1.2, 0.2), 0.0],
			"runfront": [Vector3(0.7, 1.5, 1.8), Vector3(0, 1.2, 0.2), 0.0], "low": [Vector3(0.7, 1.5, 1.8), Vector3(0, 1.2, 0.2), 0.0]}
	var wanted: PackedStringArray = _args.get("views", "front,side,left").split(",")
	var ids: PackedStringArray = _args.get("guns", "m416,akm,aug,m24,shotgun,ump,bizon,p90,mac10,deagle").split(",")
	for body: String in _args.body.split(","):
		for id: String in ids:
			var person := _person(_look(body, 0, 0, 1, "port"), Vector3.ZERO)
			var data: Resource = load("res://weapons/%s.tres" % id)
			person.set_weapon(data.kind, data)
			var view: Node3D = load("res://weapons/gun_view.gd").new()
			person.hand_socket().add_child(view)
			view.show_gun(id, 0, &"iron")
			for moment: String in wanted:
				var running := moment.begins_with("run")
				person.aiming = moment != "low"
				person.set_motion("ground", Vector2(0, 5.5 if running else 0.0))
				person.set_aim(views[moment][2])
				await _shot("gun_%s_%s_%s" % [body, id, moment], views[moment][0], views[moment][1], 36.0, 40)
			_clear()


func _play() -> void:
	var steps := [["ground", Vector2.ZERO], ["ground", Vector2(0, 1.0)], ["ground", Vector2(0, 3.0)], ["ground", Vector2(2.0, 2.0)],
			["ground", Vector2(-3.2, 0)], ["crouch", Vector2(0, 1.8)], ["prone", Vector2(0, 0.8)], ["air", Vector2.ZERO], ["ground", Vector2.ZERO],
			["swim", Vector2(0, 1.8)], ["swim", Vector2.ZERO], ["sit_ground", Vector2.ZERO], ["slide", Vector2(0, 5)], ["drive", Vector2.ZERO],
			["dead", Vector2(0, -1)]]
	var person := _person(_look("f", 1, 1, 2, "casual", 1), Vector3.ZERO, 1.0)
	var friend := _person(_look("m", 0, 0, 1, "japan", 6), Vector3(1.2, 0, 0.3), -0.6)
	friend.set_talking(1.0)
	for i in steps.size():
		person.set_motion(steps[i][0], steps[i][1])
		friend.look_at_point(person.eye_position())
		await _shot("play_%02d_%s" % [i, steps[i][0]], Vector3(0.6, 1.5, 3.4), Vector3(0.4, 0.8, 0), 40.0, 70)
	person.set_motion("ground", Vector2.ZERO)
	for gesture: String in ["wave", "dance_2", "reload", "bow"]:
		person.play_gesture(gesture)
		friend.look_at_point(person.eye_position())
		await _shot("play_g_%s" % gesture, Vector3(0.6, 1.5, 3.4), Vector3(0.4, 0.8, 0), 40.0, 50)
	person.set_first_person(true)
	friend.set_look({"outfit": "swim", "face": 2, "body": "f"})
	await _shot("play_z_first_person", Vector3(0.6, 1.5, 3.4), Vector3(0.4, 0.8, 0), 40.0, 90)


## Both uniforms, front and back.
func _uniforms() -> void:
	for body: String in _args.body.split(","):
		var guard := _look(body, 0, 0, 1, "guard", 0, 0)
		guard.merge({"top_color": Color(0.36, 0.34, 0.22), "bottom_color": Color(0.22, 0.21, 0.14), "team_color": Color(0.20, 0.24, 0.12)}, true)
		for i in 2:
			_person(guard if i == 0 else _look(body, 1, 0, 2, "port"), Vector3(i * 0.9 - 0.45, 0, 0))
		for view: Array in [["front", 0.25], ["back", PI - 0.4]]:
			for person in _people:
				person.rotation.y = view[1]
			await _shot("uniform_%s_%s" % [body, view[0]], Vector3(0, 1.4, 2.7), Vector3(0, 1.0, 0), 40.0, 40)
		_clear()


## Every way of falling, in moments, on flat ground.
func _falls() -> void:
	var at := Vector3.ZERO
	for way: Array in [["back", Vector2(0, 1)], ["front", Vector2(0, -1)], ["left", Vector2(-1, 0)], ["right", Vector2(1, 0)]]:
		var person := _person(_look("m", 0, 0, 1, "casual", 1), at, 1.1)
		for i in 20:
			await process_frame
		person.set_motion("dead", way[1])
		var passed := 0.0
		for moment: float in [0.4, 0.75, 1.8]:
			while passed < moment:
				await process_frame
				passed += root.get_process_delta_time()
			await _shot("fall_%s_%03d" % [way[0], int(moment * 100.0)], Vector3(2.2, 1.6, 2.6), Vector3(0, 0.55, 0), 40.0, 1)
		_clear()


## Standing on a slope and on a step, then turned round in small moments.
func _feet() -> void:
	for spec: Array in [[Vector3(0.0, 0.0, 0.0), 0.22, Vector3(1.6, 0.2, 1.6)], [Vector3(0.17, 0.07, 0.0), 0.0, Vector3(0.3, 0.14, 0.6)]]:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = spec[2]
		var mesh := MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		mesh.mesh.size = spec[2]
		body.add_child(shape)
		body.add_child(mesh)
		body.position = spec[0] + (Vector3(0, -0.09, 0) if spec[1] != 0.0 else Vector3.ZERO)
		body.rotation.z = spec[1]
		root.add_child(body)
		var person := _person(_look("m", 0, 0, 1, "casual"), Vector3.ZERO)
		var name := "slope" if spec[1] != 0.0 else "step"
		await _shot("feet_%s_front" % name, Vector3(0, 0.7, 2.2), Vector3(0, 0.5, 0), 36.0, 60)
		for i in 4:
			person.rotation.y += 0.45
			await _shot("feet_%s_turn%d" % [name, i], Vector3(0, 0.7, 2.2), Vector3(0, 0.5, 0), 36.0, 5)
		_clear()
		body.free()


## The torch, cup and rod, seen from outside and by the one holding them.
func _held() -> void:
	var kinds := ["torch", "cup", "rod"]
	for i in kinds.size():
		var person := _person(_look("f" if i == 1 else "m", 0, 0, 1, "casual", i), Vector3((i - 1) * 1.0, 0, 0), 0.5)
		person.hold(kinds[i])
	await _shot("held_front", Vector3(0, 1.35, 3.3), Vector3(0, 0.95, 0), 40.0, 60)
	await _shot("held_side", Vector3(3.0, 1.3, 1.2), Vector3(0, 0.95, 0), 38.0)
	await _shot("held_close", Vector3(-1.2, 1.1, 0.9), Vector3(-1.15, 0.9, 0.2), 36.0)
	_clear()
	var arms: Node3D = load("res://characters/arms.gd").new()
	_camera.add_child(arms)
	arms.setup(_look("m", 0, 0, 1, "casual"))
	_camera.position = Vector3(0, 1.6, 0)
	_camera.rotation = Vector3.ZERO
	_camera.fov = 70.0
	for kind: String in kinds:
		arms.hold_thing(kind)
		for i in 30:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/held_first_%s.png" % [_args.out, kind])
	arms.free()


## Two talking and a third listening, close up.
func _talk() -> void:
	var a := _person(_look("f", 1, 2, 1, "casual", 1), Vector3(-0.45, 0, 0), 0.5)
	var b := _person(_look("m", 0, 0, 2, "casual", 0), Vector3(0.45, 0, 0), -0.5)
	var c := _person(_look("f", 3, 1, 0, "bangla", 2), Vector3(0, 0, -0.55))
	a.set_talking(0.9)
	for i in 4:
		await _shot("talk_%d" % i, Vector3(0, 1.55, 1.9), Vector3(0, 1.45, 0), 30.0, 12 if i else 90)
	a.look_at_point(a.eye_position() + a.global_basis.z)
	for i in 4:
		await _shot("lips_%d" % i, a.eye_position() + a.global_basis.z * 0.55, a.eye_position() + Vector3(0, -0.04, 0), 26.0, 7 if i else 40)


## Every outfit in every movement state, to find skin or hair that comes through clothes.
func _poses() -> void:
	var states := {"walk": ["ground", Vector2(0, 1.6)], "run": ["ground", Vector2(0, 4.2)], "crouch": ["crouch", Vector2.ZERO],
			"prone": ["prone", Vector2.ZERO], "drive": ["drive", Vector2.ZERO], "swim": ["swim", Vector2(0, 1.8)],
			"aim": ["ground", Vector2.ZERO], "wave": ["ground", Vector2.ZERO], "bow": ["ground", Vector2.ZERO], "cheer": ["ground", Vector2.ZERO]}
	var wanted: PackedStringArray = _args.clips.split(",") if _args.clips else PackedStringArray(states.keys())
	var outfits := ["casual", "bangla", "japan", "port", "guard", "swim"]
	for body: String in _args.body.split(","):
		for name: String in wanted:
			for i in outfits.size():
				var person := _person(_look(body, i % 6, i % 4, i % 5, outfits[i], [0, 1, 6, 0, 2, 3][i], 0),
						Vector3((i % 3 - 1) * 1.5, 0, -(i / 3) * 1.8), 1.0)
				if name == "aim":
					person.set_weapon(&"rifle")
				person.set_motion(states[name][0], states[name][1])
			var passed := 0.0
			var played := false
			while passed < 0.9:
				await process_frame
				passed += root.get_process_delta_time()
				if not played:
					for person in _people:
						person.play_gesture(name)
					played = true
			await _shot("pose_%s_%s" % [body, name], Vector3(0.3, 2.3, 3.7), Vector3(0, 0.65, -0.7), 45.0, 1)
			_clear()


## GPU time of eight people, as the difference to the same view without them.
func _cost() -> void:
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	_camera.position = Vector3(0, 1.6, 4.6)
	_camera.look_at(Vector3(0, 0.9, 0))
	var times: Array[float] = []
	for count: int in [0, 8]:
		for i in count:
			_person(_look("m" if i % 2 == 0 else "f", i % 6, i % 4, i % 5, ["casual", "bangla", "japan", "port", "guard"][i % 5]),
					Vector3((i % 4 - 1.5) * 0.9, 0, -(i / 4) * 1.4))
		for i in 90:
			await process_frame
		var sum := 0.0
		for i in 120:
			await process_frame
			sum += RenderingServer.viewport_get_measured_render_time_gpu(view)
		times.append(sum / 120.0)
		print("people %d  GPU %.2f ms  triangles %d" % [count, times.back(),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	print("eight people: %.2f ms" % (times[1] - times[0]))


## Cloth, shoes and faces close up.
func _cloth() -> void:
	var outfits := ["casual", "bangla", "japan", "guard"]
	for body: String in _args.body.split(","):
		for i in outfits.size():
			var look := _look(body, i, i, i % 3, outfits[i], [0, 1, 6, 0][i], 0)
			if outfits[i] == "guard":
				look.merge({"top_color": Color(0.36, 0.34, 0.22), "bottom_color": Color(0.22, 0.21, 0.14), "team_color": Color(0.20, 0.24, 0.12)}, true)
			var person := _person(look, Vector3.ZERO, 0.35)
			await _shot("cloth_%s%d_top" % [body, i], Vector3(0, 1.4, 1.35), Vector3(0, 1.18, 0), 34.0, 60)
			await _shot("cloth_%s%d_low" % [body, i], Vector3(0, 0.9, 1.7), Vector3(0, 0.5, 0), 34.0)
			person.look_at_point(Vector3(0, 1.55, 2.0))
			person.rotation.y = 0.0
			person.set_talking(0.9 if i % 2 else 0.0)
			await _shot("cloth_%s%d_face" % [body, i], Vector3(0, person.eye_position().y, 0.6),
					Vector3(0, person.eye_position().y - 0.04, 0), 24.0, 40)
			person.rotation.y = PI * 0.85
			person.look_ahead()
			await _shot("cloth_%s%d_back" % [body, i], Vector3(0, 1.3, 2.0), Vector3(0, 0.95, 0), 36.0)
			_clear()


## Caps close up, with and without the hair, to see what shows round the peak.
func _caps() -> void:
	for body: String in _args.body.split(","):
		var person := _person(_look(body, 0, 0, 1, "port"), Vector3.ZERO)
		person.look_ahead()
		var eye := person.eye_position().y
		for view: Array in [["front", 0.0, 0.0], ["below", 0.0, -0.25], ["side", PI / 2, 0.0]]:
			person.rotation.y = view[1]
			await _shot("cap_%s_%s" % [body, view[0]], Vector3(0, eye + view[2], 0.75), Vector3(0, eye + 0.04, 0), 26.0, 40)
		(person.find_children("HAIR_" + HumanLooks.HAIR[body][3 if body == "m" else 1], "MeshInstance3D", true, false)[0] as MeshInstance3D).visible = false
		person.rotation.y = 0.0
		await _shot("cap_%s_zbald" % body, Vector3(0, eye, 0.75), Vector3(0, eye + 0.04, 0), 26.0, 20)
		_clear()


## Strips of eight moments of every change of movement, from the side and the front. Run with --fixed-fps 30.
func _motion() -> void:
	var walk := Vector2(0, 1.6)
	var still := Vector2.ZERO
	# name: seconds shown, state and velocity before, state and velocity after the change at a quarter of the time
	var scenes := {"start": [1.4, "ground", still, "ground", walk], "stop": [1.4, "ground", walk, "ground", still],
			"turn": [1.4, "ground", still, "ground", still], "strafe": [1.4, "ground", still, "ground", Vector2(1.8, 0)],
			"run": [1.4, "ground", walk, "ground", Vector2(0, 4.2)], "jump": [1.6, "ground", still, "air", still],
			"crouch": [1.2, "ground", still, "crouch", still], "gun": [1.0, "ground", still, "ground", still],
			"reload": [2.4, "ground", still, "ground", still], "sit": [1.4, "ground", still, "sit", still]}
	var wanted: PackedStringArray = _args.clips.split(",") if _args.clips else PackedStringArray(scenes.keys())
	for name: String in wanted:
		var scene: Array = scenes[name]
		for view: Array in [["side", Vector3(3.4, 0.2, 0)], ["front", Vector3(0, 0.2, 3.4)]]:
			var person := _person(_look("m" if _args.body == "m" else "f", 0, 0, 1, "casual", 1), Vector3.ZERO)
			person.look_ahead()
			if name in ["gun", "reload"]:
				var data: Resource = load("res://weapons/m416.tres")
				person.set_weapon(data.kind, data)
				person.aiming = name == "reload"
				var gun: Node3D = load("res://weapons/gun_view.gd").new()
				person.hand_socket().add_child(gun)
				gun.show_gun("m416", 0, &"iron")
			person.set_motion(scene[1], scene[2])
			var total := int(float(scene[0]) * 30.0)
			var sheet := Image.create_empty(8 * 420, 960, false, Image.FORMAT_RGB8)
			for frame in range(-30, total):
				var changed := frame >= total / 4
				var velocity: Vector2 = scene[4] if changed else scene[2]
				if name == "jump" and frame > total * 5 / 8:
					person.set_motion("ground", still)
				else:
					person.set_motion(scene[3] if changed else scene[1], velocity)
				if changed and name == "turn" and frame < total * 3 / 4:
					person.rotation.y += PI * 0.8 / (total / 2.0)
				if frame == total / 4 and name == "gun":
					person.aiming = true
				if frame == total / 4 and name == "reload":
					person.play_gesture(&"reload")
				person.position += person.basis * Vector3(velocity.x, 0, velocity.y) / 30.0
				var lift := sin(clampf((frame - total / 4.0) / (total * 3.0 / 8.0), 0.0, 1.0) * PI) * 0.45 if name == "jump" else 0.0
				person.position.y = lift
				_camera.fov = 36.0
				_camera.position = Vector3(person.position.x, 1.0, person.position.z) + view[1]
				_camera.look_at(Vector3(person.position.x, 0.95, person.position.z))
				await process_frame
				var slot := frame * 8 / total if frame >= 0 else -1
				if slot >= 0 and frame == (slot * total + 7) / 8:
					await RenderingServer.frame_post_draw
					var image := root.get_texture().get_image()
					image.convert(Image.FORMAT_RGB8)
					sheet.blit_rect(image, Rect2i(image.get_width() / 2 - 210, 90, 420, 960), Vector2i(slot * 420, 0))
			sheet.save_png("%s/motion_%s_%s.png" % [_args.out, name, view[0]])
			_clear()


## Triangles of one person at growing distances (shadows off), and a picture at each.
func _lods() -> void:
	for sun: DirectionalLight3D in root.find_children("*", "DirectionalLight3D", true, false):
		sun.shadow_enabled = false
	for outfit: String in ["casual", "guard"]:
		await _shot("lod_empty", Vector3(0, 1.2, 4), Vector3(0, 0.9, 0), 70.0, 20)
		var person := _person(_look("m", 0, 0, 1, outfit), Vector3.ZERO)
		for far: float in [1.5, 4.0, 8.0, 14.0, 22.0, 35.0]:
			print("%s at %.1f m:" % [outfit, far])
			await _shot("lod_%s_%02d" % [outfit, int(far)], Vector3(0, 1.2, far), Vector3(0, 0.9, 0), 70.0, 20)
		_clear()


## Fingers close up: round each gun, on the car's wheel, the rickshaw's bar and the boat's oar.
func _fingers() -> void:
	var guns: PackedStringArray = _args.get("guns", "m416,akm,aug,m24,shotgun,ump,bizon,p90,mac10,deagle").split(",")
	for id: String in guns:
		var person := _person(_look("m", 0, 0, 1, "casual"), Vector3.ZERO)
		person.look_ahead()
		var data: Resource = load("res://weapons/%s.tres" % id)
		person.set_weapon(data.kind, data)
		var gun: Node3D = load("res://weapons/gun_view.gd").new()
		person.hand_socket().add_child(gun)
		gun.show_gun(id, 0, &"iron")
		for i in 50:
			await process_frame
		var grip := person.hand_socket().global_position
		await _shot("grip_%s_right" % id, grip + Vector3(-0.55, 0.08, 0.12), grip + Vector3(0, 0, 0.08), 36.0, 4)
		await _shot("grip_%s_left" % id, grip + Vector3(0.55, -0.02, 0.35), grip + Vector3(0, 0, 0.12), 36.0, 4)
		_clear()
	var driver := _person(_look("f", 1, 1, 2, "casual", 1), Vector3.ZERO)
	driver.look_ahead()
	driver.set_motion("drive", Vector2.ZERO)
	for i in 60:
		await process_frame
	var at := driver.hand_socket().global_position
	await _shot("grip_wheel_front", at + Vector3(0.15, 0.25, 0.65), at + Vector3(0.15, 0, 0), 40.0, 4)
	await _shot("grip_wheel_side", at + Vector3(-0.6, 0.2, 0.15), at, 36.0, 4)
	_clear()
	for bar: Array in [["bar", Vector3(0.3, 1.0, 0.45), Vector3(-0.3, 1.0, 0.45)], ["oar", Vector3(0.12, 1.02, 0.42), Vector3(-0.14, 0.88, 0.26)]]:
		var person := _person(_look("m", 0, 0, 1, "casual"), Vector3.ZERO)
		person.look_ahead()
		var seat := Node3D.new()
		root.add_child(seat)
		var rod := MeshInstance3D.new()
		rod.mesh = CylinderMesh.new()
		rod.mesh.top_radius = 0.018
		rod.mesh.bottom_radius = 0.018
		rod.mesh.height = (bar[1] as Vector3).distance_to(bar[2]) + 0.2
		rod.position = (bar[1] + bar[2]) / 2.0
		rod.basis = Basis(Quaternion(Vector3.UP, ((bar[1] - bar[2]) as Vector3).normalized()))
		seat.add_child(rod)
		person.set_motion("sit", Vector2.ZERO)
		load("res://vehicles/seat_rig.gd").place(person, seat, Vector3(0, 0.65, -0.1), false, 1.0,
				{"LeftHand": Transform3D(Basis.IDENTITY, bar[1]), "RightHand": Transform3D(Basis.IDENTITY, bar[2])})
		for i in 60:
			await process_frame
		var middle: Vector3 = rod.position
		await _shot("grip_%s_front" % bar[0], middle + Vector3(0.25, 0.25, 0.75), middle, 36.0, 4)
		await _shot("grip_%s_side" % bar[0], middle + Vector3(-0.75, 0.2, 0.1), middle, 36.0, 4)
		seat.free()
		_clear()
