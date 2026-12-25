class_name Unstuck
extends Node
## The last way out. Somebody who pushes on without getting anywhere may hold a key, or choose "Get free" in the menu,
## and stands again where they could still walk a moment ago. The host agrees to each jump.

const PUSHING := 3.0                   # seconds of walking keys without getting anywhere before the offer
const GOT_AWAY := 0.8                  # metres that count as getting somewhere
const HOLD := 1.0                      # seconds the key is held
const PAUSE := 20.0                    # seconds between two jumps
const KEPT := 12                       # good standing places remembered
const APART := 3.0                     # metres between two of them
const BACK := 5.0                      # metres a jump goes back at least, if a place that far is known
const FAR := 80.0                      # the host refuses a longer jump inside an activity
const RINGS: Array[float] = [1.0, 1.6, 2.4, 3.4, 4.8, 6.4]

var offered := false

var _places: Array[Vector3] = []       # oldest first, all walked to by this player
var _anchor := Vector3.ZERO
var _pushed := 0.0
var _held := 0.0
var _wait := 0.0                       # own PC: until the key works again
var _note_wait := 0.0
var _last_jump := -PAUSE               # host: when this player last jumped
var _card: HudCard

@onready var player: Player = get_parent()


func _ready() -> void:
	set_process(player.is_mine())


## After a teleport the old places may be outside the activity, or behind its doors.
func forget() -> void:
	_places.clear()
	_reset()


func _process(delta: float) -> void:
	_wait -= delta
	if not _may():
		_reset()
		return
	_note(delta)
	var pushing := Controls.active() and Input.get_vector("left", "right", "forward", "back") != Vector2.ZERO
	var at := player.global_position
	if Vector2(at.x - _anchor.x, at.z - _anchor.z).length() > GOT_AWAY:
		_reset()
	elif pushing:
		_pushed += delta
	if _pushed >= PUSHING:
		offered = true
	var before := _held
	_held = _held + delta if offered and Controls.active() and Input.is_action_pressed("car") else 0.0
	if _held > 0.0 or before > 0.0:
		Hud.hold("car", "Get free", _held / HOLD)
	if _held >= HOLD:
		ask()
	_show(offered and not Hud.covered())


## Not for somebody an activity holds still, who sits, hides, flies as a ghost or is dead.
func _may() -> bool:
	return player.health > 0 and not player.seat and not player.ghost and player.motion.pace > 0.0 and player.motion.control \
		and player.motion.climb_time <= 0.0


func _reset() -> void:
	_anchor = player.global_position
	_pushed = 0.0
	_held = 0.0
	offered = false
	_show(false)


func _show(on: bool) -> void:
	if on and _card == null:
		var layer := CanvasLayer.new()
		add_child(layer)
		_card = HudCard.new(Vector2(0.5, 1), Vector2(0, -250), Vector2(0.5, 1))
		layer.add_child(_card)
		IslandUI.label(_card.line, "Stuck? Hold", 26)
		_card.line.add_child(HudKey.new("car", 26))
		IslandUI.label(_card.line, "to get free", 26, IslandUI.GOLD)
	if _card:
		if on and not _card.visible:
			(_card.line.get_child(1) as HudKey).set_key("car")     # the key may have been changed
		_card.set_shown(on)


## Keeps places where one stands firmly with room to walk on.
func _note(delta: float) -> void:
	_note_wait -= delta
	if _note_wait > 0.0:
		return
	_note_wait = 0.5
	var at := player.global_position
	if not player.is_on_floor() or player.stance not in [&"ground", &"crouch"]:
		return
	if _places.is_empty() or _places[-1].distance_to(at) > APART:
		if _open_ways(at) >= 5:
			_places.append(at)
			if _places.size() > KEPT:
				_places.pop_front()


func _open_ways(at: Vector3) -> int:
	var open := 0
	for i in 8:
		var from := at + Vector3.UP * 0.7
		open += int(_clear(from, from + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * 1.2))
	return open


func _clear(from: Vector3, to: Vector3) -> bool:
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)).is_empty()


func _has_room(feet: Vector3) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = 0.34
	body.height = 1.75
	var space := PhysicsShapeQueryParameters3D.new()
	space.shape = body
	space.transform.origin = feet + Vector3.UP * 0.95
	space.collision_mask = Layers.WORLD | Layers.VEHICLE
	return player.get_world_3d().direct_space_state.intersect_shape(space, 1).is_empty()


## A free spot near by that no wall or closed door separates from here.
func _beside() -> Vector3:
	var at := player.global_position
	var space := player.get_world_3d().direct_space_state
	for ring in RINGS:
		for i in 12:
			var p := at + Vector3.FORWARD.rotated(Vector3.UP, player.yaw + PI + i * TAU / 12.0) * ring
			var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.4, p + Vector3.DOWN * 3.0, Layers.WORLD)
			var hit := space.intersect_ray(down)
			if hit and hit.normal.y > 0.7 and _has_room(hit.position) and _clear(at + Vector3.UP * 1.3, hit.position + Vector3.UP * 1.3):
				return hit.position
	return Vector3.INF


## Where to go: back along the own way, else beside, else (outside activities) to the nearest start of the island.
func _target() -> Vector3:
	var at := player.global_position
	while not _places.is_empty():
		var place: Vector3 = _places.pop_back()
		if (place.distance_to(at) >= BACK or _places.is_empty() and place.distance_to(at) > 1.5) and _has_room(place):
			return place
	var beside := _beside()
	if beside != Vector3.INF or Activity.of(player.peer) != null:
		return beside
	for spot: Node3D in get_tree().current_scene.get_node("Island/Places").find_children("Spawn_?", "Marker3D", true, false):
		if beside == Vector3.INF or spot.global_position.distance_to(at) < beside.distance_to(at):
			beside = spot.global_position
	return beside


## From the key or the menu, on the own PC.
func ask() -> void:
	_held = 0.0
	if not _may():
		Hud.say("You cannot get free just now.")
		return
	if _wait > 0.0:
		Hud.say("Get free works again in %d s." % ceili(_wait))
		return
	var target := _target()
	if target == Vector3.INF:
		Hud.say("No free spot near. Try another direction first.")
		return
	_wait = PAUSE
	_ask.rpc_id(1, target)


@rpc("any_peer", "call_local", "reliable")
func _ask(target: Vector3) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != player.peer:
		return
	var now := Time.get_ticks_msec() * 0.001
	if not target.is_finite() or player.health <= 0 or player.seat or now - _last_jump < PAUSE - 1.0:
		return
	if Activity.of(player.peer) != null and player.global_position.distance_to(target) > FAR:
		return
	_last_jump = now
	_jump.rpc_id(player.peer, target)


@rpc("any_peer", "call_local", "reliable")
func _jump(target: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != 1 or not player.is_mine() or player.seat or player.health <= 0:
		return
	var keep := _places.duplicate()
	player.teleport(target + Vector3.UP * 0.05)
	_places = keep
