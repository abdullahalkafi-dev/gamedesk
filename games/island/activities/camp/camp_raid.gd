class_name CampRaid
extends BotMatch
## The raid on the army camp: joining at the board, rounds, spawns, falling and helping up, medkits and noise makers.
## The host decides everything and sends each friend what that friend may know.

enum { RAIDERS, GUARDS }

const Senses := preload("res://activities/camp/camp_senses.gd")
const Garrison := preload("res://activities/camp/garrison.gd")
const Mission := preload("res://activities/camp/mission_rules.gd")
const Secrets := preload("res://activities/camp/secret_rules.gd")
const Props := preload("res://activities/camp/raid_props.gd")
const CampHud := preload("res://activities/camp/camp_hud.gd")

const SIDES: Array[String] = ["Raiders", "Guards"]
const SIDE_MOST := 4                  # people and bots a side when sides fight each other
const COLORS: Array[Color] = [Color(0.20, 0.24, 0.30), Color(0.55, 0.46, 0.24)]
const SIDE_GUNS: Array = [[&"ump", &"mac10", &"deagle"], [&"m416", &"akm", &"aug", &"shotgun"]]
const FIRST_BOT := -101              # numbers apart from the bots of other matches
const COUNTDOWN := 20.0
const RESULTS := 14.0
const SAFE := 3.0
const HELP_TIME := 4.0
const HELPED_HEALTH := 40
const MEDKIT := 50
const NOISE_MAKERS := 3
const NOISE_REACH := 30.0
const WORK_REACH := 2.8              # walking away farther than this stops a job
const OPEN_REACH := 1.8              # bots open doors and gates this near
const WAYS_OUT := ["CampTruck", "CampMotor"]     # the truck at the gate and the boat in the cove

## What every PC knows about the raid. The host changes it and calls `share_state`.
var state := {"mode": &"mission", "level": "Normal", "left": 0.0, "round": 1, "totals": [0, 0], "power": true, "radar": true,
	"cameras": true, "alarm": false, "armed": true, "items": [], "out": 0, "charge": 0.0, "step": 0, "disguised": [], "result": "", "winner": -1, "moods": {}, "leaving": -1.0, "waiting": false, "time": 0.0, "alarms": 0}
var personal := {"sense": [], "progress": -1.0, "job": "", "noise": NOISE_MAKERS, "marked": []}     # own screen only
var camp: Camp
var props: Props
var garrison: Garrison
var rules: RefCounted
var hud: CampHud

var _safe := {}                      # host: number -> seconds of protection left
var _back := {}                      # host: number -> seconds until it returns
var _jobs := {}                      # host: number -> {"kind", "at", "left", "total", "label"}
var _noise_left := {}                # host: peer -> noise makers
var _start_group := 0                # which of the two raider starts this round uses
var _lent := false                   # this PC's player carries the raid's guns
var _slow := 0.0
var _fast := 0.0


func _ready() -> void:
	super._ready()
	title = "Camp raid"
	camp = get_node("../Island/Places/Camp")
	global_transform = camp.global_transform
	props = Props.new()
	props.name = "Props"
	props.raid = self
	add_child(props)
	garrison = Garrison.new(self)
	hud = CampHud.new()
	hud.raid = self
	add_child(hud)
	phase_changed.connect(_on_phase)
	for job: Interactable in camp.jobs():
		job.used.connect(_on_job.bind(String(job.name)))
	multiplayer.peer_disconnected.connect(_on_left)
	Net.people_changed.connect(_listen_to_guns)
	get_tree().node_added.connect(_on_node_added)
	Net.closed.connect(func(_reason: String) -> void: _forget_all())


func running() -> bool:
	return phase == &"running"


func alarmed() -> bool:
	return state.alarm


## Side of this PC's player, or -1 when it only watches.
func my_side() -> int:
	return team_of(Net.my_id()) if members.has(Net.my_id()) else -1


func side_members(side: int) -> Array:
	return members.keys().filter(func(id: int) -> bool: return team_of(id) == side)


## Whether this friend's side won the round that just ended.
func won(peer: int) -> bool:
	return state.winner == team_of(peer)


