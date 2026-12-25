extends Node3D
## What the raid puts into the camp: the board at the gate, medkits, uniforms, the map computer, the secrets,
## the places to help a friend up, noise makers, and the sounds of all of it. This node sits at the camp's origin.

const Sounds := preload("res://activities/camp/raid_sounds.gd")
const RadarFire := preload("res://activities/camp/radar_fire.gd")
const Models := preload("res://activities/camp/raid_models.gd")
const JoinPanel := preload("res://activities/camp/join_panel.gd")
const MapComputer := preload("res://activities/camp/map_computer.gd")
const BOARD := Vector3(-17.5, 0, 59.0)
const GATE_SPOT := Vector3(-17.0, 0.1, 62.0)
## Marker of the camp and the way from it, on the floor.
const MEDKITS := [["Post_guardhouse", Vector3(0.7, 0, 0.3)], ["Post_hq_door", Vector3(1.0, 0, -0.6)], ["Patrol_barracks_a_1", Vector3(0.9, 0, 0)],
	["Patrol_barracks_b_1", Vector3(0.9, 0, 0)], ["Patrol_mess_1", Vector3(-1.0, 0, 0)], ["Patrol_bunker_4", Vector3(0.4, 0, 0)],
	["Patrol_hangar_3", Vector3(0.6, 0, 0.6)], ["Patrol_radar_1", Vector3(-0.9, 0, 0.8)]]
const UNIFORMS := [["Patrol_barracks_a_2", Vector3(-0.8, 0, 0)], ["Patrol_barracks_b_2", Vector3(-0.8, 0, 0)]]
const COMPUTER := ["Patrol_comms_1", Vector3(1.1, 0, 0.4)]
const RADAR_TOWER := Vector3(44, 8.2, -52)  # the deck under the dish
const NOISE_TIME := 6.0
const AUDIO := "res://audio/camp/"

var raid: CampRaid
var panel: CanvasLayer

var _items: Array[Interactable] = []
var _generator: AudioStreamPlayer3D
var _powered := true
var _work := {}                      # number -> the sound of its job
var _carried := false
var _charge: Node3D                  # on the radar desk while its fuse burns
var _fires: Array[Node3D] = []


func _ready() -> void:
	var board := _use_point("Board", "Camp raid: join", Vector3(1.6, 1.8, 0.6), BOARD + Vector3.UP * 1.3)
	board.add_child(Models.board())
	board.used.connect(_open.bind(JoinPanel))
	var computer := _use_point("Computer", "Look at the map computer", Vector3(0.9, 1.2, 0.9), _at(COMPUTER) + Vector3.UP * 0.9)
	computer.add_child(Models.thing("computer", -0.9))
	computer.used.connect(_open.bind(MapComputer))
	for i in MEDKITS.size():
		var kit := _thing("medkit", i, "Use the medkit", Vector3(0.8, 0.8, 0.8), _at(MEDKITS[i]) + Vector3.UP * 0.35)
		kit.add_child(Models.thing("medkit", -0.35))
		kit.state_changed.connect(func(state: int, _instant: bool) -> void: _show_thing(kit, state == 0))
	for i in UNIFORMS.size():
		var clothes := _thing("uniform", i, "Put on a guard uniform", Vector3(0.9, 0.9, 0.9), _at(UNIFORMS[i]) + Vector3.UP * 0.4)
		clothes.add_child(Models.thing("uniform", -0.4))
		clothes.state_changed.connect(func(state: int, _instant: bool) -> void: _show_thing(clothes, state == 0))
	for i in 5:
		var item := _thing("item", i, "Take it", Vector3(1.0, 0.9, 1.0), Vector3.ZERO)
		item.add_child(Models.secret())
		_items.append(item)
	_generator = _voice(load(AUDIO + "generator.ogg"), 40.0)
	(_generator.stream as AudioStreamOggVorbis).loop = true
	_generator.position = to_local((raid.camp.jobs()[0] as Node3D).global_position)
	_generator.play()
	var desk: Node3D = raid.camp.jobs()[1]
	_charge = Models.thing("charge")
	add_child(_charge)
	_charge.global_transform = desk.global_transform.translated_local(Vector3(0.6, -0.22, 0.1))
	for spot: Array in [[radar_spot(), 2.4], [desk.global_position + Vector3.DOWN, 0.7]]:
		var fire := RadarFire.new()
		fire.size = spot[1]
		add_child(fire)
		fire.global_position = spot[0]
		_fires.append(fire)
	for cut: Node in get_tree().get_nodes_in_group("fence_cut"):
		cut.opened.connect(func() -> void: sound_at("fence_cut", cut.get_node("Use").global_position, 30.0))
	refresh()


## A place given as [marker of the camp, offset], in this node's own space.
func _at(spec: Array) -> Vector3:
	return to_local((raid.camp.get_node("Markers/" + spec[0]) as Node3D).global_position) + spec[1]


func _use_point(id: String, prompt: String, size: Vector3, at: Vector3) -> Interactable:
	var use := Interactable.new()
	use.name = id
	use.prompt = prompt
	use.position = at
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	use.add_child(shape)
	add_child(use)
	return use


## A use point the host checks, named for its kind and number.
func _thing(kind: String, number: int, prompt: String, size: Vector3, at: Vector3) -> Interactable:
	var use := _use_point("%s_%d" % [kind.capitalize(), number], prompt, size, at)
	use.used.connect(func(peer: int) -> void:
		if multiplayer.is_server():
			raid.use_thing(kind, number, peer))
	if kind == "medkit":
		use.state_changed.connect(func(state: int, instant: bool) -> void:
			if state == 1 and not instant:
				sound_at("medkit", use.global_position, 15.0))
	return use


