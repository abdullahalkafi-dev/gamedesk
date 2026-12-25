class_name Race
extends MiniGame
## A car race on the river road or a boat race on the river, through gates in order. Join at the start board; the host
## gives everybody a vehicle, adds computer rivals when few friends play, counts the gates and keeps the best times.

const KINDS := {
	&"car": {"title": "Car race", "vehicle": "coupe", "board": Vector3(62.0, 31.0, 180.0), "gate_half": 4.6, "reach": 9.0, "engine": 1.0, "top": 22.0, "lane": 1.7, "turn": 5.0,
		"start_point": 16, "points": [60, 110, 160, 214, 160, 110, 60, 16]},
	&"boat": {"title": "Boat race", "vehicle": "motor_boat", "board": Vector3(68.0, 55.0, 90.0), "gate_half": 7.5, "reach": 14.0, "engine": 2.3, "top": 13.0, "lane": 3.5, "turn": 8.0,
		"start": Vector2(105, 82),
		"gates": [Vector2(108, 150), Vector2(136, 225), Vector2(150, 262), Vector2(136, 340), Vector2(113, 412), Vector2(136, 340), Vector2(150, 262), Vector2(136, 225), Vector2(108, 150), Vector2(105, 82)]},
}
const GATHER := 15.0                   # seconds to join before the vehicles appear
const GRID := 4.0                      # seconds in the vehicles before the start
const LAST_CHANCE := 60.0              # seconds left once the first one finishes
const LIMIT := 300.0
const LAST_HUMAN := 25.0                # seconds rivals get once every friend has finished
const RESULTS := 14.0
const OUT_OF_VEHICLE := 6.0
const STUCK := 5.0
const BEST := 5
const GATE_HEIGHT := 5.0
const RIVALS := {-1: ["Rahim", 0.86], -2: ["Yuki", 0.92], -3: ["Kumar", 0.8]}    # name and how fast each one drives
const WITH_RIVALS := 4                 # rivals fill up to this many racers when fewer than three friends play
const BEHIND := 0.12                   # the most extra engine for those behind

var kind := &"car"
var _spec := {}
var _gates: Array[Transform3D] = []    # +Z is the way through; the first is the start line
var _grid: Array[Transform3D] = []
var _board := Vector3.ZERO
var _markers: Array[Node3D] = []
var _cars := {}                        # peer -> Vehicle
var _away := {}                        # host: peer -> seconds out of the vehicle
var _stuck := {}                       # host: peer -> seconds not moving
var _clock_wait := 0.0
var _course: RaceCourse
var _gate_at: Array[int] = []          # where on the course each gate is
var _places := {}                      # peer -> where on the course the racer is
var _minds := {}                       # rival -> what its driver remembers
var _drivers := {}                     # rival -> the person seen at the wheel
var _wrong := 0.0
var _was := {}                         # host: peer -> where the vehicle was a tick ago


func _init(kind_ := &"car") -> void:
	kind = kind_
	_spec = KINDS[kind]
	title = _spec.title


func _ready() -> void:
	most_members = 8
	super()
	_lay_course()
	for i in _gates.size() - (0 if kind == &"car" else 1):
		_markers.append(_marker(i))
	_show_gates()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var at: Vector3 = _spec.board
	_board = Vector3(at.x, GameKit.floor_at(get_world_3d(), at.x, at.y), at.y)
	var sign_ := GameKit.sign_board(self, title, "Join the %s" % title.to_lower())
	sign_.position = _board
	sign_.rotation.y = deg_to_rad(at.z)
	sign_.used.connect(_on_board)


func fresh() -> Dictionary:
	return {"run": 0, "left": 0.0, "time": 0.0, "grid": false}


func _lay_course() -> void:
	var points: Array[Vector3] = []
	var line: Array[Vector3] = []
	if kind == &"car":
		var road: PackedVector3Array = Roads.current.lines["port"]
		points.append(road[_spec.start_point])
		for i: int in _spec.points:
			points.append(road[mini(i, road.size() - 1)])
		for p in road:
			line.append(p)
	else:
		for p: Vector2 in [_spec.start] + _spec.gates:
			points.append(Vector3(p.x, Water.LEVEL, p.y))
		line.append(points[0] + Vector3(0, 0, -20))
		for i in _spec.gates.size() / 2 + 1:
			line.append(points[i])
	_course = RaceCourse.there_and_back(line, _spec.lane, _spec.turn)
	var from := 0
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) * Vector3(1, 0, 1)
		if way.length() < 1.0:                                  # the turn and the finish
			way = (points[i] - points[i - 1]) * Vector3(1, 0, 1)
		_gates.append(Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), points[i]))
		from = _course.reach(points[i], from, _spec.lane + 3.5)
		_gate_at.append(from)
	var start := _gates[0]
	for slot in most_members:
		if kind == &"car":
			var road: PackedVector3Array = Roads.current.lines["port"]
			var i: int = _spec.start_point - 3 - (slot / 2) * 4
			var at: Vector3 = road[maxi(i, 0)] + start.basis.x * (1.7 if slot % 2 else -1.7)
			_grid.append(Transform3D(start.basis, at + Vector3.UP * 0.5))
		else:
			var at := start.origin + start.basis.x * ((slot % 4) - 1.5) * 4.5 - start.basis.z * (8.0 + (slot / 4) * 8.0)
			_grid.append(Transform3D(start.basis, at))


