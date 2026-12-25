extends SceneTree
## Looks for traps: from every spot a player can stand on in a place, the real body must be able to walk, jump,
## climb or swim away. It uses the player's own movement code, so a way it finds is a way a person can go.
##
## "free" checks the Get free key and "flow" that control always comes back.
##
## godot --headless --path games/island -s tests/stuck_test.gd -- part=bazaar,home   (no part= runs all)

const PARTS := ["bazaar", "japan", "shrine", "bangla", "paddy", "port", "mansion", "school", "lighthouse", "onsen",
	"pagoda", "camp", "home", "water", "rocks", "edges", "free", "flow"]
const CELL := 0.4             # two feet this close and level count as the same spot
const AWAY := 22.0            # metres from the spot: free
const BUDGET := 900           # spots one search may visit
const SECOND_LOOK := 8000     # for a spot that seems a trap: a long way round a building is not one
const NEAR_SPACING := 0.55    # between spots beside something
const OPEN_SPACING := 2.2     # between spots in the open
const RUN := 4.2
const JUMP := 4.7
const FLOAT := -1.42
const BATCH_MS := 400

var _me: Node3D
var _motion: Node
var _ground: Node3D
var _main: Node
var _space: PhysicsDirectSpaceState3D
var _free := {}               # key -> feet position that has a way out
var _trapped := {}            # key -> true
var _dt := 0.05
var _since := 0
var _moves := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var parts := PARTS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			parts = a.get_slice("=", 1).split(",")
	_main = load("res://core/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	root.get_node("Controls").without_mouse = true
	root.get_node("Net").play_alone()
	_me = _main.get_node("Players/1")
	_motion = _me.get_node("Motion")
	_ground = _main.get_node("Island/Terrain")
	for part: String in parts:           # these two play the game as it is, before it is taken apart
		if part == "free":
			await _check_free()
		elif part == "flow":
			await _check_flow()
	parts = Array(parts).filter(func(part: String) -> bool: return part not in ["free", "flow"])
	if parts.is_empty():
		_finish()
		return
	_prepare()
	Engine.physics_ticks_per_second = 20
	for i in 20:
		await physics_frame
	_space = _me.get_world_3d().direct_space_state
	_since = Time.get_ticks_msec()
	for part: String in parts:
		await _check_part(part)
	_finish()


func _finish() -> void:
	print("STUCK: ALL PASSED" if _failed == 0 else "STUCK: %d FAILED" % _failed)
	quit(_failed)


## Everything solid at once, every door open (F opens them), nothing of the player running by itself.
func _prepare() -> void:
	_me.set_process(false)
	_motion.set_physics_process(false)
	_me.collision_mask = 1          # cars and boats move away; getting out of them is checked with them
	for place: Node in _main.get_node("Island/Places").get_children():
		if "near_distance" in place:
			place.near_distance = 1e9
	for thing: Node in get_nodes_in_group("shared_state"):
		if thing is Area3D and "states" in thing and str(thing.prompt).begins_with("Open"):
			thing.set_shared_state(1, true)


# ---------------------------------------------------------------- the way out and the way back
## Four walls round a player on open ground: the offer comes, the key works, then it has to rest.
func _check_free() -> void:
	var help: Node = _me.get_node("Unstuck")
	_me.teleport(Vector3(0, _ground.height_at(0, 160) + 0.05, 160), 0.0)
	await _seconds(1.0)
	Input.action_press("forward")                 # walks a way, so that a good place is remembered
	await _seconds(1.5)
	Input.action_release("forward")
	await _seconds(1.0)
	var trap := _me.global_position
	var walls: Array[Node3D] = []
	for i in 4:
		var side := Vector3.FORWARD.rotated(Vector3.UP, i * PI / 2)
		walls.append(_wall(trap + side * 0.8 + Vector3.UP * 2.0, Vector3(2.0 if i % 2 == 0 else 0.2, 4.0, 0.2 if i % 2 == 0 else 2.0)))
	await _seconds(0.3)
	_check(not help.offered, "no offer while nothing is pushed")
	Input.action_press("forward")
	await _seconds(3.6)
	_check(help.offered, "pushing against a wall for 3 s brings the offer")
	Input.action_press("get_free")
	await _seconds(1.3)
	Input.action_release("get_free")
	Input.action_release("forward")
	await _seconds(0.3)
	var gone := _me.global_position.distance_to(trap)
	_check(gone > 1.5 and gone < 30.0 and _me.is_on_floor(), "holding the key puts the player %.1f m back" % gone)
	_me.teleport(trap)
	await _seconds(0.3)
	help.ask()
	await _seconds(0.3)
	_check(_me.global_position.distance_to(trap) < 0.5, "a second jump has to wait")
	_me.motion.pace = 0.0
	Input.action_press("forward")
	await _seconds(3.6)
	_check(not help.offered, "no offer for somebody an activity holds still")
	Input.action_release("forward")
	_me.motion.pace = 1.0
	for wall in walls:
		wall.queue_free()


## Every screen closes with Esc, death and leaving the game give control back.
func _check_flow() -> void:
	var net := root.get_node("Net")
	var hud: GDScript = load("res://ui/hud.gd")
	_me.teleport(Vector3(0, _ground.height_at(0, 160) + 0.05, 160), 0.0)
	await _seconds(0.5)
	for screen: String in ["pause", "map", "journal", "help", "settings", "character", "notices"]:
		hud.open(screen)
		await _seconds(0.2)
		await _press("menu")
		_check(not hud.covered(), "Esc closes the %s screen" % screen)
	_me.set_health(0)
	await _seconds(0.5)
	_check(_me.stance == &"dead", "dies")
	await _seconds(7.0)
	var before := _me.global_position
	Input.action_press("forward")
	await _seconds(1.0)
	Input.action_release("forward")
	_check(_me.health > 0 and before.distance_to(_me.global_position) > 1.0, "outside an activity one gets up again and walks")
	var door: Area3D = _main.get_node("Island/Places/Japan").find_children("*", "Area3D", true, false).filter(
		func(node: Node) -> bool: return "states" in node and node.states == 2)[0]
	door.set_shared_state(1, true)
	_me.teleport(door.global_position + Vector3.UP * 0.05)
	await _seconds(0.3)
	door.use()
	await _seconds(0.5)
	_check(door.state == 1, "a door does not close on somebody in it")
	_me.teleport(door.global_position + door.global_basis.z * 1.3 + Vector3.UP * 0.05)
	await _seconds(0.3)
	door.use()
	await _seconds(1.0)
	_check(door.state == 0, "and closes once they stand clear")
	var seat: Area3D = _main.get_node("Island/Places").find_children("Sit0", "Area3D", true, false)[0]
	_me.teleport(seat.global_position + seat.global_basis.z)
	await _seconds(0.3)
	seat.use()
	await _seconds(0.3)
	hud.open("pause")
	net.leave()
	await _seconds(0.5)
	_check(not hud.covered() and seat.state == 0, "the game ends while sitting with a menu open: nothing stays behind")
	net.play_alone()
	await _seconds(0.5)
	_me = _main.get_node("Players/1")
	_motion = _me.get_node("Motion")
	before = _me.global_position
	Input.action_press("forward")
	await _seconds(1.0)
	Input.action_release("forward")
	_check(not _me.seat and before.distance_to(_me.global_position) > 1.0, "and the next game starts on foot")


func _wall(at: Vector3, size: Vector3) -> Node3D:
	var body := StaticBody3D.new()
	var holder := CollisionShape3D.new()
	holder.shape = BoxShape3D.new()
	holder.shape.size = size
	body.add_child(holder)
	_main.add_child(body)
	body.global_position = at
	return body


func _press(action: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await _seconds(0.1)


## Game time, not real time, so a busy PC does not change the result.
func _seconds(time: float) -> void:
	for i in ceili(time * Engine.physics_ticks_per_second):
		await physics_frame


# ---------------------------------------------------------------- parts
func _check_part(part: String) -> void:
	var started := Time.get_ticks_msec()
	var spots := _spots(part)
	var traps: Array[Vector3] = []
	_moves = 0
	print("%s: %d spots to try" % [part, spots.size()])
	for spot: Vector3 in spots:
		if _trapped.has(_key(spot)):
			traps.append(spot)
		elif not await _leads_away(spot, BUDGET) and not await _leads_away(spot, SECOND_LOOK):
			traps.append(spot)
	var pockets := _clusters(traps)
	print("%s: %d spots, %d moves, %d s, %d pockets" % [part, spots.size(), _moves, (Time.get_ticks_msec() - started) / 1000, pockets.size()])
	for pocket: Array in pockets:
		var at: Vector3 = pocket[0]
		print("    pocket at %s (%d spots, %.1f x %.1f m, ground %.2f)%s" % [at.snapped(Vector3.ONE * 0.01), pocket[1], pocket[2].x, pocket[2].z,
			_ground.height_at(at.x, at.z), _around(at)])
	_check(pockets.is_empty(), "%s: a way out from every spot" % part)


func _circles(part: String) -> Array:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/layout.json"))
	if layout.zones.has(part):
		var zone: Dictionary = layout.zones[part]
		return [[Vector2(zone.pos[0], zone.pos[1]), float(zone.radius)]]
	var circles := []
	if part == "water":
		for pond: Array in layout.ponds:
			circles.append([Vector2(pond[0], pond[1]), pond[2] + 3.0])
		for islet: Array in layout.islets:
			circles.append([Vector2(islet[0], islet[1]), islet[2] + 4.0])
		circles.append([Vector2(layout.waterfall.pool[0], layout.waterfall.pool[1]), layout.waterfall.pool_radius + 6.0])
		for road: Dictionary in layout.roads:            # both ends of every bridge
			for field: String in ["bridge", "bridge_z"]:
				if road.has(field):
					var along := 0 if field == "bridge" else 1
					for end: float in road[field]:
						var points: Array = road.points
						for i in points.size() - 1:
							var a := Vector2(points[i][0], points[i][1])
							var b := Vector2(points[i + 1][0], points[i + 1][1])
							if (end - a[along]) * (end - b[along]) <= 0.0 and a[along] != b[along]:
								circles.append([a.lerp(b, (end - a[along]) / (b[along] - a[along])), 14.0])
		for river: Dictionary in layout.rivers:          # a stretch of both banks every 90 m
			for i in river.points.size() - 1:
				var a: Array = river.points[i]
				var b: Array = river.points[i + 1]
				var from := Vector2(a[0], a[1])
				var to := Vector2(b[0], b[1])
				var across := (to - from).normalized().orthogonal()
				for n in ceili(from.distance_to(to) / 90.0):
					var mid := from.lerp(to, n * 90.0 / from.distance_to(to))
					for side: float in [-1.0, 1.0]:
						circles.append([mid + across * side * a[2] * 0.6, 6.0])
	elif part == "edges":
		var edge := 2048.0 / 2 - 6.0
		for i in 16:
			var along := -edge + i * edge * 2 / 16
			circles.append_array([[Vector2(along, -edge), 4.0], [Vector2(along, edge), 4.0], [Vector2(-edge, along), 4.0], [Vector2(edge, along), 4.0]])
		for point: Array in layout.waterfall.stream:
			circles.append([Vector2(point[0], point[1]), 6.0])
	return circles


## Every floor in the part with room for a standing body. Rocks in the wild give the spots right around them.
func _spots(part: String) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	if part == "rocks":
		var taken := {}
		for field: Node in _main.find_children("*", "Node3D", true, false):
			if field.get_script() and field.get_script().resource_path.ends_with("plant_field.gd"):
				for body: Node in field.get_children():
					if body is StaticBody3D:
						_rock_spots(body.get_rid(), taken, spots)
		return spots
	var seen := {}
	for circle: Array in _circles(part):
		var centre: Vector2 = circle[0]
		var radius: float = circle[1]
		var count := ceili(radius * 2.0 / NEAR_SPACING)
		var thin := roundi(OPEN_SPACING / NEAR_SPACING)
		for ix in count:
			for iz in count:
				var at := centre - Vector2.ONE * radius + Vector2(ix, iz) * NEAR_SPACING
				if at.distance_to(centre) > radius or seen.has(Vector2i(at / NEAR_SPACING)):
					continue
				seen[Vector2i(at / NEAR_SPACING)] = true
				for floor_at: Vector3 in _floors(at):
					var open := absf(floor_at.y - _ground.height_at(at.x, at.y)) < 0.25 and not _hits(floor_at + Vector3.UP * 1.2, 1.1, 1.6)
					if open and (ix % thin != 0 or iz % thin != 0):
						continue
					spots.append(floor_at)
	return spots


func _rock_spots(body: RID, taken: Dictionary, spots: Array[Vector3]) -> void:
	for i in PhysicsServer3D.body_get_shape_count(body):
		if PhysicsServer3D.shape_get_type(PhysicsServer3D.body_get_shape(body, i)) != PhysicsServer3D.SHAPE_CONCAVE_POLYGON:
			continue
		var rock := PhysicsServer3D.body_get_shape_transform(body, i).origin
		var cluster := Vector2i(Vector2(rock.x, rock.z) / 3.0)
		if taken.has(cluster):
			continue
		taken[cluster] = true
		for x in 5:
			for z in 5:
				spots.append_array(_floors(Vector2(rock.x, rock.z) + Vector2(x - 2, z - 2) * 0.8))


## The places to stand above and below each other at one spot of the map.
func _floors(at: Vector2) -> Array[Vector3]:
	var floors: Array[Vector3] = []
	var ground: float = _ground.height_at(at.x, at.y)
	var from := ground + 40.0
	for i in 8:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, from, at.y), Vector3(at.x, ground - 1.0, at.y), 1)
		var hit := _space.intersect_ray(ray)
		if not hit:
			break
		var p: Vector3 = hit.position
		if hit.normal.y > 0.72 and p.y > ground - 0.3 and not _hits(p + Vector3.UP * 0.98, 0.34, 1.75):
			if p.y > -1.5:
				floors.append(p)
		from = p.y - 0.12
	if ground < -1.35:                   # deep water: the spot is at the surface
		var p := _afloat(Vector3(at.x, 0.0, at.y))
		if not _hits(p + Vector3.UP * 0.98, 0.34, 1.6):
			floors.append(p)
	return floors


