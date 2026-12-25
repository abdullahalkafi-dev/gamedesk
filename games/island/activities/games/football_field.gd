class_name FootballField
extends Node3D
## The pitch: lines painted on the ground, goals with nets that shake, and low ropes that keep the ball in.
## Only the ball collides with the ropes and nets; people step over them.

const LAYER := 64                      # what only the ball hits
const DEPTH := 1.3
const ROPE := 0.75
const NET_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;
uniform vec3 hit;
uniform float since = 10.0;
void vertex() {
	VERTEX.x += 0.45 * exp(-distance(VERTEX, hit) * 1.3) * exp(-since * 2.6) * cos(since * 17.0);
}
void fragment() {
	ALBEDO = vec3(0.72);
	ALPHA = 0.85;
}"

var posts: StaticBody3D                # posts and crossbars, so the ball can ring off them
var nets: Array[StaticBody3D] = []

var _net_materials: Array[ShaderMaterial] = []
var _since := [10.0, 10.0]
var _goals: Array[Node3D] = []


func _ready() -> void:
	var half_long := Football.HALF_LONG
	var half_wide := Football.HALF_WIDE
	_paint_lines()
	posts = _body()
	var walls := _body()
	for side: float in [-1.0, 1.0]:
		_goal(side)
		_wall(walls, Vector3(0, 0.6, side * (half_wide + 0.5)), Vector3(half_long * 2.0 + 1.0, 1.2, 0.2))
		var length := half_wide + 0.5 - Football.GOAL_HALF
		for end: float in [-1.0, 1.0]:
			_wall(walls, Vector3(side * (half_long + 0.5), 0.6, end * (Football.GOAL_HALF + length / 2.0)), Vector3(0.2, 1.2, length))
	var rope := GameKit.paint(Color(0.85, 0.74, 0.5), 0.9)
	for side: float in [-1.0, 1.0]:
		var z := side * (half_wide + 0.5)
		for i in 7:
			var x := -half_long - 0.5 + i * (half_long * 2.0 + 1.0) / 6.0
			GameKit.rod(self, 0.045, 0.035, ROPE + 0.1, GameKit.wood(), Vector3(x, (ROPE + 0.1) / 2.0, z))
			if i < 6:
				GameKit.bunting(self, Vector3(x, ROPE, z), Vector3(x + (half_long * 2.0 + 1.0) / 6.0, ROPE, z), 8)
		for end: float in [-1.0, 1.0]:
			var x := side * (half_long + 0.5)
			var from := Vector3(x, ROPE, end * Football.GOAL_HALF)
			var to := Vector3(x, ROPE, end * (half_wide + 0.5))
			GameKit.rod(self, 0.012, 0.012, from.distance_to(to), rope, (from + to) / 2.0, Vector3(PI / 2.0, 0, 0))
		GameKit.rod(self, 0.05, 0.04, 2.8, GameKit.wood(), Vector3(side * (half_long + 0.5), 1.4, -half_wide - 0.5))
		GameKit.lamp(self, Vector3(side * (half_long + 0.5), 2.9, -half_wide - 0.5), 6.0, 24.0)
		GameKit.rod(self, 0.05, 0.04, 2.8, GameKit.wood(), Vector3(side * (half_long + 0.5), 1.4, half_wide + 0.5))
		GameKit.lamp(self, Vector3(side * (half_long + 0.5), 2.9, half_wide + 0.5), 6.0, 24.0)


func _body() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	add_child(body)
	return body


