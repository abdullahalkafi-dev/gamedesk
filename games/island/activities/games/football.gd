class_name Football
extends MiniGame
## Football on the village field between the two goals. The host moves the ball; everybody else sees it smoothed.
## Members kick (hold the left button) and pass (hold the right button); running into the ball dribbles it.

const CENTRE := Vector3(-228.0, 1.8, 422.0)
const HALF_LONG := 13.0
const HALF_WIDE := 9.0
const GOAL_HALF := 2.0
const GOAL_HIGH := 1.95
const RADIUS := 0.13
const WIN := 5
const AWAY := 26.0                     # walking this far from the middle leaves the game
const KICK_REACH := 1.6
const TOUCH := 0.6
const CHARGE_TIME := 1.0
const PAUSE := 3.0                     # seconds after a goal
const RESULTS := 10.0
const SEND_RATE := 30.0
const TEAMS := ["Red", "Blue"]
const COLORS := [Color(0.9, 0.15, 0.1), Color(0.1, 0.35, 0.95)]

var _ball: RigidBody3D
var _rings := {}                       # peer -> mark under a player's feet
var _kicks := {}                       # peer -> [seconds left, rig]
var _charge := -1.0
var _low := false
var _send_wait := 0.0
var _target := Vector3.ZERO
var _spin := Vector3.ZERO
var _speed := Vector3.ZERO
var _wait := 0.0                       # host: seconds until the ball goes back
var _out := 0.0
var _last := Vector3.ZERO
var _toucher := 0


func _ready() -> void:
	title = "Football"
	most_members = 8
	super()
	_build_field()
	_build_ball()


func fresh() -> Dictionary:
	return {"score": [0, 0], "news": ""}


func _build_field() -> void:
	var chalk := GameKit.paint(Color(0.86, 0.88, 0.82), 0.9)
	var lines := Node3D.new()
	lines.position = CENTRE + Vector3.UP * 0.025
	add_child(lines)
	for z: float in [-HALF_WIDE, HALF_WIDE]:
		GameKit.box(lines, Vector3(HALF_LONG * 2.0, 0.01, 0.09), chalk, Vector3(0, 0, z))
	for x: float in [-HALF_LONG, 0.0, HALF_LONG]:
		GameKit.box(lines, Vector3(0.09, 0.01, HALF_WIDE * 2.0), chalk, Vector3(x, 0, 0))
	var circle := TorusMesh.new()
	circle.inner_radius = 2.45
	circle.outer_radius = 2.54
	circle.rings = 48
	GameKit.add(lines, circle, chalk, Vector3.ZERO).scale.y = 0.1
	for x: float in [-HALF_LONG, HALF_LONG]:
		var team := 0 if x > 0.0 else 1
		GameKit.rod(lines, 0.06, 0.06, GOAL_HALF * 2.0, GameKit.paint(Color(0.92, 0.92, 0.9), 0.5), Vector3(x, GOAL_HIGH - 0.05, 0), Vector3(PI / 2.0, 0, 0))
		for z: float in [-HALF_WIDE, HALF_WIDE]:
			GameKit.rod(lines, 0.03, 0.025, 1.3, GameKit.wood(), Vector3(x, 0.65, z))
			GameKit.box(lines, Vector3(0.4, 0.26, 0.02), GameKit.paint(COLORS[1 - team], 0.6, 0.15), Vector3(x + 0.2, 1.17, z))
	var sign_ := GameKit.sign_board(self, "Football", "Play football")
	sign_.position = CENTRE + Vector3(-5.0, 0, HALF_WIDE + 1.3)
	sign_.rotation.y = PI
	sign_.used.connect(func(peer: int) -> void:
		if peer == multiplayer.get_unique_id():
			if members.has(peer):
				stop()
			else:
				ask_join())


func _build_ball() -> void:
	_ball = RigidBody3D.new()
	_ball.name = "Ball"
	_ball.collision_layer = Layers.LOOSE
	_ball.collision_mask = Layers.WORLD | Layers.VEHICLE
	_ball.mass = 0.43
	_ball.linear_damp = 0.25
	_ball.angular_damp = 1.2
	_ball.continuous_cd = true
	var material := PhysicsMaterial.new()
	material.bounce = 0.62
	material.friction = 0.7
	_ball.physics_material_override = material
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = RADIUS
	_ball.add_child(shape)
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.roughness = 0.45
	GameKit.add(_ball, _leather(), skin).visibility_range_end = 120.0
	_ball.position = CENTRE + Vector3.UP * RADIUS
	_target = _ball.position
	_last = _ball.position
	add_child(_ball)


