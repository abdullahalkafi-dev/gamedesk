class_name ShootingRange
extends Node3D
## A 60 second shooting challenge: targets pop up, quick hits in a row multiply the score.
## Place it where the shooter stands, facing -Z; press the button on the post to start.

signal progress(seconds_left: float, score: int, combo: int)
signal scored(points: int, at: Vector3, head: bool)
signal finished(results: Dictionary)

const DURATION := 60.0
const UP_TIME := 3.2
const BODY_POINTS := 10
const HEAD_POINTS := 25
const COMBO_STEP := 0.25
const MAX_MULTIPLIER := 3.0
## Where the targets stand, and how far each slides.
const SPOTS: Array[Array] = [
	[Vector3(-3, 0, -10), 0.0], [Vector3(3, 0, -12), 0.0], [Vector3(0, 0, -16), 2.5], [Vector3(-5, 0, -22), 0.0],
	[Vector3(5, 0, -25), 0.0], [Vector3(-1.5, 0, -30), 3.0], [Vector3(2.5, 0, -38), 0.0], [Vector3(-4, 0, -45), 2.0],
]

var running := false
var time_left := 0.0
var score := 0
var combo := 0
var best_combo := 0
var knocked := 0
var headshots := 0
var _targets: Array[RangeTarget] = []
var _up := {}
var _next_pop := 0.0


func _ready() -> void:
	for spot in SPOTS:
		var target: RangeTarget = load("res://weapons/target.tscn").instantiate()
		target.position = spot[0]
		target.slide = spot[1]
		target.standing = false
		target.comes_back = 0.0
		add_child(target)
		target.knocked.connect(_on_knocked.bind(target))
		_targets.append(target)
	add_child(_make_button())


func start() -> void:
	if running:
		return
	running = true
	time_left = DURATION
	score = 0
	combo = 0
	best_combo = 0
	knocked = 0
	headshots = 0
	_up.clear()
	_next_pop = 1.0
	for target in _targets:
		target.drop()
	Effects.of(self).sound("range_start")


func _process(delta: float) -> void:
	if not running:
		return
	time_left = maxf(time_left - delta, 0.0)
	_next_pop -= delta
	for target: RangeTarget in _up.keys():
		_up[target] -= delta
		if _up[target] <= 0.0:
			_up.erase(target)
			target.drop()
			combo = 0
	# More targets at once as the minute goes on.
	var wanted := 1 + int((DURATION - time_left) / 22.0)
	if _next_pop <= 0.0 and _up.size() < wanted:
		_pop()
	progress.emit(time_left, score, combo)
	get_tree().call_group("gun_hud", "show_range", time_left, score, combo)
	if time_left <= 0.0:
		_end()


func _pop() -> void:
	var free := _targets.filter(func(t: RangeTarget) -> bool: return not t.standing)
	var target: RangeTarget = free.pick_random()
	target.raise()
	_up[target] = UP_TIME
	_next_pop = 0.45


func _on_knocked(part: StringName, target: RangeTarget) -> void:
	if not running:
		return
	_up.erase(target)
	knocked += 1
	combo += 1
	best_combo = maxi(best_combo, combo)
	var head := part == &"head"
	if head:
		headshots += 1
	var multiplier := minf(1.0 + (combo - 1) * COMBO_STEP, MAX_MULTIPLIER)
	var points := roundi((HEAD_POINTS if head else BODY_POINTS) * multiplier)
	score += points
	var at := target.global_position + Vector3.UP * 1.6
	scored.emit(points, at, head)
	get_tree().call_group("gun_hud", "popup", "+%d" % points, at, head)


func _end() -> void:
	running = false
	for target in _targets:
		target.drop()
	var results := {"score": score, "knocked": knocked, "headshots": headshots, "best_combo": best_combo}
	Effects.of(self).sound("range_end")
	finished.emit(results)
	get_tree().call_group("gun_hud", "show_results", results)


func _make_button() -> StaticBody3D:
	var post := StaticBody3D.new()
	post.position = Vector3(1.4, 0, -0.6)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.14, 1.05, 0.14)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.12, 0.13, 0.14)
	paint.metallic = 0.6
	paint.roughness = 0.45
	box.material = paint
	mesh.mesh = box
	mesh.position.y = 0.525
	post.add_child(mesh)
	var knob := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.055
	disc.bottom_radius = 0.07
	disc.height = 0.05
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.75, 0.05, 0.03)
	red.roughness = 0.3
	disc.material = red
	knob.mesh = disc
	knob.position.y = 1.075
	post.add_child(knob)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = box.size
	shape.position = mesh.position
	post.add_child(shape)
	var use := Interactable.new()
	use.name = "Use"
	use.prompt = "Start the shooting challenge"
	var reach := CollisionShape3D.new()
	reach.shape = SphereShape3D.new()
	reach.shape.radius = 0.35
	reach.position.y = 1.0
	use.add_child(reach)
	use.used.connect(func(_peer: int) -> void: start())
	post.add_child(use)
	return post