## A gate: painted posts and a banner over the road, or two striped buoys on the water. Lamps burn there at night.
func _marker(i: int) -> Node3D:
	var gate := Node3D.new()
	gate.transform = _gates[i]
	add_child(gate)
	var half: float = _spec.gate_half
	var colour := Color(0.12, 0.12, 0.14) if i == 0 else Color(0.85, 0.2, 0.06)
	var white := GameKit.paint(Color(0.93, 0.92, 0.86), 0.45)
	var painted := GameKit.paint(colour, 0.45)
	for side: float in [-half, half]:
		if kind == &"car":
			for k in 8:
				GameKit.rod(gate, 0.12, 0.12, 0.575, painted if k % 2 == 0 else white, Vector3(side, 0.29 + 0.575 * k, 0))
			GameKit.rod(gate, 0.3, 0.2, 0.25, GameKit.paint(Color(0.3, 0.3, 0.3)), Vector3(side, 0.12, 0))
			GameKit.lamp(gate, Vector3(side, 4.75, 0))
		else:
			for k in 4:
				GameKit.rod(gate, 0.62 - 0.1 * k, 0.52 - 0.1 * k, 0.32, painted if k % 2 == 0 else white, Vector3(side, 0.05 + 0.32 * k, 0))
			GameKit.rod(gate, 0.05, 0.04, 2.4, GameKit.wood(), Vector3(side, 2.4, 0))
			GameKit.box(gate, Vector3(0.95, 0.6, 0.03), painted, Vector3(side - signf(side) * 0.5, 3.25, 0))
			GameKit.box(gate, Vector3(0.95, 0.18, 0.04), white, Vector3(side - signf(side) * 0.5, 3.25, 0))
			GameKit.lamp(gate, Vector3(side, 3.75, 0))
	if kind == &"car":
		var cream := GameKit.paint(Color(0.93, 0.86, 0.66), 0.6)
		GameKit.box(gate, Vector3(half * 2.0, 0.86, 0.06), cream, Vector3(0, 4.3, 0))
		GameKit.box(gate, Vector3(half * 2.0 - 0.14, 0.72, 0.09), painted, Vector3(0, 4.3, 0))
		GameKit.bunting(gate, Vector3(-half, 3.84, 0), Vector3(half, 3.84, 0), 26)
		for face: float in [1.0, -1.0]:
			var words := GameKit.text(gate, "START - FINISH" if i == 0 else "GATE %d" % i, 0.55, Vector3(0, 4.3, 0.06 * face), Color(1.0, 0.93, 0.7))
			words.rotation.y = 0.0 if face > 0.0 else PI
			words.outline_modulate = Color(0.2, 0.05, 0.03)
			words.visibility_range_end = 250.0
			if i == 0:
				for x: float in [-1.0, 1.0]:
					for k in 8:
						GameKit.box(gate, Vector3(0.18, 0.18, 0.012), white if k % 2 == int(k / 2 % 2) else painted, Vector3(x * (half - 0.45 - (k % 2) * 0.18), 4.03 + (k / 2) * 0.18, 0.052 * face))
	return gate


## The start line always shows; during a race also the next gate of the own player.
func _show_gates() -> void:
	var next := -1
	if playing() and phase != &"results":
		next = members[Player.mine.peer].get("gate", 0) + 1
	for i in _markers.size():
		var is_finish := next == _gates.size() - 1 and i == 0
		_markers[i].visible = i == 0 or i == next or is_finish


func details_for(_peer: int) -> Dictionary:
	return {}


func _on_board(peer: int) -> void:
	if peer != multiplayer.get_unique_id():
		return
	if members.has(peer):
		_start_now.rpc_id(1)
	elif phase == &"open" or phase == &"countdown" and not data.grid:
		ask_join()
	else:
		Hud.say("A race is on. Wait for it to end.")


