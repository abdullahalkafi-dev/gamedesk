class_name BoardGame
extends MiniGame
## Ludo on the bazaar table. Sitting down on one of its two seats joins, standing up leaves. The host rolls the die
## and moves the tokens; everybody near the table sees the same board, and the players look at it from above.

const SIZE := 0.8
const CELL := SIZE / 15.0
const HEIGHT := 0.762                  # the top of the board box, which covers the table model's own pieces
const TABLE := 0.7
const TURN := 30.0
const QUICK := 0.9                     # seconds before a forced move or pass happens
const RESULTS := 8.0
const WATCH := 4.0
const NAMES := ["Red", "Blue"]
const COLORS := [Color(0.62, 0.05, 0.03), Color(0.03, 0.14, 0.55)]
const YARD_SPOTS := [Vector2(1.6, 1.6), Vector2(4.4, 1.6), Vector2(1.6, 4.4), Vector2(4.4, 4.4)]

var _seats: Array[SitSpot] = []
var _board := Node3D.new()
var _pawns: Array = [[], []]
var _marks: Array[Label3D] = []
var _ring: MeshInstance3D
var _die := Node3D.new()
var _camera := Camera3D.new()
var _overhead := true
var _chosen := 0
var _roll_time := 0.0
var _shown_die := 0
var _was_seated := false


func _ready() -> void:
	title = "Ludo"
	most_members = 2
	super()
	var place: Node3D
	for child: Node in get_node("../../Island/Places").get_children():
		if child.scene_file_path.ends_with("/bazaar.tscn"):
			place = child
	var table: Node3D = place.find_child("ludo_table_1", true, false)
	_board.transform = table.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, HEIGHT, 0))
	add_child(_board)
	var near: Array = place.get_node("Seats").get_children().filter(func(seat: Node3D) -> bool: return seat.global_position.distance_to(table.global_position) < 1.2)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return table.to_local(a.global_position).z < table.to_local(b.global_position).z)
	_seats.assign(near)
	_build_board()
	_camera.top_level = true
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.fov = 45.0
	_camera.near = 0.05
	add_child(_camera)


func fresh() -> Dictionary:
	return {"tokens": [[-1, -1, -1, -1], [-1, -1, -1, -1]], "turn": 0, "die": 0, "rolls": 0, "stage": "roll", "left": TURN, "news": ""}


func _at(cell: Vector2, lift := 0.0) -> Vector3:
	return Vector3(cell.x * CELL - SIZE / 2.0, lift, cell.y * CELL - SIZE / 2.0)


