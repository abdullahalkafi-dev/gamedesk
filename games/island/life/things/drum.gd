extends "res://life/thing.gd"
## A big festival drum on its stand: every beat is heard by all.

var _head: Node3D


func _ready() -> void:
	prompt = "Beat the drum"
	super()
	_head = Node3D.new()
	_head.position.y = 0.95
	add_child(_head)
	rod(_head, 0.42, 0.6, Vector3.ZERO, RED, Vector3(PI / 2, 0, 0))
	for z: float in [-0.31, 0.31]:
		rod(_head, 0.45, 0.05, Vector3(0, 0, z), DARK, Vector3(PI / 2, 0, 0))
		rod(_head, 0.39, 0.06, Vector3(0, 0, z * 1.01), PAPER, Vector3(PI / 2, 0, 0))
	for x: float in [-0.34, 0.34]:
		box(self, Vector3(0.07, 0.75, 0.07), Vector3(x, 0.34, 0), WOOD, Vector3(0, 0, -x * 0.5))
		box(self, Vector3(0.07, 0.07, 0.72), Vector3(x * 1.45, 0.035, 0), WOOD)
	rod(self, 0.022, 0.42, Vector3(0.55, 0.3, 0.28), BAMBOO, Vector3(0.25, 0, 0.15))
	reach(Vector3(0, 0.95, 0.4), 0.55)
	solid(Vector3(0.95, 1.4, 0.75), Vector3(0, 0.7, 0))
	used.connect(func(_peer: int) -> void:
		Synth.play(self, "drum", 4.0, Vector3.UP, 120.0)
		var tween := create_tween()
		tween.tween_property(_head, "scale", Vector3.ONE * 1.07, 0.04)
		tween.tween_property(_head, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC))
