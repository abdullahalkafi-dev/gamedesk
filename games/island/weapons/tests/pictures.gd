extends SceneTree
## Takes pictures of the test range in play: sights, firing, reloading, grenades and the HUD.
## godot --path games/island --windowed --resolution 1600x900 -s weapons/tests/pictures.gd -- out=C:/folder
##     [only=sights,fire,reload,boom,view,hands] [hour=15.5]
## skin=2 puts on a finish (numbers past the own skins are the unlocked ones).
## only=hands: every gun at the hip, aimed and in the middle of the reload; guns=m416,akm and body=m|f limit it.
## fov=65 sets the view angle, pitch=60 looks up (degrees), crouch=1 crouches.
## shots=hip,aim,sights,reload:0.5,sprint,inspect,throw,cycle picks the moments; sights is aiming through each sight.

var _args := {"only": "sights,fire,reload,boom,view", "hour": "15.5", "preset": "High", "prefix": "", "guns": "", "body": "m", "outfit": "casual", "fov": "", "pitch": "0", "crouch": "", "skin": "0", "shots": "hip,aim,reload"}
var _range: Node3D
var _walker: CharacterBody3D
var _gun: Node3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	_run.call_deferred()


func _run() -> void:
	root.get_node("Graphics").apply(_args.preset)
	_range = load("res://weapons/range_test.tscn").instantiate()
	root.add_child(_range)
	current_scene = _range
	await _frames(5)
	var light: Node = root.find_children("*", "Daylight", true, false)[0]
	light.hour = float(_args.hour)
	light._apply_graphics()
	_walker = _range.walker
	_walker.set_process(false)
	_walker.set_physics_process(false)
	_gun = _walker.gun
	await _play({}, 60)
	for part: String in _args.only.split(","):
		await call("_" + part)
	quit()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


## Runs the gun as the walker would, at a steady 60 steps a second.
func _play(input: Dictionary, frames: int) -> void:
	for i in frames:
		_gun.update(1.0 / 60.0, input)
		_walker.thrower.update(input.get("throw", false))
		await process_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [_args.out, _args.prefix, file])


func _stand(at: Vector3, look: Vector3) -> void:
	_walker.global_position = at
	_walker.reset_physics_interpolation()
	var to: Vector3 = look - (at + Vector3.UP * 1.65)
	_walker.rotation.y = atan2(-to.x, -to.z)
	_walker.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	_walker.camera.rotation.x = _walker.pitch


func _pick(id: StringName, sight := 0) -> void:
	_gun.refill()
	_gun.select(_gun.IDS.find(id))
	await _play({}, 60)
	for i in 4:
		if _gun.sight == StringName(_gun.data.sights[sight]):
			break
		_gun.next_sight()
	await _play({}, 10)


func _sights() -> void:
	_stand(Vector3(-2.4, 0, 2), Vector3(-3.6, 0.9, -25))
	for shot: Array in [[&"m416", 1, "red_dot"], [&"akm", 2, "scope4"], [&"m24", 0, "scope8"], [&"aug", 0, "own3"]]:
		await _pick(shot[0], shot[1])
		await _play({"aim": true}, 60)
		await _save("sight_%s" % shot[2])
		await _play({}, 30)


func _fire() -> void:
	_stand(Vector3(0, 0, 2), Vector3(-6, 1.0, -9))
	await _pick(&"akm")
	await _play({"trigger": true}, 30)
	await _play({"trigger": true}, 1)
	await _save("fire_hip")
	await _play({}, 90)
	await _save("fire_after")
	await _pick(&"shotgun")
	await _play({"trigger": true}, 2)
	await _save("fire_shotgun")
	await _play({}, 30)
	await _save("pump")


func _reload() -> void:
	_stand(Vector3(0, 0, 2), Vector3(2, 1.2, -20))
	for id: StringName in [&"akm", &"m24", &"p90"]:
		await _pick(id)
		await _play({"trigger": true}, 3)
		await _play({}, 80)
		await _play({"reload": true}, 2)
		var frames := int(_gun.data.reload_time * 60.0 * 0.3)
		await _play({}, frames)
		await _save("reload_%s" % id)
		await _play({}, 220)
	await _pick(&"deagle")
	_gun.inspect()
	await _play({}, 55)
	await _save("inspect")
	await _play({}, 200)
	await _pick(&"m416")
	await _play({"sprint": true, "speed": 6.0}, 40)
	await _save("sprint")
	await _play({}, 30)


