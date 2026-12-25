class_name PortMatch
extends BotMatch
## Team deathmatch in the river port. Choose a team at the gate; bots fill the empty places.
## The host runs the clock, the scores, the spawns and the bots. A board at the gate sets how good the
## bots are. Who is dead can watch a living friend with the view key.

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
const CALL_REACH := 35.0
## The three lanes run from one team's end to the other's: where each lies across the yard (z), how far to
## each side of that still counts, and the middle between the two ends (x).
const LANES: Array[float] = [-34.5, 12.0, 54.0]
const LANE_WIDTH := 16.0
const MIDDLE := 2.0
const PUSH := 0.7                    # how often a bot with nothing to do heads for the other team's end

var scores: Array[int] = [0, 0]
var left := 0.0                      # seconds in this phase
var bots_wanted := true
var skill := "Normal"                  # how good the bots are
var watched := 0                     # whom this PC's dead player looks through; 0 is nobody

var _port: Node3D
var _armed := false                   # whether this PC's guns are the match's
var _spawned := {}                    # host: number -> where it was last put
var _covers := []
var _back := {}                      # host: number -> seconds until it returns
var _safe := {}                      # host: number -> seconds of protection left


func _ready() -> void:
	title = "Port arena"
	can_quit = true
	_port = get_parent()
	process_priority = 10                # after the player's own camera, so watching wins
	super._ready()
	_port.get_node("Bot_level").used.connect(_on_level_board)
	_port.get_node("Team_red").used.connect(_on_board.bind(RED))
	_port.get_node("Team_blue").used.connect(_on_board.bind(BLUE))
	var hud := MatchHud.new()
	hud.match_ = self
	add_child(hud)
	phase_changed.connect(_on_phase)
	multiplayer.peer_disconnected.connect(func(peer: int) -> void:
		if multiplayer.is_server():
			quit_member(peer))
	Net.closed.connect(func(_reason: String) -> void: _forget_all())


# ---------------------------------------------------------------- the bots' level
## Every PC hears of it; the host decides. It can change while nobody plays.
func _on_level_board(peer: int) -> void:
	if not multiplayer.is_server():
		return
	if phase != &"open":
		tell(peer, "The bots stay as they are until this match ends.")
		return
	var levels := Bot.LEVELS.keys()
	_set_skill.rpc(levels[(levels.find(skill) + 1) % levels.size()])


@rpc("authority", "call_local", "reliable")
func _set_skill(value: String) -> void:
	skill = value
	_port.get_node("BotLevel").text = "BOTS: %s" % skill.to_upper()


# ---------------------------------------------------------------- watching
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("view") and Controls.active() and _dead_member():
		watch_next()


## The next living friend of the own team, round and round.
func watch_next() -> void:
	var mine := Player.mine.peer
	var friends := members.keys().filter(func(id: int) -> bool:
		var person := Activity.person_of(id)
		return id != mine and team_of(id) == team_of(mine) and person != null and person.health > 0)
	if friends.is_empty():
		return
	friends.sort()
	watched = friends[(friends.find(watched) + 1) % friends.size()]
	Hud.say("Watching %s" % members[watched].name)


func _dead_member() -> bool:
	return Player.mine != null and members.has(Player.mine.peer) and Player.mine.health <= 0 and phase == &"running"


## Over the friend's shoulder, pulled in front of walls.
func _watch() -> void:
	if watched == 0:
		return
	var friend := Activity.person_of(watched)
	if not _dead_member() or friend == null or friend.health <= 0:
		watched = 0
		return
	var look := Basis.from_euler(Vector3(friend.pitch, friend.yaw, 0))
	var head := friend.get_global_transform_interpolated().origin + Vector3.UP * 1.65
	var to := head + look * Vector3(0.5, 0.2, 2.4)
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(head, to, Layers.WORLD))
	if wall:
		to = wall.position + (head - to).normalized() * 0.2
	Player.mine.view.camera.global_transform = Transform3D(look, to)


# ---------------------------------------------------------------- joining
## Every PC hears of it; the host decides.
func _on_board(peer: int, team: int) -> void:
	if multiplayer.is_server():
		add_player(peer, team)


## Host only.
func add_player(peer: int, team: int) -> void:
	var other := Activity.of(peer)
	if not Player.all.has(peer):
		return
	if other != null and other != self:
		tell(peer, "You are busy with %s. Leave it first (Esc)." % other.title)
		return
	if members.has(peer):
		if members[peer].team == team:
			return
		if phase in [&"running", &"results"]:
			tell(peer, "The teams are locked until this match ends.")
			return
	if people().filter(func(id: int) -> bool: return team_of(id) == team).size() >= TEAM_SIZE:
		tell(peer, "The %s team is full." % TEAMS[team].to_lower())
		return
	members[peer] = {"team": team, "kills": 0, "deaths": 0, "name": Net.people[peer].name}
	var arms: PlayerArms = Player.all[peer].arms
	if not arms.shot.is_connected(_on_shot):
		arms.shot.connect(_on_shot.bind(peer))
	_fill()
	if phase == &"open":
		_go(&"countdown", COUNTDOWN)
	elif phase == &"running":
		_spawn(peer)
	share()


