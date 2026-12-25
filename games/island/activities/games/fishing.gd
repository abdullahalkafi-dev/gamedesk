class_name Fishing
extends MiniGame
## Fishing from the river, the ponds and the jetty. Take a rod at a stand, cast, wait for the float to dip, strike, then reel in
## without breaking the line. The host picks the fish.

## x, z of the place to stand, way to the water in degrees (player yaw), water.
const STANDS := [
	[80.0, 43.4, -90.0, "river"],
	[-394.6, 428.0, -90.0, "pond"],
	[-244.3, 548.0, 90.0, "pond"],
]
const WALK_AWAY := 3.5
const CAST := [4.0, 18.0]              # metres at no and at full power
const CHARGE_TIME := 1.3
const BITE_AFTER := [2.5, 8.0]
const BITE_WINDOW := 1.4
const LAG_GRACE := 0.4
const SHOW_TIME := 4.5
const SHORTEST_FIGHT := 2.0
const LONGEST_FIGHT := 60.0
const SLACK := 2.5                      # seconds a slack line holds

var _spots: Array[Vector3] = []
var _stands: Array[Interactable] = []
var _anglers := {}                     # peer -> Angler
var _timers := {}                      # host: peer -> seconds left in this stage, or seconds fought
var _charge := -1.0
var _line_state := new_line()
var _click := 0.0
var _stage := ""                       # own stage last frame


func _ready() -> void:
	title = "Fishing"
	most_members = 8
	super()
	await get_tree().physics_frame
	await get_tree().physics_frame
	for stand: Array in STANDS:
		var turn := deg_to_rad(stand[2])
		var at := Vector3(stand[0], 0, stand[1])
		at.y = GameKit.floor_at(get_world_3d(), at.x, at.z)
		_spots.append(at)
		_build_stand(at + Vector3.RIGHT.rotated(Vector3.UP, turn) * 1.1, turn)


func may_join() -> bool:
	return phase == &"open"


func _build_stand(at: Vector3, turn: float) -> void:
	var thing := Interactable.new()
	thing.prompt = "Take a fishing rod"
	thing.position = Vector3(at.x, GameKit.floor_at(get_world_3d(), at.x, at.z), at.z)
	thing.rotation.y = turn
	add_child(thing)
	_stands.append(thing)
	var wood := GameKit.wood()
	for side: float in [-0.3, 0.3]:
		GameKit.rod(thing, 0.035, 0.03, 0.9, wood, Vector3(side, 0.45, 0))
	GameKit.box(thing, Vector3(0.74, 0.06, 0.07), wood, Vector3(0, 0.82, 0))
	for i in 3:
		GameKit.rod(thing, 0.012, 0.004, 2.2, GameKit.wood(Color(0.85, 0.66, 0.36)), Vector3(-0.18 + 0.18 * i, 1.08, 0.06), Vector3(-0.1, 0, 0.06 * (i - 1)))
	GameKit.rod(thing, 0.13, 0.16, 0.26, GameKit.paint(Color(0.2, 0.3, 0.45), 0.4), Vector3(0.52, 0.13, 0))
	GameKit.box(thing, Vector3(0.66, 0.24, 0.04), GameKit.paint(Color(0.93, 0.86, 0.66), 0.6), Vector3(0, 0.56, 0))
	GameKit.box(thing, Vector3(0.6, 0.19, 0.05), GameKit.paint(Color(0.1, 0.34, 0.42), 0.6), Vector3(0, 0.56, 0))
	for face: float in [1.0, -1.0]:
		var words := GameKit.text(thing, "Fishing", 0.13, Vector3(0, 0.56, 0.028 * face), Color(1.0, 0.93, 0.7))
		words.rotation.y = 0.0 if face > 0.0 else PI
	GameKit.bunting(thing, Vector3(-0.34, 0.9, 0), Vector3(0.34, 0.9, 0), 5)
	GameKit.lamp(thing, Vector3(0.34, 1.05, 0))
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.6
	shape.position.y = 0.7
	thing.add_child(shape)
	thing.used.connect(func(peer: int) -> void:
		if peer == multiplayer.get_unique_id() and not members.has(peer):
			ask_join())


