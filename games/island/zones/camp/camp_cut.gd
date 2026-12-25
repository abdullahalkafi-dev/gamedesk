extends Node3D
## A place where the two fences can be cut. The cut is shared: everybody sees the same hole.

signal opened

var intact: Array[Node3D] = []
var torn: Array[Node3D] = []
var shapes: Array[CollisionShape3D] = []
var link: NavigationLink3D

@onready var use: Interactable = $Use


func _ready() -> void:
	add_to_group("fence_cut")
	use.state_changed.connect(_on_state_changed)


func is_cut() -> bool:
	return use.state == 1


func _on_state_changed(state: int, _instant: bool) -> void:
	var cut := state == 1
	for node: Node3D in intact:
		node.visible = not cut
	for node: Node3D in torn:
		node.visible = cut
	for shape: CollisionShape3D in shapes:
		shape.set_deferred("disabled", cut)
	link.enabled = cut
	use.enabled = not cut
	if cut:
		opened.emit()
