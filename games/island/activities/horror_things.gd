class_name HorrorThings
extends RefCounted
## The things of a night as they stand in the house: lost things, batteries, salt, tools, chests and drawers,
## the locks on doors, the back way out and the bell. It builds them once and shows what the board says.

var night: HorrorNight
var items: Array[Interactable] = []
var batteries: Array[Interactable] = []
var salt: Array[Interactable] = []
var tools := {}                      # tool -> Interactable
var boxes: Array[Interactable] = []
var locks: Array[Interactable] = []  # on doors
var back := {}                       # tool -> Interactable
var hides: Array[Interactable] = []
var altar: Interactable
var bell: Interactable

var _gate: Node3D
var _wards: Node3D
var _iron := _material(Color(0.11, 0.12, 0.13), 0.55, 0.7)
var _brass := _material(Color(0.62, 0.44, 0.18), 0.35, 0.85)
var _wood := _material(Color(0.16, 0.09, 0.05), 0.8, 0.0)
var _old_wood := _material(Color(0.27, 0.19, 0.11), 0.9, 0.0)
var _red := _material(Color(0.36, 0.05, 0.03), 0.6, 0.1)
var _white := _material(Color(0.8, 0.8, 0.78), 0.9, 0.0)


func _init(for_night: HorrorNight) -> void:
	night = for_night
	var house := night.house
	for i in HorrorRules.WANTED:
		var item := night.thing("Item%d" % i, "Take it", Vector3(0.7, 0.9, 0.7))
		item.used.connect(night.take_item.bind(i))
		_glint(item)
		items.append(item)
	for i in HorrorRules.BATTERIES:
		var cell := night.thing("Battery%d" % i, "Take the battery", Vector3(0.7, 0.9, 0.7))
		cell.used.connect(night.take_battery.bind(i))
		for x: float in [-0.04, 0.04]:
			_box(cell, Vector3(x, 0.07, 0), Vector3(0.055, 0.14, 0.055), _iron)
			_box(cell, Vector3(x, 0.155, 0), Vector3(0.03, 0.03, 0.03), _brass)
		batteries.append(cell)
	for i in HorrorRules.SALT_PILES:
		var pile := night.thing("Salt%d" % i, "Take " + house.ward_name(), Vector3(0.7, 0.9, 0.7))
		pile.used.connect(night.take_salt.bind(i))
		_box(pile, Vector3(0, 0.015, 0), Vector3(0.28, 0.03, 0.28), _wood)
		if house.ghost_kind == "onryo":
			_cone(pile, Vector3(0, 0.09, 0), 0.11, 0.12, _white)
		else:
			for n in 9:
				_box(pile, Vector3(sin(n * 2.4) * 0.08, 0.045 + 0.004 * (n % 3), cos(n * 2.4) * 0.08), Vector3(0.012, 0.012, 0.13), _iron, Vector3(0, n * 0.7, 0))
		salt.append(pile)
	for tool: String in HorrorRules.TOOLS:
		var thing := night.thing("Tool_" + tool, "Take the " + HorrorRules.TOOL_NAMES[tool], Vector3(0.7, 0.9, 0.7))
		thing.used.connect(night.take_tool.bind(tool))
		_tool(thing, tool)
		_glint(thing)
		tools[tool] = thing
	for i in HorrorRules.WANTED + HorrorRules.TOOLS.size() + HorrorRules.LOCKS.size():
		var box := night.thing("Box%d" % i, "Open", Vector3(0.9, 1.0, 0.9))
		box.used.connect(night.open_box.bind(i))
		boxes.append(box)
	for i in HorrorRules.LOCKS.size():
		var lock := night.thing("Lock%d" % i, "Open", Vector3(1.3, 1.1, 0.8))
		lock.used.connect(night.open_lock.bind(i))
		locks.append(lock)
	for i in HorrorRules.BACK_WAY.size():
		var tool: String = HorrorRules.BACK_WAY[i]
		var part := night.thing("Back_" + tool, "", Vector3(0.55, 0.9, 0.6))
		part.used.connect(night.open_back.bind(tool))
		back[tool] = part
	_gate = Node3D.new()
	night.add_child(_gate)
	for x: float in [-0.95, 0.95]:
		_box(_gate, Vector3(x, 1.1, 0), Vector3(0.12, 2.2, 0.12), _iron)
	for n in 9:
		_box(_gate, Vector3(-0.8 + n * 0.2, 1.0, 0), Vector3(0.03, 1.9, 0.03), _iron)
	for y: float in [0.4, 1.7]:
		_box(_gate, Vector3(0, y, 0), Vector3(1.8, 0.06, 0.05), _iron)
	_wards = Node3D.new()
	night.add_child(_wards)
	var poses := house.hides()
	for i in poses.size():
		var spot := night.thing("Hide%d" % i, "Hide", Vector3(1.0, 1.4, 1.0))
		spot.global_position = poses[i].global_position + Vector3.UP * 0.7
		spot.used.connect(night.use_hide.bind(i))
		hides.append(spot)
	altar = night.thing("Altar", "Altar", Vector3(1.8, 1.2, 1.4))
	altar.global_position = house.altar().global_position
	altar.used.connect(night.use_altar)
	bell = night.thing("Bell", "Ring the prayer bell", Vector3(0.6, 0.9, 0.6))
	var beside := house.altar().global_basis.x
	bell.global_position = house.altar().global_position + beside * 1.35
	bell.used.connect(night.ring_bell)
	_cone(bell, Vector3(0, 0.12, 0), 0.14, 0.2, _brass)
	_box(bell, Vector3(0, 0.27, 0), Vector3(0.05, 0.1, 0.05), _wood)


