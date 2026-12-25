class_name ExplorationProps
extends RefCounted
## Builds the things of the search that stand in the world: puzzle props, night stones and watch towers.

const WOOD := preload("res://textures/weathered_brown_planks_diffuse.jpg")
const COLOURS: Array[Color] = [Color(0.6, 0.08, 0.05), Color(0.95, 0.68, 0.22), Color(0.12, 0.42, 0.22)]
const WINDS: Array[String] = ["north", "north east", "east", "south east", "south", "south west", "west", "north west"]
const SIGHTS := {
	"scope_shrine": ["only the high mountain", "pine slopes", "the sun rises over a hill with steam… something glints there!", "the river far away", "roofs of the village", "bamboo", "the dark forest", "snowy rocks"],
	"scope_bangla": ["the mosque", "rice fields", "the wide river", "cranes of the port", "open sea", "palm trees", "a tiny island in the sunset… something glints there!", "the old forest"],
}
const STAIR := 13.0          # metres of ground the stairs of a tower need


static func build(owner: Exploration) -> void:
	for puzzle: String in ExplorationSpots.PUZZLES:
		_puzzle(owner, puzzle)
	for i in ExplorationSpots.NIGHT_STONES.size():
		_night_stone(owner, i)
	for id: String in ExplorationSpots.LOOKOUTS:
		if ExplorationSpots.LOOKOUTS[id].has("tower"):
			_tower(owner, id)


## Where a player stands when on top of a lookout.
static func lookout_top(id: String) -> Vector3:
	var spot: Dictionary = ExplorationSpots.LOOKOUTS[id]
	if not spot.has("tower"):
		return spot.at
	return Vector3(spot.at.x, _ground(spot.at) + spot.tower, spot.at.z)


static func _ground(at: Vector3) -> float:
	return Terrain.current.height_at(at.x, at.z) if Terrain.current else at.y


static func _puzzle(owner: Exploration, puzzle: String) -> void:
	var rule: Dictionary = ExplorationSpots.PUZZLES[puzzle]
	var things: Array[Interactable] = []
	for i in rule.at.size():
		var thing := _thing(owner, "%s_%d" % [puzzle, i], rule.at[i])
		things.append(thing)
		match rule.prop:
			"bell": _bell(thing, COLOURS[i])
			"pot": _pot(thing, [1.0, 0.75, 0.55][i])
			"gong": _gong(thing)
			"lamp": _lamp(thing)
			"scope": _scope(thing)
		match rule.kind:
			"order", "both":
				thing.prompt = {"bell": "Ring the bell", "pot": "Tap the pot", "gong": "Strike the gong"}[rule.prop]
				thing.used.connect(func(_peer: int) -> void:
					ExplorationSounds.strike(owner, rule.prop, i, thing.global_position)
					owner.prop_used(puzzle, i))
			"lamps":
				thing.states = 4
				thing.prompt = "Light the lamp"
				thing.state_changed.connect(func(state: int, _instant: bool) -> void:
					_show_lights(thing, state + 1)
					owner.prop_turned(puzzle, things.map(func(t: Interactable) -> int: return t.state)))
				_show_lights(thing, 1)
			"scope":
				thing.states = WINDS.size()
				thing.prompt = "Turn the spyglass"
				thing.state_changed.connect(func(state: int, instant: bool) -> void:
					thing.get_node("Tube").rotation.y = -TAU * state / WINDS.size()
					if not instant and Player.mine and Player.mine.global_position.distance_to(thing.global_position) < 6.0:
						Hud.say("Looking %s: %s" % [WINDS[state], SIGHTS[puzzle][state]])
					owner.prop_turned(puzzle, [state]))


static func _thing(owner: Node3D, id: String, at: Vector3) -> Interactable:
	var thing := Interactable.new()
	thing.name = id
	thing.position = at
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.6
	shape.shape = ball
	shape.position.y = 0.9
	thing.add_child(shape)
	owner.add_child(thing)
	return thing


static func _night_stone(owner: Exploration, index: int) -> void:
	var thing := _thing(owner, "night_%d" % index, ExplorationSpots.NIGHT_STONES[index])
	thing.prompt = "Sit and wait for another time"
	var stone := _material(Color(0.42, 0.45, 0.47), 0.9)
	_cylinder(thing, 0.34, 0.45, 0.4, Vector3(0, 0.2, 0), stone)
	var moon := _material(Color(0.85, 0.88, 1.0), 0.4)
	moon.emission_enabled = true
	moon.emission = Color(0.45, 0.55, 0.9)
	_ball(thing, 0.13, Vector3(0, 0.52, 0), moon)
	thing.used.connect(func(_peer: int) -> void: owner.wait_for_other_time())