func _hits(centre: Vector3, radius: float, height: float) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = radius
	body.height = maxf(height, radius * 2.0)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = body
	ask.transform.origin = centre
	ask.collision_mask = 1
	return not _space.intersect_shape(ask, 1).is_empty()


# ---------------------------------------------------------------- the search
func _key(p: Vector3) -> Vector3i:
	return Vector3i((p / CELL).floor())


func _known_free(p: Vector3) -> bool:
	var other: Variant = _free.get(_key(p))
	if other == null or absf(other.y - p.y) > 0.2:
		return false
	var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, other + Vector3.UP * 0.6, 1)
	return _space.intersect_ray(ray).is_empty()


## Out at sea, far from any land, there is nothing to get stuck on.
func _open_water(p: Vector3) -> bool:
	if not _swims(p):
		return false
	for ring: float in [8.0, 18.0, 30.0]:
		for i in 12:
			if _ground.height_at(p.x + cos(i * TAU / 12.0) * ring, p.z + sin(i * TAU / 12.0) * ring) > -0.3:
				return false
	return true


## Best first, always on from the spot that is farthest out.
func _leads_away(start: Vector3, budget: int) -> bool:
	if _known_free(start) or _open_water(start):
		return true
	var came := {_key(start): [start, null]}
	var open: Array[Vector3] = [start]
	var far: Array[float] = [0.0]
	var visited := 0
	while not open.is_empty() and visited < budget:
		var best := 0
		for i in range(1, far.size()):
			if far[i] > far[best]:
				best = i
		var at := open[best]
		open[best] = open[-1]
		far[best] = far[-1]
		open.pop_back()
		far.pop_back()
		visited += 1
		for jump: bool in [false, true]:
			var moved_any := false
			for turn in 8:
				if Time.get_ticks_msec() - _since > BATCH_MS:
					await physics_frame
					_since = Time.get_ticks_msec()
				var way := Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 8.0)
				var next := _step(at, way, jump)
				if next.distance_to(at) < 0.12:
					continue
				moved_any = true
				var key := _key(next)
				if came.has(key) or _trapped.has(key):
					continue
				came[key] = [next, _key(at)]
				var out := Vector2(next.x - start.x, next.z - start.z).length()
				if _known_free(next) or out > AWAY and next.y - _ground.height_at(next.x, next.z) < 0.6 and next.y > -0.6:
					_mark_free(came, key)
					return true
				open.append(next)
				# the goal is land: dry spots first, then the shallower water
				far.append(out if next.y > -0.6 else _ground.height_at(next.x, next.z) * 10.0 + out * 0.1 - 100.0)
			# jumping is only worth it from where walking found nothing new
			if not jump and moved_any and not far.is_empty() and far.max() > Vector2(at.x - start.x, at.z - start.z).length() + 0.2 and at.y > -0.6:
				break
	if visited < budget:
		for key: Vector3i in came:
			_trapped[key] = true
	return false