## Shows the board on this PC. `seeking` is whether the own player looks for things.
func show(board: Dictionary, running: bool, seeking: bool, own: Dictionary) -> void:
	var house := night.house
	for i in items.size():
		var there: bool = running and i < board.items.size() and board.items[i].by <= 0
		_show_item(board, i, there)
		items[i].enabled = seeking and there and board.items[i].by == 0 and _out(board, board.items[i].box)
	for i in batteries.size():
		_place(batteries[i], running and i < board.batteries.size() and board.batteries[i].there, board.batteries, i)
	for i in salt.size():
		_place(salt[i], running and i < board.salt.size() and board.salt[i].there, board.salt, i)
	for tool: String in tools:
		var lies: bool = running and board.tools.has(tool) and board.tools[tool].by == 0
		tools[tool].visible = lies
		tools[tool].enabled = seeking and lies and _out(board, board.tools[tool].box)
		if lies:
			tools[tool].global_position = board.tools[tool].at
	for i in boxes.size():
		var there: bool = running and i < board.boxes.size()
		boxes[i].visible = there
		boxes[i].enabled = seeking and there and not board.boxes[i].open
		if there:
			_show_box(boxes[i], board.boxes[i])
	for i in locks.size():
		var there: bool = running and i < board.doors.size() and not board.doors[i].open
		locks[i].visible = there
		locks[i].enabled = seeking and there
		if there:
			_show_lock(locks[i], board.doors[i])
	var has_back: bool = running and board.has("back") and not board.back.is_empty()
	_gate.visible = has_back and not board.back_open
	for tool: String in back:
		var part: Interactable = back[tool]
		var done: bool = has_back and board.back.done[tool]
		part.visible = has_back and not board.back_open
		part.enabled = seeking and part.visible and not done
	if has_back:
		_show_back(board.back)
	if _wards.get_child_count() != board.wards.size():
		for old in _wards.get_children():
			old.free()
		for at: Vector3 in board.wards:
			for n in 24:
				_box(_wards, at + Vector3(sin(n * 1.7) * 0.55, 0.02 + 0.006 * (n % 3), cos(n * 3.1) * 0.55) * Vector3(1, 1, 1), Vector3(0.07, 0.02, 0.07), _white if house.ghost_kind == "onryo" else _iron, Vector3(0, n, 0))
	var poses := house.hides()
	for i in hides.size():
		hides[i].global_position = poses[i].global_position + Vector3.UP * 0.7
		hides[i].enabled = seeking
		hides[i].prompt = "Come out" if seeking and own.spot == i and own.state == "hidden" else "Hide"
	altar.enabled = seeking
	altar.prompt = "Put them on the altar" if seeking and night.carried_by(night.own_peer()) > 0 else "Light incense for a friend"
	bell.enabled = seeking


