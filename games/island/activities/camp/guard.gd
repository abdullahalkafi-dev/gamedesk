class_name Guard
extends Bot
## A guard of the camp. It walks its round, grows suspicious, searches, fights and runs to the alarm.
## The host thinks for it; everybody sees the mark over its head.

enum Mood { CALM, SUSPICIOUS, SEARCHING, FIGHTING }

const Senses := preload("res://activities/camp/camp_senses.gd")
const SUSPECT := 0.3                 # awareness at which it goes to look
const FADE := 0.22                   # awareness lost a second
const LOOK_TIME := 5.0               # seconds it looks around a suspicious place
const GIVE_UP := 25.0                # seconds it tries to get there
const CALL_MOST := 30.0              # after this it calls the alarm by radio
const SEARCH_TIME := 22.0
const SEARCH_RADIUS := 11.0
const CALM_PACE := 0.34              # share of the running speed
const CAUTIOUS_PACE := 0.52
const FIXED_HEIGHT := 2.5            # guards on towers and roofs never leave them
const CALL_REACH := 2.2
const MARKS := {Mood.CALM: "", Mood.SUSPICIOUS: "?", Mood.SEARCHING: "??", Mood.FIGHTING: "!"}
const MARK_COLORS := {Mood.CALM: Color.WHITE, Mood.SUSPICIOUS: Color(1.0, 0.88, 0.2), Mood.SEARCHING: Color(1.0, 0.56, 0.1),
	Mood.FIGHTING: Color(1.0, 0.18, 0.12)}
const GUARD_GUNS: Array[StringName] = [&"akm", &"m416", &"aug", &"akm", &"shotgun", &"m416"]

var mood := Mood.CALM
var route: Array = []                # markers it walks between; empty for a guard at a post
var post := Vector3.ZERO
var post_yaw := 0.0
var aware := {}                      # number of a raider -> 0..1
var goal := Vector3.INF              # the place it wants to check
var caller := false                  # it is running to the alarm
var call_point := Vector3.ZERO
var duty := Vector3.INF              # something broken it goes to repair

var _leg := 0
var _mood_time := 0.0
var _sweep := randf() * TAU
var _looked := 0.0
var _calling := 0.0
var _mark: Label3D


func _ready() -> void:
	super._ready()
	_mark = Label3D.new()
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.font_size = 96
	_mark.outline_size = 24
	_mark.pixel_size = 0.0045
	_mark.position.y = 2.25
	_mark.visibility_range_end = 70.0
	add_child(_mark)
	set_mood(mood)


func _gun_id() -> StringName:
	return GUARD_GUNS[absi(peer) % GUARD_GUNS.size()]


## Called on every PC.
func set_mood(value: Mood) -> void:
	if value != mood and health > 0:
		var line: StringName = [&"guard_clear" if mood == Mood.SEARCHING else &"guard_calm", &"guard_suspicious", &"guard_search", &"guard_alarm"][value]
		_say(self, line)
	mood = value
	if _mark:
		_mark.text = MARKS[value]
		_mark.modulate = MARK_COLORS[value]


func show_health(value: int, by: int, part: StringName) -> void:
	super.show_health(value, by, part)
	if value <= 0:
		_say(self, &"guard_down")
		set_mood(Mood.CALM)
		aware.clear()


## The voice of a guard: `id` names what it has to say.
static func _say(_guard: Node3D, _id: StringName) -> void:
	pass


## Host only: puts it on its round or at its post.
func station(at: Transform3D, round_: Array) -> void:
	route = round_
	_leg = randi() % maxi(route.size(), 1)
	if not route.is_empty():
		at.origin = (route[_leg] as Marker3D).global_position
	post = at.origin
	post_yaw = at.basis.get_euler().y
	place(at)
	aware.clear()
	goal = Vector3.INF
	caller = false
	duty = Vector3.INF
	_become(Mood.CALM)


func is_fixed() -> bool:
	return route.is_empty() and post.y - match_.global_position.y > FIXED_HEIGHT


func hurt(damage: int, by: int, part: StringName) -> void:
	var was := health
	super.hurt(damage, by, part)
	var attacker := Activity.person_of(by)
	if health > 0 and health < was and attacker:
		aware[by] = maxf(aware.get(by, 0.0), 0.9)
		alert(attacker.global_position)


## A loud sound, or a friend's shout: it starts to search there.
func alert(at: Vector3) -> void:
	if mood == Mood.FIGHTING or health <= 0:
		return
	goal = at
	_become(Mood.SEARCHING)


## A quiet sound: it walks there and looks.
func hear_noise(at: Vector3) -> void:
	if mood > Mood.SUSPICIOUS or health <= 0:
		return
	goal = at
	_become(Mood.SUSPICIOUS)


## Bot shots are passed to everybody through the match instead.
func hear(_at: Vector3) -> void:
	pass