@rpc("any_peer", "call_local", "reliable")
func _start_now() -> void:
	if multiplayer.is_server() and members.has(multiplayer.get_remote_sender_id()) and phase == &"countdown" and data.left > GRID:
		data.left = GRID
		sync()


func gone(peer: int) -> bool:
	return peer > 0 and super(peer)


func player_name(peer: int) -> String:
	return RIVALS[peer][0] if peer < 0 else super(peer)


# ---------------------------------------------------------------- host rules
func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	for peer: int in members.keys():
		if gone(peer) or data.grid and not members[peer].has("slot"):
			drop(peer)
	if members.keys().all(func(id: int) -> bool: return id < 0):
		if phase != &"open":
			members = {}
			_go(&"open")
		return
	match phase:
		&"open":
			data.run += 1
			data.left = GATHER
			_go(&"countdown")
		&"countdown":
			data.left -= delta
			if not data.grid and data.left <= GRID:
				_fill_grid()
			elif data.left <= 0.0:
				data.time = 0.0
				data.left = LIMIT
				_go(&"running")
		&"running":
			_run(delta)
		&"results":
			data.left -= delta
			if data.left <= 0.0:
				members = {}
				_go(&"open")


func _go(to: StringName) -> void:
	if to == &"open":
		data.grid = false
		_away.clear()
		_stuck.clear()
	phase = to
	phase_changed.emit(to)
	sync()


func _fill_grid() -> void:
	var slot := 0
	var humans := members.size()
	var racers := members.keys() + (RIVALS.keys().slice(0, WITH_RIVALS - humans) if humans < 3 else [])
	for peer: int in racers:
		members[peer] = {"slot": slot, "gate": 0, "time": 0.0, "place": slot + 1}
		slot += 1
	data.grid = true
	data.boost = {}
	_places.clear()
	_minds.clear()
	_was.clear()
	sync()
	await get_tree().create_timer(0.8).timeout
	for peer: int in members:
		if peer > 0 and _cars.has(peer):
			if Player.all[peer].has_method(&"release_seat"):
				Player.all[peer].release_seat()       # off a bench or out of another car first
			_cars[peer].put_driver(peer)


func _run(delta: float) -> void:
	data.time += delta
	data.left -= delta
	var changed := false
	var racing := 0
	for peer: int in members.keys():
		var racer: Dictionary = members[peer]
		var car: Vehicle = _cars.get(peer)
		if racer.time > 0.0 or car == null:
			continue
		racing += 1
		var seated := peer < 0 or _sits_in(Player.all[peer], car)
		_away[peer] = 0.0 if seated else _away.get(peer, 0.0) + delta
		if _away[peer] > OUT_OF_VEHICLE:
			drop(peer)
			continue
		var still: bool = seated and (peer < 0 or absf(car.throttle) > 0.5) and absf(car.speed) < 0.6 or car.global_position.y < Water.LEVEL - 1.2
		_stuck[peer] = _stuck.get(peer, 0.0) + delta if still else 0.0
		if _stuck[peer] > STUCK:
			_put_back(peer)
		var from: Vector3 = _was.get(peer, car.global_position)
		_was[peer] = car.global_position
		if seated and _passed(_gates[racer.gate + 1], from, car.global_position):
			racer.gate += 1
			changed = true
			if racer.gate == _gates.size() - 1:
				racer.time = data.time
				data.left = minf(data.left, LAST_CHANCE)
				if peer > 0:
					_note_time(peer, racer.time)
	if members.keys().all(func(id: int) -> bool: return id < 0 or members[id].time > 0.0):
		data.left = minf(data.left, LAST_HUMAN)
	_clock_wait -= delta
	if _clock_wait <= 0.0:
		_help_the_slow()
	if _place() or changed or _clock_wait <= 0.0:
		_clock_wait = 0.5
		sync()
	if racing == 0 or data.left <= 0.0:
		data.left = RESULTS
		_go(&"results")


## Whether the way from one spot to the next goes forward through a gate.
func _passed(gate: Transform3D, from: Vector3, to: Vector3) -> bool:
	var at := gate.affine_inverse() * to
	return (gate.affine_inverse() * from).z < 0.0 and at.z >= 0.0 and absf(at.x) < _spec.reach and absf(at.y) < GATE_HEIGHT


## Metres along the course, followed from one moment to the next.
func _way_done(peer: int) -> float:
	var memory: Dictionary = _places.get_or_add(peer, RaceCourse.new_memory())
	var gate: int = members[peer].get("gate", 0)
	memory.at = clampi(_course.nearest(_cars[peer].global_position, memory.at), _gate_at[gate] - 4, _gate_at[mini(gate + 1, _gates.size() - 1)] + 4)
	return memory.at * RaceCourse.STEP


