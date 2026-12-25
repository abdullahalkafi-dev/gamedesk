class_name PortMatch
extends Activity
## Team deathmatch in the river port. Choose a team at the gate; bots fill the empty places.
## The host runs the clock, the scores, the spawns and the bots.

enum { RED, BLUE }

const TEAMS: Array[String] = ["Red", "Blue"]
const COLORS: Array[Color] = [Color(0.80, 0.16, 0.13), Color(0.13, 0.34, 0.80)]
const TEAM_SIZE := 4                 # with bots
const GOAL := 40                     # kills
const LENGTH := 480.0
const COUNTDOWN := 6.0
const RESULTS := 12.0
const RESPAWN := 3.0
const SAFE := 2.0                    # seconds nobody can hurt a fresh spawn
const HEAL_AFTER := 5.0
const HEAL_RATE := 14.0
const SEND_BOTS := 1.0 / 15.0

var scores: Array[int] = [0, 0]
var left := 0.0                      # seconds in this phase
var bots_wanted := true

var _bots: Node3D
var _port: Node3D
var _back := {}                      # host: number -> seconds until it returns
var _safe := {}                      # host: number -> seconds of protection left
var _hurt := {}                      # host: number -> [seconds since the last hit, health then]
var _send := 0.0


func _ready() -> void:
	title = "Port arena"
	_port = get_parent()
	_bots = Node3D.new()
	_bots.name = "Bots"
	add_child(_bots)
	members_changed.connect(_match_bots)
	_port.get_node("Team_red").used.connect(_on_board.bind(RED))
	_port.get_node("Team_blue").used.connect(_on_board.bind(BLUE))
	var hud := MatchHud.new()
	hud.match_ = self
	add_child(hud)
	phase_changed.connect(_on_phase)
	multiplayer.peer_disconnected.connect(func(peer: int) -> void:
		if multiplayer.is_server() and members.erase(peer):
			share())
	Net.closed.connect(func(_reason: String) -> void: _forget_all())


# ---------------------------------------------------------------- joining
func team_of(id: int) -> int:
	return members.get(id, {}).get("team", RED)


func people() -> Array:
	return members.keys().filter(func(id: int) -> bool: return id > 0)


## Every PC hears of it; the host decides.
func _on_board(peer: int, team: int) -> void:
	if multiplayer.is_server():
		add_player(peer, team)


## Host only.
func add_player(peer: int, team: int) -> void:
	var other := Activity.of(peer)
	if (other != null and other != self) or not Player.all.has(peer):
		return
	members[peer] = {"team": team, "kills": 0, "deaths": 0, "name": Net.people[peer].name}
	_fill()
	if phase == &"open":
		_go(&"countdown", COUNTDOWN)
	elif phase == &"running":
		_spawn(peer)
	share()


## Puts in or takes out bots so that both teams have the same size.
func _fill() -> void:
	for id: int in members.keys():
		if id < 0:
			members.erase(id)
	if people().is_empty() or not bots_wanted:
		return
	var counts := [0, 0]
	for id: int in members:
		counts[members[id].team] += 1
	var size := maxi(TEAM_SIZE, maxi(counts[0], counts[1]))
	var number := -1
	for team in 2:
		for i in size - counts[team]:
			members[number] = {"team": team, "kills": 0, "deaths": 0, "name": Bot.title(number)}
			number -= 1


func _match_bots() -> void:
	for bot: Bot in _bots.get_children():
		if not members.has(bot.peer) or bot.get_meta("team") != team_of(bot.peer):
			_bots.remove_child(bot)
			bot.queue_free()
	for id: int in members:
		if id < 0 and not _bots.has_node(str(id)):
			var bot := Bot.new()
			bot.name = str(id)
			bot.match_ = self
			bot.set_meta("team", team_of(id))
			_bots.add_child(bot)
			if multiplayer.is_server():
				if phase == &"running":
					_spawn(id)
				else:
					bot.place(_free_spawn(id))
	_dress()