func stands(id: int) -> bool:
	var person := Activity.person_of(id)
	return person != null and person.health > 0


## The vehicles the mission can leave in.
func ways_out() -> Array:
	return get_tree().get_nodes_in_group("vehicles").filter(func(v: Node) -> bool: return String(v.name) in WAYS_OUT)


func name_of(id: int) -> String:
	return members.get(id, {}).get("name", "")


# ---------------------------------------------------------------- joining
func ask_raid(mode: StringName, level: String, side: int) -> void:
	_ask_raid.rpc_id(1, mode, level, side)


func ask_start() -> void:
	_ask_start.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _ask_raid(mode: StringName, level: String, side: int) -> void:
	if multiplayer.is_server():
		add_player(multiplayer.get_remote_sender_id(), mode, level, side)


@rpc("any_peer", "call_local", "reliable")
func _ask_start() -> void:
	if multiplayer.is_server() and phase == &"countdown" and members.has(multiplayer.get_remote_sender_id()):
		state.left = minf(state.left, 3.0)
		share_state()


## Host only. Whoever comes first chooses the mode and the difficulty.
func add_player(peer: int, mode: StringName, level: String, side: int) -> void:
	var other := Activity.of(peer)
	if (other != null and other != self) or not Player.all.has(peer):
		return
	if not members.has(peer) and people().size() >= most_members:
		return
	if phase == &"open":
		state.mode = &"secrets" if mode == &"secrets" else &"mission"
		state.level = level if level in Bot.LEVELS else "Normal"
	elif members.has(peer):
		return
	var taken := side if state.mode == &"secrets" and side == GUARDS else RAIDERS
	if state.mode == &"secrets" and side_members(taken).filter(func(id: int) -> bool: return id > 0).size() >= SIDE_MOST:
		taken = 1 - taken
	members[peer] = {"team": taken, "squad": _squad_for(taken), "kills": 0, "deaths": 0, "name": Net.people[peer].name}
	_noise_left[peer] = NOISE_MAKERS
	_fill()
	if phase == &"open":
		_go(&"countdown", COUNTDOWN)
	elif running():
		_spawn(peer)
	share()
	share_state()


## Which of the two teams that change sides plays `side` now.
func _squad_for(side: int) -> int:
	return side if state.round == 1 else 1 - side


## Host only. Leaving drops what one carries.
func remove_player(peer: int) -> void:
	if not members.has(peer):
		return
	if rules:
		rules.drop(peer)
	_stop_job(peer)
	_back.erase(peer)
	_put_back(peer)
	members.erase(peer)
	state.disguised.erase(peer)
	garrison.marked.erase(peer)
	if people().is_empty():
		_close()
		return
	_fill()
	share()
	share_state()


func ask_quit() -> void:
	_ask_quit.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _ask_quit() -> void:
	if multiplayer.is_server():
		remove_player(multiplayer.get_remote_sender_id())


func _on_left(peer: int) -> void:
	if multiplayer.is_server():
		remove_player(peer)


## Puts in or takes out bots: the guards of the mission, or the empty places of the secrets game.
func _fill() -> void:
	if state.mode == &"mission" and running():
		return                       # guards neither appear nor vanish in the middle of a mission
	var wanted: Array[int] = [0, 0]
	if state.mode == &"mission":
		wanted[GUARDS] = Garrison.guard_count(state.level, people().size())
	else:
		var humans: Array[int] = [0, 0]
		for id: int in people():
			humans[team_of(id)] += 1
		var size := clampi(maxi(humans[0], humans[1]), 2, SIDE_MOST)
		for side in 2:
			wanted[side] = maxi(size - humans[side], 0)
	for id: int in members.keys():
		if id > 0:
			continue
		var side := team_of(id)
		if wanted[side] > 0:
			wanted[side] -= 1
		else:
			if rules:
				rules.drop(id)
			members.erase(id)
	var number := FIRST_BOT
	for side in 2:
		for i in wanted[side]:
			while members.has(number):
				number -= 1
			members[number] = {"team": side, "squad": _squad_for(side), "kills": 0, "deaths": 0, "name": Bot.title(number)}