## White with a dark patch at each of the twelve corners of an icosahedron.
func _leather() -> ArrayMesh:
	var corners: Array[Vector3] = []
	var g := 1.618
	for a: float in [-1.0, 1.0]:
		for b: float in [-g, g]:
			for corner: Vector3 in [Vector3(0, a, b), Vector3(a, b, 0), Vector3(b, 0, a)]:
				corners.append(corner.normalized())
	var sphere := SphereMesh.new()
	sphere.radius = RADIUS
	sphere.height = RADIUS * 2.0
	sphere.radial_segments = 48
	sphere.rings = 32
	var arrays := sphere.get_mesh_arrays()
	var colors := PackedColorArray()
	for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		var dark := corners.any(func(c: Vector3) -> bool: return point.normalized().dot(c) > 0.93)
		colors.append(Color(0.03, 0.03, 0.04) if dark else Color(0.88, 0.87, 0.83))
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func details_for(_peer: int) -> Dictionary:
	var red := members.values().filter(func(m: Dictionary) -> bool: return m.team == 0).size()
	return {"team": 0 if red * 2 <= members.size() else 1}


func gone(peer: int) -> bool:
	return super(peer) or Player.all[peer].seat != null or Player.all[peer].global_position.distance_to(CENTRE) > AWAY


# ---------------------------------------------------------------- the ball, on the host
func _physics_process(delta: float) -> void:
	var host := multiplayer.is_server()
	_ball.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_ball.freeze = not host
	if not host:
		_target += _speed * delta
		var step := 1.0 - exp(-18.0 * delta)
		_ball.global_position = _ball.global_position.lerp(_target, step) if _ball.global_position.distance_to(_target) < 4.0 else _target
		if _spin.length() > 0.1:
			_ball.global_rotate(_spin.normalized(), _spin.length() * delta)
		return
	super(delta)
	_dribble()
	_judge(delta)
	_send_wait -= delta
	if _send_wait <= 0.0 and not multiplayer.get_peers().is_empty():
		_send_wait = 1.0 / SEND_RATE if _ball.linear_velocity.length() > 0.05 else 0.5
		_move.rpc(_ball.global_position, _ball.linear_velocity, _ball.angular_velocity)


@rpc("authority", "call_remote", "unreliable_ordered")
func _move(at: Vector3, speed: Vector3, spin: Vector3) -> void:
	_target = at
	_speed = speed
	_spin = spin


func _dribble() -> void:
	var ball := _ball.global_position
	for peer: int in members:
		var player: Player = Player.all.get(peer)
		var walk := Vector3(player.velocity.x, 0, player.velocity.z)
		var off := Vector3(ball.x - player.global_position.x, 0, ball.z - player.global_position.z)
		if walk.length() < 0.8 or off.length() > TOUCH or ball.y > player.global_position.y + 0.7:
			continue
		var along := _ball.linear_velocity.dot(walk.normalized())
		if along < walk.length() * 1.1:
			var way := (walk.normalized() + off.normalized() * 0.5).normalized()
			_ball.sleeping = false
			_ball.linear_velocity = way * walk.length() * 1.3
			_toucher = peer


## Goals, and putting a lost ball back.
func _judge(delta: float) -> void:
	var at := _ball.global_position - CENTRE
	var before := _last - CENTRE
	_last = _ball.global_position
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			if phase == &"results":
				data.score = [0, 0]
				phase = &"open"
			data.news = ""
			_place_ball(CENTRE)
			sync()
		return
	for side: float in [-1.0, 1.0]:
		if before.x * side <= HALF_LONG and at.x * side > HALF_LONG and absf(at.z) < GOAL_HALF and at.y < GOAL_HIGH:
			_goal(0 if side > 0.0 else 1)
			return
	if absf(at.x) > HALF_LONG + 1.0 or absf(at.z) > HALF_WIDE + 0.6 or at.y < -1.0:
		_out += delta
		if _out > 1.0:
			_place_ball(CENTRE + Vector3(clampf(at.x, -HALF_LONG + 1.0, HALF_LONG - 1.0), 0, clampf(at.z, -HALF_WIDE + 0.4, HALF_WIDE - 0.4)))
	else:
		_out = 0.0


func _goal(team: int) -> void:
	data.score[team] += 1
	var who: String = player_name(_toucher) if members.has(_toucher) else TEAMS[team]
	data.news = "Goal! %s scores for %s." % [who, TEAMS[team]]
	_wait = PAUSE
	if data.score[team] >= WIN:
		data.news = "%s wins %d to %d!" % [TEAMS[team], data.score[team], data.score[1 - team]]
		phase = &"results"
		_wait = RESULTS
		records["wins " + TEAMS[team]] = records.get("wins " + TEAMS[team], 0) + 1
		save_records()
	sync()
	_whistle.rpc()


