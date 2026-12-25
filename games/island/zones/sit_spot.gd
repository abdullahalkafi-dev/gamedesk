class_name SitSpot
extends Interactable
## A place to sit: F sits down, F or a movement key stands up. The state is the sitter's peer id, 0 when free.

const MOVES := [&"forward", &"back", &"left", &"right", &"jump"]
const SEAT_HEIGHT := 0.45              # the seat top above this node
const HIPS := 0.57                     # hips joint above this node
const REACH := 4.0                     # the host refuses anyone farther away
const FOOT := 0.09                     # ankle above the step it rests on

var drop := SEAT_HEIGHT                # from the seat top to where the feet rest
var _sitter: Player
var _from := Vector3.ZERO              # where the own player stood before sitting


func _ready() -> void:
	super()
	prompt = "Sit"
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.3
	shape.position.y = SEAT_HEIGHT
	add_child(shape)
	state_changed.connect(_on_state_changed)
	set_physics_process(false)


func use() -> void:
	if enabled and offered:
		_take.rpc_id(1)


func leave() -> void:
	_give_up.rpc_id(1)


## Host only: the next placement must not be replaced by the old standing point.
func release_peer(peer: int) -> void:
	if multiplayer.is_server() and peer != 0 and state == peer:
		_release.rpc()


@rpc("authority", "call_local", "reliable")
func _release() -> void:
	if is_instance_valid(_sitter) and _sitter.seat == self:
		_sitter.set_vehicle_seat(null)
	_sitter = null
	_set_state(0, true)


func pose(human: Human) -> void:
	human.set_steer(0.0)
	var reach := {}
	if not is_equal_approx(drop, SEAT_HEIGHT):
		for side: Array in [["LeftFoot", 0.13], ["RightFoot", -0.13]]:
			reach[side[0]] = Transform3D(Basis.IDENTITY, Vector3(side[1], SEAT_HEIGHT - drop + FOOT, 0.42))
	SeatRig.place(human, self, Vector3(0, HIPS, 0), false, 1.0, reach)


func camera_view() -> Dictionary:
	var ahead := global_basis.z
	return {"center": global_position, "distance": 2.8, "height": 1.3, "speed": 0.0,
		"eye": global_position + Vector3.UP * 1.2 + ahead * 0.08, "yaw": atan2(-ahead.x, -ahead.z)}


@rpc("any_peer", "call_local", "reliable")
func _take() -> void:
	if not multiplayer.is_server() or not enabled:
		return
	var player: Player = Player.all.get(multiplayer.get_remote_sender_id())
	if player == null or player.health <= 0 or player.seat or player.ghost:
		return
	if state != 0:
		refuse(player.peer, "Somebody sits there.")
	elif player.global_position.distance_to(global_position) >= REACH:
		refuse(player.peer, "Step closer and try again.")
	else:
		set_shared_state(player.peer)


@rpc("any_peer", "call_local", "reliable")
func _give_up() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == state:
		set_shared_state(0)


func _on_state_changed(_state: int, instant: bool) -> void:
	prompt = "Sit" if state == 0 else "Seat taken"
	set_physics_process(true)
	_follow(instant)


func _physics_process(_delta: float) -> void:
	_follow(true)
	if state != 0 and multiplayer.is_server():
		var player: Player = Player.all.get(state)
		if not player or player.health <= 0 or player.ghost:
			release_peer(state)
			return
	if _sitter and _sitter.is_mine() and Controls.active():
		for action: StringName in MOVES:
			if Input.is_action_just_pressed(action):
				leave()


## Seats or frees the player that the state names. A late joiner may hear of the seat before the player exists.
func _follow(quiet: bool) -> void:
	var wanted: Player = Player.all.get(state)
	if wanted == _sitter and (_sitter or state == 0):
		set_physics_process(_sitter != null)
		return
	if is_instance_valid(_sitter) and _sitter.is_inside_tree() and _sitter.seat == self:     # not one who has left
		_sitter.set_vehicle_seat(null)
		if _sitter.is_mine() and _sitter.health > 0:
			_sitter.teleport(_from)
	_sitter = wanted
	if wanted:
		if wanted.is_mine():
			_from = wanted.global_position
		wanted.set_vehicle_seat(self)
		if not quiet:
			ThingSound.play(self, "sit", -10.0, Vector3.UP * SEAT_HEIGHT)
