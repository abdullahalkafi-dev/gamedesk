class_name Football
extends MiniGame
## Football on the village field between the two goals. The host moves the ball; everybody else sees it smoothed.
## Members kick (hold the left button) and pass (hold the right button), curl the ball with the lean keys,
## dive to save with R, and dribble by running into the ball.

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
const CURL := 0.011                    # sideways push for spin times speed
const DIVE_TIME := 0.8
const DIVE_REACH := 1.25
const TEAMS := ["Red", "Blue"]
const COLORS := [Color(0.9, 0.15, 0.1), Color(0.1, 0.35, 0.95)]

var _ball: RigidBody3D
var _field: FootballField
var _rings := {}                       # peer -> mark under a player's feet
var _kicks := {}                       # peer -> [seconds since, rig, pass]
var _dives := {}                       # peer -> [seconds since, side]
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
var _knock := 0.0                      # no second bounce sound right away


func _ready() -> void:
	title = "Football"
	most_members = 8
	process_priority = 10              # after the players have placed their models, to tilt a diving one
	super()
	_build_field()
	_build_ball()


func may_join() -> bool:
	return phase in [&"open", &"running"]


func fresh() -> Dictionary:
	return {"score": [0, 0], "news": ""}


func _build_field() -> void:
	_field = FootballField.new()
	_field.position = CENTRE
	add_child(_field)
	var sign_ := GameKit.sign_board(self, "Football", "Play football", Color(0.07, 0.36, 0.2))
	sign_.position = CENTRE + Vector3(-5.0, 0, HALF_WIDE + 1.6)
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
	_ball.collision_mask = Layers.WORLD | Layers.VEHICLE | FootballField.LAYER
	_ball.contact_monitor = true
	_ball.max_contacts_reported = 4
	_ball.body_entered.connect(_on_hit)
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
	_knock -= delta
	var velocity := _ball.linear_velocity
	if velocity.length() > 3.0 and absf(_ball.angular_velocity.y) > 1.0:
		_ball.apply_central_force(Vector3(velocity.z, 0, -velocity.x) * _ball.angular_velocity.y * CURL)
	_saves()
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
		if not members.is_empty() and before.x * side <= HALF_LONG and at.x * side > HALF_LONG and absf(at.z) < GOAL_HALF and at.y < GOAL_HIGH:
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
	_cheer.rpc(team)


@rpc("authority", "call_local", "reliable")
func _cheer(team: int) -> void:
	GameKit.sound(self, "games/whistle.wav", CENTRE + Vector3.UP * 2.0, 0.0)
	GameKit.sound(self, "games/cheer.wav", CENTRE + Vector3(0, 2.0, HALF_WIDE), 2.0)
	var x := HALF_LONG if team == 0 else -HALF_LONG
	for z: float in [-GOAL_HALF, GOAL_HALF]:
		_confetti(CENTRE + Vector3(x, GOAL_HIGH, z), COLORS[team])
	for peer: int in members:
		if members[peer].team == team and Player.all.has(peer):
			Player.all[peer].human.play_gesture(&"cheer")


func _confetti(at: Vector3, color: Color) -> void:
	var paper := CPUParticles3D.new()
	paper.amount = 90
	paper.lifetime = 2.8
	paper.one_shot = true
	paper.explosiveness = 0.9
	paper.direction = Vector3.UP
	paper.spread = 55.0
	paper.initial_velocity_min = 2.5
	paper.initial_velocity_max = 6.0
	paper.gravity = Vector3(0, -3.5, 0)
	paper.damping_min = 0.8
	paper.damping_max = 1.6
	paper.angle_max = 180.0
	paper.particle_flag_rotate_y = true
	var piece := QuadMesh.new()
	piece.size = Vector2(0.07, 0.11)
	var material: StandardMaterial3D = GameKit.paint(color.lightened(0.2), 0.5, 0.4).duplicate()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	piece.material = material
	paper.mesh = piece
	paper.position = at
	add_child(paper)
	paper.emitting = true
	get_tree().create_timer(4.0).timeout.connect(paper.queue_free)


## Host only: rings off a post, rustles the net, thuds on the ground.
func _on_hit(body: Node) -> void:
	if not multiplayer.is_server() or _ball.linear_velocity.length() < 2.0 or _knock > 0.0:
		return
	_knock = 0.15
	_knocked.rpc("post" if body == _field.posts else "net" if body in _field.nets else "bounce", _ball.global_position)


@rpc("authority", "call_local", "reliable")
func _knocked(what: String, at: Vector3) -> void:
	GameKit.sound(self, "games/%s.wav" % what, at, -4.0)
	if what == "net":
		_field.shake(at)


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
func _kick(power: float, yaw: float, pass_: bool, curl: float) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not members.has(peer):
		return
	_show_kick.rpc(peer, pass_)
	var player: Player = Player.all[peer]
	var off := _ball.global_position - player.global_position
	if Vector2(off.x, off.z).length() > KICK_REACH or off.y > 1.4:
		return
	power = clampf(power, 0.0, 1.0)
	var way := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	var flat := lerpf(4.0, 12.0, power) if pass_ else lerpf(7.0, 19.0, power)
	_ball.sleeping = false
	_ball.linear_velocity = way * flat + Vector3.UP * (0.2 if pass_ else lerpf(1.0, 4.5, power))
	_ball.angular_velocity = Vector3.UP.cross(way) * flat / RADIUS * 0.3 + Vector3.UP * clampf(curl, -1.0, 1.0) * 22.0
	_toucher = peer
	_thud.rpc(power)


