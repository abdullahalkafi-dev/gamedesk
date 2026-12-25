class_name GunCaches
extends Node3D
## The guns that lie about during an Island Hunt. The host picks spots on the roads inside the first
## circle; every PC builds the same things, and whoever presses F first gets the gun.

signal taken(index: int, peer: int)

const REACH_OF_CENTRE := 450.0
const APART := 35.0
const FEWEST := 10
const MOST := 18
const SEEN_FROM := 140.0

var spots := PackedVector3Array()
var guns: Array[StringName] = []
var gone: Array[int] = []

var _things: Array[Node3D] = []


## The guns turn slowly, so that they catch the eye and show their shape.
func _process(delta: float) -> void:
	for thing: Node3D in _things:
		if thing.visible:
			(thing.get_child(0) as Node3D).rotate_y(delta * 1.2)


## Host: somewhere to put the guns of a new hunt.
static func pick(centre: Vector2, friends: int) -> PackedVector3Array:
	var roads: Array = JSON.parse_string(FileAccess.get_file_as_string(Terrain.FOLDER + "roads.json")).roads
	var points: Array[Vector3] = []
	for road: Dictionary in roads:
		for p: Array in road.points:
			if Vector2(p[0], p[2]).distance_to(centre) < REACH_OF_CENTRE:
				points.append(Vector3(p[0], p[1], p[2]))
	points.shuffle()
	var picked := PackedVector3Array()
	var wanted := clampi(friends * 2 + 4, FEWEST, MOST)
	for point: Vector3 in points:
		if picked.size() >= wanted:
			break
		if Array(picked).all(func(other: Vector3) -> bool: return other.distance_to(point) >= APART):
			picked.append(point)
	return picked


func lay(spots_: PackedVector3Array, guns_: Array, gone_: Array) -> void:
	clear()
	spots = spots_
	guns.assign(guns_)
	for i in spots.size():
		_things.append(_make(i))
	for index: int in gone_:
		take(index)


func take(index: int) -> void:
	if index >= _things.size() or index in gone:
		return
	gone.append(index)
	_things[index].hide()
	_things[index].get_node("Use").enabled = false


func clear() -> void:
	for thing: Node3D in _things:
		remove_child(thing)
		thing.queue_free()
	_things.clear()
	spots = PackedVector3Array()
	guns.clear()
	gone.clear()


func _make(i: int) -> Node3D:
	var thing := Node3D.new()
	thing.name = "Gun_%d" % i
	thing.position = spots[i]
	var view := GunView.new()
	view.position.y = 0.75
	view.rotation = Vector3(0, i * 2.4, 0)
	view.scale = Vector3.ONE * 1.4
	thing.add_child(view)
	view.show_gun(guns[i], 0, &"iron")
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.42
	mesh.outer_radius = 0.5
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = IslandUI.GOLD
	mesh.material = material
	ring.mesh = mesh
	ring.position.y = 0.08
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visibility_range_end = SEEN_FROM
	thing.add_child(ring)
	var use := Interactable.new()
	use.name = "Use"
	use.prompt = "Take the %s" % load("res://weapons/%s.tres" % guns[i]).display_name
	use.position.y = 0.7
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.6
	use.add_child(shape)
	use.used.connect(func(peer: int) -> void: taken.emit(i, peer))
	thing.add_child(use)
	add_child(thing)
	return thing
