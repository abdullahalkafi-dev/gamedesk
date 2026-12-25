class_name Zone
extends Node3D
## Root of a place on the island. Its origin is the zone's position in layout.json, on flat ground.
## Put small things (furniture, clutter, indoor lamps) under a child called "Near": it exists only while a player is close.

@export var title := ""
@export var near_distance := 160.0

@onready var _near: Node3D = get_node_or_null("Near")

var _wait := 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if not _near or _wait > 0.0:
		return
	_wait = 0.4
	var camera := get_viewport().get_camera_3d()
	if camera:
		var show_it := camera.global_position.distance_to(global_position) < near_distance + (15.0 if _near.visible else 0.0)
		if show_it != _near.visible:
			_near.visible = show_it
			_near.process_mode = Node.PROCESS_MODE_INHERIT if show_it else Node.PROCESS_MODE_DISABLED