@rpc("authority", "call_local", "reliable")
func _thud(power: float) -> void:
	GameKit.sound(self, "games/bounce.wav", _ball.global_position, -2.0 + power * 6.0, 1.3)


## `side` is -1 to the left, 1 to the right.
@rpc("any_peer", "call_local", "reliable")
func _dive(side: float) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if members.has(peer) and not _dives.has(peer):
		_dives[peer] = [0.0, signf(side)]


## Host only: a diving keeper pushes the ball away.
func _saves() -> void:
	for peer: int in _dives:
		var player: Player = Player.all.get(peer)
		if not player or _dives[peer][0] > DIVE_TIME * 0.7:
			continue
		var right := Vector3.RIGHT.rotated(Vector3.UP, player.facing)
		var hands: Vector3 = player.global_position + right * _dives[peer][1] * 0.8 + Vector3.UP * 0.8
		var off := _ball.global_position - hands
		if off.length() < DIVE_REACH and _ball.linear_velocity.length() > 2.0:
			var away := (off * Vector3(1, 0, 1)).normalized()
			_ball.linear_velocity = _ball.linear_velocity.bounce(away) * 0.45 + Vector3.UP * 2.0 if _ball.linear_velocity.dot(away) < 0.0 else _ball.linear_velocity
			_toucher = peer
			_thud.rpc(0.6)
			_dives[peer][0] = DIVE_TIME * 0.7


@rpc("authority", "call_local", "reliable")
func _show_kick(peer: int, pass_: bool) -> void:
	var player: Player = Player.all.get(peer)
	if not player or _kicks.has(peer):
		return
	var skeletons := player.human.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var rig := SeatRig.new()
	rig.seat = player.human
	skeletons[0].add_child(rig)
	_kicks[peer] = [0.0, rig, pass_]


# ---------------------------------------------------------------- own player and pictures
## The right foot swings back and then through; a pass stays low and uses the side of the foot.
func _swing(delta: float) -> void:
	for peer: int in _kicks.keys():
		var kick: Array = _kicks[peer]
		kick[0] += delta
		if kick[0] > 0.36 or not is_instance_valid(kick[1]):
			if is_instance_valid(kick[1]):
				kick[1].queue_free()
			_kicks.erase(peer)
			continue
		var back := Vector3(-0.1, 0.18 if kick[2] else 0.42, -0.25 if kick[2] else -0.45)
		var through := Vector3(0.02 if kick[2] else -0.1, 0.14 if kick[2] else 0.55, 0.45 if kick[2] else 0.75)
		var rest := Vector3(-0.1, 0.09, 0.0)
		var foot := rest.lerp(back, kick[0] / 0.1) if kick[0] < 0.1 else back.lerp(through, (kick[0] - 0.1) / 0.1) if kick[0] < 0.2 else through.lerp(rest, (kick[0] - 0.2) / 0.16)
		kick[1].targets = {"RightFoot": Transform3D(Basis.IDENTITY, foot)}


## A diving keeper leans over to the side.
func _lean(delta: float) -> void:
	for peer: int in _dives.keys():
		var dive: Array = _dives[peer]
		dive[0] += delta
		var player: Player = Player.all.get(peer)
		if not player or dive[0] > DIVE_TIME:
			_dives.erase(peer)
			continue
		var tilt := sin(PI * minf(dive[0] / DIVE_TIME, 1.0)) * 1.25
		var frame := player.human.global_transform
		var pivot := frame.origin + Vector3.UP * 0.7
		var turn := Basis(frame.basis.z.normalized(), tilt * dive[1])      # the model faces +Z, its right is -X
		player.human.global_transform = Transform3D(turn * frame.basis, pivot + turn * (frame.origin - pivot))


func _process(delta: float) -> void:
	_swing(delta)
	_lean(delta)
	_show_teams()
	if playing() and Controls.active():
		var player := Player.mine
		if Input.is_action_just_pressed("reload") and not _dives.has(player.peer) and player.is_on_floor():
			var side := Input.get_axis("left", "right")
			if side == 0.0:
				side = signf((_ball.global_position - player.global_position).dot(Vector3.RIGHT.rotated(Vector3.UP, player.yaw)))
			side = 1.0 if side >= 0.0 else -1.0
			player.velocity = Vector3.RIGHT.rotated(Vector3.UP, player.yaw) * side * 6.0 + Vector3.UP * 3.2
			_dive.rpc(side)
		var held := Input.is_action_pressed("fire") or Input.is_action_pressed("aim")
		if _charge < 0.0:
			if Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("aim"):
				_charge = 0.0
				_low = Input.is_action_just_pressed("aim")
		elif held:
			_charge = minf(_charge + delta / CHARGE_TIME, 1.0)
		else:
			_kick.rpc_id(1, _charge, player.yaw, _low, Input.get_axis("lean_right", "lean_left"))
			_charge = -1.0
	else:
		_charge = -1.0
	super(delta)


func won(peer: int) -> bool:
	return members.has(peer) and data.score[members[peer].team] >= WIN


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
		shown.hint = "You are %s: score in the goal with the %s flags.\nHold %s to kick, %s to pass, with %s or %s to curl.   %s: dive   %s: stop" % [
			TEAMS[members[Player.mine.peer].team], TEAMS[1 - members[Player.mine.peer].team], key("fire"), key("aim"), key("lean_left"), key("lean_right"), key("reload"), key("menu")]
		if _charge >= 0.0:
			shown.bars = [["Pass" if _low else "Kick", _charge]]
	return shown
