extends Node3D
## Small moving things of the place it belongs to: flags, steam, birds, fish and a sleeping cat.

const Flag := preload("res://zones/life/flag.gd")
const Steam := preload("res://zones/life/steam.gd")
const Swarm := preload("res://zones/life/swarm.gd")
const Cat := preload("res://zones/life/cat.gd")


func _ready() -> void:
	match get_parent().scene_file_path.get_file().get_basename():
		"port":
			_put(Flag.new(), Vector3(-63, 0.1, -20))
			_put(Flag.new(), Vector3(-63, 0.1, 0))
			_birds(Vector3(20, 14, 40), 9, 18.0)
		"bazaar":
			_put(Cat.new(), Vector3(-9.77, 0.5, -8.74))
			_birds(Vector3(0, 13, 0), 6, 14.0)
		"bangla":
			_put(Steam.new(), Vector3(8.83, 1.46, 10.96))
		"japan":
			_put(Steam.new(), Vector3(-12.41, 1.5, 7.57))
			var fish := Swarm.new()
			fish.count = 7
			fish.radius = 2.4
			_put(fish, Vector3(22, 0.162, 43))


func _put(thing: Node3D, at: Vector3) -> void:
	thing.position = at
	add_child(thing)


func _birds(at: Vector3, count: int, radius: float) -> void:
	var birds := Swarm.new()
	birds.bird = true
	birds.count = count
	birds.radius = radius
	_put(birds, at)