func _wall(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	body.add_child(shape)


## A chalk picture of the lines, projected onto the ground.
func _paint_lines() -> void:
	const PIXELS := 40.0                       # a metre
	var half := Vector2(Football.HALF_LONG, Football.HALF_WIDE)
	var size := (half + Vector2.ONE) * 2.0
	var image := Image.create_empty(int(size.x * PIXELS), int(size.y * PIXELS), false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	var dot := func(p: Vector2) -> void:
		var centre := (p + size / 2.0) * PIXELS
		for y in range(-2, 3):
			for x in range(-2, 3):
				var at := Vector2i(centre) + Vector2i(x, y)
				if Rect2i(Vector2i.ZERO, image.get_size()).has_point(at):
					var chalk := clampf(0.86 + noise.get_noise_2d(at.x, at.y) * 0.45, 0.3, 1.0)
					image.set_pixelv(at, Color(0.93, 0.93, 0.88, chalk))
	var line := func(from: Vector2, to: Vector2) -> void:
		var steps := int(from.distance_to(to) * PIXELS / 2.0) + 1
		for i in steps + 1:
			dot.call(from.lerp(to, float(i) / steps))
	var arc := func(centre: Vector2, radius: float, from: float, to: float) -> void:
		var steps := int(absf(to - from) * radius * PIXELS / 2.0) + 1
		for i in steps + 1:
			dot.call(centre + Vector2.from_angle(lerpf(from, to, float(i) / steps)) * radius)
	for y: float in [-half.y, half.y]:
		line.call(Vector2(-half.x, y), Vector2(half.x, y))
	for x: float in [-half.x, 0.0, half.x]:
		line.call(Vector2(x, -half.y), Vector2(x, half.y))
	arc.call(Vector2.ZERO, 2.5, 0.0, TAU)
	arc.call(Vector2.ZERO, 0.12, 0.0, TAU)
	for side: float in [-1.0, 1.0]:
		var edge := side * half.x
		var box := side * (half.x - 4.0)
		line.call(Vector2(box, -4.5), Vector2(box, 4.5))
		for y: float in [-4.5, 4.5]:
			line.call(Vector2(edge, y), Vector2(box, y))
		arc.call(Vector2(side * (half.x - 3.0), 0), 0.1, 0.0, TAU)
		for y: float in [-half.y, half.y]:
			var start := Vector2(-side, -signf(y)).angle()
			arc.call(Vector2(edge, y), 0.6, start - PI / 4.0, start + PI / 4.0)
	image.generate_mipmaps()
	var decal := Decal.new()
	decal.texture_albedo = ImageTexture.create_from_image(image)
	decal.size = Vector3(size.x, 0.24, size.y)
	decal.upper_fade = 0.05
	decal.lower_fade = 0.05
	add_child(decal)


## Posts, crossbar and net. The goal's own +X points away from the pitch.
func _goal(side: float) -> void:
	var goal := Node3D.new()
	goal.position.x = side * Football.HALF_LONG
	goal.rotation.y = 0.0 if side > 0.0 else PI
	add_child(goal)
	_goals.append(goal)
	var white := GameKit.paint(Color(0.93, 0.93, 0.9), 0.4)
	var wide := Football.GOAL_HALF
	var high := Football.GOAL_HIGH
	for z: float in [-wide, wide]:
		GameKit.rod(goal, 0.065, 0.065, high, white, Vector3(0, high / 2.0, z))
		GameKit.rod(goal, 0.03, 0.03, DEPTH, white, Vector3(DEPTH / 2.0, 0.03, z), Vector3(0, 0, PI / 2.0))
	GameKit.rod(goal, 0.065, 0.065, wide * 2.0 + 0.13, white, Vector3(0, high, 0), Vector3(PI / 2.0, 0, 0))
	_wall(posts, goal.position + Vector3(0, high, 0), Vector3(0.14, 0.14, wide * 2.0))
	for z: float in [-wide, wide]:
		_wall(posts, goal.position + Vector3(0, high / 2.0, z * side), Vector3(0.13, high, 0.13))
	var net := _body()
	nets.append(net)
	_wall(net, goal.position + Vector3(side * DEPTH, high / 2.0, 0), Vector3(0.1, high, wide * 2.0))
	_wall(net, goal.position + Vector3(side * DEPTH / 2.0, high + 0.05, 0), Vector3(DEPTH, 0.1, wide * 2.0))
	for z: float in [-wide, wide]:
		_wall(net, goal.position + Vector3(side * DEPTH / 2.0, high / 2.0, z * 1.03), Vector3(DEPTH, high, 0.1))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_LINES)
	var back_top := high * 0.82
	_mesh_of(tool, Vector3(DEPTH, 0, -wide), Vector3(0, 0, wide * 2.0), Vector3(0, back_top, 0))
	_mesh_of(tool, Vector3(DEPTH, back_top, -wide), Vector3(0, 0, wide * 2.0), Vector3(-DEPTH, high - back_top, 0))
	for z: float in [-wide, wide]:
		_mesh_of(tool, Vector3(0, 0, z), Vector3(DEPTH, 0, 0), Vector3(0, back_top, 0))
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = NET_SHADER
	_net_materials.append(material)
	GameKit.add(goal, tool.commit(), material)


## A square mesh of cords over the rectangle from `corner` along `u` and `v`.
func _mesh_of(tool: SurfaceTool, corner: Vector3, u: Vector3, v: Vector3) -> void:
	const CELL := 0.13
	var across := maxi(int(u.length() / CELL), 1)
	var up := maxi(int(v.length() / CELL), 1)
	for i in across + 1:
		for j in up + 1:
			var p := corner + u * (float(i) / across) + v * (float(j) / up)
			if i < across:
				tool.add_vertex(p)
				tool.add_vertex(p + u / across)
			if j < up:
				tool.add_vertex(p)
				tool.add_vertex(p + v / up)


## Shakes the net where the ball hit it.
func shake(at: Vector3) -> void:
	var i := 0 if at.x < global_position.x else 1
	_net_materials[i].set_shader_parameter("hit", _goals[i].to_local(at))
	_since[i] = 0.0


func _process(delta: float) -> void:
	for i in 2:
		if _since[i] < 3.0:
			_since[i] += delta
			_net_materials[i].set_shader_parameter("since", _since[i])
