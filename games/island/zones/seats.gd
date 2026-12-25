extends Node3D
## Puts places to sit on the benches, chairs, beds, steps and stools of the place it belongs to.

# model -> [x, seat top, z, way the sitter faces in degrees (0 is the model's +Z), drop to the feet]
const SPOTS := {
	"bench_park": [[-0.42, 0.45, 0.0, 0], [0.42, 0.45, 0.0, 0]],
	"japan/bench": [[-0.45, 0.45, 0.0, 0], [0.45, 0.45, 0.0, 0]],
	"chair": [[0.0, 0.45, -0.02, 0]],
	"charpoy": [[-0.45, 0.42, 0.28, 0], [0.45, 0.42, -0.28, 180]],
	"banyan_seat": [[0.0, 0.5, 2.62, 0], [1.85, 0.5, 1.85, 45], [2.62, 0.5, 0.0, 90], [1.85, 0.5, -1.85, 135],
		[0.0, 0.5, -2.62, 180], [-1.85, 0.5, -1.85, 225], [-2.62, 0.5, 0.0, 270], [-1.85, 0.5, 1.85, 315]],
	"carrom_table": [[0.0, 0.45, -0.88, 0], [-0.88, 0.45, 0.0, 90], [0.0, 0.45, 0.88, 180], [0.88, 0.45, 0.0, 270]],
	"ludo_table": [[0.0, 0.45, -0.76, 0], [0.0, 0.45, 0.76, 180]],
	"tea_stall": [[-1.05, 0.45, 2.12, 180], [1.15, 0.45, 2.12, 180]],
	"stage": [[-3.0, 0.45, 3.18, 0, 0.45], [-1.0, 0.45, 3.18, 0, 0.45], [1.0, 0.45, 3.18, 0, 0.45], [3.0, 0.45, 3.18, 0, 0.45]],
	"japan/stage": [[-2.2, 0.55, 2.75, 0, 0.55], [0.0, 0.55, 2.75, 0, 0.55], [2.2, 0.55, 2.75, 0, 0.55]],
	"japan/stall_ramen": [[-0.9, 0.65, 1.42, 180], [0.0, 0.65, 1.42, 180], [0.9, 0.65, 1.42, 180]],
	"japan/stall_dango": [[-0.9, 0.65, 1.42, 180], [0.0, 0.65, 1.42, 180], [0.9, 0.65, 1.42, 180]],
	"ghat": [[-0.8, -0.8, 1.5, 0, 0.2], [0.8, -0.8, 1.5, 0, 0.2]],
}


func _ready() -> void:
	var count := 0
	for thing: Node in get_parent().find_children("*", "Node3D", true, false):
		var model: Variant = thing.get("model")
		var key: String = model if model is String else thing.scene_file_path.get_file().get_basename()
		if not SPOTS.has(key):
			continue
		var places: Array = []
		if model is String:
			places = thing.get("copies")
		if places.is_empty():
			places = [Transform3D.IDENTITY]
		for place: Transform3D in places:
			for spec: Array in SPOTS[key]:
				var spot := SitSpot.new()
				spot.name = "Sit%d" % count
				count += 1
				if spec.size() > 4:
					spot.drop = spec[4]
				add_child(spot)
				var local := Transform3D(Basis(Vector3.UP, deg_to_rad(spec[3])), Vector3(spec[0], spec[1] - SitSpot.SEAT_HEIGHT, spec[2]))
				spot.global_transform = (thing as Node3D).global_transform * place * local