func make_bot(id: int) -> Bot:
	var bot: Bot = Guard.new() if team_of(id) == GUARDS else RaiderBot.new()
	bot.level = state.level
	return bot


func look_of(id: int) -> Dictionary:
	if team_of(id) == GUARDS:
		return _uniform(absi(id))
	return look_of_raider()


## Shirt, cargo trousers, boots, cap and the duty belt with its radio; two shades of cloth.
func _uniform(number: int) -> Dictionary:
	var olive := Color(0.22, 0.27, 0.13) if number % 3 else Color(0.27, 0.25, 0.14)
	return {"outfit": "guard", "top_color": olive, "bottom_color": olive.darkened(0.3), "team_color": olive.darkened(0.45)}


func start_bot(bot: Bot) -> void:
	if running():
		_spawn(bot.peer)
	else:
		bot.place(_spawn_at(bot.peer))


## Clothes and guns that fit the side, for every player in the raid.
func _dress() -> void:
	for peer: int in Player.all:
		var player: Player = Player.all[peer]
		var inside := members.has(peer) and phase != &"open"
		if inside:
			var side := team_of(peer)
			player.wear(_uniform(peer) if side == GUARDS or peer in state.disguised else look_of_raider())
			player.set_meta("camp", true)
		elif player.has_meta("camp"):
			player.remove_meta("camp")
			player.wear({})
			player.arms.quiet = false
			_shoes(player, -1)
		if inside:
			player.arms.quiet = team_of(peer) == RAIDERS
			_shoes(player, team_of(peer))
	for bot: Bot in _bots.get_children():
		_shoes(bot, team_of(bot.peer))
	var mine := Player.mine
	if mine == null:
		return
	var wanted: Array = SIDE_GUNS[team_of(mine.peer)] if members.has(mine.peer) and phase in [&"countdown", &"running"] else []
	if wanted.is_empty():
		if _lent:                    # never the guns another activity handed out
			_lent = false
			mine.arms.loadout = []
			mine.arms.draw(false)
	elif not _lent or mine.arms.loadout != Array(wanted, TYPE_STRING_NAME, &"", null):
		_lent = true
		mine.arms.draw(false)
		mine.arms.loadout.assign(wanted)
		mine.arms.draw(true)


func look_of_raider() -> Dictionary:
	return {"outfit": "casual", "top_color": COLORS[RAIDERS], "bottom_color": COLORS[RAIDERS].darkened(0.3), "team_color": COLORS[RAIDERS]}


## Guards walk in noisy boots, raiders in quiet shoes: how far their steps carry to human ears.
func _shoes(person: Node, side: int) -> void:
	for steps: Node in person.get_children():
		if steps is Footsteps:
			steps.max_distance = Footsteps.HEARD if side != RAIDERS else 14.0
			steps.unit_size = 8.0 if side == GUARDS else 2.0 if side == RAIDERS else 5.0


## The host hears every player's shots.
func _listen_to_guns() -> void:
	await get_tree().process_frame
	for peer: int in Player.all:
		var arms: PlayerArms = Player.all[peer].arms
		var heard := _on_player_shot.bind(peer)
		if not arms.shot.is_connected(heard):
			arms.shot.connect(heard)


func _on_player_shot(_points: PackedVector3Array, peer: int) -> void:
	if not multiplayer.is_server() or not running() or not members.has(peer):
		return
	var side := team_of(peer)
	garrison.sound(Activity.position_of(peer), "silenced" if side == RAIDERS else "shot", side)
	if peer in state.disguised:
		state.disguised.erase(peer)
		share_state()


func _on_node_added(node: Node) -> void:
	if node is Grenade and multiplayer.is_server():
		node.exploded.connect(func(kind: StringName, at: Vector3) -> void:
			if running() and kind != &"smoke":
				garrison.sound(at, "explosion", RAIDERS))


# ---------------------------------------------------------------- phases
func _go(to: StringName, seconds: float) -> void:
	state.left = seconds
	_phase.rpc(to)
	share_state()