static func _bell(thing: Node3D, colour: Color) -> void:
	var wood := _wood()
	for x: float in [-0.38, 0.38]:
		_box(thing, Vector3(0.09, 1.5, 0.09), Vector3(x, 0.75, 0), wood)
	_box(thing, Vector3(1.0, 0.1, 0.14), Vector3(0, 1.52, 0), wood)
	var metal := _material(colour, 0.32, 0.8)
	_cylinder(thing, 0.13, 0.22, 0.34, Vector3(0, 1.18, 0), metal)
	_ball(thing, 0.13, Vector3(0, 1.35, 0), metal)
	_cylinder(thing, 0.02, 0.02, 0.2, Vector3(0, 0.93, 0), wood)


static func _pot(thing: Node3D, size: float) -> void:
	var clay := _material(Color(0.62, 0.28, 0.14), 0.75)
	_cylinder(thing, 0.46, 0.5, 0.06, Vector3(0, 0.03, 0), _material(Color(0.86, 0.82, 0.72), 0.9))        # white plinth marks the three
	_cylinder(thing, 0.175 * size, 0.165 * size, 0.06 * size, Vector3(0, 0.65 * size, 0), _material(COLOURS[0], 0.6))
	_ball(thing, 0.34 * size, Vector3(0, 0.31 * size, 0), clay)
	_cylinder(thing, 0.16 * size, 0.12 * size, 0.18 * size, Vector3(0, 0.68 * size, 0), clay)
	_cylinder(thing, 0.19 * size, 0.19 * size, 0.04, Vector3(0, 0.78 * size, 0), clay)


static func _gong(thing: Node3D) -> void:
	var wood := _wood()
	for x: float in [-0.6, 0.6]:
		_box(thing, Vector3(0.12, 1.8, 0.12), Vector3(x, 0.9, 0), wood)
	_box(thing, Vector3(1.5, 0.12, 0.18), Vector3(0, 1.82, 0), wood)
	var brass := _material(Color(0.75, 0.55, 0.2), 0.35, 0.85)
	var disc := _cylinder(thing, 0.45, 0.45, 0.06, Vector3(0, 1.15, 0), brass)
	disc.rotation.x = PI / 2
	_ball(thing, 0.11, Vector3(0, 1.15, 0.02), brass)
	for x: float in [-0.25, 0.25]:
		_box(thing, Vector3(0.015, 0.3, 0.015), Vector3(x, 1.62, 0), wood)


static func _lamp(thing: Node3D) -> void:
	var stone := _material(Color(0.27, 0.27, 0.24), 0.95)
	_box(thing, Vector3(0.45, 0.12, 0.45), Vector3(0, 0.06, 0), stone)
	_cylinder(thing, 0.09, 0.13, 0.7, Vector3(0, 0.47, 0), stone)
	_box(thing, Vector3(0.42, 0.08, 0.42), Vector3(0, 0.86, 0), stone)
	_box(thing, Vector3(0.3, 0.26, 0.3), Vector3(0, 1.03, 0), stone)
	_cylinder(thing, 0.04, 0.34, 0.2, Vector3(0, 1.26, 0), stone)
	var glow := _material(Color(1.0, 0.7, 0.3), 0.5)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.55, 0.15)
	glow.emission_energy_multiplier = 2.0
	for i in 4:
		var light := _ball(thing, 0.033, Vector3((i - 1.5) * 0.068, 1.03, 0.155), glow)
		light.name = "Light%d" % i


static func _show_lights(thing: Node3D, count: int) -> void:
	for i in 4:
		thing.get_node("Light%d" % i).visible = i < count


static func _scope(thing: Node3D) -> void:
	var wood := _wood()
	for i in 3:
		var leg := _cylinder(thing, 0.025, 0.035, 1.25, Vector3(cos(TAU * i / 3.0) * 0.2, 0.6, sin(TAU * i / 3.0) * 0.2), wood)
		leg.rotation = Vector3(sin(TAU * i / 3.0) * -0.3, 0, cos(TAU * i / 3.0) * 0.3)
	var tube := Node3D.new()
	tube.name = "Tube"
	tube.position.y = 1.28
	thing.add_child(tube)
	var brass := _material(Color(0.78, 0.6, 0.26), 0.3, 0.9)
	for part: Array in [[0.065, 0.5, -0.05], [0.085, 0.14, -0.34], [0.04, 0.2, 0.28]]:
		var piece := _cylinder(tube, part[0], part[0], part[1], Vector3(0, 0, part[2]), brass)
		piece.rotation.x = PI / 2