func _build_board() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var thick := HEIGHT - TABLE
	GameKit.box(_board, Vector3(SIZE + 0.05, thick, SIZE + 0.05), GameKit.wood(Color(0.42, 0.26, 0.14)), Vector3(0, -thick / 2.0 - 0.0006, 0))
	var paper := Color(0.68, 0.63, 0.5)
	var ink := Color(0.12, 0.09, 0.06)
	_square(tool, Vector2.ZERO, Vector2(15, 15), ink, 0.0004)
	var yards := [[Vector2(0, 0), COLORS[0]], [Vector2(9, 9), COLORS[1]], [Vector2(9, 0), Color(0.05, 0.27, 0.09)], [Vector2(0, 9), Color(0.6, 0.4, 0.02)]]
	for yard: Array in yards:
		_square(tool, yard[0] + Vector2(0.05, 0.05), yard[0] + Vector2(5.95, 5.95), yard[1], 0.0008)
		_square(tool, yard[0] + Vector2(0.7, 0.7), yard[0] + Vector2(5.3, 5.3), paper, 0.0012)
		for spot: Vector2 in YARD_SPOTS:
			_square(tool, yard[0] + spot - Vector2(0.6, 0.6), yard[0] + spot + Vector2(0.6, 0.6), yard[1].lerp(paper, 0.45), 0.0016)
	for i in Ludo.TRACK:
		var cell := Vector2(Ludo.CELLS[i])
		var color := COLORS[0] if i == 0 else COLORS[1] if i == 26 else paper
		_square(tool, cell + Vector2(0.06, 0.06), cell + Vector2(0.94, 0.94), color, 0.0008)
		if i in Ludo.SAFE and i % 26 != 0:
			_square(tool, cell + Vector2(0.3, 0.3), cell + Vector2(0.7, 0.7), Color(0.45, 0.4, 0.32), 0.0012)
	for side in 2:
		for step in range(51, 56):
			var cell := Vector2(Ludo.cell(side, step))
			_square(tool, cell + Vector2(0.06, 0.06), cell + Vector2(0.94, 0.94), COLORS[side], 0.0008)
	for x in range(6, 9):                     # the two unused arms and the centre
		for y in range(1, 6):
			if x == 7:
				_square(tool, Vector2(x + 0.06, y + 0.06), Vector2(x + 0.94, y + 0.94), Color(0.05, 0.27, 0.09), 0.0008)
				_square(tool, Vector2(x + 0.06, 14 - y + 0.06), Vector2(x + 0.94, 14 - y + 0.94), Color(0.6, 0.4, 0.02), 0.0008)
	_square(tool, Vector2(6.06, 6.06), Vector2(8.94, 8.94), Color(0.35, 0.27, 0.12), 0.0008)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.8
	material.metallic_specular = 0.2
	GameKit.add(_board, tool.commit(), material)
	for side in 2:
		for i in 4:
			var pawn := Node3D.new()
			_board.add_child(pawn)
			var paint := GameKit.paint(COLORS[side].lightened(0.1), 0.25)
			GameKit.rod(pawn, 0.017, 0.006, 0.03, paint, Vector3(0, 0.015, 0))
			GameKit.ball(pawn, 0.011, paint, Vector3(0, 0.036, 0))
			GameKit.rod(pawn, 0.019, 0.019, 0.004, GameKit.paint(Color(0.97, 0.95, 0.9), 0.3), Vector3(0, 0.002, 0))
			_pawns[side].append(pawn)
	for i in 4:
		var mark := GameKit.text(_board, str(i + 1), 0.035, Vector3.ZERO)
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mark.no_depth_test = true
		_marks.append(mark)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.024
	torus.outer_radius = 0.031
	_ring = GameKit.add(_board, torus, GameKit.paint(Color(1.0, 0.95, 0.4), 0.3, 1.5))
	_build_die()


func _square(tool: SurfaceTool, from: Vector2, to: Vector2, color: Color, lift: float) -> void:
	var corners := [_at(from, lift), _at(Vector2(to.x, from.y), lift), _at(to, lift), _at(Vector2(from.x, to.y), lift)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		tool.set_color(color)
		tool.add_vertex(corners[i])


func _build_die() -> void:
	const HALF := 0.022
	_board.add_child(_die)
	GameKit.box(_die, Vector3.ONE * HALF * 2.0, GameKit.paint(Color(0.95, 0.93, 0.86), 0.3))
	var black := GameKit.paint(Color(0.05, 0.04, 0.04), 0.3)
	# value -> the face it is painted on: out, right, down
	var faces := {1: [Vector3.UP, Vector3.RIGHT, Vector3.BACK], 6: [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		2: [Vector3.RIGHT, Vector3.UP, Vector3.BACK], 5: [Vector3.LEFT, Vector3.UP, Vector3.BACK],
		3: [Vector3.BACK, Vector3.RIGHT, Vector3.UP], 4: [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]}
	var pips := {1: [Vector2.ZERO], 2: [Vector2(-1, -1), Vector2(1, 1)], 3: [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)],
		4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)], 5: [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)],
		6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]}
	for value: int in faces:
		var face: Array = faces[value]
		for pip: Vector2 in pips[value]:
			GameKit.ball(_die, 0.0045, black, face[0] * (HALF - 0.0022) + (face[1] * pip.x + face[2] * pip.y) * HALF * 0.55)


# ---------------------------------------------------------------- host rules
func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_seat_players()
	match phase:
		&"open":
			if members.size() == 2:
				data = fresh()
				phase = &"running"
				sync()
		&"running":
			data.left -= delta
			if data.left <= 0.0:
				_act_alone()
		&"results":
			data.left -= delta
			if data.left <= 0.0:
				data = fresh()
				phase = &"open"
				sync()