func _out(board: Dictionary, box: int) -> bool:
	return box < 0 or board.boxes[box].open


func _place(thing: Interactable, there: bool, list: Array, i: int) -> void:
	thing.visible = there
	thing.enabled = there and night.is_seeking()
	if there:
		thing.global_position = list[i].at


## Lost things lie where they are or stand in a row on the altar.
func _show_item(board: Dictionary, i: int, there: bool) -> void:
	var item := items[i]
	item.visible = there
	if not there:
		return
	var id: String = board.items[i].id
	if item.get_meta("id", "") != id:
		if item.has_node("Model"):
			item.get_node("Model").free()
		var model := Relics.make(id)
		model.name = "Model"
		model.scale = Vector3.ONE * 0.75
		item.add_child(model)
		item.set_meta("id", id)
	if board.items[i].by == -1:
		var across := night.house.altar().global_basis.x
		item.global_position = night.house.altar().global_position + across * (i - 2) * 0.24
	else:
		item.global_position = board.items[i].at


## A chest with a lid, or a little cabinet with a drawer.
func _show_box(box: Interactable, state: Dictionary) -> void:
	if box.get_meta("drawer", -1) != int(state.drawer):
		box.set_meta("drawer", int(state.drawer))
		for child in box.get_children():
			if not child is CollisionShape3D:
				child.free()
		var moving := Node3D.new()
		moving.name = "Moving"
		box.add_child(moving)
		if state.drawer:
			_box(box, Vector3(0, 0.3, -0.04), Vector3(0.66, 0.6, 0.38), _wood)
			_box(box, Vector3(0, 0.62, 0), Vector3(0.72, 0.04, 0.46), _old_wood)
			moving.position = Vector3(0, 0.45, 0.14)
			_box(moving, Vector3(0, -0.08, 0), Vector3(0.58, 0.02, 0.34), _old_wood)
			_box(moving, Vector3(0, 0, 0.17), Vector3(0.6, 0.19, 0.03), _old_wood)
			_box(moving, Vector3(0, 0, 0.2), Vector3(0.1, 0.025, 0.02), _brass)
		else:
			_box(box, Vector3(0, 0.03, 0), Vector3(0.7, 0.06, 0.44), _old_wood)
			for z: float in [-0.21, 0.21]:
				_box(box, Vector3(0, 0.19, z), Vector3(0.7, 0.32, 0.03), _wood)
			for x: float in [-0.34, 0.34]:
				_box(box, Vector3(x, 0.19, 0), Vector3(0.03, 0.32, 0.42), _wood)
				_box(box, Vector3(x * 1.05, 0.19, 0), Vector3(0.015, 0.34, 0.07), _iron)
			moving.position = Vector3(0, 0.36, -0.22)
			_box(moving, Vector3(0, 0.03, 0.22), Vector3(0.74, 0.06, 0.47), _wood)
			_box(moving, Vector3(0, -0.02, 0.45), Vector3(0.08, 0.09, 0.02), _brass)
		var bound := Node3D.new()
		bound.name = "Bound"
		box.add_child(bound)
	box.global_position = state.at
	box.global_rotation = Vector3(0, state.yaw, 0)
	var moving: Node3D = box.get_node("Moving")
	if state.drawer:
		moving.position.z = 0.44 if state.open else 0.14
	else:
		moving.rotation.x = -1.9 if state.open else 0.0
	var bound: Node3D = box.get_node("Bound")
	var lock := "" if state.open else String(state.lock)
	if bound.get_meta("lock", "") != lock:
		bound.set_meta("lock", lock)
		for child in bound.get_children():
			child.free()
		if lock != "":
			_bind(bound, lock, 0.78, 0.3, 0.26)
	box.prompt = "Open" if state.lock == "" else "Open (needs the %s)" % HorrorRules.TOOL_NAMES[state.lock]


