extends SceneTree
## A rough model of nights with a friend as the ghost, to balance the numbers in HorrorRules. Simple computer friends
## search, carry, throw, shine, hide and run; a simple computer ghost hears, sees, chases and grabs under the same
## rules. It is only a model: real players will be cleverer and clumsier than this.
##
## godot --headless --path games/island -s tests/horror_balance.gd            (under a minute)
##   add level=calm or level=nightmare; only Normal is aimed at 35 to 65 %

const NIGHTS := 40
const SEEKERS: Array[int] = [1, 2, 3, 5]
const HOUSES: Array[String] = ["school", "mansion"]
const TICK := 0.5
# How the model players behave.
const WALK := 3.6
const SPRINT := 5.6
const STAMINA := 12.0                # seconds somebody keeps sprinting before they tire
const SEARCH := 8.0                  # seconds to look round a place and open what is there
const WORK := 5.0                    # seconds at a lock or the altar
const NOTICE := 11.0                 # a friend sees her this far off
const GHOST_EYES := 11.0
const SHARP := .6                   # share of the chances a friend takes: throwing, shining, hiding
const FOUND_HIDDEN := 0.25           # chance that the ghost looks into the hiding place she passes

var _rules: GDScript
var _kind := ""
var _weakness: GDScript
var _points: Array[Vector3] = []     # places: items first, then hides, patrols, the altar, exits, starts, spawns
var _kinds := {}                     # kind -> place numbers
var _names := {}                     # item marker name -> place number
var _rooms: Array = []
var _ways := {}                      # "from,to" -> [samples, nearest place of each sample]
var _visible: Array[PackedByteArray] = []
var _map: RID
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_rules = load("res://activities/horror_rules.gd")
	_weakness = load("res://activities/ghost_weakness.gd")
	var level := "normal"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("level="):
			level = arg.get_slice("=", 1)
	var outside := 0
	print("house    friends   ghost wins   average length")
	for house: String in HOUSES:
		await _learn(house)
		for count: int in SEEKERS:
			var won := 0
			var length := 0.0
			for night in NIGHTS:
				_rng.seed = night * 977 + count * 31 + house.length()
				var result := _play(count, _rules.friend(_kind, count, level))
				won += int(result[0])
				length += result[1]
			var share := 100.0 * won / NIGHTS
			outside += int(share < 35.0 or share > 65.0)
			print("%-8s %d         %3.0f %%        %.1f min" % [house, count, share, length / NIGHTS / 60.0])
	print("ALL BETWEEN 35 AND 65 %" if outside == 0 else "%d cases outside 35 to 65 %%" % outside)
	quit(outside)


## Reads the house: its places, what each place sees and the ways between them.
func _learn(house: String) -> void:
	var scene: Node = load("res://zones/%s/%s.tscn" % [house, house]).instantiate()
	_points.clear()
	_kinds.clear()
	_names.clear()
	_ways.clear()
	for kind: String in ["Item", "Hide", "Patrol", "Altar", "Exit", "Start", "GhostSpawn"]:
		_kinds[kind] = []
		for marker: Node3D in scene.get_node("Markers").get_children():
			if marker.name.begins_with(kind + "_"):
				_kinds[kind].append(_points.size())
				if kind == "Item":
					_names[String(marker.name)] = _points.size()
				_points.append(marker.position)
	_kind = "nishi" if house == "mansion" else "onryo"
	scene.free()
	_rooms = JSON.parse_string(FileAccess.get_file_as_string("res://zones/%s/rooms.json" % house))
	if _map.is_valid():
		NavigationServer3D.free_rid(_map)
	_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(_map, 0.25)
	NavigationServer3D.map_set_cell_height(_map, 0.25)
	NavigationServer3D.map_set_active(_map, true)
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(region, _map)
	NavigationServer3D.region_set_navigation_mesh(region, load("res://zones/%s/navigation.tres" % house))
	while NavigationServer3D.map_get_iteration_id(_map) < 2:
		await physics_frame
	_visible.clear()
	for a in _points.size():
		var row := PackedByteArray()
		row.resize(_points.size())
		for b in _points.size():
			var straight := _points[a].distance_to(_points[b])
			if absf(_points[a].y - _points[b].y) < 1.5 and straight < 16.0 and _length(_way(a, b)) < straight * 1.15 + 0.8:
				row[b] = 1
		_visible.append(row)


