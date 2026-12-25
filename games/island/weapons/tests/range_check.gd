extends SceneTree
## Plays the test range with real key and mouse events and checks what happens.
## godot --headless --path games/island --fixed-fps 60 -s weapons/tests/range_check.gd

var _range: Node3D
var _walker: CharacterBody3D
var _gun: Node3D
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_range = load("res://weapons/range_test.tscn").instantiate()
	root.add_child(_range)
	current_scene = _range
	await _wait(1.0)
	_walker = _range.walker
	_gun = _walker.gun
	await _switching()
	await _shooting_and_reloading()
	await _other_actions()
	await _headshot()
	await _every_gun()
	await _grenades()
	await _barrels()
	await _challenge()
	print("FAILED %d" % _failed if _failed else "ALL PASSED")
	quit(1 if _failed else 0)


func _check(what: String, ok: bool, detail: Variant = "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, detail])
	_failed += int(not ok)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await process_frame


func _key(action: String, down: bool) -> void:
	var event: InputEvent = InputMap.action_get_events(action)[0].duplicate()
	event.pressed = down
	Input.parse_input_event(event)


func _tap(action: String, then := 0.1) -> void:
	_key(action, true)
	await _wait(0.1)
	_key(action, false)
	await _wait(then)


func _switching() -> void:
	await _tap("slot_2", 0.8)
	_check("number key picks a gun", _gun.id == &"akm", _gun.id)
	await _tap("next", 0.8)
	_check("wheel goes to the next gun", _gun.id == &"aug", _gun.id)
	await _tap("previous", 0.8)
	await _tap("previous", 0.8)
	_check("wheel goes back", _gun.id == &"m416", _gun.id)


func _shooting_and_reloading() -> void:
	var shots := [0]
	var count := func(_a: Vector3, _b: Vector3, _c: Array) -> void: shots[0] += 1
	_gun.fired.connect(count)
	var turned := [0.0]
	_gun.kicked.connect(func(up: float, _left: float) -> void: turned[0] += up)
	_key("fire", true)
	await _wait(1.0)
	_key("fire", false)
	_check("automatic fire keeps shooting", shots[0] >= 11 and shots[0] <= 14, "%d shots in 1 s" % shots[0])
	_check("recoil pushes the view up", turned[0] > 0.02, "%.3f rad" % turned[0])
	var high: float = turned[0]
	await _wait(1.0)
	_check("recoil recovers", turned[0] < high * 0.6, "%.3f rad" % turned[0])
	_key("fire", true)
	await _wait(2.0)
	_check("magazine runs empty", _gun.mag_ammo == 0, _gun.mag_ammo)
	await _wait(0.6)
	_check("an empty gun reloads by itself", _gun.reloading)
	_key("fire", false)
	await _wait(2.6)
	_check("reload refills the magazine", _gun.mag_ammo == 30 and _gun.reserve_ammo == 120, "%d / %d" % [_gun.mag_ammo, _gun.reserve_ammo])
	await _tap("fire", 0.3)
	await _tap("reload", 2.8)
	_check("the reload key tops up", _gun.mag_ammo == 30 and _gun.reserve_ammo < 120, "%d / %d" % [_gun.mag_ammo, _gun.reserve_ammo])
	_gun.fired.disconnect(count)


func _other_actions() -> void:
	await _tap("sight")
	_check("sight key changes the sight", _gun.sight == &"red_dot", _gun.sight)
	await _tap("skin")
	_check("skin key changes the finish", _gun.skin == 1, _gun.skin)
	await _tap("inspect")
	_check("inspect", _gun.state == &"inspect", _gun.state)
	await _tap("fire", 0.2)
	_check("shooting ends the inspection", _gun.state == &"ready", _gun.state)
	await _tap("holster", 0.5)
	_check("holster", _gun.holstered)
	await _tap("fire", 0.2)
	await _tap("holster", 0.5)
	_check("draw again", _gun.state == &"ready", _gun.state)


func _look_at(point: Vector3) -> void:
	var to: Vector3 = point - _walker.camera.global_position
	_walker.rotation.y = atan2(-to.x, -to.z)
	_walker.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	_walker.camera.rotation.x = _walker.pitch


func _headshot() -> void:
	var parts: Array[StringName] = []
	var killed := [false]
	var note := func(part: StringName, dead: bool) -> void:
		parts.append(part)
		killed[0] = dead
	_gun.hit_confirmed.connect(note)
	var target: Node3D = _range.get_node("Target10")
	_key("aim", true)
	await _wait(0.6)
	for spot: Array in [[1.39, &"head"], [0.85, &"body"], [0.47, &"limb"]]:
		if not target.standing:
			target.raise()
		target.health = 40
		await _wait(0.4)
		_look_at(target.global_position + Vector3(0, spot[0], 0))
		parts.clear()
		await _tap("fire", 0.3)
		_check("%s shot is detected" % spot[1], not parts.is_empty() and parts[0] == spot[1], parts)
		if spot[1] == &"head":
			_check("a head shot knocks the target down", killed[0] and not target.standing)
	_key("aim", false)
	_gun.hit_confirmed.disconnect(note)


func _every_gun() -> void:
	for i in _gun.guns.size():
		_gun.refill()
		_gun.select(i)
		await _wait(0.9)
		var full: int = _gun.mag_ammo
		_key("aim", true)
		await _wait(0.6)
		_key("fire", true)
		await _wait(0.4)
		_key("fire", false)
		_key("aim", false)
		var after: int = _gun.mag_ammo
		await _wait(1.5)
		await _tap("reload", 7.0 if _gun.data.single_shells else 3.8)
		_check("%s shoots and reloads" % _gun.id, after < full and _gun.mag_ammo == full, "%d -> %d -> %d" % [full, after, _gun.mag_ammo])


func _grenades() -> void:
	var thrower: Node3D = _walker.thrower
	_walker.rotation.y = 0.0
	_walker.pitch = 0.0
	_walker.camera.rotation.x = 0.0
	for kind: StringName in [&"frag", &"smoke", &"flash"]:
		var had: int = thrower.counts[kind]
		_key("grenade", true)
		await _wait(0.5)
		_check("%s: holding shows the arc" % kind, thrower.holding)
		_key("grenade", false)
		await _wait(0.1)
		var thrown := current_scene.get_children().filter(func(n: Node) -> bool: return n is RigidBody3D and n.get("kind") == kind)
		_check("%s: letting go throws" % kind, thrown.size() == 1 and thrower.counts[kind] == had - 1)
		await _wait(4.0)
		_check("%s: goes off" % kind, thrown.size() == 1 and not is_instance_valid(thrown[0]))
		await _tap("grenade_kind")
	_check("smoke leaves a cloud", not get_nodes_in_group("smoke").is_empty())
	await _damage_and_walls()


func _damage_and_walls() -> void:
	var grenade: GDScript = load("res://weapons/grenade.gd")
	var target: Node3D = _range.get_node("Target25")
	var hits := [0]
	target.hit.connect(func(_p: StringName, _d: int) -> void: hits[0] += 1)
	grenade.throw(_range, &"frag", target.global_position + Vector3(1.0, 0.3, 0.5), Vector3.ZERO)
	await _wait(3.8)
	_check("frag knocks a target down, once", hits[0] == 1 and not target.standing, "%d hits" % hits[0])
	await _wait(3.0)
	hits[0] = 0
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(6, 4, 0.3)
	wall.add_child(shape)
	wall.position = target.global_position + Vector3(0, 1, 1.2)
	_range.add_child(wall)
	grenade.throw(_range, &"frag", target.global_position + Vector3(0, 0.3, 2.5), Vector3.ZERO)
	await _wait(3.8)
	_check("a wall stops the blast", hits[0] == 0 and target.standing, "%d hits" % hits[0])
	wall.queue_free()
	_look_at(Vector3(0, 0.5, -5))
	grenade.throw(_range, &"flash", Vector3(0, 0.3, -5), Vector3.ZERO)
	await _wait(2.1)
	_check("flash blinds when looked at", _walker.hud._flash > 0.5, "%.2f" % _walker.hud._flash)


func _barrels() -> void:
	_gun.refill()
	_gun.select(0)
	await _wait(0.9)
	var barrels: Array = []
	for i in 4:
		barrels.append(_range.get_node("Barrel%d" % i))
	_walker.global_position = Vector3(8, 0.05, -2)
	await _wait(0.3)
	_look_at(barrels[0].global_position + Vector3(0, 0.45, 0))
	_key("aim", true)
	await _wait(0.5)
	await _tap("fire", 0.2)
	_check("one hit does not blow up a barrel", not barrels[0].gone and barrels[0].health < 75, barrels[0].health)
	_key("fire", true)
	await _wait(0.4)
	_key("fire", false)
	_key("aim", false)
	await _wait(5.0)
	_check("barrels set each other off", barrels.all(func(b: Node) -> bool: return b.gone), barrels.map(func(b: Node) -> bool: return b.gone))
	await _wait(26.0)
	_check("barrels come back", barrels.all(func(b: Node) -> bool: return not b.gone and b.health == 75))


func _challenge() -> void:
	var challenge: Node3D = _range.challenge
	var results := {}
	challenge.finished.connect(func(r: Dictionary) -> void: results.merge(r))
	_walker.global_position = challenge.global_position + Vector3(1.4, 0.05, 0.6)
	await _wait(0.3)
	_look_at(challenge.global_position + Vector3(1.4, 1.0, -0.6))
	await _tap("use", 0.3)
	_check("F starts the challenge", challenge.running)
	await _wait(1.5)
	for target in challenge.get_children():
		if target.has_method("raise") and target.standing:
			target.take_hit(100, &"head", Vector3.FORWARD)
	_check("a knocked target scores", challenge.score >= 25 and challenge.headshots == 1, challenge.score)
	await _wait(61.0)
	_check("it ends after 60 s with results", not challenge.running and results.get("score", 0) >= 25, results)