func _boom() -> void:
	_stand(Vector3(3, 0, -2), Vector3(9.5, 1.0, -14))
	await _pick(&"m416")
	await _play({"throw": true}, 20)
	await _save("arc")
	_walker.thrower.update(false)
	await _play({}, 1)
	for barrel in 4:
		_range.get_node("Barrel%d" % barrel).take_hit(40, &"body", Vector3.FORWARD)
	await _play({}, 60)
	await _save("burning")
	await _play({}, 112)
	await _save("explosion")
	await _play({}, 30)
	await _save("explosion_late")
	await _play({}, 240)
	_stand(Vector3(0, 0, 2), Vector3(0, 1.0, -12))
	load("res://weapons/grenade.gd").throw(_range, &"smoke", Vector3(0, 0.3, -10), Vector3.ZERO)
	await _play({}, 330)
	await _save("smoke")
	load("res://weapons/grenade.gd").throw(_range, &"flash", Vector3(1.0, 0.4, -5), Vector3.ZERO)
	await _play({}, 126)
	await _save("flash")


func _view() -> void:
	_walker.hud._flash = 0.0
	var view: Node3D = load("res://weapons/gun_view.gd").new()
	view.position = Vector3(-0.2, 1.4, -0.3)
	view.rotation.y = PI / 2.0
	_range.add_child(view)
	_gun.holster(true)
	await _play({}, 30)
	_stand(Vector3(0, 0, 1.2), Vector3(-0.2, 1.3, -0.3))
	view.show_gun(&"akm", 0, &"red_dot")
	await _play({}, 20)
	view.play_shot(PackedVector3Array([Vector3(-9, 1.3, -6)]))
	await _play({}, 1)
	await _save("view_other")
	view.queue_free()
	_gun.holster(false)
	_stand(Vector3(26.0, 0, 3.5), Vector3(26, 0.9, -12))
	_range.challenge.start()
	await _play({}, 200)
	_walker.hud.kill_feed("Kafi", "AKM", "Rafi", true)
	_walker.hud.damage_from(Vector3(1, 0, 0.3))
	_walker.hud.hit_marker(&"head", true)
	_walker.hud.popup("+25", Vector3(26, 1.6, -10), true)
	await _play({}, 4)
	await _save("hud_range")


func _hands() -> void:
	_stand(Vector3(0, 0, 2), Vector3(2, 1.2, -20))
	if _args.fov != "":
		_gun.hip_fov = float(_args.fov)
	_walker.pitch += deg_to_rad(float(_args.pitch))
	_walker.camera.rotation.x = _walker.pitch
	var held := {"crouched": _args.crouch != ""}
	var ground: MeshInstance3D = _range.get_node("Ground").get_child(0)
	ground.material_override.albedo_color = Color(0.22, 0.24, 0.16)
	_gun.arms.setup({"body": _args.body, "outfit": _args.outfit, "skin": 1, "top_color": HumanLooks.TOP_COLORS[0]})
	var ids: PackedStringArray = _args.guns.split(",", false)
	for id: StringName in _gun.IDS:
		if not ids.is_empty() and not String(id) in ids:
			continue
		await _pick(id)
		await _play(held, 20)
		_gun._rig.set_skin(int(_args.skin))
		if "hip" in _args.shots:
			await _save("%s_hip" % id)
		if "aim" in _args.shots:
			await _play({"aim": true}, 40)
			await _save("%s_aim" % id)
			await _play({}, 30)
		if "sights" in _args.shots:
			for sight in _gun.data.sights.size():
				await _pick(id, sight)
				await _play({"aim": true}, 40)
				await _save("%s_aim_%s" % [id, _gun.sight])
				await _play({}, 30)
			await _pick(id)
		if "sprint" in _args.shots:
			await _play({"sprint": true, "speed": 6.0}, 40)
			await _save("%s_sprint" % id)
			await _play({}, 30)
		if "inspect" in _args.shots:
			_gun.inspect()
			for moment: int in [55, 75]:
				await _play({}, moment)
				await _save("%s_inspect%d" % [id, moment])
			await _play({}, 150)
		if "throw" in _args.shots:
			_walker.thrower.refill()
			await _play({"throw": true}, 30)
			await _save("%s_throw0" % id)
			await _play({}, 9)
			await _save("%s_throw1" % id)
			await _play({}, 60)
		if "cycle" in _args.shots:
			_gun.refill()
			await _play({"trigger": true}, 2)
			for moment: int in [20, 14]:
				await _play({}, moment)
				await _save("%s_cycle%d" % [id, moment])
			await _play({}, 90)
		for at: String in _args.shots.split(",", false):
			if not at.begins_with("reload"):
				continue
			_gun.refill()
			await _play({"trigger": true}, 2)
			await _play({}, 90)
			await _play({"reload": true}, 2)
			var share := float(at.trim_prefix("reload").trim_prefix(":")) if ":" in at else 0.3
			while _gun.reloading and _gun._time < _gun.data.reload_time * share:
				await _play({}, 1)
			await _save("%s_%s" % [id, at.replace(":", "")])
			await _play({}, 400)