func _way(from: int, to: int) -> Array:
	var key := from * 1000 + to
	if _ways.has(key):
		return _ways[key]
	var path := NavigationServer3D.map_get_path(_map, _points[from], _points[to], true)
	if path.is_empty():
		path = PackedVector3Array([_points[from], _points[to]])
	var samples: Array[Vector3] = [_points[from]]
	for corner in path:
		while samples[-1].distance_to(corner) > 0.5:
			samples.append(samples[-1].move_toward(corner, 0.5))
	samples.append(_points[to])
	var near := PackedInt32Array()
	for i in samples.size():
		var best := from
		if i % 4 == 0 or i == samples.size() - 1:
			for p in _points.size():
				if samples[i].distance_squared_to(_points[p]) < samples[i].distance_squared_to(_points[best]):
					best = p
		else:
			best = near[i - 1]
		near.append(best)
	_ways[key] = [samples, near]
	return _ways[key]


func _length(way: Array) -> float:
	return (way[0].size() - 1) * 0.5


## Somebody who walks between places.
class Walker:
	var way: Array
	var gone := 0.0
	var at: Vector3
	var near := 0
	var goal := 0

	func move(distance: float) -> void:
		gone += distance
		var i := mini(int(gone * 2.0), way[0].size() - 1)
		at = way[0][i]
		near = way[1][i]

	func arrived() -> bool:
		return gone * 2.0 >= way[0].size() - 1


func _head(walker: Walker, to: int) -> void:
	walker.goal = to
	walker.way = _way(walker.near, to)
	walker.gone = 0.0


func _stand_at(walker: Walker, place: int) -> void:
	walker.near = place
	walker.at = _points[place]
	_head(walker, place)


func _sees(a: Walker, b: Walker, reach: float) -> bool:
	return absf(a.at.y - b.at.y) < 1.5 and a.at.distance_to(b.at) < reach and (a.at.distance_to(b.at) < 2.0 or _visible[a.near][b.near] == 1)