func _mark_free(came: Dictionary, key: Variant) -> void:
	while key != null:
		_free[key] = came[key][0]
		key = came[key][1]


## One short move with a movement key held: about 0.6 m, or one jump.
func _step(from: Vector3, way: Vector3, jump: bool) -> Vector3:
	_moves += 1
	_me.global_position = from
	_me.stance = &"swim" if _swims(from) else &"ground"
	_body()
	_me.velocity = Vector3.DOWN
	_me.move_and_slide()
	_me.global_position = from
	_me.yaw = atan2(-way.x, -way.z)
	if jump:
		if _motion._try_climb():
			return _climbed()
		if _me.stance == &"swim":
			return from
		_me.velocity.y = JUMP
	for i in (18 if jump else 10 if _me.stance == &"swim" else 3):     # about 0.6 m on land, 1 m in water
		_motion._keep_on_island()
		_me.stance = &"swim" if _motion._swims() else &"ground"
		_body()
		var swimming: bool = _me.stance == &"swim"
		var speed := 2.0 if swimming else RUN
		_me.velocity.x = way.x * speed
		_me.velocity.z = way.z * speed
		if swimming:
			_me.velocity.y = (FLOAT - _me.global_position.y) * 5.0
		elif not _me.is_on_floor():
			_me.velocity.y -= 12.5 * _dt
			if jump and _me.velocity.y < 1.5 and _motion._try_climb():
				return _climbed()
		_motion._move(_dt)
		if jump and i > 4 and _me.is_on_floor():
			break
	return _settle()


