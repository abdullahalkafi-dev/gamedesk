class_name Villagers
extends Node3D
## The villagers' day. The host decides where each one should be by the island clock, the rain and the noise,
## and finds the way; the other PCs only walk them along it. Talking to one gets a short line, spoken and written.

const People := preload("res://life/people.gd")
const THINK_EVERY := 0.5
const CELLS := 1200                    # of a walk grid looked at in one physics step
const STAY := Vector2(25.0, 70.0)      # seconds at one spot before the next of the list
const DAY := 6.0
const EVENING := 17.0
const NIGHT := 20.0
const LATE := 23.0
const WET := 0.3                       # rain from which people take cover
const BANG_REACH := 40.0
const DUCK := 5.0
const GREET := 2.8
const GREET_AGAIN := 90.0
const FAR := 220.0                     # nobody this near: they are moved, not walked
const SUBTITLE := 6.0

var people: Array[Villager] = []

var _grids := {}                       # zone -> WalkGrid
var _origins := {}                     # zone -> Vector3
var _wanted: Array[String] = []        # host: what each one is doing, as "home" or "list:number"
var _stay: Array[float] = []
var _said: Array[int] = []             # host: the line each one says next
var _greeted := {}                     # host: [villager, peer] -> time
var _think := 0.0
var _bang_wait := 0.0
var _gun: Node
var _daylight: Daylight
var _text: Label
var _text_box: Control
var _text_time := 0.0


func _ready() -> void:
	add_to_group("shared_state")
	_daylight = get_parent().get_node("Daylight")
	for id: String in People.AREAS:
		var zone: Dictionary = Places.layout.zones[id]
		_origins[id] = Vector3(zone.pos[0], zone.y + People.AREAS[id].floor, zone.pos[1])
	for i in People.PEOPLE.size():
		var person := Villager.new()
		person.name = "V%d" % i
		person.data = People.PEOPLE[i]
		add_child(person)
		person.talk.used.connect(_answer.bind(i))
		people.append(person)
	_wanted.resize(people.size())
	_stay.resize(people.size())
	_said.resize(people.size())
	for i in people.size():
		_put_now(i, _plan(i, 0))
	Net.closed.connect(func(_reason: String) -> void: _wanted.fill(""))


## The spot list in force for one of them: "home", "day" or "eve".
func list_for(i: int) -> String:
	var data: Dictionary = people[i].data
	var hour := _daylight.hour
	if hour < DAY or hour >= (LATE if data.has("late") else NIGHT):
		return "home"
	if _daylight.rain > WET and not data.has("wet"):
		return "home"
	if data.zone == "port" and _arena_busy():
		return "home"
	return "eve" if hour >= EVENING and data.has("eve") else "day"


## Where one of the lists leads: [point on the ground plane, what to do, way to face, at home].
func _plan(i: int, number: int) -> Array:
	var data: Dictionary = people[i].data
	var origin: Vector3 = _origins[data.zone]
	var list := list_for(i)
	var flat := Vector2(origin.x, origin.z)
	if list == "home":
		return [flat + data.home, &"stand", 0.0, true]
	var spot: Array = data[list][number % data[list].size()]
	return [flat + Vector2(spot[0], spot[1]), StringName(spot[3]), deg_to_rad(spot[2]), false]


func _put_now(i: int, plan: Array) -> void:
	people[i].put(_on_floor(i, plan[0]), PackedVector2Array(), plan[1], plan[2], plan[3], Villager.WALK)


func _on_floor(i: int, at: Vector2) -> Vector3:
	var origin: Vector3 = _origins[people[i].data.zone]
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, origin.y + WalkGrid.LOOK_FROM, at.y), Vector3(at.x, origin.y - 4.0, at.y), Layers.WORLD)
	var hit := space.intersect_ray(ray)
	return Vector3(at.x, float(hit.position.y) if hit else origin.y, at.y)


func _physics_process(delta: float) -> void:
	_listen_for_shots(delta)
	if not multiplayer.is_server() or not Net.online():
		return
	_build_grids()
	_think -= delta
	if _think > 0.0:
		return
	_think += THINK_EVERY
	var time := Time.get_ticks_msec() * 0.001
	for i in people.size():
		_decide(i)
		var person := people[i]
		if person.indoors or person.ducking > 0.0:
			continue
		for player: Player in Player.all.values():
			if not player.ghost and player.global_position.distance_to(person.global_position) < GREET:
				if time - float(_greeted.get([i, player.peer], -999.0)) > GREET_AGAIN:
					CharacterVoice.say(person, _greeting(person))
				_greeted[[i, player.peer]] = time


func _decide(i: int) -> void:
	var person := people[i]
	var list := list_for(i)
	var at := _wanted[i].get_slice(":", 0)
	var number := int(_wanted[i].get_slice(":", 1))
	if list == at:
		if list == "home" or not person.route.is_empty() or person.data[list].size() < 2:
			return
		_stay[i] -= THINK_EVERY
		if _stay[i] > 0.0:
			return
		number += 1
	else:
		number = 0
	var grid: WalkGrid = _grids.get(person.data.zone)
	if not grid or not grid.ready:
		return
	var plan := _plan(i, number)
	var first := _wanted[i] == ""
	_wanted[i] = "%s:%d" % [list, number]
	_stay[i] = randf_range(STAY.x, STAY.y)
	var near := Player.all.values().any(func(p: Player) -> bool: return p.global_position.distance_to(person.global_position) < FAR)
	var from := Vector2(person.global_position.x, person.global_position.z)
	if person.indoors:
		from = Vector2(_origins[person.data.zone].x, _origins[person.data.zone].z) + person.data.home
		if near:
			_put.rpc(i, _on_floor(i, from), PackedVector2Array(), &"stand", 0.0, false, Villager.WALK)
	var way := grid.path(from, plan[0]) if near and not first else PackedVector2Array()
	if way.is_empty():
		_put.rpc(i, _on_floor(i, plan[0]), way, plan[1], plan[2], plan[3], Villager.WALK)
	else:
		_go.rpc(i, way, plan[1], plan[2], plan[3], Villager.RUN if _daylight.rain > WET else Villager.WALK)