## Team colours on every player's clothes while they are in the match.
func _dress() -> void:
	for peer: int in Player.all:
		var look: Dictionary = Net.people.get(peer, {}).get("look", {}).duplicate()
		if members.has(peer):
			look["team_color"] = COLORS[team_of(peer)]
			Player.all[peer].human.set_look(look)
		elif Player.all[peer].has_meta("dressed"):
			Player.all[peer].apply_info()
		Player.all[peer].set_meta("dressed", members.has(peer))
	var mine := Player.mine
	if mine and mine.arms.drawn != (members.has(mine.peer) and phase in [&"countdown", &"running"]):
		mine.arms.draw(not mine.arms.drawn)


func _forget_all() -> void:
	members = {}
	phase = &"open"
	_match_bots()


# ---------------------------------------------------------------- phases
func _go(to: StringName, seconds: float) -> void:
	_phase.rpc(to, seconds, scores)


@rpc("authority", "call_local", "reliable")
func _phase(to: StringName, seconds: float, scores_: Array) -> void:
	left = seconds
	scores.assign(scores_)
	phase = to
	_show_scores()
	phase_changed.emit(to)


func send_state_to(peer: int) -> void:
	super.send_state_to(peer)
	_phase.rpc_id(peer, phase, left, scores)


func _on_phase(to: StringName) -> void:
	_dress()
	_port.get_node("MatchStatus").text = {&"open": "WAITING FOR PLAYERS", &"countdown": "GET READY", &"running": "MATCH RUNNING", &"results": "FINISHED"}[to]
	var mine := Player.mine
	if mine and members.has(mine.peer) and to == &"running":
		mine.arms.refill()
	if not multiplayer.is_server():
		return
	match to:
		&"running":
			for id: int in members:
				_spawn(id)
		&"open":
			var i := 0
			for id: int in people():
				Player.all[id].set_health(Player.FULL_HEALTH)
				_place.rpc(id, _port.gate_places()[i % 8].global_transform)
				i += 1
			members.clear()
			share()


func _process(delta: float) -> void:
	if phase != &"open":
		left = maxf(left - delta, 0.0)
	if not multiplayer.is_server() or phase == &"open":
		return
	if people().is_empty():
		_go(&"open", 0.0)
		return
	if phase == &"running":
		_run_match(delta)
	if left <= 0.0:
		match phase:
			&"countdown":
				scores = [0, 0]
				for id: int in members:
					members[id].kills = 0
					members[id].deaths = 0
				share()
				_go(&"running", LENGTH)
			&"running":
				_go(&"results", RESULTS)
			&"results":
				_go(&"open", 0.0)


func _run_match(delta: float) -> void:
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
	for id: int in people():
		_heal(Player.all.get(id), delta)
	_send -= delta
	if _send <= 0.0 and not multiplayer.get_peers().is_empty():
		_send = SEND_BOTS
		var states := []
		for bot: Bot in _bots.get_children():
			states.append(bot.state())
		_bot_states.rpc(states)
	if maxi(scores[0], scores[1]) >= GOAL:
		_go(&"results", RESULTS)


## Health comes back after some quiet seconds.
func _heal(player: Player, delta: float) -> void:
	if player == null or player.health <= 0 or player.health >= Player.FULL_HEALTH:
		return
	var record: Array = _hurt.get_or_add(player.peer, [0.0, player.health, 0.0])
	if player.health < record[1]:
		record[0] = 0.0
	record[1] = player.health
	record[0] += delta
	if record[0] > HEAL_AFTER:
		record[2] += delta * HEAL_RATE
		if record[2] >= 5.0:
			record[2] = 0.0
			record[1] = mini(player.health + 5, Player.FULL_HEALTH)
			player.set_health(record[1])


# ---------------------------------------------------------------- spawns
func _spawn(id: int) -> void:
	_safe[id] = SAFE
	var at := _free_spawn(id)
	if id > 0:
		if Player.all.has(id):
			Player.all[id].set_health(Player.FULL_HEALTH)
	_place.rpc(id, at)


