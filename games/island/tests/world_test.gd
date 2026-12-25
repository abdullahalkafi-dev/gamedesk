extends SceneTree
## Clock, weather and explosive barrels, alone on one PC.

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	root.get_node("Net").play_alone()
	var daylight: Node = main.get_node("Island/Daylight")
	var clock: Node = main.get_node("Island/Clock")
	daylight.hour = 12.0
	await _seconds(2.0)
	_check(daylight.hour > 12.005 and daylight.hour < 12.1, "the sun moves (%.3f)" % daylight.hour)
	daylight.hour = 23.99
	await _seconds(2.0)
	_check(daylight.hour < 1.0, "midnight passes (%.3f)" % daylight.hour)
	clock._change = 0.0
	await _seconds(2.0)
	_check(daylight.rain > 0.02, "a shower begins (%.2f)" % daylight.rain)
	clock._change = 0.0
	await _seconds(3.0)
	_check(daylight.rain == 0.0, "and ends (%.2f)" % daylight.rain)

	var barrels: Array[Node] = []
	for i in 2:
		var barrel: Node3D = load("res://weapons/explosive_barrel.tscn").instantiate()
		barrel.name = "Barrel%d" % i
		main.add_child(barrel)
		barrel.global_position = Vector3(200 + i * 2, 60, 200)
		barrels.append(barrel)
	await _seconds(0.2)
	barrels[0].take_hit(40, &"body", Vector3.ZERO)
	_check(barrels[0].burning, "a hit barrel burns")
	await _seconds(2.8)
	_check(barrels[0].gone, "and explodes")
	await _seconds(0.5)
	_check(barrels[1].gone, "the next one follows")
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _seconds(time: float) -> void:
	await create_timer(time).timeout


func _check(good: bool, text: String) -> void:
	_failed += int(not good)
	print("%s  %s" % ["pass" if good else "FAIL", text])