## Hidden things keep working for the host; only this PC cannot see or choose them.
func _show_thing(thing: Node3D, on: bool) -> void:
	thing.visible = on
	(thing.get_node("Shape") as CollisionShape3D).set_deferred("disabled", not on)


func _open(peer: int, screen: GDScript) -> void:
	if peer != Net.my_id() or is_instance_valid(panel):
		return
	panel = screen.new()
	panel.set("raid", raid)
	raid.add_child(panel)


## Host only: true when `player` stands at the thing and it was still there.
func take(id: String, player: Player) -> bool:
	var thing := get_node(id) as Interactable
	if thing.state != 0 or thing.global_position.distance_to(player.global_position) > 3.5:
		return false
	thing.set_shared_state(1)
	return true


## Host only.
func reset() -> void:
	for node: Node in get_children():
		if node is Interactable and node.state != 0:
			node.set_shared_state(0)


func gate_spot(number: int) -> Transform3D:
	return Transform3D(global_basis, to_global(GATE_SPOT + Vector3((number % 4) * 1.2, 0, floori(number / 4.0) * 1.2)))


func radar_spot() -> Vector3:
	return to_global(RADAR_TOWER)


## What can be seen and used, after the state changed.
func refresh() -> void:
	if _powered != raid.state.power:
		_powered = raid.state.power
		_generator.playing = _powered
		if not _powered:
			sound_at("generator_off", _generator.global_position, 90.0)
			sound_here("power_down")
	_charge.visible = raid.state.charge > 0.0
	for fire: Node3D in _fires:
		fire.visible = not raid.state.radar
	var items: Array = raid.state.items
	for i in _items.size():
		var there: bool = raid.phase != &"results" and raid.my_side() == CampRaid.RAIDERS and i < items.size() and items[i].carrier == 0 and not items[i].out
		if there:
			_items[i].global_position = items[i].at
			_items[i].prompt = "Take the files" if raid.state.mode == &"mission" else "Take the secret"
		_show_thing(_items[i], there)
	var carries: bool = items.any(func(item: Dictionary) -> bool: return item.carrier == Net.my_id())
	if carries and not _carried:
		sound_here("pick_up")
	_carried = carries
	_refresh_help()


## One use point over every fallen raider of the mission.
func _refresh_help() -> void:
	for id: int in raid.members:
		var label := "Help_%d" % id
		if id > 0 and not has_node(label):
			var use := _use_point(label, "Help your friend up", Vector3(1.6, 1.4, 1.6), Vector3.ZERO)
			use.used.connect(func(peer: int) -> void:
				if multiplayer.is_server():
					raid.use_thing("help", id, peer))
			_show_thing(use, false)


func _process(delta: float) -> void:
	for node: Node in get_children():
		if node.name.begins_with("Help_"):
			var id := String(node.name).trim_prefix("Help_").to_int()
			var down: bool = raid.running() and raid.state.mode == &"mission" and id != Net.my_id() \
					and raid.my_side() == CampRaid.RAIDERS and raid.members.has(id) and not raid.stands(id)
			if down:
				(node as Node3D).global_position = Activity.position_of(id) + Vector3.UP * 0.4
			if down != (node as Node3D).visible:
				_show_thing(node, down)


func _stream(name: String) -> AudioStream:
	var folder := "res://audio/ui/" if name == "count" else AUDIO
	return load(folder + name + ".ogg")


func stop_work() -> void:
	for id: int in _work.keys():
		working(id, Vector3.INF)


## The sound of a job where somebody works; `at` INF ends it.
func working(id: int, at: Vector3) -> void:
	if _work.has(id):
		_work[id].queue_free()
		_work.erase(id)
	if at == Vector3.INF:
		return
	var voice := _voice(_stream("repair").duplicate(), 25.0)
	(voice.stream as AudioStreamOggVorbis).loop = true
	voice.global_position = at
	voice.play()
	_work[id] = voice


func _voice(stream: AudioStream, reach: float) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.bus = &"Effects"
	voice.unit_size = 5.0
	voice.max_distance = reach
	add_child(voice)
	return voice


func sound_at(name: String, at: Vector3, reach := 45.0) -> void:
	var voice := _voice(_stream(name), reach)
	voice.global_position = at
	voice.finished.connect(voice.queue_free)
	voice.play()


func sound_here(name: String) -> void:
	var voice := AudioStreamPlayer.new()
	voice.stream = _stream(name)
	voice.bus = &"Effects"
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


## A small box that beeps where it was thrown.
func noise_maker(at: Vector3) -> void:
	var device := Models.thing("noise")
	add_child(device)
	device.global_position = at
	var tween := device.create_tween().set_loops(int(NOISE_TIME))
	tween.tween_callback(func() -> void:
		var voice := _voice(Sounds.beep(), 45.0)
		voice.global_position = at
		voice.finished.connect(voice.queue_free)
		voice.play())
	tween.tween_interval(1.0)
	get_tree().create_timer(NOISE_TIME).timeout.connect(device.queue_free)


func blow_radar() -> void:
	_blow.rpc()


@rpc("authority", "call_local", "reliable")
func _blow() -> void:
	var effects := Effects.of(self)
	effects.explosion(radar_spot())
	effects.explosion((raid.camp.jobs()[1] as Node3D).global_position)
	for i in 3:                                  # and the tower's own cables and fuel, one after another
		await get_tree().create_timer(0.25).timeout
		effects.explosion(radar_spot() + Vector3(1.4, 0.8, 0).rotated(Vector3.UP, i * TAU / 3.0))