func details_for(peer: int) -> Dictionary:
	var at: Vector3 = Activity.position_of(peer)
	var stand := 0
	for i in _spots.size():
		if _spots[i].distance_to(at) < _spots[stand].distance_to(at):
			stand = i
	return {"stage": "ready", "stand": stand, "at": Vector3.ZERO, "fish": 0, "cm": 0}


func gone(peer: int) -> bool:
	return super(peer) or Player.all[peer].seat != null or Player.all[peer].global_position.distance_to(_spots[members[peer].stand]) > WALK_AWAY


func _physics_process(delta: float) -> void:
	super(delta)
	if not multiplayer.is_server():
		return
	for peer: int in members:
		var state: Dictionary = members[peer]
		if state.stage == "reel":
			_timers[peer] = _timers.get(peer, 0.0) + delta
			if _timers[peer] > LONGEST_FIGHT:
				_tell.rpc_id(peer, "The fish got away.")
				_to(peer, "ready")
		elif state.stage != "ready":
			_timers[peer] = _timers.get(peer, 0.0) - delta
			if _timers[peer] > 0.0:
				continue
			match state.stage:
				"wait":
					_to(peer, "bite", BITE_WINDOW + LAG_GRACE)
				"bite":
					_tell.rpc_id(peer, "It got away. Wait for the next one.")
					_to(peer, "wait", randf_range(BITE_AFTER[0], BITE_AFTER[1]))
				"show":
					_to(peer, "ready")


func _to(peer: int, stage: String, seconds := 0.0) -> void:
	members[peer].stage = stage
	_timers[peer] = seconds
	sync()


@rpc("authority", "call_local", "reliable")
func _tell(text: String) -> void:
	Hud.say(text)


@rpc("any_peer", "call_local", "reliable")
func _cast(power: float, yaw: float) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or members.get(peer, {}).get("stage") != "ready":
		return
	var way := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	var at: Vector3 = Activity.position_of(peer) + way * lerpf(CAST[0], CAST[1], clampf(power, 0.0, 1.0))
	if Water.depth_at(at.x, at.z) < 0.25:
		_tell.rpc_id(peer, "That is not deep water. Aim at the water.")
		return
	members[peer].at = Vector3(at.x, Water.LEVEL, at.z)
	_to(peer, "wait", randf_range(BITE_AFTER[0], BITE_AFTER[1]))


@rpc("any_peer", "call_local", "reliable")
func _strike() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server():
		return
	match members.get(peer, {}).get("stage"):
		"wait":
			_tell.rpc_id(peer, "Too early. Wait until the float goes under.")
			_to(peer, "ready")
		"bite":
			var fish := Fish.pick(STANDS[members[peer].stand][3])
			members[peer].fish = fish.id
			members[peer].cm = fish.cm
			_to(peer, "reel")


@rpc("any_peer", "call_local", "reliable")
func _reeled(landed: bool) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or members.get(peer, {}).get("stage") != "reel":
		return
	if not landed or _timers[peer] < SHORTEST_FIGHT:
		_to(peer, "ready")
		return
	var state: Dictionary = members[peer]
	var kind: String = Fish.ALL[state.fish].name
	var news := "%s caught a %s of %d cm." % [player_name(peer), kind, state.cm]
	if state.cm > records.get(kind, [0])[0]:
		records[kind] = [state.cm, player_name(peer)]
		save_records()
		news += " A new record!"
	_tell.rpc(news)
	_to(peer, "show", SHOW_TIME)


func record_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for kind: String in records:
		lines.append("%s  %d cm  %s" % [kind, records[kind][0], records[kind][1]])
	return lines


# ---------------------------------------------------------------- own player and pictures
func _process(delta: float) -> void:
	for peer: int in _anglers.keys():
		if not members.has(peer) or not is_instance_valid(_anglers[peer].person):
			_anglers[peer].queue_free()
			_anglers.erase(peer)
	for peer: int in members:
		if not _anglers.has(peer):
			if not Player.all.has(peer):
				continue
			var angler := Angler.new()
			angler.person = Player.all[peer]
			add_child(angler)
			_anglers[peer] = angler
		_anglers[peer].charge = _charge if peer == multiplayer.get_unique_id() else -1.0
		_anglers[peer].update(members[peer], delta)
	for thing in _stands:
		thing.collision_layer = 0 if playing() else Layers.INTERACT   # not `enabled`: the host answers friends
	_play(delta)
	super(delta)