## A wooden platform on four posts with stairs on its south side.
static func _tower(owner: Node3D, id: String) -> void:
	var spot: Dictionary = ExplorationSpots.LOOKOUTS[id]
	var height: float = spot.tower
	var top := lookout_top(id)
	var body := StaticBody3D.new()
	body.name = "Tower_" + id
	body.position = Vector3(top.x, top.y - height, top.z)
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.set_meta("surface", "wood")
	owner.add_child(body)
	var wood := _wood()
	var floor_y := height - 0.08
	_solid(body, Vector3(3.6, 0.16, 3.6), Vector3(0, floor_y, 0), wood)
	for x: float in [-1.65, 1.65]:
		for z: float in [-1.65, 1.65]:
			_solid(body, Vector3(0.22, height + 4.0, 0.22), Vector3(x, height / 2.0 - 0.9, z), wood)
			_box(body, Vector3(0.14, 1.3, 0.14), Vector3(x, height + 1.7, z), wood)
	for side: Array in [[Vector3(3.5, 0.09, 0.09), Vector3(0, 1.0, -1.7)], [Vector3(0.09, 0.09, 3.5), Vector3(-1.7, 1.0, 0)], [Vector3(0.09, 0.09, 3.5), Vector3(1.7, 1.0, 0)]]:
		_solid(body, side[0], side[1] + Vector3(0, height, 0), wood)
		_box(body, side[0], side[1] + Vector3(0, height - 0.5, 0), wood)
	var roof := _cylinder(body, 0.05, 2.9, 1.2, Vector3(0, height + 2.9, 0), _material(Color(0.45, 0.3, 0.14), 0.95))
	(roof.mesh as CylinderMesh).radial_segments = 4
	roof.rotation.y = PI / 4
	for x: float in [-1.65, 1.65]:                # cross braces
		for lean: float in [-0.9, 0.9]:
			_box(body, Vector3(0.08, 4.1, 0.08), Vector3(x, height - 2.0, 0), wood).rotation.x = lean
	_stairs(body, height, wood)


static func _stairs(body: StaticBody3D, height: float, wood: Material) -> void:
	var foot_z := 1.8 + STAIR
	var at := body.position
	var foot_y := _ground(at + Vector3(0, 0, foot_z)) - at.y
	var run := Vector3(0, height - foot_y, -STAIR)
	var tilt := atan2(run.y, STAIR)
	var middle := Vector3(0, (height + foot_y) / 2.0, 1.8 + STAIR / 2.0)
	var ramp := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.4, 0.2, run.length() + 0.3)
	ramp.shape = shape
	ramp.position = middle - Vector3(0, cos(tilt), sin(tilt)) * 0.1
	ramp.rotation.x = tilt
	body.add_child(ramp)
	var steps := int(run.y / 0.24)
	for i in steps:
		var t := (i + 0.5) / steps
		_box(body, Vector3(1.4, 0.07, STAIR / steps + 0.06), Vector3(0, foot_y + run.y * t, foot_z - STAIR * t), wood)
	for x: float in [-0.72, 0.72]:
		_box(body, Vector3(0.09, 0.24, run.length()), middle + Vector3(x, -0.1, 0), wood).rotation.x = tilt
		_box(body, Vector3(0.07, 0.07, run.length()), middle + Vector3(x, 0.95, 0), wood).rotation.x = tilt
		for i in 6:
			var t := i / 5.0
			_box(body, Vector3(0.08, 1.0, 0.08), Vector3(x, foot_y + run.y * t + 0.45, foot_z - STAIR * t), wood)


static func _solid(body: StaticBody3D, size: Vector3, at: Vector3, material: Material) -> void:
	_box(body, size, at, material)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)


static func _wood() -> StandardMaterial3D:
	var material := _material(Color.WHITE, 0.85)
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.albedo_texture = WOOD
	material.albedo_color = Color(0.85, 0.8, 0.72)
	material.uv1_scale = Vector3.ONE * 0.6
	return material


static func _material(colour: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = rough
	material.metallic = metal
	return material


static func _part(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	mesh.material = material
	part.mesh = mesh
	part.position = at
	part.visibility_range_end = 600.0
	parent.add_child(part)
	return part


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(parent, mesh, at, material)


static func _cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 20
	mesh.rings = 1
	return _part(parent, mesh, at, material)


static func _ball(parent: Node3D, radius: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return _part(parent, mesh, at, material)