func _climbed() -> Vector3:
	_motion.climb_time = 0.0
	_me.global_position = _motion._climb_to
	_me.stance = &"ground"
	_body()
	return _settle()


func _body() -> void:
	_motion._set_height(1.2 if _me.stance == &"swim" else 1.8)


func _swims(p: Vector3) -> bool:
	return -_ground.height_at(p.x, p.z) > 1.35 and -p.y > 1.25


## Lets the body come to rest.
func _settle() -> Vector3:
	_me.velocity = Vector3.ZERO
	for i in 60:
		_motion._keep_on_island()
		if _motion._swims():
			return _afloat(_me.global_position)
		if _me.stance == &"swim":
			_me.stance = &"ground"
			_body()
			_motion._keep_on_island()
		_me.velocity = Vector3(0, _me.velocity.y - 12.5 * _dt, 0)
		_me.move_and_slide()
		if _me.is_on_floor():
			break
	return _me.global_position


func _afloat(p: Vector3) -> Vector3:
	return Vector3(p.x, maxf(FLOAT, _ground.height_at(p.x, p.z)), p.z)


# ---------------------------------------------------------------- the report
## Spots that are close together, as [first spot, count, size].
func _clusters(points: Array[Vector3]) -> Array:
	var clusters := []
	for p in points:
		var found := false
		for c: Array in clusters:
			var box: AABB = c[3]
			if box.grow(1.5).has_point(p):
				c[3] = box.expand(p)
				c[1] += 1
				found = true
				break
		if not found:
			clusters.append([p, 1, Vector3.ZERO, AABB(p, Vector3.ZERO)])
	for c: Array in clusters:
		c[2] = (c[3] as AABB).size
	return clusters


## What stands around a pocket, so it can be found in the scenes.
func _around(at: Vector3) -> String:
	var ball := SphereShape3D.new()
	ball.radius = 0.9
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.transform.origin = at + Vector3.UP * 0.8
	ask.collision_mask = 1
	var names := {}
	for hit in _space.intersect_shape(ask, 8):
		var body: Node = hit.collider
		var shape: Node = body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) if body.get_shape_owners().size() > 0 else null
		names["%s%s" % [_main.get_path_to(body), "/" + shape.name if shape else ""]] = true
	return " by " + ", ".join(names.keys())


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	_failed += int(not ok)