func _build_grids() -> void:
	for id: String in People.AREAS:
		var grid: WalkGrid = _grids.get(id)
		if grid and grid.ready:
			continue
		if not grid:
			grid = WalkGrid.new(_origins[id], People.AREAS[id].area)
			_grids[id] = grid
		# small solid things are away while nobody looks; they are brought back for this moment
		var near := _near_of(id)
		if near:
			near.process_mode = Node.PROCESS_MODE_INHERIT
		var done := grid.fill(get_world_3d().direct_space_state, CELLS)
		if near and done:
			near.process_mode = Node.PROCESS_MODE_INHERIT if near.visible else Node.PROCESS_MODE_DISABLED
		return


func _near_of(id: String) -> Node:
	for place: Node in get_parent().get_node("Places").get_children():
		if place.scene_file_path.get_file() == id + ".tscn":
			return place.get_node_or_null("Near")
	return null


## Whether every way can be found already.
func walks_ready() -> bool:
	return _grids.size() == People.AREAS.size() and _grids.values().all(func(g: WalkGrid) -> bool: return g.ready)


func grid_of(zone: String) -> WalkGrid:
	return _grids.get(zone)


func _arena_busy() -> bool:
	return Activity.all.any(func(a: Activity) -> bool: return a is PortMatch and a.phase != &"open")


func _greeting(person: Villager) -> StringName:
	return &"salam" if person.data.look.outfit == "bangla" else &"hello"


@rpc("authority", "call_local", "reliable")
func _go(i: int, way: PackedVector2Array, what: StringName, yaw: float, home: bool, pace: float) -> void:
	people[i].go(way, what, yaw, home, pace)


@rpc("authority", "call_local", "reliable")
func _put(i: int, at: Vector3, way: PackedVector2Array, what: StringName, yaw: float, home: bool, pace: float) -> void:
	people[i].put(at, way, what, yaw, home, pace)


func send_state_to(peer: int) -> void:
	for i in people.size():
		var p := people[i]
		_put.rpc_id(peer, i, p.global_position, p.route, p.kind, p._goal_yaw, p._goes_home, p.speed)


# ---------------------------------------------------------------- talking
## Host: somebody pressed F.
func _answer(peer: int, i: int) -> void:
	var person := people[i]
	var player: Player = Player.all.get(peer)
	if not multiplayer.is_server() or not player or person.indoors or person.ducking > 0.0:
		return
	var line: int = _said[i] % person.data.lines.size()
	_said[i] += 1
	if person.route.is_empty() and person.kind not in [&"sit", &"ground"]:
		var to := player.global_position - person.global_position
		_face.rpc(i, atan2(to.x, to.z))
	CharacterVoice.say(person, _greeting(person) if line == 0 else [&"yes", &"look", &"laugh", &"thanks"].pick_random(), true)
	_say.rpc_id(peer, i, line)


@rpc("authority", "call_local", "reliable")
func _face(i: int, yaw: float) -> void:
	people[i]._goal_yaw = yaw


@rpc("authority", "call_local", "reliable")
func _say(i: int, line: int) -> void:
	if not _text:
		_add_subtitle()
	var data: Dictionary = people[i].data
	_text.text = "%s, %s: %s" % [data.name, data.title, data.lines[line]]
	_text_box.visible = true
	_text_time = SUBTITLE


func _add_subtitle() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	_text_box = PanelContainer.new()
	_text_box.theme = IslandUI.THEME
	_text_box.theme_type_variation = &"HudPlate"
	_text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_text_box)
	_text = IslandUI.label(IslandUI.padded(_text_box, 4), "", 26)
	_text.custom_minimum_size.x = 760
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 110)
	_text_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_text_box.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _process(delta: float) -> void:
	if _text_box and _text_box.visible:
		_text_time -= delta
		_text_box.visible = _text_time > 0.0


# ---------------------------------------------------------------- noise
## The own PC notices its own shots and grenades and tells the host.
func _listen_for_shots(delta: float) -> void:
	_bang_wait -= delta
	var player := Player.mine
	if not player or not player.arms or player.arms.gun == _gun or not player.arms.gun:
		return
	_gun = player.arms.gun
	_gun.fired.connect(func(from: Vector3, _direction: Vector3, _hits: Array) -> void: bang(from))
	if not player.arms.thrower.thrown.is_connected(_on_thrown):
		player.arms.thrower.thrown.connect(_on_thrown)


func _on_thrown(_kind: StringName, from: Vector3, _velocity: Vector3) -> void:
	bang(from)


## Something loud happened here.
func bang(at: Vector3) -> void:
	if _bang_wait <= 0.0:
		_bang_wait = 1.0
		_bang.rpc_id(1, at)


@rpc("any_peer", "call_local", "reliable")
func _bang(at: Vector3) -> void:
	if not multiplayer.is_server():
		return
	for i in people.size():
		if not people[i].indoors and people[i].global_position.distance_to(at) < BANG_REACH:
			_duck.rpc(i)


@rpc("authority", "call_local", "reliable")
func _duck(i: int) -> void:
	people[i].duck(DUCK)
