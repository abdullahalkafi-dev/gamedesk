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
	# nobody dies faster or slower than the balance table allows (docs/handover/guns.md)
	var odd: Array[String] = []
	for gun: Resource in _gun.guns:
		var hits := ceili(100.0 / roundi(gun.damage_at(5.0, &"body") * gun.pellets))
		var time: float = (hits - 1) * 60.0 / gun.shots_per_minute
		if gun.action == &"auto" and (time < 0.27 or time > 0.45) or roundi(gun.damage_at(5.0, &"head") * gun.pellets) < 50:
			odd.append("%s %.2f s" % [gun.id, time])
	_check(odd.is_empty(), "time to kill in range, two head hits are enough with any gun %s" % [odd])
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


# ---------------------------------------------------------------- grenades
func _part_grenades() -> void:
	await _open_range()
	var grenade_script: GDScript = load("res://weapons/grenade.gd")
	var thrower_script: GDScript = load("res://weapons/grenade_thrower.gd")
	var smoke: GDScript = load("res://weapons/smoke_cloud.gd")
	var thrower: Node3D = _walker.thrower
	_walker.global_position = Vector3(0, 0, 2)
	_walker.reset_physics_interpolation()
	await _seconds(0.2)
	# the arc tells where it really goes
	var from := Vector3(0, 1.6, 1.0)
	var speed := Vector3(1.5, 3.0, -11.0)
	var arc: PackedVector3Array = thrower_script.path(_walker.get_world_3d(), from, speed, 3.4, &"frag")
	var frag: Node3D = grenade_script.throw(_range, &"frag", from, speed, false)
	var last := {"at": Vector3.ZERO}
	frag.exploded.connect(func(_kind: StringName, at: Vector3) -> void: last.at = at)
	await _seconds(3.7)
	var apart: float = last.at.distance_to(arc[arc.size() - 1])
	_check(apart < 2.5, "the arc ends %.1f m from where the frag goes off (%.0f m throw)" % [apart, from.distance_to(last.at)])
	# cooking: the fuse is shorter in the air, and it goes off in the hand when held too long
	thrower.refill()
	var fuses: Array[float] = []
	thrower.thrown.connect(func(_k: StringName, _f: Vector3, _v: Vector3, fuse: float) -> void: fuses.append(fuse))
	thrower.update(true, Vector3.ZERO, true, 0.0)
	for i in 60:
		thrower.update(true, Vector3.ZERO, false, 1.0 / 60.0)
	thrower.update(false)
	_check(fuses.size() == 1 and absf(fuses[0] - 2.5) < 0.1, "cooked for a second, %.1f s are left" % fuses[-1])
	thrower.update(true, Vector3.ZERO, true, 0.0)
	for i in 230:
		thrower.update(true, Vector3.ZERO, false, 1.0 / 60.0)
		if not thrower.holding:
			break
	_check(fuses.size() == 2 and fuses[1] == 0.0 and thrower.counts[&"frag"] == 0, "held too long it goes off in the hand")
	await _seconds(1.0)
	# smoke hides
	var a := Vector3(0, 1.5, 0)
	var b := Vector3(0, 1.5, -20)
	grenade_script.throw(_range, &"smoke", Vector3(0, 0.1, -10), Vector3.ZERO, false, 0.0)
	await _seconds(0.3)
	_check(not smoke.blocks(self, a, b), "a fresh cloud does not hide yet")
	await _seconds(2.0)
	_check(smoke.blocks(self, a, b) and not smoke.blocks(self, a + Vector3(6, 0, 0), b + Vector3(6, 0, 0)), "a grown cloud hides what is behind it, not what passes 6 m beside")
	# fire hurts what stands in it, and smoke puts it out
	var target: Node3D = _range.find_children("*", "RangeTarget", true, false)[0]
	var place: Vector3 = target.global_position
	grenade_script.throw(_range, &"fire", Vector3(place.x, 1.0, place.z + 0.8), Vector3(0, -3, 0))
	await _seconds(0.8)
	var fires := func() -> Array: return _range.get_children().filter(func(c: Node) -> bool: return c.get_script() == load("res://weapons/fire_patch.gd"))
	_check(fires.call().size() == 1, "a fire grenade breaks on the ground")
	await _seconds(9.0)
	_check(fires.call().is_empty(), "the fire burns out")
	grenade_script.throw(_range, &"fire", Vector3(0, 1.0, -10), Vector3(0, -3, 0), false)
	await _seconds(2.0)
	grenade_script.throw(_range, &"smoke", Vector3(0, 0.1, -10), Vector3.ZERO, false, 0.0)
	await _seconds(4.0)
	_check(fires.call().is_empty(), "smoke puts a fire out")
