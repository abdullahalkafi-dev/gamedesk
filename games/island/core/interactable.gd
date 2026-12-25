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
const SKIN := 0.3                      # something solid this close to the thing does not hide it
const LEAF_PASSES := 0.9                 # seconds a moving door leaf goes past the own player instead of shoving

var offered: bool = true               # false hides it from the own player only; friends can still use it
var state := 0
var _doorway: Array[Array] = []        # a door: its closed leaf, as [shape, where it stands]
var _leaves: Array[RID] = []           # a door: the bodies of its leaf, which never hide it


func _ready() -> void:
	collision_layer = Layers.INTERACT
	collision_mask = 0
	monitoring = false
	add_to_group("shared_state")
	Net.closed.connect(_forget)


## A door calls this while it is still closed: the host will not close it on somebody.
func keep_clear(leaf: Array) -> void:
	state_changed.connect(_let_pass)
	for solid: CollisionShape3D in leaf:
		_doorway.append([solid.shape, solid.global_transform])
		_leaves.append((solid.get_parent() as CollisionObject3D).get_rid())


## The middle of what F reaches for.
func centre() -> Vector3:
	var shape := _reach_shape()
	return global_position if shape == null else shape.global_position


## A swinging leaf does not push the player about.
func _let_pass(_state_: int, instant: bool) -> void:
	var me := Player.mine
	if instant or me == null:
		return
	for leaf in _leaves:
		PhysicsServer3D.body_add_collision_exception(me.get_rid(), leaf)
	get_tree().create_timer(LEAF_PASSES).timeout.connect(func() -> void:
		if is_instance_valid(me):
			for leaf in _leaves:
				PhysicsServer3D.body_remove_collision_exception(me.get_rid(), leaf))


## Where one aims at on this thing from `from`, looking along `forward`.
func aim_point(from: Vector3, forward: Vector3) -> Vector3:
	var shape := _reach_shape()
	if shape == null:
		return global_position
	return _closest(shape, from + forward * maxf((shape.global_position - from).dot(forward), 0.0))


## Nothing solid stands between the eyes and the thing: no prompt through walls and closed doors.
func in_sight(eye: Vector3, point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(eye, point, Layers.WORLD, _leaves)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit or is_ancestor_of(hit.collider):
		return true
	var shape := _reach_shape()
	return hit.position.distance_to(point if shape == null else _closest(shape, hit.position)) < SKIN


func _reach_shape() -> CollisionShape3D:
	for child in get_children():
		if child is CollisionShape3D:
			return child
	return null


func _closest(shape: CollisionShape3D, to: Vector3) -> Vector3:
	var local := shape.global_transform.affine_inverse() * to
	if shape.shape is BoxShape3D:
		var half: Vector3 = shape.shape.size / 2.0
		local = local.clamp(-half, half)
	elif shape.shape is SphereShape3D:
		local = local.limit_length(shape.shape.radius)
	else:
		local = Vector3.ZERO
	return shape.global_transform * local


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
	var from := player.global_position + Vector3.UP
	if from.distance_to(aim_point(from, from.direction_to(global_position))) > Player.REACH + LAG_REACH:
		refuse(peer, "Step closer and try again.")
		return
	if state == 1 and _somebody_in_doorway():
		refuse(peer, "Somebody is in the doorway.")
		return
	if states > 0:
		_set_state.rpc((state + 1) % states, false)
	_was_used.rpc(peer)


func _somebody_in_doorway() -> bool:
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.collision_mask = Layers.PLAYER
	for leaf: Array in _doorway:
		ask.shape = leaf[0]
		ask.transform = leaf[1]
		if not get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty():
			return true
	return false


## Host only: says to one player why F did nothing.
func refuse(peer: int, why: String) -> void:
	_refused.rpc_id(peer, why)


@rpc("authority", "call_local", "reliable")
func _refused(why: String) -> void:
	Hud.say(why)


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