func _become(value: Mood) -> void:
	_mood_time = 0.0
	_looked = 0.0
	if value != mood:
		match_.show_mood(peer, value)


func _look_for_enemies() -> void:
	var best: Node3D = null
	var best_distance := INF
	var forward := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	for id: int in match_.members:
		var other := Activity.person_of(id)
		var level_now: float = aware.get(id, 0.0)
		var rate := 0.0
		if other and other.health > 0 and match_.allows_hit(peer, id):
			var way := other.global_position - global_position
			var distance := way.length()
			var flat := Vector3(way.x, 0, way.z).normalized()
			rate = match_.notice_rate(self, id, distance, forward.dot(flat))
			if rate > 0.0 and not _sees(other):
				rate = 0.0
		if rate > 0.0:
			level_now = minf(level_now + rate * Senses.NOTICE[level] * THINK_EVERY, 1.0)
			# a sure guard keeps the person in view without doubting again
			if level_now >= 1.0 and global_position.distance_to(other.global_position) < best_distance:
				best = other
				best_distance = global_position.distance_to(other.global_position)
			elif level_now >= SUSPECT and mood <= Mood.SUSPICIOUS:
				goal = other.global_position
				_become(Mood.SUSPICIOUS)
		else:
			level_now = maxf(level_now - FADE * THINK_EVERY, 0.0)
		if level_now > 0.0:
			aware[id] = level_now
		else:
			aware.erase(id)
	if best != _target:
		_seen_for = 0.0
		_miss = Vector2.from_angle(randf() * TAU) * randf_range(0.6, 1.0)
	if best:
		goal = best.global_position
		_become(Mood.FIGHTING)
		match_.guard_sees(self, best)
	elif _target and mood == Mood.FIGHTING:
		_become(Mood.SEARCHING)
	_target = best


func _choose_way() -> void:
	_mood_time += THINK_EVERY
	if caller:
		_calling += THINK_EVERY
		_agent.target_position = call_point
		if global_position.distance_to(call_point) < CALL_REACH or _calling > CALL_MOST:
			_calling = 0.0
			match_.raise_alarm(self)
		return
	_calling = 0.0
	match mood:
		Mood.FIGHTING:
			var range_ := 12.0 if gun.sound_set == &"shotgun" else 38.0
			_agent.target_position = goal if _target and global_position.distance_to(goal) > range_ else global_position
		Mood.SUSPICIOUS:
			_agent.target_position = goal
			if _arrived():
				_looked += THINK_EVERY
			if _looked > LOOK_TIME or _mood_time > GIVE_UP:
				_become(Mood.CALM)
		Mood.SEARCHING:
			if _arrived() or _stuck > 1.5:
				_stuck = 0.0
				goal += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * SEARCH_RADIUS
			_agent.target_position = goal
			if _mood_time > SEARCH_TIME and not match_.alarmed():
				_become(Mood.CALM)
		Mood.CALM:
			_calm_way()


func _calm_way() -> void:
	if duty != Vector3.INF:
		_agent.target_position = duty
		match_.work_on(self)
	elif route.is_empty():
		_agent.target_position = post
	else:
		if global_position.distance_to((route[_leg] as Marker3D).global_position) < 1.8 or _stuck > 1.5:
			_stuck = 0.0
			_leg = (_leg + 1) % route.size()
		_agent.target_position = (route[_leg] as Marker3D).global_position


func _arrived() -> bool:
	return is_fixed() or _agent.is_navigation_finished() or global_position.distance_to(goal) < 1.8


func _walk(delta: float) -> Vector3:
	var wish := super._walk(delta)
	if is_fixed():
		wish = Vector3.ZERO
	elif caller:
		var way := _agent.get_next_path_position() - global_position
		wish = Vector3(way.x, 0, way.z).normalized() * RUN
	if wish.length() < 0.2:
		_stuck = 0.0
		if not _target:
			_turn_about(delta)
	if caller:
		return wish
	match mood:
		Mood.CALM:
			return wish * CALM_PACE
		Mood.SUSPICIOUS:
			return wish * CAUTIOUS_PACE
	return wish


## Standing still it looks around: at the thing it suspects, or left and right from its post.
func _turn_about(delta: float) -> void:
	_sweep += delta
	var wanted := post_yaw + sin(_sweep * 0.5) * 1.0
	if mood != Mood.CALM and goal != Vector3.INF:
		var to := goal - global_position
		var near := Vector2(to.x, to.z).length() < 2.5
		wanted = yaw + delta * 1.8 if near else atan2(-to.x, -to.z) + sin(_sweep * 1.3) * 0.5
	elif not route.is_empty():
		return
	yaw = lerp_angle(yaw, wanted, 1.0 - exp(-TURN * 0.5 * delta))