## One night. Returns [ghost won, seconds].
func _play(count: int, balance: Array) -> Array:
	var night: Dictionary = _rules.plan(_names.keys(), _rooms, _kinds.Exit.size() - 1, _rng)
	var places: Array = _names.values()
	var contents := {}                 # place -> "thing", "tool:x", "salt"
	for name: String in night.things:
		contents[_names[name]] = "thing"
	for tool: String in night.tools:
		contents[_names[night.tools[tool]]] = "tool:" + tool
	for name: String in night.salt:
		contents[_names[name]] = "salt"
	var lock_of := {}                  # place -> tool that opens the way to it
	var lock_at := {}                  # tool -> place of its lock
	for lock: Dictionary in night.locks:
		for name: String in lock.places:
			lock_of[_names[name]] = lock.tool
		lock_at[lock.tool] = _names[lock.places[0]]
	var altar: int = _kinds.Altar[0]
	var back_exit: int = _kinds.Exit[1 + night.back % (_kinds.Exit.size() - 1)]
	var friends: Array[Dictionary] = []
	for i in count:
		var body := Walker.new()
		_stand_at(body, _kinds.Start[i % _kinds.Start.size()])
		friends.append({"body": body, "tool": "", "salt": 0, "carried": 0, "busy": 0.0, "flee": 0.0, "breath": STAMINA, "hidden": 0.0,
				"state": "free", "freed": false, "lives": balance[4], "task": "", "torch": 60.0 * 5})
	var ghost := Walker.new()
	var far: int = _kinds.GhostSpawn[0]
	for spawn: int in _kinds.GhostSpawn:
		if _points[spawn].distance_to(_points[_kinds.Start[0]]) > _points[far].distance_to(_points[_kinds.Start[0]]):
			far = spawn
	_stand_at(ghost, far)
	var weak: RefCounted = _weakness.new()
	var opened := {}                   # tools whose lock is open
	var searched := {}
	var known := {}                    # place -> what somebody saw there
	var done := {}                     # back gate parts
	var wards: Array = []              # [place, seconds left]
	var home := 0
	var bell := 0.0
	var unseen := 0.0
	var unseen_wait := 0.0
	var grab := 0.0
	var grab_wait := 0.0
	var clue := -1                     # where the ghost last heard or saw somebody
	var time := 0.0
	while time < balance[3] * 60.0:
		time += TICK
		bell -= TICK
		unseen -= TICK
		unseen_wait -= TICK
		grab_wait -= TICK
		for ward: Array in wards:
			ward[1] -= TICK
		wards = wards.filter(func(w: Array) -> bool: return w[1] > 0.0)
		var beams := 0
		for f: Dictionary in friends:
			if f.state != "free":
				continue
			var body: Walker = f.body
			f.busy -= TICK
			f.flee -= TICK
			var sees_her: bool = time > _rules.BLIND and unseen <= 0.0 and _sees(body, ghost, NOTICE)
			var felt: bool = body.at.distance_to(ghost.at) < _rules.HEART_REACH and absf(body.at.y - ghost.at.y) < 2.5
			if f.hidden > 0.0:
				f.hidden -= TICK
				continue
			if sees_her:
				var distance := body.at.distance_to(ghost.at)
				if f.torch > 0.0 and _rng.randf() < SHARP:
					beams += 1
					f.torch -= TICK * _rules.FOCUS_COST
				if f.salt > 0 and distance < _rules.SALT_REACH and weak.stun <= 0.0 and _rng.randf() < SHARP * 0.5:
					f.salt -= 1
					weak.stun = _rules.STUN
					grab = 0.0
				elif body.near == altar and bell <= 0.0 and _rng.randf() < SHARP:
					bell = _rules.BELL_PAUSE
					weak.rest = _rules.BELL_REST
					_stand_at(ghost, far)
				if f.flee <= 0.0:
					f.flee = 6.0
					f.task = ""
					f.busy = 0.0
					_head(body, _escape_from(body, ghost))
			elif felt and f.flee <= 0.0 and _rng.randf() < 0.05 * SHARP:
				var hide := _nearest(body.near, _kinds.Hide)
				if _points[hide].distance_to(body.at) < 7.0:
					_stand_at(body, hide)
					f.hidden = 10.0
					continue
			# Out of her sight again, one who has just run ducks into a hiding place close by.
			if f.flee > 0.0 and not sees_her and not _sees(ghost, body, GHOST_EYES):
				var near_hide := _nearest(body.near, _kinds.Hide)
				if _points[near_hide].distance_to(body.at) < 4.0 and _rng.randf() < SHARP * 0.3:
					_stand_at(body, near_hide)
					f.hidden = 8.0
					f.flee = 0.0
					continue
			if f.busy > 0.0:
				continue
			var running: bool = f.flee > 0.0 and f.breath > 0.0
			f.breath = clampf(f.breath + (-TICK if running else TICK * 0.5), 0.0, STAMINA)
			if not body.arrived():
				body.move((SPRINT if running else WALK) * TICK)
				if body.at.distance_to(ghost.at) < (14.0 if running else 6.0) and (running or _rng.randf() < 0.2):
					clue = body.near
				continue
			# Arrived: do what was meant here, then choose the next thing to do.
			var place := body.goal
			if f.task != "" and contents.has(place) and (not lock_of.has(place) or opened.has(lock_of[place])):
				known[place] = contents[place]
			match f.task:
				"search":
					searched[place] = true
				"lock":
					if f.tool != "" and lock_at.get(f.tool, -1) == place:
						opened[f.tool] = true
						clue = place if body.at.distance_to(ghost.at) < 18.0 else clue
				"altar":
					home += f.carried
					f.carried = 0
					for other: Dictionary in friends:
						if other.state == "spirit" and not other.freed:
							other.state = "free"
							other.freed = true
							_stand_at(other.body, altar)
							break
				"back":
					if f.tool != "" and f.tool in _rules.BACK_WAY:
						done[f.tool] = true
						clue = place if body.at.distance_to(ghost.at) < 16.0 else clue
						if f.tool == "fuse":
							f.tool = ""
				"leave":
					f.state = "out"
					continue
			match known.get(place, ""):
				"thing":
					f.carried += 1
					known.erase(place)
					contents.erase(place)
				"salt":
					if f.salt < _rules.SALT_CARRIED:
						f.salt += 1
						known.erase(place)
						contents.erase(place)
			_choose(f, friends, places, searched, known, contents, lock_of, lock_at, opened, done, home, altar, back_exit)
		if friends.any(func(f: Dictionary) -> bool: return f.state == "out"):
			return [false, time]
		if time < _rules.BLIND:
			continue
		# ---------------------------------------------------------- the ghost
		var holy := INF
		for place: int in _kinds.Exit + _kinds.Altar:
			holy = minf(holy, _points[place].distance_to(ghost.at))
		var pace: float = weak.step(TICK, beams, holy) * balance[0]
		var prey: Dictionary = {}
		for f: Dictionary in friends:
			if f.state == "free" and f.hidden <= 0.0 and _sees(ghost, f.body, GHOST_EYES) and (prey.is_empty() or ghost.at.distance_to(f.body.at) < ghost.at.distance_to(prey.body.at)):
				prey = f
		if not prey.is_empty():
			clue = prey.body.near
			if unseen_wait <= 0.0 and ghost.at.distance_to(prey.body.at) > 4.0 and weak.can_catch():
				unseen = _rules.UNSEEN
				unseen_wait = _rules.POWER_PAUSE.unseen * balance[2]
		if weak.weak and clue >= 0:
			clue = -1
			_head(ghost, _escape_from(ghost, ghost))
		elif clue >= 0 and ghost.goal != clue:
			_head(ghost, clue)
		elif clue < 0 and ghost.arrived():
			var alive := friends.filter(func(f: Dictionary) -> bool: return f.state == "free")
			# Like a player, she goes where the friends must come: now and then close to one of them.
			_head(ghost, alive[_rng.randi() % alive.size()].body.near if not alive.is_empty() and _rng.randf() < 0.12 else _kinds.Patrol[_rng.randi() % _kinds.Patrol.size()])
		if not ghost.arrived():
			var next: Vector3 = ghost.way[0][mini(int((ghost.gone + 1.0) * 2.0), ghost.way[0].size() - 1)]
			if wards.any(func(w: Array) -> bool: return next.distance_to(_points[w[0]]) < _rules.WARD_REACH):
				_head(ghost, _kinds.Patrol[_rng.randi() % _kinds.Patrol.size()])
				clue = -1
			else:
				ghost.move((SPRINT if not prey.is_empty() else WALK) * pace * TICK)
		elif clue == ghost.goal:
			clue = -1
		for f: Dictionary in friends:
			if f.state != "free" or not weak.can_catch() or unseen > 0.0 or grab_wait > 0.0:
				continue
			var near: bool = ghost.at.distance_to(f.body.at) < _rules.GRAB_REACH and absf(ghost.at.y - f.body.at.y) < 1.5
			if f.hidden > 0.0:
				near = near and _rng.randf() < FOUND_HIDDEN * TICK
			elif f.salt > 0 and near and _rng.randf() < SHARP * 0.4:
				wards.append([f.body.near, _rules.WARD])
				f.salt -= 1
			if not near:
				continue
			# A moving friend slips out of the hand now and then.
			if _rng.randf() < (0.55 if f.flee > 0.0 and f.breath > 0.0 else 0.3):
				grab_wait = _rules.GRAB_MISS
				break
			weak.rest = balance[1]
			grab_wait = 0.5
			clue = -1
			# What was carried lies where it happened, and the others know where.
			var lost: Array = []
			if f.tool != "":
				lost.append("tool:" + f.tool)
			for i in f.carried:
				lost.append("thing")
			for what: String in lost:
				var spot: int = -1
				for p: int in places:
					if not contents.has(p) and (not lock_of.has(p) or opened.has(lock_of[p])) \
							and (spot < 0 or _points[p].distance_to(f.body.at) < _points[spot].distance_to(f.body.at)):
						spot = p
				contents[spot] = what
				known[spot] = what
			f.tool = ""
			f.carried = 0
			f.hidden = 0.0
			f.flee = 0.0
			f.task = ""
			if f.lives > 0:
				f.lives -= 1
				_stand_at(f.body, _kinds.Start[_rng.randi() % _kinds.Start.size()])
			else:
				f.state = "spirit"
			break
		if not friends.any(func(f: Dictionary) -> bool: return f.state == "free"):
			return [true, time]
	return [true, balance[3] * 60.0]


