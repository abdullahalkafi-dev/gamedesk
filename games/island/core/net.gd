extends Node
## Connects friends. One PC hosts (a player, or a server without a screen) and the others join by address.
## `people` is the same on every PC: peer id -> {"name", "look"}. The island adds one Player for each entry.

signal people_changed
signal joined
signal closed(reason: String)

const PORT := 24545
const MOST_PEOPLE := 8

var port := PORT   # where to host
var people := {}
var me := {"name": "Player", "look": {}}


func _ready() -> void:
	multiplayer.peer_connected.connect(_send_shared_states)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(func() -> void: _register.rpc_id(1, me))
	multiplayer.connection_failed.connect(func() -> void: leave("Could not connect."))
	multiplayer.server_disconnected.connect(func() -> void: leave("The host closed the game."))


func online() -> bool:
	return not people.is_empty()


func is_host() -> bool:
	return multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id()


## Starts a game that friends can join. `dedicated` is for a server without its own player.
func host(dedicated := false) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, MOST_PEOPLE)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	people = {} if dedicated else {1: me}
	people_changed.emit()
	joined.emit()
	return OK


## Plays alone; nobody can join.
func play_alone() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	people = {1: me}
	people_changed.emit()
	joined.emit()


func join(address: String) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address.get_slice(":", 0), int(address.get_slice(":", 1)) if ":" in address else PORT)
	if error == OK:
		multiplayer.multiplayer_peer = peer
	return error


func leave(reason := "") -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	people = {}
	people_changed.emit()
	closed.emit(reason)


## Changes the own name or look, for everybody.
func update_me(name_: String, look: Dictionary) -> void:
	me = {"name": name_.strip_edges().left(20), "look": look}
	if online():
		_register.rpc_id(1, me)


@rpc("any_peer", "call_local", "reliable")
func _register(info: Dictionary) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	var is_new := not people.has(id)
	people[id] = {"name": String(info.get("name", "Player")).left(20), "look": info.get("look", {})}
	_set_people.rpc(people, id if is_new else 0)


@rpc("authority", "call_local", "reliable")
func _set_people(all: Dictionary, newcomer: int) -> void:
	people = all
	people_changed.emit()
	if newcomer == my_id():
		joined.emit()


func _on_peer_left(id: int) -> void:
	if is_host() and people.erase(id):
		_set_people.rpc(people, 0)


func _send_shared_states(peer: int) -> void:
	if is_host():
		get_tree().call_group("shared_state", "send_state_to", peer)