@rpc("authority", "call_local", "reliable")
func _phase(to: StringName) -> void:
	phase = to
	phase_changed.emit(to)


func send_state_to(peer: int) -> void:
	super.send_state_to(peer)
	_show_state.rpc_id(peer, _view_for(peer))
	_phase.rpc_id(peer, phase)


func _on_phase(to: StringName) -> void:
	_dress()
	props.refresh()
	if not multiplayer.is_server():
		return
	match to:
		&"running":
			_start_round()
		&"open":
			_close()


func _start_round() -> void:
	_safe.clear()
	_back.clear()
	_jobs.clear()
	_start_group = randi() % 2
	state.merge({"power": true, "radar": true, "cameras": true, "alarm": false, "armed": true, "items": [], "out": 0,
		"charge": 0.0, "step": 0, "disguised": [], "result": "", "moods": {}, "leaving": -1.0, "waiting": false, "alarms": 0}, true)
	_reset_camp(true)
	state.erase("fused")
	rules = Mission.new(self) if state.mode == &"mission" else Secrets.new(self)
	rules.setup()
	_fill()
	for peer: int in _noise_left:
		_noise_left[peer] = NOISE_MAKERS
	share()
	garrison.reset()
	for id: int in members:
		_spawn(id)
	share_state()


## Doors stand open for the guards, gates, barrier and fences are closed, medkits and uniforms lie ready.
func _reset_camp(playing: bool) -> void:
	for door: Node in get_tree().get_nodes_in_group("camp_door"):
		(door.get_node("Use") as Interactable).set_shared_state(1 if playing and String(door.name).begins_with("Door_") else 0)
	(camp.get_node("Boom/Use") as Interactable).set_shared_state(0)
	for cut: Node in get_tree().get_nodes_in_group("fence_cut"):
		(cut.get_node("Use") as Interactable).set_shared_state(0)
	props.reset()
	for vehicle: Vehicle in ways_out():
		vehicle.send_home()


## Host only: what is carried goes where its carrier goes, so it can drop even when that player has left.
func keep_carried() -> void:
	for item: Dictionary in state.items:
		if item.carrier != 0 and Activity.person_of(item.carrier):
			item.at = Activity.position_of(item.carrier) + Vector3.UP * 0.25


## Host only: true when `id` carried something, which now lies where they were.
func drop_carried(id: int) -> bool:
	keep_carried()
	var dropped := false
	for item: Dictionary in state.items:
		if item.carrier == id:
			item.carrier = 0
			dropped = true
	return dropped


## Host only: the round is over. `text` says who did it.
func end_round(text: String, winner: int) -> void:
	if not running():
		return
	state.result = text
	state.winner = winner
	state.time = rules_length() - state.left
	for id: int in _jobs.keys():
		_stop_job(id)
	state.charge = 0.0
	_go(&"results", RESULTS)


func _after_results() -> void:
	if state.mode == &"secrets" and state.round == 1:
		state.round = 2
		state.items = []
		state.disguised = []
		for id: int in members:
			members[id].team = 1 - members[id].team
		for id: int in members.keys():
			if id < 0:
				members.erase(id)
		share()
		_fill()
		share()
		_go(&"countdown", COUNTDOWN * 0.5)
	else:
		_go(&"open", 0.0)


## Everybody back to the gate, the camp as it was.
func _close() -> void:
	_reset_camp(false)                  # first: nobody stays in a seat
	var i := 0
	for peer: int in people():
		Player.all[peer].set_health(Player.FULL_HEALTH)
		_put(peer, props.gate_spot(i))
		i += 1
	members.clear()
	rules = null
	_noise_left.clear()
	state.merge({"round": 1, "totals": [0, 0], "power": true, "radar": true, "cameras": true, "alarm": false, "items": [],
		"charge": 0.0, "disguised": [], "moods": {}, "leaving": -1.0, "waiting": false}, true)
	share()
	if phase != &"open":
		_phase.rpc(&"open")
	share_state()


