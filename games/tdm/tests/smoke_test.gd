extends SceneTree
## Loads the look test, then walks, sprints into a wall and fires, using real input events.
## godot --path games/tdm --windowed -s tests/smoke_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: Node3D = load("res://look_test.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player: CharacterBody3D = scene.get_node("Player")
	await _seconds(0.5)
	_check(player.is_on_floor(), "stands on the ground")

	var start := player.position
	await _hold(KEY_W, 1.5)
	var walked := start.distance_to(player.position)
	_check(walked > 4.0 and walked < 7.5, "walks at walking speed (%.1f m in 1.5 s)" % walked)

	player.position = Vector3(20, 0.2, 3)
	player.rotation.y = -PI / 2
	await _hold(KEY_W, 2.0)
	_check(player.position.x < 24.0 and player.position.y > -0.5, "stops at the perimeter wall")

	player.position = Vector3(-0.6, 0.2, 13)
	player.rotation.y = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _seconds(0.6)
	_mouse(MOUSE_BUTTON_LEFT, false)
	var holes := scene.find_children("*", "Decal", false, false).size()
	_check(holes >= 5 and holes <= 9, "fires automatically and hits (%d bullet holes)" % holes)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("%s" % ("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed))
	quit(_failed)


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)


func _seconds(s: float) -> void:
	await create_timer(s).timeout


func _hold(key: Key, s: float) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		Input.parse_input_event(e)
		if down:
			await _seconds(s)


func _mouse(button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)