## Friends and rivals who are behind get a little more engine; a rival far ahead eases off.
func _help_the_slow() -> void:
	var lead := 0.0
	for peer: int in members:
		if peer > 0 and _cars.has(peer):
			lead = maxf(lead, _way_done(peer))
	for peer: int in members:
		if _cars.has(peer):
			var behind := lead - _way_done(peer)
			data.boost[peer] = snappedf(1.0 + clampf(behind / 400.0, -BEHIND if peer < 0 else 0.0, BEHIND), 0.02)


## Sets everybody's place; true when one changed.
func _place() -> bool:
	var order := members.keys()
	var rank := func(peer: int) -> float:
		var racer: Dictionary = members[peer]
		if racer.time > 0.0:
			return racer.time
		var next: Vector3 = _gates[racer.gate + 1].origin
		var far: float = _cars[peer].global_position.distance_to(next) if _cars.has(peer) else 0.0
		return 1e7 - racer.gate * 1e4 + far
	order.sort_custom(func(a: int, b: int) -> bool: return rank.call(a) < rank.call(b))
	var changed := false
	for i in order.size():
		changed = changed or members[order[i]].place != i + 1
		members[order[i]].place = i + 1
	return changed


func _note_time(peer: int, time: float) -> void:
	var best: Array = records.get("best", [])
	best.append([time, player_name(peer)])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	records.best = best.slice(0, BEST)
	save_records()


func record_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for entry: Array in records.get("best", []):
		lines.append("%s  %s" % [_clock(entry[0]), entry[1]])
	return lines


@rpc("any_peer", "call_local", "reliable")
func _ask_back() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and phase == &"running" and _cars.has(peer):
		_put_back(peer)


## Host only: back on the last gate, looking at the next one.
func _put_back(peer: int) -> void:
	if members[peer].time > 0.0:            # home already: there is no next gate
		return
	_stuck[peer] = 0.0
	_was.erase(peer)
	var gate: int = members[peer].get("gate", 0)
	var at := _gates[gate].origin if gate > 0 else _grid[members[peer].slot].origin
	var way := _gates[gate + 1].origin - at
	_places[peer] = RaceCourse.new_memory()
	_places[peer].at = _gate_at[gate]
	_minds[peer] = _places[peer].duplicate()
	_cars[peer].put_back(Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), at + Vector3.UP * (0.8 if kind == &"car" else 0.1)))


# ---------------------------------------------------------------- vehicles, on every PC
func _applied() -> void:
	var wanted := {}
	if data.get("grid", false):
		for peer: int in members:
			if members[peer].has("slot"):
				wanted[peer] = "Racer_%d_%d" % [data.run, members[peer].slot]
	for peer: int in _cars.keys():
		if not wanted.has(peer) or _cars[peer].name != wanted[peer]:
			_remove_car(peer)
	for peer: int in wanted:
		if not _cars.has(peer):
			_add_car(peer, wanted[peer])
	for peer: int in _cars:
		_cars[peer].held = phase == &"countdown"
		_cars[peer].boost = _spec.engine * data.get("boost", {}).get(peer, 1.0)
	_show_gates()


func _add_car(peer: int, name_: String) -> void:
	var car: Vehicle = Car.new() if kind == &"car" else Boat.new()
	car.name = name_
	car.kind = _spec.vehicle
	car.transform = _grid[members[peer].slot]
	car.held = true
	car.set(&"reserved_for", peer)                   # nobody else takes this wheel
	add_child(car)
	if car is Car:
		car.set_paint(members[peer].slot)             # every racer in another colour
	for other: Vehicle in _cars.values():
		car.add_collision_exception_with(other)          # nobody can spin another off
	_cars[peer] = car
	_places.erase(peer)
	_minds.erase(peer)
	if peer < 0:
		_add_rival(peer, car)
	if peer == multiplayer.get_unique_id() and Player.mine and Player.mine.seat and Player.mine.seat.has_method("leave"):
		Player.mine.seat.leave()


## A person at the wheel for everybody to see; the host also drives.
func _add_rival(peer: int, car: Vehicle) -> void:
	var human: Human = load("res://characters/human.tscn").instantiate()
	human.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(human)
	human.set_look(Human.random_look(-peer * 977))
	human.set_motion(&"drive", Vector2.ZERO)
	_drivers[peer] = human
	if multiplayer.is_server():
		car.pilot = _rival_drive.bind(peer, car)