## Planks, a chain or a padlock across something `width` wide, at height `y`, `z` in front of its middle.
func _bind(parent: Node3D, tool: String, width: float, y: float, z: float) -> void:
	match tool:
		"crowbar":
			for n in 3:
				_box(parent, Vector3(0, y - 0.2 + n * 0.22, z), Vector3(width * 1.15, 0.13, 0.035), _old_wood, Vector3(0, 0, [0.09, -0.06, 0.13][n]))
				for x: float in [-0.45, 0.45]:
					_box(parent, Vector3(x * width, y - 0.2 + n * 0.22 + x * [0.09, -0.06, 0.13][n] * width, z + 0.022), Vector3(0.025, 0.025, 0.012), _iron)
		"pliers":
			for side: float in [-1.0, 1.0]:
				for n in 16:
					var t := n / 15.0 - 0.5
					_box(parent, Vector3(t * width, y + side * t * 0.34 - 0.05 * cos(t * PI), z), Vector3(width / 13.0, 0.035, 0.022), _iron, Vector3(n % 2 * 1.3, 0, side * 0.3))
		"key":
			_box(parent, Vector3(0, y, z + 0.01), Vector3(0.12, 0.11, 0.05), _brass)
			_box(parent, Vector3(0, y + 0.085, z + 0.01), Vector3(0.09, 0.025, 0.025), _iron)
			for x: float in [-0.035, 0.035]:
				_box(parent, Vector3(x, y + 0.065, z + 0.01), Vector3(0.018, 0.05, 0.018), _iron)
			_box(parent, Vector3(0, y, z - 0.012), Vector3(width * 0.7, 0.05, 0.02), _iron)


func _show_lock(lock: Interactable, state: Dictionary) -> void:
	var door := night.house.get_node_or_null(NodePath(state.path)) as Node3D
	if door == null:
		return
	if lock.get_meta("path", "") != state.path + state.tool:
		lock.set_meta("path", state.path + state.tool)
		for child in lock.get_children():
			if not child is CollisionShape3D:
				child.free()
		for side: float in [0.0, PI]:      # seen from the corridor and from the room
			var face := Node3D.new()
			face.rotation.y = side
			lock.add_child(face)
			_bind(face, state.tool, 1.15, 0.05, 0.14)
	lock.global_position = night.door_middle(door as Interactable) + Vector3.UP * 1.05
	lock.global_rotation = Vector3(0, door.global_rotation.y, 0)
	lock.prompt = "Open (needs the %s)" % HorrorRules.TOOL_NAMES[state.tool]


