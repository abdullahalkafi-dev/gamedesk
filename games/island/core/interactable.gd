class_name Interactable
extends Area3D
## Anything a player can use with F: a door, a seat, a clue. Add a CollisionShape3D child and set `prompt`.
## With `states` above 0 it also has a shared state (a door: 0 closed, 1 open) that every player sees,
## including players who join later. The host decides, so two players cannot use it at the same moment.

signal used(peer: int)
signal state_changed(state: int, instant: bool)

@export var prompt := "Use"
@export var states := 0
@export var enabled := true

const LAG_REACH := 2.0                 # metres a friend may have moved before the host hears them

var offered: bool = true               # false hides it from the own player only; friends can still use it
var state := 0


func _ready() -> void:
	collision_layer = Layers.INTERACT
	collision_mask = 0
	monitoring = false
	add_to_group("shared_state")
	Net.closed.connect(_forget)


## Called on the player's own PC when they press F.
func use() -> void:
	if enabled and offered:
		_ask.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _ask() -> void:
	if not multiplayer.is_server() or not enabled:
		return
	var peer := multiplayer.get_remote_sender_id()
	var player: Player = Player.all.get(peer)
	if not Net.people.has(peer) or not is_instance_valid(player) or player.health <= 0:
		return
	if (player.global_position + Vector3.UP).distance_to(global_position) > Player.REACH + LAG_REACH:
		return
	if states > 0:
		_set_state.rpc((state + 1) % states, false)
	_was_used.rpc(peer)


## Host only: sets the state for everyone, for example when a match resets.
func set_shared_state(value: int, instant := false) -> void:
	_set_state.rpc(value, instant)


## Host only: tells a player who just joined.
func send_state_to(peer: int) -> void:
	if state != 0:
		_set_state.rpc_id(peer, state, true)


## After leaving a game everything is as new, for the next one.
func _forget(_reason: String) -> void:
	if state != 0:
		_set_state(0, true)


@rpc("authority", "call_local", "reliable")
func _was_used(peer: int) -> void:
	used.emit(peer)


@rpc("authority", "call_local", "reliable")
func _set_state(value: int, instant: bool) -> void:
	state = value
	state_changed.emit(value, instant)
