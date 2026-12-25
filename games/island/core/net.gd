extends Node
## Connects friends. One PC hosts (a player, or a server without a screen) and the others join by address.
## `people` is the same on every PC: peer id -> {"name", "look"}. The island adds one Player for each entry.

signal people_changed
signal joined
signal closed(reason: String)

const PORT := 24545
const MOST_PEOPLE := 8
var direct_for := 4.0                  # seconds for the fast way, then the same address is tried over TCP
const LOST_AFTER := Vector2i(10000, 20000)  # milliseconds without an answer, at the least and at the most; a slow PC may stop for some seconds
const NO_ANSWER := "No answer. Check the address, that your friend is hosting with the same version of the game, and that there is a free place (8 at most). Over the internet your friend's router must let the game in."

var people := {}
var last_positions := {}                # positions of people who left this session
var me := {"name": "Player", "look": {}}
var port := PORT                       # where to host and to join
var router := Router.new()
var over_tcp := false                  # this PC reached the host only through the tunnel
var _tunnel: Tunnel
var _tries := 0


func _ready() -> void:
	router.name = "Router"
	add_child(router)
	multiplayer.peer_connected.connect(_watch)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(func() -> void: _register.rpc_id(1, me))
	multiplayer.connection_failed.connect(func() -> void: leave(NO_ANSWER))
	multiplayer.server_disconnected.connect(func() -> void: leave("The connection to the host is gone. The host left, or one of you lost the internet."))


func online() -> bool:
	return not people.is_empty()


func is_host() -> bool:
	return multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id()


## Starts a game that friends can join. `dedicated` is for a server without its own player.
func host(dedicated := false) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, MOST_PEOPLE - (0 if dedicated else 1))
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	_open_tunnel().serve(port)             # a taken TCP port only means that nobody can come that way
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
	var parts := address.strip_edges().split(":")
	var there := int(parts[1]) if parts.size() > 1 else port
	over_tcp = false
	var error := _connect(parts[0], there)
	if error == OK:
		_try_tcp(parts[0], there)
	return error


func _connect(address: String, there: int) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, there)
	if error == OK:
		multiplayer.multiplayer_peer = peer
	return error


## Some homes get no UDP answer from a server although everything else works.
func _try_tcp(address: String, there: int) -> void:
	_tries += 1
	var this := _tries
	var direct := multiplayer.multiplayer_peer
	await get_tree().create_timer(direct_for, true, false, true).timeout
	if this != _tries or multiplayer.multiplayer_peer != direct or direct.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTING:
		return
	if _open_tunnel().connect_to(address, there) == OK:
		over_tcp = true
		_connect("127.0.0.1", _tunnel.port)
		direct.close()


func _open_tunnel() -> Tunnel:
	_close_tunnel()
	_tunnel = Tunnel.new()
	return _tunnel


func _close_tunnel() -> void:
	if _tunnel:
		_tunnel.close()
		_tunnel = null


func _exit_tree() -> void:
	_close_tunnel()


func leave(reason := "") -> void:
	router.close()
	_tries += 1
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	_close_tunnel()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	people = {}
	people_changed.emit()
	closed.emit(reason)
	last_positions.clear()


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
	last_positions.erase(id)
	people[id] = {"name": String(info.get("name", "Player")).left(20), "look": info.get("look", {})}
	_set_people.rpc(people, id if is_new else 0)
	# Only now the newcomer has a node for every player, so the states can arrive.
	if is_new and id != 1:
		get_tree().call_group("shared_state", "send_state_to", id)


@rpc("authority", "call_local", "reliable")
func _set_people(all: Dictionary, newcomer: int) -> void:
	people = all
	people_changed.emit()
	if newcomer == my_id():
		joined.emit()


## A friend whose connection is gone should not stand or drive around for long.
func _watch(id: int) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer and (is_host() or id == 1):
		peer.get_peer(id).set_timeout(0, LOST_AFTER.x, LOST_AFTER.y)


func _on_peer_left(id: int) -> void:
	if is_host() and people.erase(id):
		_set_people.rpc(people, 0)