func _forget_all() -> void:
	members = {}
	phase = &"open"
	rules = null
	_jobs.clear()
	_back.clear()
	props.stop_work()
	state.merge({"round": 1, "totals": [0, 0], "power": true, "radar": true, "alarm": false, "items": [], "disguised": [], "moods": {}}, true)
	_dress()
	_apply_to_camp()
	_match_bots()
	props.refresh()


func _process(delta: float) -> void:
	if phase != &"open":
		state.left = maxf(state.left - delta, 0.0)
		state.charge = maxf(state.charge - delta, 0.0)
		if not multiplayer.is_server() and state.leaving > 0.0:
			state.leaving = maxf(state.leaving - delta, 0.0)
	if not multiplayer.is_server() or phase == &"open":
		return
	if people().is_empty():
		_close()
		return
	if running():
		_run(delta)
	elif state.left <= 0.0:
		if phase == &"countdown":
			_go(&"running", rules_length())
		else:
			_after_results()


func time_left() -> float:
	return state.left


func set_time_left(seconds: float) -> void:
	state.left = seconds


func rules_length() -> float:
	return Mission.LENGTH if state.mode == &"mission" else Secrets.LENGTH


func _run(delta: float) -> void:
	for id: int in _safe.keys():
		_safe[id] -= delta
		if _safe[id] <= 0.0:
			_safe.erase(id)
	for id: int in _back.keys():
		_back[id] -= delta
		if _back[id] <= 0.0:
			_back.erase(id)
			if members.has(id):
				_spawn(id)
	_run_jobs(delta)
	send_bots(delta)
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.25
		garrison.think(0.25)
		rules.think(0.25)
		if running():
			_open_for_bots()
	_fast -= delta
	if _fast <= 0.0:
		_fast = 0.1
		_tell_each()
	if running() and state.left <= 0.0:
		rules.out_of_time()


func _open_for_bots() -> void:
	var ways: Array = get_tree().get_nodes_in_group("camp_door")
	ways.append(camp.get_node("Boom"))
	for way: Node3D in ways:
		var use := way.get_node("Use") as Interactable
		if use.state == 0 and bots().any(func(b: Bot) -> bool: return b.health > 0 and b.global_position.distance_to(use.global_position) < OPEN_REACH + 1.0):
			use.set_shared_state(1)


# ---------------------------------------------------------------- spawns
## Host only: a seat would pull them back to where it stands.
func _put(peer: int, at: Transform3D) -> void:
	if Player.all.has(peer):
		Player.all[peer].release_seat()
	_place.rpc(peer, at)


func _spawn(id: int) -> void:
	_safe[id] = SAFE
	_stop_job(id)
	var at := _spawn_at(id)
	if id > 0:
		if Player.all.has(id):
			Player.all[id].set_health(Player.FULL_HEALTH)
		_put(id, at)
	elif Bot.all.has(id):
		var bot: Bot = Bot.all[id]
		if bot is Guard:
			garrison.station(bot)
		else:
			bot.place(at)
		_bot_health.rpc(id, Bot.FULL_HEALTH, 0, &"")


func _spawn_at(id: int) -> Transform3D:
	var side := team_of(id)
	var index := maxi(side_members(side).find(id), 0)
	if side == RAIDERS:
		return camp.raider_starts()[(_start_group * 4 + index) % 8].global_transform   # two groups of four
	if id > 0:
		return camp.guard_starts()[index % camp.guard_starts().size()].global_transform
	return garrison.station_of(garrison.number_of(id)).at


@rpc("authority", "call_local", "reliable")
func _place(id: int, at: Transform3D) -> void:
	if id > 0 and Player.mine and Player.mine.peer == id:
		Player.mine.teleport(at.origin + Vector3.UP * 0.05, at.basis.get_euler().y)
		Player.mine.arms.refill()


func roam_point(bot: Bot) -> Vector3:
	return rules.goal_of(bot) if rules else bot.global_position


# ---------------------------------------------------------------- fighting and falling
func allows_hit(by: int, victim: int) -> bool:
	return running() and team_of(by) != team_of(victim) and not _safe.has(victim)


func shows_place(peer: int, to: int) -> bool:
	return phase != &"running" or not members.has(to) or team_of(peer) == team_of(to)


