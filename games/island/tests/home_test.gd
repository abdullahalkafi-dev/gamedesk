extends SceneTree
## Walks with the real player through the shared house and up the lighthouse, and checks the named things.
## godot --headless --path games/island -s tests/home_test.gd

const UP := 3.7
## Places in the house model, which stands at (-4, -2) in its zone: [x, height, z].
const HOUSE: Array = [
	"road", [-7, 0, 28], [-5, 0, 20], [-3, 0, 13], [-2.6, 0, 7], [-2.6, 0.45, 3.6], "living room", [-2.6, 0.45, 0.4],
	"kitchen", [-4.0, 0.45, -0.2], [-6.0, 0.45, -0.2], [-6.2, 0.45, -2.8], [-6.0, 0.45, -0.2], [-4.0, 0.45, -0.2], [-2.6, 0.45, 0.4],
	"relic room", [0.9, 0.45, 0.5], [2.8, 0.45, -0.9], [4.3, 0.45, -0.9], [4.3, 0.45, -4.4], [6.2, 0.45, -4.4], [6.2, 0.45, 0.8],
	[4.3, 0.45, 0.8], [4.3, 0.45, -0.9], [2.4, 0.45, -0.9],
	"stair", [2.2, 0.45, -3.8], [2.0, 0.45, -5.2], [1.4, 0.45, -5.2], [-3.3, UP, -5.2], [-3.9, UP, -5.2], [-3.9, UP, -3.7],
	"wardrobe", [4.5, UP, -4.0], [4.5, UP, -4.9], [4.5, UP, -3.7],
	"bedroom one", [-1.5, UP, -3.7], [-1.5, UP, -1.0], "bed 1", [-3.75, UP, -0.8], "bed 2", [-2.4, UP, -0.6],
	"bed 3", [-0.55, UP, -0.6], "bed 4", [0.8, UP, -0.8], [-1.5, UP, -1.0], [-1.5, UP, -3.7],
	"bedroom two", [4.4, UP, -3.7], [4.4, UP, -1.0], "bed 5", [2.25, UP, -0.8], "bed 6", [3.6, UP, -0.6],
	"bed 7", [5.45, UP, -0.6], "bed 8", [6.6, UP, -0.8], [4.4, UP, -1.0], [4.4, UP, -3.7],
	"down", [-3.9, UP, -3.7], [-3.9, UP, -5.2], [-3.2, UP, -5.2], [1.4, 0.45, -5.2], [2.2, 0.45, -5.0], [2.2, 0.45, -0.9], [0.9, 0.45, 0.4],
	"south veranda", [0.9, 0.45, 3.7], "east veranda", [8.6, 0.45, 3.7], [8.6, 0.45, 0.2], [8.6, 0.45, 3.7], [0.9, 0.45, 3.7],
	"bonfire", [0.9, 0, 7.0], [3.0, 0, 11.5], [2.0, 0, 7.0],
	"jetty", [14, 0, 6.4], [22, -1.0, 6.0], [28.6, -2.2, 6.0], [32, -2.38, 6.0], [44, -2.38, 6.0],
]

var _failed := 0
var _me: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	root.get_node("Net").play_alone()
	_me = main.get_node("Players/1")
	root.get_node("Controls").without_mouse = true
	var places := main.get_node("Island/Places")
	var home: Node3D = places.get_node("Home")
	var tower: Node3D = places.get_node("Lighthouse")
	await _seconds(0.5)

	var names := ["Wardrobe", "Radio", "Bonfire", "Shelves"]
	for i in range(1, 9):
		names.append("Bed_%d" % i)
	for i in range(1, 43):
		names.append("Shelves/Shelf_%d" % i)
	var missing := names.filter(func(n: String) -> bool: return not home.has_node(n))
	missing += ["Telescope", "Lookout"].filter(func(n: String) -> bool: return not tower.has_node(n))
	_check(missing.is_empty(), "all named things are there %s" % [missing])

	for place: Node3D in [home, tower]:
		for thing in place.find_children("Door*", "Area3D", true, false):
			thing.set_shared_state(1, true)
	await _seconds(0.5)

	var at := home.global_position + Vector3(-4, 0, -2)
	await _walk("house", at, HOUSE)
	await _walk("lighthouse", tower.global_position, _tower_route())
	for floor_at: Array in [[at + Vector3(-2.6, 0.45, 0.4), &"wood", "living room"], [at + Vector3(0, UP, -3.7), &"wood", "corridor upstairs"],
			[at + Vector3(32, -2.38, 6), &"wood", "jetty"], [tower.global_position + Vector3(-2.6, 18, 0), &"metal", "gallery"]]:
		var ask := PhysicsRayQueryParameters3D.create(floor_at[0] + Vector3.UP * 0.5, floor_at[0] + Vector3.DOWN * 0.6, 1)
		var hit := _me.get_world_3d().direct_space_state.intersect_ray(ask)
		_check(not hit.is_empty() and hit.collider.get_meta("surface", &"") == floor_at[1], "%s sounds like %s" % [floor_at[2], floor_at[1]])
	for thing_name: String in ["Bonfire", "Radio", "Lamp_1"]:
		var thing: Node = home.get_node(thing_name)
		_me.teleport(thing.global_position + Vector3.LEFT)       # the host refuses hands from far away
		await _seconds(0.1)
		thing.use()
		await _seconds(0.2)
		_check(thing.state == 1, "%s changes when used" % thing_name)
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