func _seat_players() -> void:
	var seated := {}
	for side in _seats.size():
		var peer: int = _seats[side].state
		if peer > 0 and Player.all.has(peer) and Activity.of(peer) in [null, self]:
			seated[peer] = {"side": side}
	if seated == members:
		return
	# whoever takes over a seat in the middle of a game does not get its tokens: that game ends first
	var left := phase == &"running" and members.keys().any(func(id: int) -> bool: return not seated.has(id))
	var stayed := members.keys().filter(func(id: int) -> bool: return seated.has(id))
	members = seated
	if not left:
		sync()
	elif stayed.is_empty():
		_end("Nobody wins: the other player left.")
	else:
		_end("%s wins: the other player left." % player_name(stayed[0]), stayed[0])


func _side_peer() -> int:
	for peer: int in members:
		if members[peer].side == data.turn:
			return peer
	return 0


@rpc("any_peer", "call_local", "reliable")
func _roll() -> void:
	if multiplayer.is_server() and phase == &"running" and data.stage == "roll" and multiplayer.get_remote_sender_id() == _side_peer():
		roll(randi_range(1, 6))


## Host only.
func roll(die: int) -> void:
	data.die = die
	data.rolls += 1
	var can := Ludo.movable(data.tokens, data.turn, die)
	data.stage = "pass" if can.is_empty() else "move"
	var same_place := can.all(func(i: int) -> bool: return data.tokens[data.turn][i] == data.tokens[data.turn][can[0]])
	data.left = QUICK * 1.6 if can.is_empty() else QUICK if same_place else TURN
	data.news = "%s rolled %d%s" % [NAMES[data.turn], die, ", no move." if can.is_empty() else "."]
	sync()


@rpc("any_peer", "call_local", "reliable")
func _move(token: int) -> void:
	if multiplayer.is_server() and phase == &"running" and data.stage == "move" and multiplayer.get_remote_sender_id() == _side_peer():
		if token in Ludo.movable(data.tokens, data.turn, data.die):
			_play(token)


func _play(token: int) -> void:
	var side: int = data.turn
	var caught := Ludo.move(data.tokens, side, token, data.die)
	if Ludo.won(data.tokens, side):
		records[player_name(_side_peer())] = records.get(player_name(_side_peer()), 0) + 1
		save_records()
		_end("%s wins the game!" % player_name(_side_peer()), _side_peer())
		return
	if caught:
		data.news = "%s sends a token home and rolls again." % NAMES[side]
	_next(caught or data.die == 6)


func _next(again: bool) -> void:
	if not again:
		data.turn = 1 - data.turn
	data.stage = "roll"
	data.left = TURN
	sync()


## A slow player's turn goes on by itself.
func _act_alone() -> void:
	match data.stage:
		"roll":
			roll(randi_range(1, 6))
		"move":
			_play(Ludo.movable(data.tokens, data.turn, data.die)[-1])
		"pass":
			_next(data.die == 6)


func _end(news: String, winner := 0) -> void:
	data.winner = winner
	data.news = news
	data.stage = "over"
	data.left = RESULTS
	phase = &"results"
	sync()


func won(peer: int) -> bool:
	return data.get("winner", 0) == peer


func record_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for who: String in records:
		lines.append("%s  %d games won" % [who, records[who]])
	return lines


func stop() -> void:
	if _seated() >= 0:
		Player.mine.seat.leave()


# ---------------------------------------------------------------- own player and pictures
func _seated() -> int:
	return _seats.find(Player.mine.seat) if Player.mine and Player.mine.seat is SitSpot else -1


func _can() -> Array[int]:
	var mine := _seated()
	if mine < 0 or phase != &"running" or data.turn != mine or data.stage != "move":
		return []
	return Ludo.movable(data.tokens, mine, data.die)


## At the table the view key belongs to the board; taken here, before the player's own camera hears it.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("view") and _seated() >= 0 and Controls.active():
		_overhead = not _overhead
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	var mine := _seated()
	if mine < 0 or not Controls.active():
		return
	super(event)
	var can := _can()
	for i in 4:
		if event.is_action_pressed("slot_%d" % (i + 1)) and i in can:
			_chosen = i
	for turn: Array in [["next", 1], ["previous", -1]]:
		if event.is_action_pressed(turn[0]) and not can.is_empty():
			_chosen = can[posmod(can.find(_chosen) + turn[1], can.size())]
	if event.is_action_pressed("fire") and phase == &"running" and data.turn == mine:
		if data.stage == "roll":
			_roll.rpc_id(1)
		elif _chosen in can:
			_move.rpc_id(1, _chosen)


