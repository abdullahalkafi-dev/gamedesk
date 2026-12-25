class_name Activity
extends Node3D
## Base of everything friends can join: a match, a race, the horror night, a hunt.
## The host runs the rules. `members` is the same on every PC.

signal members_changed
signal phase_changed(phase: StringName)

const HEAL_AFTER := 5.0                # quiet seconds before health comes back
const HEAL_STEP := 5
const HEAL_RATE := 14.0                # health a second
const CLOCK_EVERY := 5.0
const CLOCK_GRACE := 0.3

static var all: Array[Activity] = []

@export var title := ""
@export var most_members := 8
@export var allows_flying := false      # whether members may use a helicopter while it runs

var can_quit := false                  # whether a member may give up from the pause menu

var members := {}                      # peer id -> shared details, such as {"team": 0, "score": 0}
var phase := &"open"                   # open, countdown, running, results

var _hurt := {}                        # host: number -> [quiet seconds, health then, healing saved up]


func _enter_tree() -> void:
	all.append(self)
	add_to_group("shared_state")
	var clock := Timer.new()
	clock.wait_time = CLOCK_EVERY
	clock.autostart = true
	clock.timeout.connect(_send_clock)
	add_child(clock)


func _exit_tree() -> void:
	all.erase(self)


static func of(peer: int) -> Activity:
	for a in all:
		if a.members.has(peer):
			return a
	return null


## Players can hurt each other only inside the same activity, and only if its rules say so.
static func may_hurt(by: int, victim: int) -> bool:
	var a := of(victim)
	return a != null and a.members.has(by) and a.allows_hit(by, victim)


## Rules of the activity. Replace these.
func allows_hit(_by: int, _victim: int) -> bool:
	return false


## Whether this PC's player may know where another one is: on the map, on the compass, by the name over the head.
static func knows_place(peer: int) -> bool:
	var a := of(peer)
	return a == null or Player.mine == null or a.shows_place(peer, Player.mine.peer)


func shows_place(_peer: int, _to: int) -> bool:
	return true


## Runs on every PC when a member dies. `by` is 0 when nobody did it.
func on_death(_victim: int, _by: int, _part: StringName) -> void:
	pass


## Where a player or bot stands.
static func position_of(id: int) -> Vector3:
	var person := person_of(id)
	return person.global_position if person else Net.last_positions.get(id, Vector3.ZERO)


## Players have positive numbers, bots negative ones.
static func person_of(id: int) -> Node3D:
	return Player.all.get(id) if id > 0 else Bot.all.get(id)


## Host only: health comes back after some quiet seconds.
func heal(player: Player, delta: float) -> void:
	if player == null or player.health <= 0 or player.health >= Player.FULL_HEALTH:
		return
	var record: Array = _hurt.get_or_add(player.peer, [0.0, player.health, 0.0])
	if player.health < record[1]:
		record[0] = 0.0
	record[1] = player.health
	record[0] += delta
	if record[0] > HEAL_AFTER:
		record[2] += delta * HEAL_RATE
		if record[2] >= HEAL_STEP:
			record[2] = 0.0
			record[1] = mini(player.health + HEAL_STEP, Player.FULL_HEALTH)
			player.set_health(record[1])


func details_for(_peer: int) -> Dictionary:
	return {}


func ask_join() -> void:
	_join.rpc_id(1)


func ask_leave() -> void:
	_leave.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _join() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not Net.people.has(peer) or not Player.all.has(peer):
		return
	if not _base_join_open() or of(peer) != null or members.size() >= most_members:
		return
	if Player.all[peer].health <= 0:
		return
	members[peer] = details_for(peer)
	share()


func _base_join_open() -> bool:
	if self is Race:
		return phase == &"open" or phase == &"countdown" and not (self as Race).data.grid
	if self is Football:
		return phase in [&"open", &"running"]
	return self is Fishing and phase == &"open"


@rpc("any_peer", "call_local", "reliable")
func _leave() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and Net.people.has(peer) and Player.all.has(peer) and members.has(peer) \
			and (can_quit or self is Fishing or self is Football or self is Race):
		quit_member(peer)


## Host only: takes one member out. Activities that hand out things take them back here.
func quit_member(peer: int) -> void:
	if self is MiniGame:
		(self as MiniGame).drop(peer)
		return
	members.erase(peer)
	share()


## The games keep their own clocks; this timer also works when they override _process.
func _remaining_time() -> float:
	if "left" in self:
		return get("left")
	if "state" in self:
		return get("state").get("left", -1.0)
	if "data" in self:
		return get("data").get("left", -1.0)
	return -1.0


func _send_clock() -> void:
	if multiplayer.is_server() and phase == &"running" and not multiplayer.get_peers().is_empty():
		var seconds := _remaining_time()
		if seconds >= 0.0:
			_sync_clock.rpc(seconds)


@rpc("authority", "call_remote", "unreliable_ordered")
func _sync_clock(seconds: float) -> void:
	if phase != &"running" or absf(_remaining_time() - seconds) < CLOCK_GRACE:
		return
	if "left" in self:
		set("left", seconds)
	elif "state" in self:
		get("state").left = seconds
	elif "data" in self:
		get("data").left = seconds


## Host only: a short message for one friend.
func tell(peer: int, text: String) -> void:
	if peer == multiplayer.get_unique_id():
		Hud.say(text)
	elif peer in multiplayer.get_peers():
		_told.rpc_id(peer, text)


@rpc("authority", "call_remote", "reliable")
func _told(text: String) -> void:
	Hud.say(text)


## Host only: sends members and phase to everybody after a change.
func share() -> void:
	_share.rpc(members, phase)


func send_state_to(peer: int) -> void:
	_share.rpc_id(peer, members, phase)


@rpc("authority", "call_local", "reliable")
func _share(members_: Dictionary, phase_: StringName) -> void:
	members = members_
	members_changed.emit()
	if phase != phase_:
		phase = phase_
		phase_changed.emit(phase)