func on_death(victim: int, by: int, _part: StringName) -> void:
	if not multiplayer.is_server() or not members.has(victim) or not running():
		return
	members[victim].deaths += 1
	if members.has(by):
		members[by].kills += 1
	_stop_job(victim)
	state.disguised.erase(victim)
	state.moods.erase(victim)
	rules.drop(victim)
	rules.fell(victim)
	if team_of(victim) == GUARDS:
		garrison.fell(victim)
	share()
	share_state()


## Host only: `id` comes back after some seconds.
func come_back(id: int, seconds: float) -> void:
	_back[id] = seconds


## Host only: a friend finished helping a fallen friend up.
func _stand_up(id: int) -> void:
	if members.has(id) and Player.all.has(id) and Player.all[id].health <= 0:
		_safe[id] = SAFE
		Player.all[id].set_health(HELPED_HEALTH)
		share_state()


## Host only: a use point of the raid (medkit, uniform, help, item, exit) was used.
func use_thing(kind: String, number: int, peer: int) -> void:
	if not running() or not members.has(peer) or not stands(peer):
		return
	var player: Player = Player.all[peer]
	match kind:
		"medkit":
			if player.health < Player.FULL_HEALTH and props.take("Medkit_%d" % number, player):
				player.set_health(mini(player.health + MEDKIT, Player.FULL_HEALTH))
		"uniform":
			if team_of(peer) == RAIDERS and not peer in state.disguised and props.take("Uniform_%d" % number, player):
				state.disguised.append(peer)
				share_state()
		"help":
			if team_of(peer) == team_of(number) and not stands(number):
				start_job(peer, "help", Activity.position_of(number), HELP_TIME, "Helping %s up" % name_of(number), number)
		"item":
			rules.take_item(number, peer)


# ---------------------------------------------------------------- jobs that take time
## Host only. Walking away or falling stops it.
func start_job(id: int, kind: String, at: Vector3, seconds: float, label: String, number := 0) -> void:
	if _jobs.has(id) and _jobs[id].kind == kind:
		return
	_jobs[id] = {"kind": kind, "at": at, "left": seconds, "total": seconds, "label": label, "number": number}
	if kind != "help":
		_working.rpc(id, at)


func busy(id: int) -> bool:
	return _jobs.has(id)


func _run_jobs(delta: float) -> void:
	for id: int in _jobs.keys():
		var job: Dictionary = _jobs[id]
		if not stands(id) or Activity.position_of(id).distance_to(job.at) > WORK_REACH:
			_stop_job(id)
			continue
		job.left -= delta
		if job.left > 0.0:
			continue
		_stop_job(id)
		if job.kind == "help":
			_stand_up(job.number)
		else:
			rules.job_done(job.kind, id)


func _stop_job(id: int) -> void:
	if _jobs.erase(id):
		_working.rpc(id, Vector3.INF)


@rpc("authority", "call_local", "reliable")
func _working(id: int, at: Vector3) -> void:
	props.working(id, at)


func _on_job(peer: int, job: String) -> void:
	if multiplayer.is_server() and running() and members.has(peer) and stands(peer):
		rules.use_job(job, peer)


# ---------------------------------------------------------------- what the guards do
func notice_rate(guard: Guard, id: int, distance: float, facing: float) -> float:
	return garrison.notice_rate(guard, id, distance, facing)


func guard_sees(guard: Guard, person: Node3D) -> void:
	garrison.seen(guard, person)


func raise_alarm(guard: Guard) -> void:
	garrison.raise_alarm(guard)


func work_on(guard: Guard) -> void:
	garrison.work_on(guard)


func show_mood(id: int, mood: int) -> void:
	state.moods[id] = mood
	_mood.rpc(id, mood)


@rpc("authority", "call_local", "reliable")
func _mood(id: int, mood: int) -> void:
	state.moods[id] = mood
	if Bot.all.has(id):
		var guard := Bot.all[id] as Guard
		if guard:
			var was := guard.mood
			guard.set_mood(mood)
			if mood > was and mood != Guard.Mood.SEARCHING:
				props.sound_at("alert", guard.global_position)


