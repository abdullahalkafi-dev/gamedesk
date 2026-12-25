class_name IslandHunt
extends Activity
## Everybody against everybody on the whole island. It starts when 70 % of the friends vote for it.
## All begin with a pistol; better guns lie on the roads.
## The dead become fast ghosts who look for hiders; at a light on the map they can come back to life.
## The host runs the vote, the clock, the safe circle and the points.

const SHARE := 0.7                     # part of the friends who must say yes
const VOTE_TIME := 30.0
const HIDE := 60.0
const LENGTH := 840.0
const RESULTS := 20.0
const LIVES := 2                       # times a player may come back
const WAIT := 45.0                     # seconds as a ghost before that
const NO_RETURN := 180.0               # nobody comes back when only this much time is left
const DOWN := 3.0                      # seconds between death and ghost
const SAFE := 4.0
const FIRST_RADIUS := 1100.0
const LAST_RADIUS := 60.0
const SHRINK_FROM := 150.0             # seconds after the start
const SHRINK_TO := 720.0
const OUTSIDE_DAMAGE := 6              # every 2 seconds
const DRUM_EVERY := 60.0
const DRUM_SIZE := 90.0                # radius of the rough place on the map
const DRUM_SHOWN := 15.0
const SPOT_RANGE := 130.0
const SPOT_WAIT := 8.0
const SPOT_SHOWN := 10.0
const SPOT_HELP := 15.0                # seconds a good ghost waits less
const REACH := 5.0                     # metres around a light
const FIRST_GUN := &"deagle"
const POINTS := {"kill": 100, "spot": 20, "minute": 10}
const CENTRES: Array[String] = ["bazaar", "japan", "bangla", "pagoda"]
## Open places, on or beside a road, where ghosts come back: x and z.
const LIGHTS: Array[Vector2] = [Vector2(-88, 25), Vector2(-405, -570), Vector2(290, -335), Vector2(655, 655),
	Vector2(-430, -20), Vector2(-172, 508), Vector2(455, 300), Vector2(560, -165), Vector2(-318, -170)]

static var current: IslandHunt

var least := 2                         # friends needed; a test may play alone
var left := 0.0
var centre := Vector2.ZERO
var clues: Array[Dictionary] = []      # {"at": Vector2, "size": metres, "left": seconds}
var vote := {}                         # {"by", "yes": [], "no": [], "of", "need", "left"}
var caches := GunCaches.new()

var _timers := {}                      # host: number -> {"down", "safe", "spot"}
var _drum := DRUM_EVERY
var _hurt_wait := 2.0
var _spot_wait := 0.0                  # own ghost
var _wall: MeshInstance3D
var _lights: Array[Node3D] = []
var _sound: AudioStreamPlayer
var _out := {}                         # host: peer -> true once somebody has given up
var _armed := false                    # whether this PC's guns are the hunt's
var _warned := {}                      # host: which news have been told


func _enter_tree() -> void:
	super._enter_tree()
	current = self


func _ready() -> void:
	title = "Island Hunt"
	can_quit = true
	caches.name = "Guns"
	add_child(caches)
	caches.taken.connect(_on_gun)
	members_changed.connect(_dress)
	phase_changed.connect(_on_phase)
	multiplayer.peer_disconnected.connect(_on_left)
	Net.closed.connect(func(_reason: String) -> void: _forget_all())
	_sound = AudioStreamPlayer.new()
	_sound.bus = &"Effects"
	add_child(_sound)
	_wall = MeshInstance3D.new()
	_wall.mesh = load("res://activities/hunt/wall.tres")
	_wall.visible = false
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wall)
	for at in LIGHTS:
		var light := MeshInstance3D.new()
		light.mesh = load("res://activities/hunt/light.tres")
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.visible = false
		light.position = Vector3(at.x, Terrain.current.height_at(at.x, at.y), at.y)
		add_child(light)
		_lights.append(light)
	var hud := HuntHud.new()
	hud.hunt = self
	add_child(hud)


# ---------------------------------------------------------------- voting
func propose() -> void:
	_ask_vote.rpc_id(1)


func answer(yes: bool) -> void:
	if not vote.is_empty():
		_ask_answer.rpc_id(1, yes)