func _place_ball(at: Vector3) -> void:
	_out = 0.0
	_ball.linear_velocity = Vector3.ZERO
	_ball.angular_velocity = Vector3.ZERO
	_ball.global_position = at + Vector3.UP * (RADIUS + 0.02)
	_ball.reset_physics_interpolation()
	_last = _ball.global_position


func drop(peer: int) -> void:
	super(peer)
	_reset_if_empty()


func _reset_if_empty() -> void:
	if members.is_empty() and multiplayer.is_server() and (data.score != [0, 0] or _ball.global_position.distance_to(CENTRE) > 1.0):
		data.score = [0, 0]
		data.news = ""
		phase = &"open"
		_wait = 0.0
		_place_ball(CENTRE)
		sync()


@rpc("any_peer", "call_local", "reliable")
func _kick(power: float, yaw: float, pass_: bool) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not members.has(peer):
		return
	_show_kick.rpc(peer)
	var player: Player = Player.all[peer]
	var off := _ball.global_position - player.global_position
	if Vector2(off.x, off.z).length() > KICK_REACH or off.y > 1.4:
		return
	power = clampf(power, 0.0, 1.0)
	var way := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	var flat := lerpf(4.0, 12.0, power) if pass_ else lerpf(7.0, 19.0, power)
	_ball.sleeping = false
	_ball.linear_velocity = way * flat + Vector3.UP * (0.2 if pass_ else lerpf(1.0, 5.0, power))
	_ball.angular_velocity = Vector3.UP.cross(way) * flat / RADIUS * 0.3
	_toucher = peer
	_thud.rpc(power)


@rpc("authority", "call_local", "reliable")
func _thud(power: float) -> void:
	GameKit.sound(self, "steps/land_%d" % (randi() % 2), _ball.global_position, -4.0 + power * 6.0, 1.5)


@rpc("authority", "call_local", "reliable")
func _whistle() -> void:
	GameKit.sound(self, "things/relic_found", CENTRE + Vector3.UP * 2.0, 0.0, 1.3)


@rpc("authority", "call_local", "reliable")
func _show_kick(peer: int) -> void:
	var player: Player = Player.all.get(peer)
	if not player or _kicks.has(peer):
		return
	var skeletons := player.human.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var rig := SeatRig.new()
	rig.seat = player.human
	rig.targets = {"RightFoot": Transform3D(Basis.IDENTITY, Vector3(-0.1, 0.35, 0.65))}
	skeletons[0].add_child(rig)
	_kicks[peer] = [0.22, rig]


# ---------------------------------------------------------------- own player and pictures
func _process(delta: float) -> void:
	for peer: int in _kicks.keys():
		_kicks[peer][0] -= delta
		if _kicks[peer][0] <= 0.0:
			if is_instance_valid(_kicks[peer][1]):
				_kicks[peer][1].queue_free()
			_kicks.erase(peer)
	_show_teams()
	if playing() and Controls.active():
		var held := Input.is_action_pressed("fire") or Input.is_action_pressed("aim")
		if _charge < 0.0:
			if Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("aim"):
				_charge = 0.0
				_low = Input.is_action_just_pressed("aim")
		elif held:
			_charge = minf(_charge + delta / CHARGE_TIME, 1.0)
		else:
			_kick.rpc_id(1, _charge, Player.mine.yaw, _low)
			_charge = -1.0
	else:
		_charge = -1.0
	super(delta)


func _show_teams() -> void:
	for peer: int in _rings.keys():
		if not members.has(peer) or not Player.all.has(peer):
			_rings[peer].queue_free()
			_rings.erase(peer)
	for peer: int in members:
		var player: Player = Player.all.get(peer)
		if not player:
			continue
		if not _rings.has(peer):
			var mesh := TorusMesh.new()
			mesh.inner_radius = 0.38
			mesh.outer_radius = 0.46
			var ring := GameKit.add(self, mesh, GameKit.paint(COLORS[members[peer].team], 0.5, 0.6))
			ring.scale.y = 0.15
			ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			_rings[peer] = ring
		_rings[peer].global_position = player.get_global_transform_interpolated().origin + Vector3.UP * 0.04


func screen() -> Dictionary:
	var near := Player.mine.global_position.distance_to(CENTRE) < AWAY
	if not playing() and not (near and not members.is_empty()):
		return {}
	var score := "%s %d  :  %d %s" % [TEAMS[0], data.score[0], data.score[1], TEAMS[1]]
	var shown := {"headline": score if data.news == "" else "%s\n%s" % [data.news, score]}
	if playing():
		shown.hint = "You are %s: score in the goal with the %s flags.\nHold %s to kick, %s to pass.   %s: stop" % [
			TEAMS[members[Player.mine.peer].team], TEAMS[1 - members[Player.mine.peer].team], key("fire"), key("aim"), key("menu")]
		if _charge >= 0.0:
			shown.bars = [["Pass" if _low else "Kick", _charge]]
	return shown