## Host only: guns away, health back and to the gate.
func quit_member(peer: int) -> void:
	if not members.erase(peer):
		return
	_back.erase(peer)
	_safe.erase(peer)
	if Player.all.has(peer):
		Player.all[peer].set_health(Player.FULL_HEALTH)
		put(peer, _port.gate_places()[absi(peer) % 8].global_transform)
	_fill()
	share()


## Who shoots gives up the protection of a fresh spawn.
func _on_shot(_points: PackedVector3Array, peer: int) -> void:
	_safe.erase(peer)


## Puts in or takes out bots so that both teams have the same size.
func _fill() -> void:
	var old := members.duplicate()
	for id: int in members.keys():
		if id < 0:
			members.erase(id)
	if people().is_empty() or not bots_wanted:
		return
	var counts := [0, 0]
	for id: int in members:
		counts[members[id].team] += 1
	var number := -1
	for team in 2:
		for i in TEAM_SIZE - counts[team]:
			var stays: bool = old.get(number, {}).get("team", -1) == team
			members[number] = old[number] if stays else {"team": team, "kills": 0, "deaths": 0, "name": Bot.title(number)}
			number -= 1
	# A number that went or changed sides is another bot: the old one's times are not its own.
	for id: int in old:
		if id < 0 and members.get(id, {}).get("team", -1) != old[id].team:
			_back.erase(id)
			_safe.erase(id)


func won(peer: int) -> bool:
	return scores[team_of(peer)] > scores[1 - team_of(peer)]


func look_of(id: int) -> Dictionary:
	return {"team_color": COLORS[team_of(id)]}


func start_bot(bot: Bot) -> void:
	if phase == &"running":
		_spawn(bot.peer)
	else:
		bot.place(_free_spawn(bot.peer))


## The team boards say what pressing F at them would do.
func _name_boards() -> void:
	var mine := Player.mine
	for team in 2:
		var board: Interactable = _port.get_node("Team_" + TEAMS[team].to_lower())
		var on := mine != null and members.has(mine.peer) and team_of(mine.peer) == team
		board.prompt = "You are on the %s team" % TEAMS[team].to_lower() if on else "Join %s team" % TEAMS[team].to_lower()


## Team colours on every player's clothes while they are in the match.
func _dress() -> void:
	_name_boards()
	for peer: int in Player.all:
		var player: Player = Player.all[peer]
		if members.has(peer):
			player.wear(look_of(peer))
			player.set_meta("dressed", true)
		elif player.has_meta("dressed"):
			player.remove_meta("dressed")
			player.wear({})
	_arm()


## The guns come out for who plays and go away when they stop; other activities' guns are left alone.
func _arm() -> void:
	var mine := Player.mine
	if mine == null:
		return
	var plays := members.has(mine.peer) and phase in [&"countdown", &"running"]
	if plays or _armed:
		mine.arms.draw(plays)
	_armed = plays


func _forget_all() -> void:
	members = {}
	scores = [0, 0]
	phase = &"open"
	_match_bots()
	_show_scores()
	_port.get_node("MatchStatus").text = "WAITING FOR PLAYERS"


# ---------------------------------------------------------------- phases
func _go(to: StringName, seconds: float) -> void:
	_phase.rpc(to, seconds, scores)


@rpc("authority", "call_local", "reliable")
func _phase(to: StringName, seconds: float, scores_: Array) -> void:
	left = seconds
	scores.assign(scores_)
	phase = to
	_back.clear()
	_safe.clear()
	_show_scores()
	phase_changed.emit(to)


func send_state_to(peer: int) -> void:
	super.send_state_to(peer)
	_set_skill.rpc_id(peer, skill)
	_phase.rpc_id(peer, phase, left, scores)
	for bot: Bot in _bots.get_children():
		if bot.health < Bot.FULL_HEALTH:
			_bot_health.rpc_id(peer, bot.peer, bot.health, 0, &"")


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
				put(id, _port.gate_places()[i % 8].global_transform)
				i += 1
			members.clear()
			share()


func _process(delta: float) -> void:
	_watch()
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
		heal(Player.all.get(id), delta)
	send_bots(delta)
	if maxi(scores[0], scores[1]) >= GOAL:
		_go(&"results", RESULTS)