@rpc("any_peer", "call_local", "reliable")
func _ask_vote() -> void:
	if multiplayer.is_server():
		open_vote(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_local", "reliable")
func _ask_answer(yes: bool) -> void:
	if multiplayer.is_server():
		count(multiplayer.get_remote_sender_id(), yes)


## Friends who are not busy in another activity.
func voters() -> Array:
	return Player.all.keys().filter(func(id: int) -> bool: return Activity.of(id) == null)


## Host only.
func open_vote(by: int) -> void:
	if phase != &"open" or not vote.is_empty() or not Player.all.has(by):
		return
	var free := voters()
	if not by in free:
		tell(by, "Leave what you are in first, then ask for a hunt.")
		return
	if free.size() < least:
		_say.rpc("An Island Hunt needs %d free friends." % least)
		return
	vote = {"by": Net.people.get(by, {}).get("name", ""), "yes": [], "no": [], "of": free.size(), "need": ceili(free.size() * SHARE - 0.001), "left": VOTE_TIME}
	_sound_all(&"horn")
	count(by, true)


## Host only.
func count(peer: int, yes: bool) -> void:
	if vote.is_empty() or not peer in voters():
		return
	vote.yes.erase(peer)
	vote.no.erase(peer)
	vote["yes" if yes else "no"].append(peer)
	_tally()


## Host only: who may vote can change while a vote is open, so it is counted again each time.
func _tally() -> void:
	var free := voters()
	vote.yes = vote.yes.filter(func(id: int) -> bool: return id in free)
	vote.no = vote.no.filter(func(id: int) -> bool: return id in free)
	vote.of = free.size()
	vote.need = ceili(free.size() * SHARE - 0.001)
	if free.size() < least or vote.no.size() > vote.of - vote.need:
		vote = {}
		_say.rpc("The vote for an Island Hunt did not pass.")
	elif vote.yes.size() >= vote.need:
		vote = {}
		_begin()
	_show_vote.rpc(vote)


@rpc("authority", "call_local", "reliable")
func _show_vote(vote_: Dictionary) -> void:
	vote = vote_


@rpc("authority", "call_local", "reliable")
func _say(text: String) -> void:
	Hud.say(text)


# ---------------------------------------------------------------- phases
func _begin() -> void:
	var place := Places.position_of(CENTRES.pick_random())
	centre = Vector2(place.x, place.z)
	_timers.clear()
	_warned.clear()
	_out.clear()
	for id: int in voters():
		members[id] = _fresh(id, &"alive", LIVES)
	var spots := GunCaches.pick(centre, members.size())
	var ids := Gun.IDS.filter(func(id: StringName) -> bool: return id != FIRST_GUN)
	ids.shuffle()
	_laid.rpc(spots, range(spots.size()).map(func(i: int) -> StringName: return ids[i % ids.size()]), [])
	share()
	_go(&"countdown", HIDE)


func _fresh(id: int, state: StringName, lives: int) -> Dictionary:
	return {"name": Net.people.get(id, {}).get("name", "Player"), "state": state, "lives": lives, "wait": WAIT, "kills": 0, "spots": 0, "lived": 0.0, "guns": [FIRST_GUN]}


func _go(to: StringName, seconds: float) -> void:
	_phase.rpc(to, seconds, centre)


@rpc("authority", "call_local", "reliable")
func _phase(to: StringName, seconds: float, centre_: Vector2) -> void:
	left = seconds
	centre = centre_
	phase = to
	phase_changed.emit(to)


func send_state_to(peer: int) -> void:
	super.send_state_to(peer)
	if not caches.spots.is_empty():
		_laid.rpc_id(peer, caches.spots, caches.guns, caches.gone)
	_phase.rpc_id(peer, phase, left, centre)
	_show_vote.rpc_id(peer, vote)


func _on_phase(to: StringName) -> void:
	_dress()
	clues.clear()
	_drum = DRUM_EVERY
	if to == &"running" and Player.mine and Player.mine.arms.drawn:
		Player.mine.arms.refill()
	if to in [&"results", &"open"]:
		caches.clear()
	if to != &"open":
		_play(&"horn")
	if to == &"open" and multiplayer.is_server():
		for id: int in members:
			if Player.all.has(id):
				Player.all[id].set_health(Player.FULL_HEALTH)
		members.clear()
		share()


func _forget_all() -> void:
	members = {}
	vote = {}
	phase = &"open"
	clues.clear()
	caches.clear()
	_out.clear()
	_timers.clear()
	_dress()


func _on_left(peer: int) -> void:
	if not multiplayer.is_server():
		return
	_take_out(peer)
	if not vote.is_empty():
		_tally.call_deferred()


## Host only: somebody gives up and is not taken back into this hunt.
func quit_member(peer: int) -> void:
	if not members.has(peer):
		return
	_out[peer] = true
	if Player.all.has(peer):
		Player.all[peer].set_health(Player.FULL_HEALTH)
	_say.rpc("%s left the hunt." % members[peer].name)
	_take_out(peer)


func _take_out(peer: int) -> void:
	if not members.erase(peer):
		return
	share()
	if phase in [&"countdown", &"running"] and members.size() < least:
		_say.rpc("Not enough friends are left, so the Island Hunt ends.")
		_finish()


@rpc("authority", "call_local", "reliable")
func _laid(spots: PackedVector3Array, guns: Array, gone: Array) -> void:
	caches.lay(spots, guns, gone)


@rpc("authority", "call_local", "reliable")
func _gun_gone(index: int) -> void:
	caches.take(index)


## Every PC hears of it; the host decides.
func _on_gun(index: int, peer: int) -> void:
	if not multiplayer.is_server() or state_of(peer) != &"alive" or index in caches.gone:
		return
	var gun: StringName = caches.guns[index]
	if gun in members[peer].guns:
		tell(peer, "You already carry that gun.")
		return
	members[peer].guns.append(gun)
	_gun_gone.rpc(index)
	share()


## Guns and ghosts follow the members list on every PC.
func _dress() -> void:
	for id: int in Player.all:
		Player.all[id].set_ghost(phase in [&"countdown", &"running"] and members.get(id, {}).get("state", &"") == &"ghost")
	var mine := Player.mine
	if mine:
		_arm(mine)
	_wall.visible = phase == &"running"
	for i in _lights.size():
		_lights[i].visible = mine != null and mine.ghost


## This PC's guns are the ones its player carries in the hunt, and none while hiding or dead.
func _arm(mine: Player) -> void:
	if phase == &"running" and state_of(mine.peer) in [&"alive", &"down"]:
		var carried: Array = members[mine.peer].guns
		if _armed and mine.arms.drawn and mine.arms.loadout.size() == carried.size():
			return
		mine.arms.draw(false)
		mine.arms.loadout.assign(carried)
		mine.arms.draw(true)
		mine.arms.gun.select(carried.size() - 1)
		_armed = true
	elif _armed or members.has(mine.peer):
		mine.arms.draw(false)
		if _armed:
			mine.arms.loadout.clear()
		_armed = false


# ---------------------------------------------------------------- every frame
func state_of(id: int) -> StringName:
	return members.get(id, {}).get("state", &"")


func won(peer: int) -> bool:
	return peer in alive()


func alive() -> Array:
	return members.keys().filter(func(id: int) -> bool: return members[id].state == &"alive")


## The safe circle now.
func radius() -> float:
	var gone := LENGTH - left if phase == &"running" else 0.0
	return lerpf(FIRST_RADIUS, LAST_RADIUS, clampf((gone - SHRINK_FROM) / (SHRINK_TO - SHRINK_FROM), 0.0, 1.0))


## Lights that still stand inside the circle.
func lights() -> Array[Vector2]:
	return LIGHTS.filter(func(at: Vector2) -> bool: return at.distance_to(centre) < radius())


func can_return(id: int) -> bool:
	return phase == &"running" and left > NO_RETURN and members[id].lives > 0 and not lights().is_empty()


func points(id: int) -> int:
	var m: Dictionary = members[id]
	return m.kills * POINTS.kill + m.spots * POINTS.spot + int(m.lived / 60.0) * POINTS.minute


func _process(delta: float) -> void:
	if not vote.is_empty():
		vote.left = maxf(vote.left - delta, 0.0)
		if multiplayer.is_server():
			if vote.left <= 0.0:
				vote = {}
				_show_vote.rpc(vote)
				_say.rpc("The vote for an Island Hunt did not pass.")
			elif voters().size() != vote.of:
				_tally()
	if phase == &"open":
		return
	left = maxf(left - delta, 0.0)
	_spot_wait -= delta
	for i in range(clues.size() - 1, -1, -1):
		clues[i].left -= delta
		if clues[i].left <= 0.0:
			clues.remove_at(i)
	for id: int in members:
		if members[id].state == &"ghost":
			members[id].wait = maxf(members[id].wait - delta, 0.0)
	if _wall.visible:
		_wall.global_position = Vector3(centre.x, 0, centre.y)
		_wall.scale = Vector3(radius(), 1, radius())
	if multiplayer.is_server():
		_host(delta)


func _host(delta: float) -> void:
	if members.is_empty():
		_go(&"open", 0.0)
		return
	if phase in [&"countdown", &"running"]:
		_let_newcomers_in()
	if phase == &"running":
		_run(delta)
	if left > 0.0:
		return
	match phase:
		&"countdown": _go(&"running", LENGTH)
		&"running": _finish()
		&"results": _go(&"open", 0.0)


## Who comes late, or leaves another activity, starts as a ghost.
func _let_newcomers_in() -> void:
	var added := false
	for id: int in voters():
		if _out.has(id):
			continue
		members[id] = _fresh(id, &"alive" if phase == &"countdown" else &"ghost", 1)
		added = true
	if added:
		share()


func _run(delta: float) -> void:
	for id: int in members:
		if not _timers.has(id):
			_timers[id] = {"down": 0.0, "safe": 0.0, "spot": 0.0}
		var timer: Dictionary = _timers[id]
		timer.safe -= delta
		timer.spot -= delta
		if members[id].state == &"alive":
			members[id].lived += delta
			heal(Player.all.get(id), delta)
		elif members[id].state == &"down":
			timer.down -= delta
			if timer.down <= 0.0:
				members[id].state = &"ghost"
				members[id].wait = WAIT
				if Player.all.has(id):
					Player.all[id].set_health(Player.FULL_HEALTH)
				share.call_deferred()
	_hurt_wait -= delta
	if _hurt_wait <= 0.0:
		_hurt_wait = 2.0
		for id: int in alive():
			var player: Player = Player.all.get(id)
			if player and _flat(player.global_position).distance_to(centre) > radius():
				player.set_health(maxi(player.health - OUTSIDE_DAMAGE, 0))
	_drum -= delta
	if _drum <= 0.0:
		_drum = DRUM_EVERY
		var places := PackedVector2Array()
		for id: int in alive():
			places.append(_flat(Activity.position_of(id)) + Vector2.from_angle(randf() * TAU) * randf() * DRUM_SIZE * 0.7)
		_beat.rpc(places)
	if not _warned.has("mist") and LENGTH - left >= SHRINK_FROM:
		_warned.mist = true
		_say.rpc("The mist is closing in. The safe circle is on the map.")
	if not _warned.has("two") and members.size() > 2 and alive().size() == 2:
		_warned.two = true
		_say.rpc("Only two are left alive!")
	var hopeful := members.keys().any(func(id: int) -> bool: return members[id].state != &"alive" and can_return(id))
	if alive().size() <= 1 and members.size() >= least and not hopeful:
		_finish()


func _finish() -> void:
	share()
	_go(&"results", RESULTS)


@rpc("authority", "call_local", "reliable")
func _beat(places: PackedVector2Array) -> void:
	_play(&"drum")
	for at in places:
		clues.append({"at": at, "size": DRUM_SIZE, "left": DRUM_SHOWN})


# ---------------------------------------------------------------- ghosts
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("vote_yes"):
		answer(true)
	elif event.is_action_pressed("vote_no"):
		answer(false)
	var mine := Player.mine
	if mine == null or not mine.ghost or not Controls.active():
		return
	if event.is_action_pressed("use"):
		_ask_return.rpc_id(1)
	elif event.is_action_pressed("fire") and _spot_wait <= 0.0:
		_look_for_hider(mine)


func near_light(at: Vector3) -> bool:
	return lights().any(func(light: Vector2) -> bool: return light.distance_to(_flat(at)) < REACH)


@rpc("any_peer", "call_local", "reliable")
func _ask_return() -> void:
	if multiplayer.is_server():
		bring_back(multiplayer.get_remote_sender_id())


## Host only.
func bring_back(id: int) -> void:
	if state_of(id) != &"ghost" or not can_return(id) or members[id].wait > 0.0 or not near_light(Activity.position_of(id)):
		return
	members[id].state = &"alive"
	members[id].lives -= 1
	_timers[id].safe = SAFE
	Player.all[id].set_health(Player.FULL_HEALTH)
	share()
	_land.rpc(id)
	_say.rpc("%s is back from the dead." % members[id].name)


@rpc("authority", "call_local", "reliable")
func _land(id: int) -> void:
	var player: Player = Player.all.get(id)
	if player and player.is_mine():
		var at := player.global_position
		at.y = Terrain.current.height_at(at.x, at.z) + 0.1
		player.teleport(at)
		player.arms.refill()


func _look_for_hider(mine: Player) -> void:
	var eye := mine.view.camera.global_position
	var ask := PhysicsRayQueryParameters3D.create(eye, eye - mine.view.camera.global_basis.z * SPOT_RANGE, Layers.HIT | Layers.WORLD)
	ask.collide_with_areas = true
	var hit := mine.get_world_3d().direct_space_state.intersect_ray(ask)
	if hit and hit.collider is HitBoxes and hit.collider.person is Player:
		_spot_wait = SPOT_WAIT
		_ask_spot.rpc_id(1, hit.collider.person.peer)


@rpc("any_peer", "call_local", "reliable")
func _ask_spot(who: int) -> void:
	if multiplayer.is_server():
		spot(multiplayer.get_remote_sender_id(), who)


## Host only: a ghost shows a hider to everybody.
func spot(by: int, who: int) -> void:
	if phase != &"running" or state_of(by) != &"ghost" or state_of(who) != &"alive" or _timers[by].spot > 0.0:
		return
	if Activity.position_of(by).distance_to(Activity.position_of(who)) > SPOT_RANGE + 10.0 or not _in_sight(by, who):
		return
	_timers[by].spot = SPOT_WAIT
	members[by].spots += 1
	members[by].wait = maxf(members[by].wait - SPOT_HELP, 0.0)
	share()
	_spotted.rpc(_flat(Activity.position_of(who)))
	_say.rpc("The ghost of %s found %s near %s!" % [members[by].name, members[who].name, place_name(Activity.position_of(who))])


## Host only: no wall between the ghost's eyes and the hider's head or chest.
func _in_sight(by: int, who: int) -> bool:
	var eye := Activity.position_of(by) + Vector3.UP * 1.6
	return [1.6, 1.0].any(func(height: float) -> bool:
		var ask := PhysicsRayQueryParameters3D.create(eye, Activity.position_of(who) + Vector3.UP * height, Layers.WORLD)
		return get_world_3d().direct_space_state.intersect_ray(ask).is_empty())


@rpc("authority", "call_local", "reliable")
func _spotted(at: Vector2) -> void:
	_play(&"whisper")
	clues.append({"at": at, "size": 14.0, "left": SPOT_SHOWN})


static func place_name(at: Vector3) -> String:
	var best := ""
	var nearest := INF
	for id: String in Places.layout.zones:
		var away := at.distance_to(Places.position_of(id))
		if away < nearest:
			nearest = away
			best = id
	return "the " + String(IslandMapCanvas.PLACE_NAMES.get(best, best)).to_lower()


# ---------------------------------------------------------------- rules
func allows_hit(by: int, victim: int) -> bool:
	return phase == &"running" and by != victim and state_of(by) in [&"alive", &"down"] and state_of(victim) == &"alive" and _timers.get(victim, {}).get("safe", 0.0) <= 0.0


func shows_place(peer: int, to: int) -> bool:
	return phase == &"results" or peer == to or state_of(peer) == &"ghost" and state_of(to) == &"ghost"


func on_death(victim: int, by: int, _part: StringName) -> void:
	if not multiplayer.is_server() or state_of(victim) != &"alive":
		return
	members[victim].state = &"down"
	_timers.get_or_add(victim, {"down": 0.0, "safe": 0.0, "spot": 0.0}).down = DOWN
	if members.has(by) and by != victim:
		members[by].kills += 1
		_say.rpc("%s got %s." % [members[by].name, members[victim].name])
	else:
		_say.rpc("The mist took %s." % members[victim].name)
	share()


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _sound_all(id: StringName) -> void:
	_play_there.rpc(id)


@rpc("authority", "call_local", "reliable")
func _play_there(id: StringName) -> void:
	_play(id)


func _play(id: StringName) -> void:
	_sound.stream = load("res://audio/hunt/%s.wav" % id)
	_sound.play()
