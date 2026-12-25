extends SceneTree
## Plays alone with real key presses: walk, sprint, jump, crouch, steps, climb, swim, dive, water exit.
## godot --path games/island --windowed --resolution 960x540 -s tests/walk_test.gd

var _failed := 0
var _me: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var net := root.get_node("Net")
	net.play_alone()
	_me = main.get_node("Players/1")
	root.get_node("Controls").without_mouse = true

	_place(0, 160, 0.0)
	await _seconds(0.6)
	_check(_me.is_on_floor() and _me.stance == &"ground", "stands on the ground")
	var before := _me.global_position
	await _hold([KEY_W], 1.5)
	_between(before.distance_to(_me.global_position), 4.8, 6.6, "runs %.1f m in 1.5 s")
	before = _me.global_position
	await _hold([KEY_W, KEY_SHIFT], 1.5)
	_between(before.distance_to(_me.global_position), 8.0, 10.4, "sprints %.1f m in 1.5 s")
	await _seconds(0.5)
	before = _me.global_position
	var top := 0.0
	_key(KEY_SPACE, true)
	for i in 60:
		await physics_frame
		top = maxf(top, _me.global_position.y - before.y)
	_key(KEY_SPACE, false)
	_check(top > 0.5, "jumps %.2f m high" % top)
	await _seconds(0.6)
	await _hold([KEY_C], 0.1)
	await _seconds(0.3)
	_check(_me.stance == &"crouch" and _me.shape.shape.height < 1.4, "crouches")
	await _hold([KEY_C], 0.1)

	for step: Array in [[0.0, 0.25], [8.0, 0.38]]:
		_place(step[0], 160, 0.0)
		await _seconds(0.3)
		var ground: float = current_scene.get_node("Island/Terrain").height_at(step[0], 158.9)   # where the step begins
		_box(Vector3(3, 0.8, 3), Vector3(0, ground + step[1] - 0.4 - _me.global_position.y, -2.6))
		await _seconds(0.1)
		await _hold([KEY_W], 0.7)
		_check(_me.global_position.y > ground + step[1] - 0.04, "walks up a %.2f m step (%.2f m)" % [step[1], _me.global_position.y - ground])
	_place(30, 165, 0.0)
	await _seconds(0.4)
	_box(Vector3(3, 1.7, 3), Vector3(0, 0.85, -2.6))
	before = _me.global_position
	await _hold([KEY_W, KEY_SPACE], 1.3)
	await _seconds(0.3)
	_check(_me.global_position.y - before.y > 1.4, "climbs a 1.7 m wall (rose %.2f m)" % (_me.global_position.y - before.y))

	_me.teleport(Vector3(122, 0.5, -40), 0.0)
	await _seconds(3.0)
	_check(_me.stance == &"swim", "swims in the river")
	_between(_me.global_position.y, -1.75, -1.1, "floats with the head above water (feet at %.2f m)")
	before = _me.global_position
	await _hold([KEY_W], 2.0)
	_between(before.distance_to(_me.global_position), 2.2, 4.4, "swims %.1f m in 2 s")
	await _hold([KEY_C], 1.5)
	_check(_me.global_position.y < -2.6 and _me.motion.breath < 45.0, "dives (feet at %.1f m)" % _me.global_position.y)
	await _seconds(4.0)
	_check(_me.global_position.y > -2.0, "comes up again by itself")
	_me.yaw = PI / 2
	await _hold([KEY_W, KEY_SHIFT], 14.0)
	_check(_me.global_position.y > 0.3 and _me.stance == &"ground", "walks out of the river (at %s)" % _me.global_position)
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _place(x: float, z: float, yaw: float) -> void:
	_me.teleport(Vector3(x, current_scene.get_node("Island/Terrain").height_at(x, z) + 0.05, z), yaw)


func _box(size: Vector3, offset: Vector3) -> void:
	var body := StaticBody3D.new()
	var holder := CollisionShape3D.new()
	holder.shape = BoxShape3D.new()
	holder.shape.size = size
	body.add_child(holder)
	current_scene.add_child(body)
	body.global_position = _me.global_position + offset


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)


func _between(value: float, low: float, high: float, what: String) -> void:
	_check(value >= low and value <= high, what % value)


## Game time, not real time, so a busy PC does not change the result.
func _seconds(s: float) -> void:
	for i in ceili(s * Engine.physics_ticks_per_second):
		await physics_frame


func _key(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = down
	Input.parse_input_event(e)


func _hold(keys: Array, s: float) -> void:
	for key: Key in keys:
		_key(key, true)
	await _seconds(s)
	for key: Key in keys:
		_key(key, false)
	await _seconds(0.05)
