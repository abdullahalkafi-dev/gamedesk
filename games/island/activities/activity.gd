class_name Activity
extends Node3D
## Base of everything friends can join: a match, a race, the horror night, a hunt.
## The host runs the rules. `members` is the same on every PC.

signal members_changed
signal phase_changed(phase: StringName)

static var all: Array[Activity] = []

@export var title := ""
@export var most_members := 8

var members := {}                      # peer id -> shared details, such as {"team": 0, "score": 0}
var phase := &"open"                   # open, countdown, running, results


func _enter_tree() -> void:
	all.append(self)
	add_to_group("shared_state")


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


## Runs on every PC when a member dies. `by` is 0 when nobody did it.
func on_death(_victim: int, _by: int, _part: StringName) -> void:
	pass


## Where a player or bot stands.
static func position_of(id: int) -> Vector3:
	var person := person_of(id)
	return person.global_position if person else Vector3.ZERO


## Players have positive numbers, bots negative ones.
static func person_of(id: int) -> Node3D:
	return Player.all.get(id) if id > 0 else Bot.all.get(id)


func details_for(_peer: int) -> Dictionary:
	return {}


func ask_join() -> void:
	_join.rpc_id(1)


func ask_leave() -> void:
	_leave.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _join() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if of(peer) == null and members.size() < most_members:
		members[peer] = details_for(peer)
		share()


@rpc("any_peer", "call_local", "reliable")
func _leave() -> void:
	if members.erase(multiplayer.get_remote_sender_id()):
		share()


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