# ---------------------------------------------------------------- noise makers
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("noise") and Controls.active() and running() and my_side() == RAIDERS:
		var camera := get_viewport().get_camera_3d()
		var space := get_world_3d().direct_space_state
		var from := camera.global_position
		var far := from - camera.global_basis.z * NOISE_REACH * 0.9
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, far, Layers.WORLD))
		var at: Vector3 = hit.position + hit.normal * 0.2 if hit else far
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 40.0, Layers.WORLD))
		if ground:
			ask_noise(ground.position)


func ask_noise(at: Vector3) -> void:
	_ask_noise.rpc_id(1, at)


@rpc("any_peer", "call_local", "reliable")
func _ask_noise(at: Vector3) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not running() or team_of(peer) != RAIDERS or not stands(peer):
		return
	if _noise_left.get(peer, 0) <= 0 or Activity.position_of(peer).distance_to(at) > NOISE_REACH:
		return
	_noise_left[peer] -= 1
	_noise.rpc(at)
	garrison.sound(at, "noise", RAIDERS)


@rpc("authority", "call_local", "reliable")
func _noise(at: Vector3) -> void:
	props.noise_maker(at)


# ---------------------------------------------------------------- telling the friends
## Host only: what each friend may know, after a change.
func share_state() -> void:
	for peer: int in multiplayer.get_peers():
		_show_state.rpc_id(peer, _view_for(peer))
	_show_state(_view_for(1))


func _view_for(peer: int) -> Dictionary:
	var view := state.duplicate(true)
	if state.mode == &"secrets" and (not members.has(peer) or team_of(peer) == GUARDS):
		view.items = []
	return view


@rpc("authority", "call_remote", "reliable")
func _show_state(view: Dictionary) -> void:
	if not multiplayer.is_server():
		state = view
		for id: int in state.moods:
			if Bot.all.has(id):
				(Bot.all[id] as Guard).set_mood(state.moods[id])
	_apply_to_camp()
	_dress()
	props.refresh()


func _apply_to_camp() -> void:
	camp.set_power(state.power)
	camp.set_radar(state.radar)
	camp.alarm(state.alarm)
	for camera: Node3D in camp.cameras():
		camera.watching = state.power and state.cameras


func _tell_each() -> void:
	for peer: int in people().filter(_linked):
		var job: Dictionary = _jobs.get(peer, {})
		var mine := {"sense": garrison.sensing(peer), "progress": 1.0 - job.left / job.total if job else -1.0,
			"job": job.get("label", ""), "noise": _noise_left.get(peer, 0), "marked": garrison.known_to(peer)}
		_personal.rpc_id(peer, mine)


@rpc("authority", "call_local", "unreliable_ordered")
func _personal(mine: Dictionary) -> void:
	personal = mine


## Whether messages can reach this friend.
func _linked(peer: int) -> bool:
	return peer == 1 or peer in multiplayer.get_peers()


## Host only: a line of text for one friend, or for a whole side.
func say(text: String, side := -1, sound := "") -> void:
	for peer: int in people().filter(_linked):
		if side < 0 or team_of(peer) == side:
			_say.rpc_id(peer, text, sound)


func say_to(peer: int, text: String) -> void:
	if peer > 0 and _linked(peer):
		_say.rpc_id(peer, text, "")


@rpc("authority", "call_local", "reliable")
func _say(text: String, sound: String) -> void:
	Hud.say(text)
	if sound:
		props.sound_here(sound)


## Host only: the radio of the raiders crackles.
func crackle(at: Vector3) -> void:
	for peer: int in people().filter(_linked):
		if team_of(peer) == RAIDERS:
			_crackle.rpc_id(peer, at)


@rpc("authority", "call_local", "reliable")
func _crackle(at: Vector3) -> void:
	hud.crackle(at)
	props.sound_here("radio_crackle")
	Hud.say("Radio crackle: a guard is waiting near a secret")


func _put_back(peer: int) -> void:
	if Player.all.has(peer) and phase != &"open":
		Player.all[peer].set_health(Player.FULL_HEALTH)
		_put(peer, props.gate_spot(0))