func _rival_drive(peer: int, car: Vehicle) -> Vector3:
	var memory: Dictionary = _minds.get_or_add(peer, RaceCourse.new_memory())
	if phase != &"running" or members.get(peer, {}).get("time", 0.0) > 0.0:
		return Vector3(0, 0, 1)
	return _course.drive(car, memory, _spec.top * RIVALS[peer][1] * data.boost.get(peer, 1.0), get_physics_process_delta_time())


func _remove_car(peer: int) -> void:
	var car: Vehicle = _cars[peer]
	_cars.erase(peer)
	car.pilot = Callable()
	if _drivers.has(peer):
		_drivers[peer].queue_free()
		_drivers.erase(peer)
	for player: Player in Player.all.values():
		if _sits_in(player, car):
			player.set_vehicle_seat(null)
			if player.is_mine():
				var side := (player.peer % 5 - 2) * 0.9
				player.teleport(_board + Vector3(side, 0.3, 1.6).rotated(Vector3.UP, deg_to_rad(_spec.board.z)))
	car.set_physics_process(false)
	car.hide()
	car.collision_layer = 0
	car.collision_mask = 0
	car.freeze = true
	get_tree().create_timer(1.0).timeout.connect(car.queue_free)


static func _sits_in(player: Player, car: Vehicle) -> bool:
	return player.seat is VehicleSeat and (player.seat as VehicleSeat).vehicle == car


func _process(delta: float) -> void:
	if not multiplayer.is_server() and phase != &"open":   # the clock runs on between the host's updates
		data.left = data.get("left", 0.0) - delta
		data.time = data.get("time", 0.0) + delta
	if playing() and phase == &"running" and Controls.active() and Input.is_action_just_pressed("reload"):
		_ask_back.rpc_id(1)
	for peer: int in _drivers:
		_cars[peer].seats[0].pose(_drivers[peer])
	_watch_way(delta)
	super(delta)


## Notices when the own player drives against the course.
func _watch_way(delta: float) -> void:
	var me := multiplayer.get_unique_id()
	if not playing() or phase != &"running" or not _cars.has(me):
		_wrong = 0.0
		return
	var car: Vehicle = _cars[me]
	_way_done(me)
	var against := car.current_velocity().dot(_course.way_at(_places[me].at)) < -3.0
	_wrong = _wrong + delta if against else 0.0


func won(peer: int) -> bool:
	var racer: Dictionary = members.get(peer, {})
	return racer.get("place", 0) == 1 and racer.get("time", 0.0) > 0.0


func _clock(seconds: float) -> String:
	return "%d:%04.1f" % [int(seconds) / 60, fmod(seconds, 60.0)]


func screen() -> Dictionary:
	if not playing():
		return {}
	var mine: Dictionary = members[Player.mine.peer]
	var leave := "%s: leave the race" % key("menu")
	match phase:
		&"countdown":
			if not data.grid:
				return {"headline": "%s starts in %d" % [title, ceili(data.left)],
					"hint": "%d in the race. Friends join at the board. %s on the board: start now.   %s" % [members.size(), key("use"), leave]}
			return {"headline": str(ceili(data.left)), "big": true, "hint": "Get ready!"}
		&"running":
			if mine.get("time", 0.0) > 0.0:
				return {"headline": "Finished %s in %s" % [_ordinal(mine.place), _clock(mine.time)], "hint": leave}
			var gate: int = mine.get("gate", 0)
			var far := Player.mine.global_position.distance_to(_gates[gate + 1].origin)
			var go := "GO!   " if data.time < 1.5 else ""
			if _wrong > 1.2:
				return {"headline": "Wrong way! Turn round", "hint": "%s: back to the last gate   %s" % [key("reload"), leave]}
			return {"headline": "%sGate %d of %d   %s of %d   %s" % [go, gate + 1, _gates.size() - 1, _ordinal(mine.get("place", 1)), members.size(), _clock(data.time)],
				"hint": "Next gate %d m.   %s: back to the last gate   %s" % [far, key("reload"), leave]}
		&"results":
			var order := members.keys()
			order.sort_custom(func(a: int, b: int) -> bool: return members[a].get("place", 9) < members[b].get("place", 9))
			var lines := PackedStringArray()
			for peer: int in order:
				var time: float = members[peer].get("time", 0.0)
				lines.append("%s  %s   %s" % [_ordinal(members[peer].get("place", 1)), player_name(peer), _clock(time) if time > 0.0 else "not finished"])
			return {"headline": "Results\n" + "\n".join(lines)}
	return {}


static func _ordinal(place: int) -> String:
	return "%d%s" % [place, {1: "st", 2: "nd", 3: "rd"}.get(place, "th")]
