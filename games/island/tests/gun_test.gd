extends SceneTree
## Checks the gunfight, one part a run (about a minute each):
## godot --headless --path games/island -s tests/gun_test.gd -- part=feel

var _failed := 0
var _args := {"part": "feel", "out": ""}
var _range: Node3D
var _walker: CharacterBody3D
var _gun: Node3D
var _climbed := Vector2.ZERO


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	_run.call_deferred()


func _run() -> void:
	seed(3)
	root.get_node("Controls").without_mouse = true
	await call("_part_" + _args.part)
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)


func _seconds(s: float) -> void:
	for i in ceili(s * Engine.physics_ticks_per_second):
		await physics_frame


# ---------------------------------------------------------------- how the guns feel
func _open_range() -> void:
	_range = load("res://weapons/range_test.tscn").instantiate()
	root.add_child(_range)
	current_scene = _range
	await _seconds(0.3)
	_walker = _range.walker
	_walker.set_process(false)
	_walker.set_physics_process(false)
	_gun = _walker.gun
	_gun.kicked.connect(func(up: float, left: float) -> void: _climbed += Vector2(left, up))


func _play(input: Dictionary, time: float) -> void:
	for i in ceili(time * 60.0):
		_gun.update(1.0 / 60.0, input)
		await physics_frame


func _pick(id: StringName) -> void:
	_gun.refill()
	_gun.select(_gun.IDS.find(id))
	await _play({}, 0.8)
	_climbed = Vector2.ZERO


## The path of the view over the first shots of a long burst.
func _burst_path(shots: int) -> PackedVector2Array:
	var path := PackedVector2Array()
	var start: int = _gun.mag_ammo
	var pressed := true
	var seen := 0
	_climbed = Vector2.ZERO
	for i in 600:
		_gun.update(1.0 / 60.0, {"trigger": pressed})
		pressed = true if _gun.data.action == &"auto" else not pressed
		await physics_frame
		var fired: int = start - _gun.mag_ammo
		if fired > seen:
			seen = fired
			path.append(_climbed)
		if fired >= shots:
			break
	_gun.update(1.0 / 60.0, {})
	return path


func _part_feel() -> void:
	await _open_range()
	var paths := {}
	for id: StringName in _gun.IDS:
		await _pick(id)
		var shots: int = mini(_gun.data.magazine, 12)
		if _gun.data.action in [&"pump", &"bolt"]:
			shots = 2
		var first := await _burst_path(shots)
		await _play({}, 2.0)
		var left := _climbed.y / maxf(first[first.size() - 1].y, 0.0001)
		_gun.refill()
		_climbed = Vector2.ZERO
		var second := await _burst_path(shots)
		var apart := 0.0
		for i in mini(first.size(), second.size()):
			apart = maxf(apart, first[i].distance_to(second[i]))
		paths[id] = first
		var top := rad_to_deg(first[first.size() - 1].y)
		_check(apart < deg_to_rad(0.25 + top * 0.04) and top > 0.5 and left < 0.6,
			"%-8s %2d shots climb %.1f deg, repeat within %.2f deg, %d%% stays after resting" % [id, first.size(), top, rad_to_deg(apart), roundi(left * 100.0)])
		await _play({}, 1.0)
		_gun.refill()
		var still: float = _gun.spread()
		await _play({"speed": 4.0}, 0.2)
		var walking: float = _gun.spread()
		await _play({"grounded": false}, 0.2)
		var air: float = _gun.spread()
		await _play({}, 1.0)
		_check(still < walking and walking < air, "%-8s spread %.2f, walking %.2f, in the air %.2f" % [id, still, walking, air])
		# the last round, the empty click and the count
		_gun._mags[_gun.index] = 1
		var reserve: int = _gun.reserve_ammo
		await _play({"trigger": true}, 0.05)
		_check(_gun.mag_ammo == 0, "%-8s the last round leaves it empty" % id)
		await _play({}, 0.6)
		_check(_gun.reloading, "%-8s an empty gun reloads" % id)
		var whole: float = _gun.data.reload_time * (_gun.data.magazine if _gun.data.single_shells else 1.0)
		await _play({}, whole + 0.2)
		var loaded := mini(_gun.data.magazine, reserve)
		_check(_gun.mag_ammo == loaded and _gun.reserve_ammo == reserve - loaded, "%-8s reload: %d / %d" % [id, _gun.mag_ammo, _gun.reserve_ammo])
	var same := 0
	var ids: Array = paths.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: PackedVector2Array = paths[ids[i]]
			var b: PackedVector2Array = paths[ids[j]]
			same += int(a.size() == b.size() and a[a.size() - 1].distance_to(b[b.size() - 1]) < 0.002)
	_check(same == 0, "no two guns kick the same way")
	# a magazine that is already in stays in, even when the reload is broken off
	await _pick(&"m416")
	_gun._mags[_gun.index] = 10
	await _play({"reload": true}, _gun.data.reload_time * 0.7)
	await _pick_without_refill(&"akm")
	await _pick_without_refill(&"m416")
	_check(_gun.mag_ammo == 30, "a magazine that went in counts (%d)" % _gun.mag_ammo)


func _pick_without_refill(id: StringName) -> void:
	_gun.select(_gun.IDS.find(id))
	await _play({}, 0.8)