## A fuse box, a chain and a padlock at the back gate.
func _show_back(state: Dictionary) -> void:
	var turn := Basis(Vector3.UP, state.yaw)
	_gate.global_position = state.at
	_gate.global_rotation = Vector3(0, state.yaw, 0)
	var prompts := {"fuse": "Put the fuse in the box", "pliers": "Cut the chain", "key": "Unlock the gate"}
	for i in HorrorRules.BACK_WAY.size():
		var tool: String = HorrorRules.BACK_WAY[i]
		var part: Interactable = back[tool]
		part.global_position = state.at + turn * Vector3(-0.6 + 0.6 * i, 1.0, 0.25)
		part.global_rotation = Vector3(0, state.yaw, 0)
		part.prompt = prompts[tool] if night.holds(night.own_peer(), tool) else "%s (needs the %s)" % [prompts[tool], HorrorRules.TOOL_NAMES[tool]]
		var done: bool = state.done[tool]
		if part.get_meta("done", -1) == int(done):
			continue
		part.set_meta("done", int(done))
		for child in part.get_children():
			if not child is CollisionShape3D:
				child.free()
		if tool == "fuse":
			_box(part, Vector3.ZERO, Vector3(0.26, 0.34, 0.1), _iron)
			_box(part, Vector3(0, 0.05, 0.055), Vector3(0.06, 0.12, 0.02), _white if done else _wood)
			_box(part, Vector3(0, -0.1, 0.055), Vector3(0.025, 0.025, 0.02), _material(Color(0.1, 0.9, 0.25) if done else Color(0.9, 0.1, 0.05), 0.4, 0.0, true))
		elif not done:
			_bind(part, tool, 0.5, 0.0, 0.0)


func _tool(parent: Node3D, tool: String) -> void:
	match tool:
		"crowbar":
			_box(parent, Vector3(0, 0.025, 0), Vector3(0.6, 0.035, 0.035), _red)
			_box(parent, Vector3(0.32, 0.055, 0), Vector3(0.09, 0.03, 0.035), _iron, Vector3(0, 0, 0.8))
			_box(parent, Vector3(-0.31, 0.03, 0), Vector3(0.07, 0.018, 0.045), _iron, Vector3(0, 0, -0.3))
		"pliers":
			for side: float in [-1.0, 1.0]:
				_box(parent, Vector3(-0.07, 0.02, side * 0.035), Vector3(0.18, 0.025, 0.03), _red, Vector3(0, side * 0.2, 0))
				_box(parent, Vector3(0.08, 0.02, side * 0.012), Vector3(0.12, 0.022, 0.022), _iron, Vector3(0, -side * 0.12, 0))
		"key":
			for n in 10:
				var a := n * TAU / 10.0
				_box(parent, Vector3(-0.09 + cos(a) * 0.045, 0.015, sin(a) * 0.045), Vector3(0.022, 0.02, 0.032), _brass, Vector3(0, -a, 0))
			_box(parent, Vector3(0.03, 0.015, 0), Vector3(0.15, 0.018, 0.018), _brass)
			for x: float in [0.07, 0.1]:
				_box(parent, Vector3(x, 0.015, 0.022), Vector3(0.015, 0.018, 0.03), _brass)
		"fuse":
			_box(parent, Vector3(0, 0.03, 0), Vector3(0.11, 0.055, 0.055), _white)
			for x: float in [-0.07, 0.07]:
				_box(parent, Vector3(x, 0.03, 0), Vector3(0.035, 0.065, 0.065), _brass)


func _glint(parent: Node3D) -> void:
	var glint := OmniLight3D.new()
	glint.light_color = Color(0.75, 0.85, 1.0)
	glint.light_energy = 0.12
	glint.omni_range = 0.9
	glint.position.y = 0.3
	parent.add_child(glint)


static func _material(colour: Color, roughness: float, metal: float, lit := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	material.metallic = metal
	if lit:
		material.emission_enabled = true
		material.emission = colour
	return material


static func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material, turn := Vector3.ZERO) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.material_override = material
	mesh.position = at
	mesh.rotation = turn
	mesh.visibility_range_end = 40.0
	parent.add_child(mesh)


static func _cone(parent: Node3D, at: Vector3, radius: float, height: float, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.bottom_radius = radius
	shape.top_radius = radius * 0.15
	shape.height = height
	shape.radial_segments = 12
	shape.rings = 1
	mesh.mesh = shape
	mesh.material_override = material
	mesh.position = at
	mesh.visibility_range_end = 40.0
	parent.add_child(mesh)
