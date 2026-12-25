class_name IslandSocial
extends Node
## Shares the small pieces of information used by the HUD.

signal message(text: String)

const CHAT_LIMIT := 100
const PING_INTERVAL := 3.0

var markers: Dictionary = {}
var pings: Dictionary = {}
var _wait := 0.0


func _ready() -> void:
	Net.closed.connect(func(_reason: String) -> void:
		markers.clear()
		pings.clear())
	Net.people_changed.connect(_people_changed)


func _process(delta: float) -> void:
	if not Net.online():
		return
	_wait -= delta
	if _wait <= 0:
		_wait = PING_INTERVAL
		for peer: int in multiplayer.get_peers():
			_probe.rpc_id(peer, Time.get_ticks_msec())


func send_chat(text: String) -> void:
	var clean := text.strip_edges().left(CHAT_LIMIT)
	if clean.is_empty() or not Net.online():
		return
	_show_chat(Net.my_id(), clean)
	if not multiplayer.get_peers().is_empty():
		_chat.rpc(clean)


func _show_chat(peer: int, text: String) -> void:
	if Net.people.has(peer):
		message.emit("%s  ·  %s" % [Net.people[peer].name, text.strip_edges().left(CHAT_LIMIT)])


@rpc("any_peer", "call_remote", "reliable")
func _chat(text: String) -> void:
	_show_chat(multiplayer.get_remote_sender_id(), text)


func place_marker(position_: Vector2) -> void:
	markers[Net.my_id()] = position_
	if not multiplayer.get_peers().is_empty():
		_marker.rpc(position_)


@rpc("any_peer", "call_remote", "reliable")
func _marker(position_: Vector2) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if Net.people.has(peer) and position_.is_finite() and position_.abs().x <= Terrain.SIZE / 2 and position_.abs().y <= Terrain.SIZE / 2:
		markers[peer] = position_


func _people_changed() -> void:
	for peer: int in markers.keys():
		if not Net.people.has(peer):
			markers.erase(peer)
	for peer: int in pings.keys():
		if not Net.people.has(peer):
			pings.erase(peer)
	if markers.has(Net.my_id()) and not multiplayer.get_peers().is_empty():
		_marker.rpc(markers[Net.my_id()])


@rpc("any_peer", "call_remote", "unreliable")
func _probe(sent: int) -> void:
	_reply.rpc_id(multiplayer.get_remote_sender_id(), sent)


@rpc("any_peer", "call_remote", "unreliable")
func _reply(sent: int) -> void:
	pings[multiplayer.get_remote_sender_id()] = maxi(0, Time.get_ticks_msec() - sent)


static func gestures() -> Array[StringName]:
	var script: Script = load("res://characters/human.gd")
	var offered: Variant = script.get_script_constant_map().get("GESTURES", [])
	var names: Array[StringName] = []
	if offered is Array or offered is PackedStringArray or offered is Dictionary:
		for gesture: Variant in offered:
			names.append(StringName(gesture))
	return names


func emote(gesture: StringName) -> void:
	_play(Net.my_id(), gesture)
	if not multiplayer.get_peers().is_empty():
		_emote.rpc(gesture)


@rpc("any_peer", "call_remote", "reliable")
func _emote(gesture: StringName) -> void:
	_play(multiplayer.get_remote_sender_id(), gesture)


func _play(peer: int, gesture: StringName) -> void:
	var player: Player = Player.all.get(peer)
	if player and gesture in gestures():
		player.human.play_gesture(gesture)