func _mine() -> String:
	return members[Player.mine.peer].stage if playing() and members.has(Player.mine.peer) else ""


func _play(delta: float) -> void:
	var stage := _mine()
	if stage == "reel" and _stage != "reel":
		_line_state = new_line()
	_stage = stage
	var active := Controls.active()
	if stage == "ready" and active:
		if Input.is_action_just_pressed("fire"):
			_charge = 0.0
		elif _charge >= 0.0 and Input.is_action_pressed("fire"):
			_charge = minf(_charge + delta / CHARGE_TIME, 1.0)
		elif _charge >= 0.0:
			_cast.rpc_id(1, _charge, Player.mine.yaw)
			_charge = -1.0
		return
	_charge = -1.0
	if stage in ["wait", "bite"] and active and Input.is_action_just_pressed("fire"):
		_strike.rpc_id(1)
	elif stage == "reel":
		_fight(delta, active and Input.is_action_pressed("fire"))


## Hold to pull the fish in; let go while it runs, or the line breaks.
func _fight(delta: float, pull: bool) -> void:
	if is_over(_line_state):
		return
	var state: Dictionary = members[Player.mine.peer]
	fight_step(_line_state, strength(state.fish, state.cm), pull, delta)
	_click -= delta
	if pull and _click <= 0.0:
		_click = 0.45
		GameKit.sound(self, "games/reel.wav", Player.mine.global_position + Vector3.UP, -8.0, 1.0 - _line_state.tension * 0.2)
	if is_over(_line_state):
		if _line_state.tension >= 1.0:
			Hud.say("The line broke.")
		elif _line_state.slack > SLACK:
			Hud.say("The line was slack and the fish got free.")
		_reeled.rpc_id(1, _line_state.landed >= 1.0)


## How hard a fish fights, about 0.7 for the smallest to 1.6 for a big old one.
static func strength(fish: int, cm: int) -> float:
	var span: Array = Fish.ALL[fish].length
	return 0.6 + 0.4 * cm / float(span[1]) + 0.6 * cm / 130.0


static func new_line() -> Dictionary:
	return {"tension": 0.35, "landed": 0.1, "slack": 0.0, "run": false, "next": 1.0}


static func is_over(line: Dictionary) -> bool:
	return line.landed >= 1.0 or line.tension >= 1.0 or line.slack > SLACK


## One moment of the fight. The fish runs now and then: pulling against it soon breaks the line.
static func fight_step(line: Dictionary, force: float, pull: bool, delta: float) -> void:
	line.next -= delta
	if line.next <= 0.0:
		line.run = not line.run
		line.next = randf_range(0.5, 0.7 + 0.4 * force) if line.run else randf_range(0.9, 2.2)
	var run: float = 1.0 if line.run else 0.0
	line.tension = clampf(line.tension + delta * ((0.29 if pull else -0.6) + run * force * (0.3 if pull else 0.12)), 0.0, 1.0)
	line.landed = clampf(line.landed + delta * (0.28 / force * (1.0 - 0.6 * run) if pull else -0.015 * force), 0.0, 1.0)
	line.slack = line.slack + delta if line.tension <= 0.02 else 0.0


func screen() -> Dictionary:
	var fire := key("fire")
	match _mine():
		"ready":
			return {"headline": "", "hint": "Look at the water. Hold %s to cast, longer is farther.   %s: put the rod back" % [fire, key("menu")],
				"bars": [["Cast", _charge]] if _charge >= 0.0 else []}
		"wait":
			return {"hint": "Wait until the float goes under, then click %s.   %s: put the rod back" % [fire, key("menu")]}
		"bite":
			return {"headline": "A bite!", "hint": "Click %s now!" % fire}
		"reel":
			return {"headline": "Reel it in", "hint": "Hold %s to pull. Let go when the line is tight." % fire,
				"bars": [["Fish landed", _line_state.landed], ["Line tension", _line_state.tension]]}
		"show":
			var state: Dictionary = members[Player.mine.peer]
			return {"headline": "%s, %d cm" % [Fish.ALL[state.fish].name, state.cm]}
	return {}
