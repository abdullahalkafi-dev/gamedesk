extends Zone
## The mansion exposes local hiding, search, patrol and escape poses to the horror rules.

signal creak(position: Vector3)


func _ready() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i)
			if material:
				var path := "res://zones/mansion/materials/%s.tres" % material.resource_name
				if ResourceLoader.exists(path):
					mesh.set_surface_override_material(i, load(path))
	for door: Interactable in $Near/Doors.get_children():
		door.creak.connect(func(at: Vector3) -> void: creak.emit(at))


func _poses(prefix: String) -> Array[Marker3D]:
	var result: Array[Marker3D] = []
	for marker: Marker3D in $Markers.get_children():
		if marker.name.begins_with(prefix):
			result.append(marker)
	return result


func items() -> Array[Marker3D]:
	return _poses("Item_")


func hides() -> Array[Marker3D]:
	return _poses("Hide_")


func patrols() -> Array[Marker3D]:
	return _poses("Patrol_")


func ghost_spawns() -> Array[Marker3D]:
	return _poses("GhostSpawn_")


func starts() -> Array[Marker3D]:
	return _poses("Start_")


func exits() -> Array[Marker3D]:
	return _poses("Exit_")