func _process(delta: float) -> void:
	if not multiplayer.is_server() and phase != &"open":   # the clock runs on between the host's updates
		data.left = maxf(data.left - delta, 0.0)
	var can := _can()
	if not can.is_empty() and not _chosen in can:
		_chosen = can[0]
	_place_pawns(delta, can)
	_turn_die(delta)
	_use_camera()
	super(delta)


func _place_pawns(delta: float, can: Array[int]) -> void:
	var taken := {}
	for side in 2:
		for i in 4:
			var step: int = data.tokens[side][i]
			var spot: Vector2 = Vector2(side * 9, side * 9) + YARD_SPOTS[i]
			if step >= 0:
				spot = Vector2(Ludo.cell(side, step)) + Vector2(0.5, 0.5)
				var here: int = taken.get(spot, 0)
				taken[spot] = here + 1
				spot += Vector2(here % 2, here / 2) * 0.32 * (1.0 if here else 0.0)
			var pawn: Node3D = _pawns[side][i]
			var target := _at(spot, 0.002)
			var flat := Vector2(pawn.position.x - target.x, pawn.position.z - target.z).length()
			var next := pawn.position.lerp(target, 1.0 - exp(-8.0 * delta))
			next.y = target.y + minf(flat * 0.6, 0.05)
			pawn.position = next
	_ring.visible = _chosen in can
	for i in 4:
		_marks[i].visible = i in can
		if i in can:
			var at: Vector3 = _pawns[data.turn][i].position
			_marks[i].position = at + Vector3.UP * 0.07
			if i == _chosen:
				_ring.position = at + Vector3.UP * 0.004


func _turn_die(delta: float) -> void:
	if data.rolls != _shown_die:
		_shown_die = data.rolls
		_roll_time = 0.5
		GameKit.sound(self, "things/sit", _board.global_position, -12.0, 2.4)
	_roll_time = maxf(_roll_time - delta, 0.0)
	var corner: float = 3.0 + 9.0 * data.turn
	_die.position = _at(Vector2(corner, corner), 0.024 + absf(sin(_roll_time * 14.0)) * _roll_time * 0.12)
	var faces := {0: Vector3.ZERO, 1: Vector3.ZERO, 6: Vector3(PI, 0, 0), 2: Vector3(0, 0, PI / 2), 5: Vector3(0, 0, -PI / 2), 3: Vector3(-PI / 2, 0, 0), 4: Vector3(PI / 2, 0, 0)}
	_die.rotation = faces[data.die] + Vector3(_roll_time * 17.0, _roll_time * 11.0, _roll_time * 13.0)


## Seated players look straight down at the board, their own side at the bottom.
func _use_camera() -> void:
	var mine := _seated()
	var above := mine >= 0 and _overhead
	if above:
		var far := _board.global_basis.z * (1.0 if mine == 0 else -1.0)
		_camera.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, far), _board.global_position + Vector3.UP * 1.55)
		if not _camera.current:
			_camera.make_current()
	elif _was_seated and _camera.current:
		Player.mine.view.camera.make_current()
	if mine >= 0 and not _was_seated:
		_overhead = true
	_was_seated = mine >= 0


func screen() -> Dictionary:
	var mine := _seated()
	if members.is_empty() or mine < 0 and Player.mine.global_position.distance_to(_board.global_position) > WATCH:
		return {}
	var views := "%s: other view   %s: stand up" % [key("view"), key("use")]
	match phase:
		&"open":
			return {"headline": "Ludo: waiting for a second player", "hint": views} if mine >= 0 else {}
		&"results":
			return {"headline": data.news}
	var turn: String = "Your turn" if data.turn == mine else "%s's turn" % NAMES[data.turn]
	var hint := ""
	if mine >= 0:
		hint = "You are %s.   %s" % [NAMES[mine], views]
		if data.turn == mine and data.stage == "roll":
			hint = "Click %s to roll the die.\n%s" % [key("fire"), hint]
		elif data.turn == mine and data.stage == "move":
			hint = "Pick a token with 1 to 4 or the mouse wheel, then click %s.\n%s" % [key("fire"), hint]
	return {"headline": "%s  (%d)\n%s" % [turn, ceili(data.left), data.news], "hint": hint}