## The path, the keeper's hut, the door, six turns of stair, then once round the gallery.
func _tower_route() -> Array:
	var route: Array = ["path", [-24, 0, -5], [-12.4, 0, -3.0], "keeper's hut", [-12.4, 0.3, -6.8], [-11.0, 0.3, -7.6],
		[-12.4, 0.3, -6.8], [-12.4, 0, -3.0], "tower door", [-6.0, 0, 0], [-4.6, 0, 0], [-2.2, 0.3, 0]]
	var start := PI + 0.55
	var angle := start - 0.2
	route.append_array(["stair foot", _round(1.5, angle, 0.3)])
	while angle < start + TAU * 6.0:
		angle = minf(angle + 0.5, start + TAU * 6.0)
		route.append(_round(1.35, angle, 0.3 + 17.7 * maxf(angle - start, 0.0) / (TAU * 6.0)))
	route.insert(route.size() - 1, "lamp room")
	var door := start + 0.14 * TAU
	route.append_array(["gallery door", _round(1.45, door, 18.0), _round(2.95, door, 18.0), "all round the gallery"])
	for i in range(1, 17):
		route.append(_round(2.95, door + TAU * i / 16.0, 18.0))
	return route


func _round(radius: float, angle: float, height: float) -> Array:
	return [cos(angle) * radius, height, sin(angle) * radius]


## Follows the points with real key presses; a name in the list starts a new part of the way.
func _walk(title: String, origin: Vector3, route: Array) -> void:
	var part := ""
	var placed := false
	var ok := true
	for step: Variant in route:
		if step is String:
			if part:
				_check(ok, "%s: %s" % [title, part])
			part = step
			ok = true
			continue
		var goal := origin + Vector3(step[0], step[1], step[2])
		if not placed:
			_me.teleport(goal + Vector3.UP * 0.1, 0.0)
			await _seconds(0.5)
			placed = true
			continue
		if not await _go(goal):
			ok = false
			print("      stopped at %s, wanted %s" % [_me.global_position - origin, goal - origin])
			_me.teleport(goal + Vector3.UP * 0.1, 0.0)
			await _seconds(0.3)
	_check(ok, "%s: %s" % [title, part])


func _go(goal: Vector3) -> bool:
	_key(true)
	var flat := Vector2.ZERO
	var frames := 0
	var limit := int((Vector2(goal.x - _me.global_position.x, goal.z - _me.global_position.z).length() / 2.5 + 1.0) * Engine.physics_ticks_per_second)
	while frames < limit:
		flat = Vector2(goal.x - _me.global_position.x, goal.z - _me.global_position.z)
		if flat.length() < 0.25:
			break
		_me.yaw = atan2(-flat.x, -flat.y)
		await physics_frame
		frames += 1
	var there := frames < limit and absf(_me.global_position.y - goal.y) < 0.6
	_key(false)
	await _seconds(0.15)
	return there


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)


func _seconds(s: float) -> void:
	for i in ceili(s * Engine.physics_ticks_per_second):
		await physics_frame


func _key(down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_W
	e.keycode = KEY_W
	e.pressed = down
	Input.parse_input_event(e)
