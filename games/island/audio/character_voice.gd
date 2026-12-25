class_name CharacterVoice
extends AudioStreamPlayer3D
## The spoken lines of one person. It speaks by itself when something happens to them; everybody near hears it. Never two lines at once.

const HEARD := 35.0
const LOUD := -3.0
const UNDER_CHAT := -16.0               # friends who talk are always louder
const PAUSE := Vector2(0.8, 2.2)        # quiet seconds after a line before the next one that nobody asked for
const DANGER: Array[StringName] = [&"hit", &"help", &"medkit", &"grenade", &"she_here", &"run", &"guard_alarm", &"guard_man_down"]
## Seconds before the same is said again by itself, and how often it is said at all.
const AGAIN := {&"grunt": 0.7, &"hit": 8.0, &"medkit": 25.0, &"reload": 14.0, &"enemy": 15.0, &"got_one": 6.0, &"nice_shot": 20.0, &"jump": 6.0}
const CHANCE := {&"reload": 0.5, &"got_one": 0.7, &"nice_shot": 0.35, &"enemy": 0.8, &"jump": 0.3}
## Said instead when a voice has no line of its own for this.
const INSTEAD := {&"hello": &"over_here", &"salam": &"over_here", &"thanks": &"clap", &"lets_go": &"over_here",
		&"run": &"lets_go", &"medkit": &"help", &"won": &"cheer", &"lost": &"no"}
const GESTURES := {&"wave": &"hello", &"salam": &"salam", &"bow": &"thanks", &"clap": &"clap", &"cheer": &"cheer", &"laugh": &"laugh", &"point": &"look"}
const LOW_HEALTH := 35
const BIG_HIT := 25
const LONG_FALL := 0.8                  # seconds in the air that make a landing hurt a little
const SPOT_RANGE := 45.0

var person: CharacterBody3D             # a Player or Bot
var line := &""                         # what is being said or was said last

var _last := {}                         # what -> time it was said
var _quiet_until := 0.0
var _talking := false
var _health := 0
var _stance := &"ground"
var _air := 0.0
var _under := 0.0
var _gun: Node
var _phase := &""
var _look_wait := 0.0


static func attach(to: CharacterBody3D) -> void:
	var voice := CharacterVoice.new()
	voice.name = "Speech"
	voice.person = to
	to.add_child(voice)


static func of(who: Node) -> CharacterVoice:
	return who.get_node_or_null("Speech") as CharacterVoice if is_instance_valid(who) else null


## Makes a person or bot say something, on every PC. Call it on the host or on the person's own PC; other calls do nothing.
## what: a line such as &"found", or a guard's line such as &"guard_alarm". `now` is for a line the player chose.
static func say(who: Node, what: StringName, now := false) -> void:
	var voice := of(who)
	if voice and (voice.multiplayer.is_server() or voice.is_multiplayer_authority()):
		voice._speak(what, now)


## As say(), but not every time: for things that happen often.
static func remark(who: Node, what: StringName) -> void:
	if randf() < CHANCE.get(what, 1.0):
		say(who, what)


## The line that goes with a gesture of the wheel.
static func gesture(who: Node, clip: StringName) -> void:
	if GESTURES.has(clip):
		say(who, GESTURES[clip], true)


func _ready() -> void:
	set_multiplayer_authority(person.get_multiplayer_authority())
	position = Vector3.UP * 1.6
	bus = &"Voices"
	max_distance = HEARD
	unit_size = 6.0
	attenuation_filter_cutoff_hz = 9000.0
	_health = person.health
	if person is Player:
		person.died.connect(_on_died)
		if person.is_mine():
			add_child(QuickChat.new())


## The folder of this person's voice: each face has its own, guards share three.
func voice_of(what: StringName) -> String:
	if String(what).begins_with("guard_"):
		return "guard_%d" % (absi(person.peer) % 3)
	var look: Dictionary = person.human.look
	var face: int = int(look.face) % HumanLooks.FACES[look.body].size()
	# the made-up face has no voice of its own
	return "%s%d" % [look.body, 3 if face == HumanLooks.MADE_UP_FACE and look.body == "f" else face]


## The sounds there are for a line; one of them is played.
func takes(what: StringName) -> Array[String]:
	var found: Array[String] = []
	var body: String = person.human.look.body
	match what:
		&"grunt":
			for i in 3:
				found.append("res://audio/voice/hurt_%s_%d.ogg" % ["f" if body == "f" else "m", i])
		&"jump":
			found = ["res://audio/voice/jump_0.ogg", "res://audio/voice/jump_1.ogg"]
		&"gasp", &"dive":
			found = ["res://audio/voice/%s.ogg" % what]
		_:
			var path := "res://audio/people/%s/%s" % [voice_of(what), String(what).trim_prefix("guard_")]
			for end: String in [".ogg", "_2.ogg", "_3.ogg"]:
				found.append(path + end)
	found.assign(found.filter(func(file: String) -> bool: return ResourceLoader.exists(file)))
	if found.is_empty() and INSTEAD.has(what):
		return takes(INSTEAD[what])
	return found


## Returns whether the line was sent out.
func _speak(what: StringName, now: bool) -> bool:
	var time := Time.get_ticks_msec() * 0.001
	if person is Player and person.ghost:
		return false
	if not now and (time - float(_last.get(what, -999.0)) < AGAIN.get(what, 3.0) or not _free(what, time)):
		return false
	var count := takes(what).size()
	if count == 0:
		return false
	_last[what] = time
	_hear.rpc(what, randi() % count, now)
	return true