## The next thing a friend goes to do: leave, carry home, work a lock, fetch something known, or search on.
func _choose(f: Dictionary, friends: Array[Dictionary], places: Array, searched: Dictionary, known: Dictionary, contents: Dictionary,
		lock_of: Dictionary, lock_at: Dictionary, opened: Dictionary, done: Dictionary, home: int, altar: int, back_exit: int) -> void:
	var body: Walker = f.body
	var go := func(place: int, task: String, seconds: float) -> void:
		f.task = task
		f.busy = seconds
		_head(body, place)
	if home >= _rules.WANTED:
		go.call(_kinds.Exit[0], "leave", 0.0)
		return
	if done.size() == _rules.BACK_WAY.size():
		go.call(back_exit, "leave", 0.0)
		return
	# A tool that has done its work is put down, so that the hand is free for the next one.
	if f.tool != "" and (not lock_at.has(f.tool) or opened.has(f.tool)) and (f.tool not in _rules.BACK_WAY or done.has(f.tool)):
		f.tool = ""
	var carried := 0
	for other: Dictionary in friends:
		carried += other.carried
	if f.carried >= 2 or f.carried > 0 and home + carried >= _rules.WANTED:
		go.call(altar, "altar", WORK)
		return
	if f.tool in _rules.BACK_WAY and not done.has(f.tool):
		go.call(back_exit, "back", WORK)
		return
	if f.tool != "" and not opened.has(f.tool) and lock_at.has(f.tool):
		go.call(lock_at[f.tool], "lock", WORK)
		return
	var open := func(place: int) -> bool: return not lock_of.has(place) or opened.has(lock_of[place])
	for place: int in known:
		var what: String = known[place]
		if not contents.has(place) or not open.call(place):
			continue
		if what.begins_with("tool:") and f.tool == "":
			var tool := what.get_slice(":", 1)
			if tool in _rules.BACK_WAY and not done.has(tool) or lock_at.has(tool) and not opened.has(tool):
				f.tool = tool
				known.erase(place)
				contents.erase(place)
				go.call(place, "", WORK)
				return
		elif what == "thing":
			go.call(place, "", 1.0)
			return
	var left := places.filter(func(p: int) -> bool: return not searched.has(p) and open.call(p))
	if left.is_empty():
		if f.carried > 0:
			go.call(altar, "altar", WORK)
		else:
			searched.clear()
			go.call(places[_rng.randi() % places.size()], "search", SEARCH)
		return
	left.sort_custom(func(a: int, b: int) -> bool: return body.at.distance_squared_to(_points[a]) < body.at.distance_squared_to(_points[b]))
	var pick: int = left[_rng.randi() % mini(3, left.size())]
	f.task = "search"
	f.busy = SEARCH
	_head(body, pick)


func _nearest(from: int, among: Array) -> int:
	var best: int = among[0]
	for place: int in among:
		if _points[place].distance_to(_points[from]) < _points[best].distance_to(_points[from]):
			best = place
	return best


## A place to run to: far from her, not too far from here.
func _escape_from(body: Walker, ghost: Walker) -> int:
	var best: int = _kinds.Patrol[0]
	var score := -INF
	for place: int in _kinds.Patrol:
		var value: float = _points[place].distance_to(ghost.at) - 0.6 * _points[place].distance_to(body.at) + _rng.randf() * 4.0
		if value > score:
			score = value
			best = place
	return best