# ---------------------------------------------------------------- spawns
func _spawn(id: int) -> void:
	_safe[id] = SAFE
	var at := _free_spawn(id)
	_spawned[id] = at.origin
	if id > 0:
		if Player.all.has(id):
			Player.all[id].set_health(Player.FULL_HEALTH)
	put(id, at)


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
			# Somebody just put down may not have arrived on the host's screen yet.
			var where: Vector3 = _spawned[other_id] if _safe.has(other_id) else other.global_position
			var distance := where.distance_to(marker.global_position)
			if team_of(other_id) != team_of(id):
				value += minf(distance, 60.0) * 0.3
			elif distance < 1.5:
				value -= 100.0
		if value > best_value:
			best_value = value
			best = marker
	return best.global_transform


func make_bot(_id: int) -> Bot:
	var bot := PortBot.new()
	bot.level = skill
	return bot


func cover_points() -> Array:
	if _covers.is_empty():
		_covers = _port.covers().map(func(marker: Marker3D) -> Vector3: return marker.global_position)
	return _covers


## Each bot keeps to one of the lanes, so they do not all run the same way, and mostly pushes forward.
func roam_point(bot: Bot) -> Vector3:
	var lane := LANES[posmod(bot.peer, LANES.size())]
	var ahead := 1.0 if team_of(bot.peer) == RED else -1.0
	var points := cover_points().filter(func(at: Vector3) -> bool:
		var local: Vector3 = _port.to_local(at)
		return absf(local.z - lane) < LANE_WIDTH and at.distance_to(bot.global_position) > 15.0)
	if randf() < PUSH:
		var forward := points.filter(func(at: Vector3) -> bool: return (_port.to_local(at).x - MIDDLE) * ahead > 0.0)
		if not forward.is_empty():
			return forward.pick_random()
	return (points if not points.is_empty() else cover_points()).pick_random()


# ---------------------------------------------------------------- what bots share
## Host only: the team near a bot hears where it saw somebody.
func call_out(from: PortBot, at: Vector3) -> void:
	CharacterVoice.remark(from, &"enemy")
	for bot: PortBot in bots():
		if bot != from and team_of(bot.peer) == team_of(from.peer) and bot.global_position.distance_to(from.global_position) < CALL_REACH:
			bot.told(at)


## Whether a friend already holds or runs to that piece of cover.
func taken(asking: PortBot, point: Vector3) -> bool:
	return bots().any(func(bot: PortBot) -> bool: return bot != asking and bot.health > 0 and bot.holds(point))


# ---------------------------------------------------------------- bot grenades
func bot_grenade(id: int, from: Vector3, speed: Vector3) -> void:
	_bot_grenade.rpc(id, from, speed)


@rpc("authority", "call_local", "reliable")
func _bot_grenade(id: int, from: Vector3, speed: Vector3) -> void:
	var grenade := Grenade.throw(get_tree().current_scene, &"frag", from, speed, false)
	if multiplayer.is_server():
		grenade.exploded.connect(func(_kind: StringName, at: Vector3) -> void: _blast(id, at))


## Host only: the harm of a bot's grenade counts as the bot's.
func _blast(by: int, at: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	for id: int in members.keys():
		var person := Activity.person_of(id)
		if person == null or person.health <= 0:
			continue
		var chest := person.global_position + Vector3.UP
		var away := at.distance_to(chest)
		if away < Grenade.FRAG_RADIUS and space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, chest, Layers.WORLD)).is_empty():
			var share := clampf((Grenade.FRAG_RADIUS - away) / (Grenade.FRAG_RADIUS - Grenade.FULL_DAMAGE_RADIUS), 0.0, 1.0)
			person.hurt(roundi(Grenade.FRAG_DAMAGE * share), by, &"body")


# ---------------------------------------------------------------- fighting
func allows_hit(by: int, victim: int) -> bool:
	return phase == &"running" and team_of(by) != team_of(victim) and not _safe.has(victim)


func shows_place(peer: int, to: int) -> bool:
	return phase != &"running" or not members.has(to) or team_of(peer) == team_of(to)


func on_death(victim: int, by: int, part: StringName) -> void:
	if Player.mine and Player.mine.peer == victim and phase == &"running":
		Hud.say("%s: watch a friend" % Settings.key_name("view"))
	var weapon := ""
	var killer := Activity.person_of(by)
	if killer is Player and killer.arms.gun_id != &"":
		weapon = load("res://weapons/%s.tres" % killer.arms.gun_id).display_name
	elif killer is Bot:
		weapon = killer.gun.display_name
	if Player.mine and Player.mine.arms.hud and members.has(by):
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