## Danger is said even over small talk, but never over other danger. A cry of pain does not wait for the pause.
func _free(what: StringName, time: float) -> bool:
	if what in DANGER:
		return not playing or line not in DANGER
	if what == &"grunt":
		return not playing
	return not playing and time >= _quiet_until


@rpc("any_peer", "call_local", "reliable")
func _hear(what: StringName, take: int, now: bool) -> void:
	if multiplayer.get_remote_sender_id() not in [1, get_multiplayer_authority()]:
		return
	if not now and not _free(what, Time.get_ticks_msec() * 0.001):
		return
	var found := takes(what)
	if found.is_empty():
		return
	line = what
	stream = load(found[take % found.size()])
	pitch_scale = randf_range(0.98, 1.02)
	_quiet_until = Time.get_ticks_msec() * 0.001 + stream.get_length() + randf_range(PAUSE.x, PAUSE.y)
	_duck()
	play()
	if what == &"got_one":
		_praise()


## A friend close by sometimes answers.
func _praise() -> void:
	var friend := Player.mine
	if not (person is Player) or friend == null or friend == person or friend.global_position.distance_to(person.global_position) > 20.0:
		return
	var together := Activity.of(friend.peer)
	if together and together == Activity.of(person.peer) and not Activity.may_hurt(friend.peer, person.peer):
		get_tree().create_timer(1.8).timeout.connect(func() -> void: CharacterVoice.remark(friend, &"nice_shot"))


func _process(_delta: float) -> void:
	if not playing and not _talking:
		return
	var chat: float = person.talking if person is Player else 0.0
	_duck()
	if playing and line not in [&"grunt", &"jump", &"gasp", &"dive"]:       # the mouth moves with a line
		person.human.set_talking(maxf(chat, 0.3 + 0.4 * absf(sin(Time.get_ticks_msec() * 0.014))))
		_talking = true
	elif _talking:
		person.human.set_talking(chat)
		_talking = false


func _duck() -> void:
	var loud := LOUD
	for peer: int in Player.all:
		if Player.all[peer].talking > 0.05:
			loud = UNDER_CHAT
			break
	if volume_db != loud:
		volume_db = loud


# ---------------------------------------------------------------- what happens to the person, noticed on their own PC
func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	_notice_health()
	if not (person is Player) or person.ghost:
		return
	_notice_moves(delta)
	if person.is_mine():
		_notice_weapons()
		_notice_result()
		_look_wait -= delta
		if _look_wait <= 0.0:
			_look_wait = 0.4
			_notice_enemy()


func _notice_health() -> void:
	var health: int = person.health
	if health < _health:
		var said := false
		if health > 0 and health < LOW_HEALTH and _health >= LOW_HEALTH:
			said = _speak(&"medkit" if randf() < 0.4 else &"hit", false)
		elif health > 0 and _health - health >= BIG_HIT:
			said = _speak(&"hit", false)
		if not said:
			_speak(&"grunt", health <= 0)
	_health = health


func _notice_moves(delta: float) -> void:
	var stance: StringName = person.stance
	if stance == &"air":
		_air += delta
		if _stance == &"ground" and person.velocity.y > 2.0:
			CharacterVoice.remark(person, &"jump")
	else:
		if _air > LONG_FALL:
			_speak(&"dive" if stance == &"swim" else &"grunt", false)
		_air = 0.0
	if stance == &"swim" and person.global_position.y + 1.6 < Water.LEVEL:
		_under += delta
	else:
		if _under > 4.0 and stance == &"swim":
			_speak(&"gasp", false)
		_under = 0.0
	_stance = stance


func _notice_weapons() -> void:
	var arms: PlayerArms = person.arms
	if arms.gun == _gun or arms.gun == null:
		return
	_gun = arms.gun
	arms.gun.reload_started.connect(func() -> void: CharacterVoice.remark(person, &"reload"))
	arms.gun.hit_confirmed.connect(func(_part: StringName, killed: bool) -> void:
		if killed:
			CharacterVoice.remark(person, &"got_one"))
	arms.thrower.thrown.connect(func(_kind: StringName, _from: Vector3, _velocity: Vector3) -> void: CharacterVoice.say(person, &"grenade"))


func _notice_result() -> void:
	var activity := Activity.of(person.peer)
	var phase := activity.phase if activity else &""
	if phase != _phase and phase == &"results":
		if activity is PortMatch:
			var team: int = activity.team_of(person.peer)
			say(person, &"won" if activity.scores[team] > activity.scores[1 - team] else &"lost")
		elif activity.has_method("won"):
			say(person, &"won" if activity.won(person.peer) else &"lost")
		elif activity.has_method("alive"):
			say(person, &"won" if person.peer in activity.alive() else &"lost")
	_phase = phase


## Somebody to fight comes into the middle of the view.
func _notice_enemy() -> void:
	var activity := Activity.of(person.peer)
	if activity == null or not person.arms.drawn:
		return
	var camera: Camera3D = person.view.camera
	for id: int in activity.members:
		var other := Activity.person_of(id)
		if other == null or id == person.peer or other.health <= 0 or not Activity.may_hurt(person.peer, id):
			continue
		var way := other.global_position + Vector3.UP - camera.global_position
		if way.length() > SPOT_RANGE or way.normalized().dot(-camera.global_basis.z) < 0.95:
			continue
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + way, Layers.WORLD | Layers.VEHICLE)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			CharacterVoice.remark(person, &"enemy")
			return


## A bot that shot somebody says so.
func _on_died(by: int) -> void:
	var killer := Activity.person_of(by)
	if multiplayer.is_server() and killer is Bot:
		CharacterVoice.remark(killer, &"got_one")
