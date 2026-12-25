class_name Places
extends Node3D
## Puts every place from layout.json that has a scene (zones/<id>/<id>.tscn) on the island.

static var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/layout.json"))


func _ready() -> void:
	for id: String in layout.zones:
		var path := "res://zones/%s/%s.tscn" % [id, id]
		if ResourceLoader.exists(path):
			var place: Node3D = (load(path) as PackedScene).instantiate()
			place.position = position_of(id)
			add_child(place)


static func position_of(id: String) -> Vector3:
	var zone: Dictionary = layout.zones[id]
	return Vector3(zone.pos[0], zone.y, zone.pos[1])
