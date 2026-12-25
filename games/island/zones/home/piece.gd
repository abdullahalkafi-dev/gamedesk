extends "res://zones/japan/piece.gd"
## A model that also uses the materials of the shared house and the lighthouse.

const OwnMats := preload("res://zones/home/mats.gd")

## What feet sound like on this model; empty means stone.
@export var surface := &""


func _solid(boxes: Array) -> void:
	super(boxes)
	if surface and not boxes.is_empty():
		get_child(get_child_count() - 1).set_meta("surface", surface)


func _show(source: Node) -> void:
	for found: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		OwnMats.apply(found.mesh)
	super(source)


func _door(spec: Dictionary, id: String) -> void:
	super(spec, id)
	var door: Interactable = get_child(get_child_count() - 1)
	var sound := AudioStreamPlayer3D.new()
	sound.bus = &"Effects"
	sound.max_distance = 25.0
	sound.position.y = 1.0
	door.add_child(sound)
	var paper: bool = spec.panel in ["shoji", "fusuma"]
	door.state_changed.connect(func(value: int, instant: bool) -> void:
		if instant:
			return
		var file := "shoji" if paper else ("door_open" if value else "door_close")
		sound.stream = load("res://audio/things/%s.ogg" % file)
		sound.play())
