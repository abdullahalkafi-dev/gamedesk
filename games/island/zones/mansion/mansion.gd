extends HauntedHouse
## The abandoned zamindar mansion, home of the Nishi, who calls people by their names.

const GATE := Vector3(5.6, 0.0, 41.0)


func _ready() -> void:
	super()
	ghost_kind = "nishi"
	$Collision.set_meta("surface", &"wood")
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i)
			if material:
				var path := "res://zones/mansion/materials/%s.tres" % material.resource_name
				if ResourceLoader.exists(path):
					mesh.set_surface_override_material(i, load(path))
	for door: Interactable in $Near/Doors.get_children():
		door.creak.connect(func(at: Vector3) -> void:
			play_at(&"things/door_open" if door.state == 1 else &"things/door_close", at, -2.0)
			creak.emit(at))
	open_for_play(Transform3D(Basis.IDENTITY, GATE))
