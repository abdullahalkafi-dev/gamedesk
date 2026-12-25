class_name Music
extends Node
## Background music. It follows what the own player does; an activity can ask for a mood with Music.mood().
## Moods: &"island", &"stealth", &"fight", &"hunt", &"win", &"lose", &"silent", and &"" to decide by itself again.

const TRACKS := {&"island": ["music/island", -17.0], &"stealth": ["music/stealth", -15.0], &"fight": ["music/fight", -14.0],
		&"hunt": ["hunt/tension", -13.0], &"win": ["music/win", -9.0], &"lose": ["music/lose", -9.0]}
const ONCE: Array[StringName] = [&"win", &"lose"]
const FADE := 2.5                       # seconds from one track to another
const QUIET := Vector2(150.0, 320.0)    # seconds between two visits of the island theme
const VISIT := 48.0
const FIRST := 40.0

static var _asked := &""

var playing := &""                      # the mood heard now, or &""

var _players := {}                      # mood -> AudioStreamPlayer
var _island := FIRST                    # until the theme starts, and below 0 while it plays
var _phase := &""


static func mood(id: StringName) -> void:
	_asked = id


func _ready() -> void:
	for id: StringName in TRACKS:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://audio/%s.ogg" % TRACKS[id][0])
		player.stream.loop = id not in ONCE
		player.bus = &"Music"
		player.volume_linear = 0.0
		add_child(player)
		_players[id] = player
	Net.closed.connect(func(_reason: String) -> void: Music.mood(&""))


func _process(delta: float) -> void:
	var wanted := _wanted(delta)
	if wanted != playing:
		playing = wanted
		if _players.has(wanted):
			var next: AudioStreamPlayer = _players[wanted]
			if wanted in ONCE:
				next.volume_linear = db_to_linear(TRACKS[wanted][1])
				next.play()
			elif not next.playing:
				next.play()
	for id: StringName in _players:
		var player: AudioStreamPlayer = _players[id]
		var target := db_to_linear(TRACKS[id][1]) if id == playing else 0.0
		player.volume_linear = move_toward(player.volume_linear, target, db_to_linear(TRACKS[id][1]) * delta / FADE)
		if player.volume_linear <= 0.0 and player.playing and id != playing:
			player.stop()


func _wanted(delta: float) -> StringName:
	var activity := Activity.of(Player.mine.peer) if Player.mine else null
	var phase := activity.phase if activity else &""
	if phase == &"results" and _phase != &"results":
		_asked = &""
		var won := false
		if activity.has_method("won"):
			won = activity.won(Player.mine.peer)
		elif activity is PortMatch:
			var team: int = activity.team_of(Player.mine.peer)
			won = activity.scores[team] > activity.scores[1 - team]
		elif activity.has_method("alive"):
			won = Player.mine.peer in activity.alive()
		_phase = phase
		return &"win" if won else &"lose"
	_phase = phase
	if playing in ONCE and _players[playing].playing:
		return playing
	if _asked in ONCE:
		var asked := _asked
		_asked = &""
		return asked
	if _asked != &"":
		return _asked
	if phase == &"running":
		return &"fight" if activity is PortMatch else (&"hunt" if activity.has_method("alive") else &"")
	if Player.mine == null or _haunted(Player.mine.global_position):
		return &""
	_island -= delta
	if _island <= -VISIT:
		_island = randf_range(QUIET.x, QUIET.y)
	return &"island" if _island <= 0.0 else &""


## The haunted woods keep their own sounds only.
func _haunted(at: Vector3) -> bool:
	for spot: Array in Places.layout.forests.haunted:
		if Vector2(at.x - spot[0], at.z - spot[1]).length() < spot[2]:
			return true
	return false
