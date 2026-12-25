extends HauntedHouse
## The abandoned zamindar mansion, home of the Nishi, who calls people by their names.

const GATE := Vector3(7.5, 0.0, 43.0)
## The rooms are deep: a dim pool at each lamp marker keeps their shapes readable by torch.
const MOONLIGHT := Color(0.5, 0.62, 0.95)
const EMBER := Color(1.0, 0.6, 0.3)           # down in the cellar no moon reaches
const CELLAR := 2.6                           # markers lower than this are in the cellar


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
			play_at(&"door_creak" if door.state == 1 else &"things/door_close", at, -2.0)
			creak.emit(at))
	for marker in _poses("Lamp_"):
		var light := OmniLight3D.new()
		light.light_color = EMBER if marker.position.y < CELLAR else MOONLIGHT
		light.light_energy = 0.45
		light.omni_range = 7.0
		light.distance_fade_enabled = true
		light.distance_fade_begin = 22.0
		light.distance_fade_length = 10.0
		_add_near(light, marker.position)
	open_for_play(Transform3D(Basis.IDENTITY, GATE))
