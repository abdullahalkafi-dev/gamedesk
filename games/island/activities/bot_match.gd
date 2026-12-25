class_name BotMatch
extends Activity
## Base of matches with computer players: their bodies, teams, shots and health on every PC.

const SEND_BOTS := 1.0 / 15.0

var _bots: Node3D
var _send := 0.0


func _ready() -> void:
	_bots = Node3D.new()
	_bots.name = "Bots"
	add_child(_bots)
	members_changed.connect(_match_bots)


func team_of(id: int) -> int:
	return members.get(id, {}).get("team", 0)


func people() -> Array:
	return members.keys().filter(func(id: int) -> bool: return id > 0)


func bots() -> Array:
	return _bots.get_children()


# ---------------------------------------------------------------- what a match may replace
## Changes to a bot's random look, such as team colours.
func look_of(_id: int) -> Dictionary:
	return {}


## Host only: sets a member down somewhere. A seat would pull them back to where it stands.
func put(id: int, at: Transform3D) -> void:
	if Player.all.has(id):
		Player.all[id].release_seat()
	_place.rpc(id, at)


@rpc("authority", "call_local", "reliable")
func _place(id: int, at: Transform3D) -> void:
	if id < 0:
		var bot: Bot = Bot.all.get(id)
		if bot:
			bot.place(at)
	elif Player.mine and Player.mine.peer == id:
		Player.mine.teleport(at.origin + Vector3.UP * 0.05, at.basis.get_euler().y)
		Player.mine.arms.refill()


## Where a bot with nothing to do walks next.
func roam_point(_bot: Bot) -> Vector3:
	return Vector3.ZERO


func make_bot(_id: int) -> Bot:
	return Bot.new()


## Host only: puts a new bot where it starts.
func start_bot(_bot: Bot) -> void:
	pass


## Clothes and guns of the players, after members or bots changed.
func _dress() -> void:
	pass


# ---------------------------------------------------------------- bodies
func _match_bots() -> void:
	for bot: Bot in _bots.get_children():
		if not members.has(bot.peer) or bot.get_meta("team") != team_of(bot.peer):
			_bots.remove_child(bot)
			bot.queue_free()
	for id: int in members:
		if id < 0 and not _bots.has_node(str(id)):
			var bot := make_bot(id)
			bot.name = str(id)
			bot.match_ = self
			bot.set_meta("team", team_of(id))
			_bots.add_child(bot)
			if multiplayer.is_server():
				start_bot(bot)
	_dress()


func send_state_to(peer: int) -> void:
	super.send_state_to(peer)
	for bot: Bot in _bots.get_children():
		if bot.health < Bot.FULL_HEALTH:
			_bot_health.rpc_id(peer, bot.peer, bot.health, 0, &"")


# ---------------------------------------------------------------- bots on the network
## Host only: called every frame while the match runs.
func send_bots(delta: float) -> void:
	_send -= delta
	if _send > 0.0 or multiplayer.get_peers().is_empty():
		return
	_send = SEND_BOTS
	var states := []
	for bot: Bot in _bots.get_children():
		states.append(bot.state())
	_bot_states.rpc(states)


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
			Bot.all[state[0]].receive(state[1], state[2], state[3], state[4])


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