## The team's spawn that is farthest from enemies and not taken.
func _free_spawn(id: int) -> Transform3D:
	var best: Marker3D
	var best_value := -INF
	for marker: Marker3D in _port.spawns(TEAMS[team_of(id)]):
		var value := randf() * 6.0
		for other_id: int in members:
			var other := Activity.person_of(other_id)
			if other == null or other_id == id or other.health <= 0:
				continue
			var distance := other.global_position.distance_to(marker.global_position)
			if team_of(other_id) != team_of(id):
				value += minf(distance, 60.0) * 0.3
			elif distance < 1.5:
				value -= 100.0
		if value > best_value:
			best_value = value
			best = marker
	return best.global_transform


@rpc("authority", "call_local", "reliable")
func _place(id: int, at: Transform3D) -> void:
	if id < 0:
		var bot: Bot = Bot.all.get(id)
		if bot:
			bot.place(at)
	elif Player.mine and Player.mine.peer == id:
		Player.mine.teleport(at.origin + Vector3.UP * 0.05, at.basis.get_euler().y)
		Player.mine.arms.refill()


func roam_point() -> Vector3:
	return (_port.covers().pick_random() as Marker3D).global_position


# ---------------------------------------------------------------- fighting
func allows_hit(by: int, victim: int) -> bool:
	return phase == &"running" and team_of(by) != team_of(victim) and not _safe.has(victim)


func on_death(victim: int, by: int, part: StringName) -> void:
	var weapon := ""
	var killer := Activity.person_of(by)
	if killer is Player and killer.arms.gun_id != &"":
		weapon = load("res://weapons/%s.tres" % killer.arms.gun_id).display_name
	elif killer is Bot:
		weapon = killer.gun.display_name
	if Player.mine and Player.mine.arms.hud:
		Player.mine.arms.hud.kill_feed(members.get(by, {}).get("name", ""), weapon, members.get(victim, {}).get("name", ""), part == &"head")
	if not multiplayer.is_server() or not members.has(victim):
		return
	members[victim].deaths += 1
	if members.has(by):
		members[by].kills += 1
		scores[team_of(by)] += 1
	_back[victim] = RESPAWN
	share()
	_phase_scores.rpc(scores)


@rpc("authority", "call_local", "reliable")
func _phase_scores(scores_: Array) -> void:
	scores.assign(scores_)
	_show_scores()


func _show_scores() -> void:
	_port.get_node("Scoreboard").text = "RED  %02d    |    %02d  BLUE" % scores


# ---------------------------------------------------------------- bots on the network
func ask_hit_bot(id: int, damage: int, part: StringName) -> void:
	_hit_bot.rpc_id(1, id, damage, part)


@rpc("any_peer", "call_local", "reliable")
func _hit_bot(id: int, damage: int, part: StringName) -> void:
	if multiplayer.is_server() and Bot.all.has(id):
		Bot.all[id].hurt(damage, multiplayer.get_remote_sender_id(), part)


func set_bot_health(id: int, value: int, by: int, part: StringName) -> void:
	_bot_health.rpc(id, value, by, part)


@rpc("authority", "call_local", "reliable")
func _bot_health(id: int, value: int, by: int, part: StringName) -> void:
	if Bot.all.has(id):
		Bot.all[id].show_health(value, by, part)


@rpc("authority", "call_remote", "unreliable_ordered")
func _bot_states(states: Array) -> void:
	for state: Array in states:
		if Bot.all.has(state[0]):
			Bot.all[state[0]].receive(state[1], state[2], state[3])


func show_bot_shot(id: int, points: PackedVector3Array) -> void:
	_bot_shot.rpc(id, points)
	for bot: Bot in _bots.get_children():
		bot.hear(points[0])


@rpc("authority", "call_local", "unreliable")
func _bot_shot(id: int, points: PackedVector3Array) -> void:
	if Bot.all.has(id):
		Bot.all[id].show_shot(points)


func show_bot_gesture(id: int, clip: StringName) -> void:
	_bot_gesture.rpc(id, clip)


@rpc("authority", "call_local", "unreliable")
func _bot_gesture(id: int, clip: StringName) -> void:
	if Bot.all.has(id):
		Bot.all[id].human.play_gesture(clip)
