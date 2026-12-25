extends "res://life/thing.gd"
## A bamboo garden with a little gate that opens and closes for everybody.

const HALF := 1.6                      # half the side of the fenced square
const WIDE := 1.2                      # of the gate

var _leaf := AnimatableBody3D.new()


func _ready() -> void:
	states = 2
	prompt = "Open the gate"
	super()
	_fence(Vector3(-HALF, 0, -HALF), Vector3(HALF, 0, -HALF))
	_fence(Vector3(-HALF, 0, -HALF), Vector3(-HALF, 0, HALF))
	_fence(Vector3(HALF, 0, -HALF), Vector3(HALF, 0, HALF))
	_fence(Vector3(-HALF, 0, HALF), Vector3(-WIDE / 2.0, 0, HALF))
	_fence(Vector3(WIDE / 2.0, 0, HALF), Vector3(HALF, 0, HALF))
	_leaf.sync_to_physics = false
	_leaf.collision_mask = 0
	_leaf.position = Vector3(-WIDE / 2.0, 0, HALF)
	add_child(_leaf)
	for y: float in [0.3, 0.75]:
		box(_leaf, Vector3(WIDE, 0.06, 0.04), Vector3(WIDE / 2.0, y, 0), WOOD)
	for i in 6:
		rod(_leaf, 0.028, 0.9, Vector3(0.1 + i * 0.2, 0.47, 0.035), BAMBOO)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(WIDE, 1.0, 0.1)
	shape.position = Vector3(WIDE / 2.0, 0.5, 0)
	_leaf.add_child(shape)
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for i in 26:
		var at := Vector3(random.randf_range(-HALF, HALF) * 0.82, 0, random.randf_range(-HALF, HALF) * 0.82)
		var tall := random.randf_range(0.18, 0.42)
		rod(self, 0.012, tall, at + Vector3.UP * tall / 2.0, Color(0.16, 0.34, 0.1))
		var head := SphereMesh.new()
		head.radius = 0.07
		head.height = 0.09
		part(self, head, at + Vector3.UP * tall, [Color(0.95, 0.5, 0.1), Color(0.9, 0.82, 0.2), Color(0.8, 0.12, 0.2)][i % 3])
	reach(Vector3(0, 0.7, HALF), 0.6)
	state_changed.connect(_swing)


func _fence(from: Vector3, to: Vector3) -> void:
	var along := to - from
	var turn := Vector3(0, atan2(-along.z, along.x), 0)
	var middle := (from + to) / 2.0
	for y: float in [0.35, 0.8]:
		box(self, Vector3(along.length(), 0.05, 0.035), middle + Vector3.UP * y, WOOD, turn)
	for i in int(along.length() / 0.22) + 1:
		rod(self, 0.03, 0.95, from + along.normalized() * i * 0.22 + Vector3.UP * 0.47, BAMBOO)
	var body := StaticBody3D.new()
	body.set_meta("surface", &"wood")
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(along.length(), 1.0, 0.1)
	shape.position = middle + Vector3.UP * 0.5
	shape.rotation = turn
	body.add_child(shape)
	add_child(body)


func _swing(value: int, instant: bool) -> void:
	prompt = "Close the gate" if value else "Open the gate"
	var turn := value * 1.9
	if instant:
		_leaf.rotation.y = turn
		return
	ThingSound.play(self, "door_open" if value else "door_close", -10.0, Vector3(0, 0.6, HALF))
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(_leaf, "rotation:y", turn, 0.6)
