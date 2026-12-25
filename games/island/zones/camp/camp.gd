class_name Camp
extends Zone
## The army camp in the eastern mountains. It puts the camp together from camp.json and the models, and
## answers the mission rules: where things are, and what the generator, the radar and the alarm do.

signal power_changed(on: bool)
signal alarm_changed(on: bool)

const Mats := preload("res://zones/camp/mats.gd")
const CameraHead := preload("res://zones/camp/camp_camera.gd")
const Cut := preload("res://zones/camp/camp_cut.gd")
const Door := preload("res://zones/bangla/door.gd")
const FOLDER := "res://zones/camp/"
const AREA: Array[AABB] = [
	AABB(Vector3(-80, -2, -76), Vector3(164, 30, 140)),
	AABB(Vector3(50, -40, 52), Vector3(40, 45, 140)),
]
const BATCH := 3                        # this many copies of a model are drawn as one
const CELL := 40.0                      # props and fences are batched per square, so that far ones are culled
const INSIDE_RANGE := 48.0
const SMALL_RANGE := 140.0
const DOOR_RANGE := 110.0
const SMALL_MODELS := ["barrier", "hesco", "cam_pole"]
const PROP_RANGE := {"crate": 70.0, "crate_wood": 90.0, "tyre_stack": 90.0, "bin": 70.0, "aircon": 60.0, "generator": 60.0, "barrel_green": 110.0}
const SOLID_PROPS := ["crate", "crate_wood", "barrel_green", "tyre_stack", "bin", "generator"]
const SEARCH_PITCH := -0.32
const SEE_THROUGH := ["mesh", "coil", "camo", "flag"]   # their shadows have holes, so they cast their own
const MERGE_FROM := 3                   # a model with this many materials casts its shadow as one plain mesh

var area: Array[AABB]:
	get:
		var bounds: Array[AABB] = []
		for box: AABB in AREA:
			bounds.append(global_transform * box)
		return bounds

var power := true
var radar := true
var alarmed := false

var _data: Dictionary
var _models := {}                        # name -> {"body": Mesh, "inner": Mesh, "data": Dictionary}
var _solid: StaticBody3D
var _markers := {}                       # name -> Marker3D
var _routes: Array = []
var _jobs := {}
var _lamps: Array[OmniLight3D] = []
var _search: Array[Node3D] = []
var _cameras: Array[Node3D] = []
var _sirens: Array[Node3D] = []
var _dish: Node3D
var _daylight: Daylight
var _darkness := -1.0
var _clock := 0.0
var _door_count := 0


func _ready() -> void:
	_data = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "camp.json"))
	_solid = StaticBody3D.new()
	_solid.name = "Collision"
	_solid.collision_layer = Layers.WORLD
	_solid.collision_mask = 0
	add_child(_solid)
	var holder := Node3D.new()
	holder.name = "Markers"
	add_child(holder)
	_build_pieces()
	_build_fences()
	_build_rocks()
	_build_bushes()
	_build_gates()
	_build_cameras()
	_build_searchlights()
	_build_sirens()
	_build_dish()
	_build_markers()
	_find_daylight.call_deferred()


func _process(delta: float) -> void:
	super._process(delta)
	_clock += delta
	if radar:
		_dish.rotate_y(delta * 0.7)
	for i in _search.size():
		if power and _search[i].visible:
			_search[i].rotation.y = float(_search[i].get_meta("yaw")) + sin(_clock * 0.23 + i * 1.9) * 0.9
	if alarmed:
		for siren: Node3D in _sirens:
			siren.get_node("Turn").rotate_y(delta * 7.0)
	if _daylight and absf(_daylight.night - _darkness) > 0.01:
		_darkness = _daylight.night
		_set_lamps()


# ---------------------------------------------------------------- what the mission rules ask
## The eight things to steal.
func secrets() -> Array[Marker3D]:
	return _numbered("Secret_")


func raider_starts() -> Array[Marker3D]:
	return _numbered("Raider_")


func guard_starts() -> Array[Marker3D]:
	return _numbered("Guard_")


## The dock and the truck on the road outside the main gate.
func exits() -> Array[Marker3D]:
	return [_markers["Exit_dock"], _markers["Exit_truck"]]


## Each route is an Array[Marker3D].
func patrols() -> Array:
	return _routes


func posts() -> Array[Marker3D]:
	return _numbered("Post_")


func covers() -> Array[Marker3D]:
	return _numbered("Cover_")


func boat_places() -> Array[Marker3D]:
	return _numbered("Boat_")


func truck_places() -> Array[Marker3D]:
	return _numbered("Truck_")


## Job_generator, Job_radar, Job_cameras. The rules decide what using them does.
func jobs() -> Array[Interactable]:
	return [_jobs["Job_generator"], _jobs["Job_radar"], _jobs["Job_cameras"]]


func cameras() -> Array[Node3D]:
	return _cameras


## Blown: the dish topples on its deck.
func set_radar(on: bool) -> void:
	if on == radar:
		return
	radar = on
	var seconds := 0.05 if on else 1.3
	var fall := create_tween().set_parallel().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	fall.tween_property(_dish, "rotation", Vector3(0.0 if on else 1.2, _dish.rotation.y, 0.0 if on else 0.9), seconds)
	fall.tween_property(_dish, "position", _vector(_data.dish) + Vector3(0, 0.0 if on else -0.7, 0), seconds)


## Off: every lamp, search light and camera dies and the red emergency lamps come on.
func set_power(on: bool) -> void:
	if on == power:
		return
	power = on
	Mats.set_power(on)
	for camera: Node3D in _cameras:
		camera.watching = on
	_set_lamps()
	power_changed.emit(on)


func alarm(on: bool) -> void:
	if on == alarmed:
		return
	alarmed = on
	for siren: Node3D in _sirens:
		siren.get_node("Turn").visible = on
		var voice := siren.get_node_or_null("Voice") as AudioStreamPlayer3D
		if voice:
			voice.playing = on
	alarm_changed.emit(on)


# ---------------------------------------------------------------- models
func _model(id: String) -> Dictionary:
	if not _models.has(id):
		var path := FOLDER + "models/" + id
		var found := {"data": JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))}
		var source: Node = load(path + ".glb").instantiate()
		for node: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			Mats.apply(node.mesh)
			found["inner" if node.name.begins_with("inner") else "body"] = node.mesh
		source.free()
		if found.has("body"):
			found["shadow"] = _shadow_mesh(found.body)
		_models[id] = found
	return _models[id]


## Every material of a model is drawn once more for every shadow map. One plain mesh with the same shape
## costs one draw instead. Null if the model is simple or has parts with holes.
func _shadow_mesh(mesh: Mesh) -> Mesh:
	if mesh.get_surface_count() < MERGE_FROM:
		return null
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i)
		if SEE_THROUGH.any(func(id: String) -> bool: return material == Mats.material(id)):
			return null
		var arrays := mesh.surface_get_arrays(i)
		var start := points.size()
		points.append_array(arrays[Mesh.ARRAY_VERTEX])
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			indices.append(start + index)
	var whole := []
	whole.resize(Mesh.ARRAY_MAX)
	whole[Mesh.ARRAY_VERTEX] = points
	whole[Mesh.ARRAY_NORMAL] = normals
	whole[Mesh.ARRAY_INDEX] = indices
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, whole)
	maker.generate_lods(60.0, 60.0, [])
	return maker.get_mesh()


## The pieces of one model at its places, with the plain shadow mesh in place of their own shadows.
func _place(model: Dictionary, id: String, list: Array, reach: float) -> void:
	var meshes := [model.body]
	if model.shadow:
		meshes.append(model.shadow)
	for mesh: Mesh in meshes:
		var nodes: Array[GeometryInstance3D] = []
		if list.size() >= BATCH:
			nodes.append(_many(mesh, self, list, reach))
		else:
			for at: Transform3D in list:
				nodes.append(_instance(mesh, self, at, reach))
		for i in nodes.size():
			nodes[i].name = "%s_%d" % [id, i + 1]
			if mesh == model.shadow:
				nodes[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				nodes[i].lod_bias = 0.2      # a shadow shows no fine detail
			elif model.shadow:
				nodes[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _instance(mesh: Mesh, parent: Node, at: Transform3D, reach := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = at
	node.visibility_range_end = reach
	parent.add_child(node)
	return node


func _many(mesh: Mesh, parent: Node, places: Array, reach := 0.0) -> MultiMeshInstance3D:
	var middle := Vector3.ZERO
	for place: Transform3D in places:
		middle += place.origin / places.size()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = places.size()
	for i in places.size():
		var place: Transform3D = places[i]
		batch.set_instance_transform(i, Transform3D(place.basis, place.origin - middle))
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.position = middle
	node.visibility_range_end = reach
	parent.add_child(node)
	return node


func _box_shape(size: Vector3, at: Transform3D) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.transform = at
	_solid.add_child(shape)
	return shape


static func _vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


static func _turned(at: Vector3, yaw: float, stretch := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled_local(stretch), at)


func _build_pieces() -> void:
	var places := {}                      # model -> [Transform3D]
	for piece: Array in _data.pieces:
		if not places.has(piece[0]):
			places[piece[0]] = []
		places[piece[0]].append(_turned(Vector3(piece[1], piece[2], piece[3]), piece[4]))
	var props := {}                       # "kind|inside|cell" -> [Transform3D]
	for id: String in places:
		var model := _model(id)
		var list: Array = places[id]
		var reach := SMALL_RANGE if id in SMALL_MODELS else 0.0
		if model.has("body"):
			_place(model, id, list, reach)
		if model.has("inner"):
			# furniture stands under a roof, so it needs no shadow of its own
			for at: Transform3D in list:
				_instance(model.inner, $Near, at, INSIDE_RANGE).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for at: Transform3D in list:
			_build_parts(model.data, at, props)
	for key: String in props:
		var kind := key.get_slice("|", 0)
		var inside := key.get_slice("|", 1) == "true"
		var reach: float = INSIDE_RANGE if inside else PROP_RANGE.get(kind, SMALL_RANGE)
		_many(_model("prop_" + kind).body, $Near if inside else self, props[key], reach)


## Walls to bump into, doors, lamps, things to use, places and loose things of one model.
func _build_parts(data: Dictionary, at: Transform3D, props: Dictionary) -> void:
	for box: Array in data.boxes:
		var basis := Basis(Vector3(box[0][0], box[1][0], box[2][0]), Vector3(box[0][1], box[1][1], box[2][1]), Vector3(box[0][2], box[1][2], box[2][2]))
		_box_shape(_vector(box[3]), at * Transform3D(basis, Vector3(box[0][3], box[1][3], box[2][3])))
	for points: Array in data.get("hulls", []):
		var shape := CollisionShape3D.new()
		var hull := ConvexPolygonShape3D.new()
		var moved := PackedVector3Array()
		for p: Array in points:
			moved.append(at * _vector(p))
		hull.points = moved
		shape.shape = hull
		_solid.add_child(shape)
	var turn := rad_to_deg(at.basis.get_euler().y)
	for spec: Dictionary in data.get("doors", []):
		_door_count += 1
		_door("Door_%d" % _door_count, spec.leaf, at * _vector(spec.pos), spec.yaw + turn, spec.angle, 1.3)
	for spec: Dictionary in data.get("lamps", []):
		_lamp(spec, at * _vector(spec.pos))
	for spec: Dictionary in data.get("uses", []):
		_use(spec, at * _vector(spec.pos), spec.yaw + turn)
	for spec: Dictionary in data.get("markers", []):
		_marker(spec.name, at * _vector(spec.pos), spec.yaw + turn)
	for spec: Dictionary in data.get("props", []):
		_prop(spec, at * _vector(spec.pos), spec.yaw + turn, props)


func _prop(spec: Dictionary, at: Vector3, yaw: float, props: Dictionary) -> void:
	var kind: String = spec.kind
	var size := _vector(_data.prop_sizes[kind]) * float(spec.scale)
	var place := _turned(at, yaw, Vector3.ONE * float(spec.scale))
	if kind == "barrel_red":
		_barrel(place, size)
		return
	var key := "%s|%s|%d|%d" % [kind, spec.inside, floori(at.x / CELL), floori(at.z / CELL)]
	if not props.has(key):
		props[key] = []
	props[key].append(place)
	if kind in SOLID_PROPS and spec.scale >= 1.0:
		_box_shape(size, _turned(at + Vector3.UP * size.y / 2.0, yaw))


func _barrel(place: Transform3D, size: Vector3) -> void:
	var barrel := ExplosiveBarrel.new()
	barrel.transform = place
	barrel.collision_layer = Layers.WORLD | Layers.HIT
	var mesh := MeshInstance3D.new()
	mesh.mesh = _model("prop_barrel_red").body
	mesh.visibility_range_end = SMALL_RANGE
	barrel.add_child(mesh)
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = size.x / 2.0
	shape.shape.height = size.y
	shape.position.y = size.y / 2.0
	barrel.add_child(shape)
	add_child(barrel)


# ---------------------------------------------------------------- things to use
func _interactable(parent: Node, id: String, prompt: String, size: Vector3, at: Transform3D, states := 0) -> Interactable:
	var use := Interactable.new()
	use.name = id
	use.prompt = prompt
	use.states = states
	use.transform = at
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	use.add_child(shape)
	parent.add_child(use)
	return use


## A leaf that swings about its hinge; `yaw` turns the closed leaf, which reaches along its local +x.
func _door(id: String, leaf: String, hinge_at: Vector3, yaw: float, angle: float, width: float) -> Node3D:
	var door := Node3D.new()
	door.name = id
	door.transform = _turned(hinge_at, yaw)
	door.set_script(Door)
	door.open_angle = angle
	door.add_to_group("camp_door")
	var hinge := Node3D.new()
	hinge.name = "Hinge"
	door.add_child(hinge)
	var model := _model(leaf)
	_instance(model.body, hinge, Transform3D.IDENTITY, DOOR_RANGE)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	hinge.add_child(body)
	for box: Array in model.data.boxes:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = _vector(box[3])
		shape.position = Vector3(box[0][3], box[1][3], box[2][3])
		body.add_child(shape)
	var height := 2.9 if leaf.begins_with("gate") else 2.2
	_interactable(door, "Use", "Open door", Vector3(width, height, 0.7), Transform3D(Basis.IDENTITY, Vector3(width / 2.0, height / 2.0, 0)), 2)
	add_child(door)
	return door


func _use(spec: Dictionary, at: Vector3, yaw: float) -> void:
	_jobs[spec.kind] = _interactable(self, spec.kind, spec.prompt, _vector(spec.size), _turned(at, yaw))


func _build_gates() -> void:
	var count := 0
	for gate: Array in _data.gates:
		count += 1
		var width := 3.0 if gate[0] == "gate3" else 2.0
		var door := _door("Gate_%d" % count, gate[0], Vector3(gate[1], 0.0, gate[2]), gate[3], gate[4], width)
		(door.get_node("Use") as Interactable).prompt = "Open gate"
	var pivot := Node3D.new()
	pivot.name = "Boom"
	pivot.position = _vector(_data.boom)
	add_child(pivot)
	var arm := Node3D.new()
	pivot.add_child(arm)
	_instance(_model("boom").body, arm, Transform3D.IDENTITY)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_mask = 0
	arm.add_child(body)
	for box: Array in _model("boom").data.boxes:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = _vector(box[3])
		shape.position = Vector3(box[0][3], box[1][3], box[2][3])
		body.add_child(shape)
	var use := _interactable(pivot, "Use", "Raise the barrier", Vector3(1.2, 1.6, 1.4), Transform3D(Basis.IDENTITY, Vector3(0.2, -0.2, 0)), 2)
	use.state_changed.connect(func(state: int, instant: bool) -> void:
		use.prompt = "Lower the barrier" if state == 1 else "Raise the barrier"
		var angle := deg_to_rad(80.0) if state == 1 else 0.0
		if instant:
			arm.rotation.z = angle
		else:
			create_tween().tween_property(arm, "rotation:z", angle, 1.2).set_trans(Tween.TRANS_SINE))


# ---------------------------------------------------------------- fences and rocks
func _panel_transform(panel: Array) -> Transform3D:
	return _turned(Vector3(panel[0], panel[1], panel[2]), panel[3], Vector3(panel[4], 1, 1))


func _panel_shape(panel: Array) -> CollisionShape3D:
	var at := _turned(Vector3(panel[0], panel[1] + 1.65, panel[2]), panel[3])
	return _box_shape(Vector3(3.0 * float(panel[4]) + 0.06, 3.3, 0.12), at)


func _build_fences() -> void:
	var cells := {}
	for panel: Array in _data.fence:
		var key := Vector2i(floori(panel[0] / CELL), floori(panel[2] / CELL))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(_panel_transform(panel))
		_panel_shape(panel)
	for key: Vector2i in cells:
		_many(_model("fence").body, self, cells[key])
	for i in _data.cuts.size():
		var cut := Node3D.new()
		cut.name = "Cut_%d" % (i + 1)
		var panels: Array = _data.cuts[i]
		var intact: Array[Node3D] = []
		var torn: Array[Node3D] = []
		var shapes: Array[CollisionShape3D] = []
		var middle := Vector3.ZERO
		for panel: Array in panels:
			var at := _panel_transform(panel)
			middle += at.origin / panels.size()
			intact.append(_instance(_model("fence").body, cut, at))
			torn.append(_instance(_model("fence_cut").body, cut, at))
			torn.back().visible = false
			shapes.append(_panel_shape(panel))
		var out := _vector([panels[1][0] - panels[0][0], 0, panels[1][2] - panels[0][2]]).normalized()
		var link := NavigationLink3D.new()
		link.enabled = false
		link.start_position = _vector([panels[1][0], 0.1, panels[1][2]]) + out * 1.0
		link.end_position = _vector([panels[0][0], 0.1, panels[0][2]]) - out * 1.0
		cut.add_child(link)
		var turn: float = panels[0][3]
		_interactable(cut, "Use", "Cut the fence", Vector3(1.8, 1.8, 4.6), _turned(middle + Vector3.UP, turn), 2)
		cut.set_script(Cut)
		cut.intact = intact
		cut.torn = torn
		cut.shapes = shapes
		cut.link = link
		add_child(cut)


func _build_rocks() -> void:
	var meshes := {}
	var batches := {}
	for rock: Array in _data.rocks:
		var id: String = rock[0]
		if not meshes.has(id):
			meshes[id] = load("res://nature/meshes/%s_1.res" % id)
		var size: float = rock[5]
		var at := _turned(Vector3(rock[1], rock[2], rock[3]), rock[4])
		var key := "%s|%d|%d" % [id, floori(rock[1] / CELL), floori(rock[3] / CELL)]
		if not batches.has(key):
			batches[key] = []
		batches[key].append(Transform3D(at.basis.scaled(Vector3.ONE * size), at.origin))
		var faces: PackedVector3Array = meshes[id].get_faces()
		for i in faces.size():
			faces[i] *= size
		var shape := CollisionShape3D.new()
		var surface := ConcavePolygonShape3D.new()
		surface.set_faces(faces)
		shape.shape = surface
		shape.transform = at
		_solid.add_child(shape)
	for key: String in batches:
		_many(meshes[key.get_slice("|", 0)], self, batches[key])


## Bushes to look at only: nothing to bump into.
func _build_bushes() -> void:
	var batches := {}
	for bush: Array in _data.bushes:
		if not batches.has(bush[0]):
			batches[bush[0]] = []
		var at := _turned(Vector3(bush[1], bush[2], bush[3]), bush[4])
		batches[bush[0]].append(Transform3D(at.basis.scaled(Vector3.ONE * float(bush[5])), at.origin))
	for id: String in batches:
		_many(load("res://nature/meshes/%s_1.res" % id), self, batches[id], SMALL_RANGE)


# ---------------------------------------------------------------- lamps, cameras, sirens
func _lamp(spec: Dictionary, at: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = Color(spec.colour[0], spec.colour[1], spec.colour[2])
	lamp.light_energy = spec.energy
	lamp.omni_range = spec.range
	lamp.omni_attenuation = 1.3 if spec.kind != "out" else 0.9
	lamp.distance_fade_enabled = true
	var indoors: bool = spec.kind != "out"
	lamp.distance_fade_begin = 24.0 if indoors else 110.0
	lamp.distance_fade_length = 10.0 if indoors else 40.0
	lamp.distance_fade_shadow = 14.0
	lamp.shadow_enabled = indoors and Graphics.now.local_shadows
	lamp.set_meta("energy", float(spec.energy))
	lamp.set_meta("kind", spec.kind)
	lamp.visible = spec.kind != "red"
	_lamps.append(lamp)
	($Near if indoors else self).add_child(lamp)


func _set_lamps() -> void:
	var dark := clampf(_darkness, 0.0, 1.0)
	for lamp: OmniLight3D in _lamps:
		var kind: String = lamp.get_meta("kind")
		var amount := 0.0
		if kind == "red":
			amount = 0.0 if power else 1.0
		elif power:
			amount = smoothstep(0.0, 0.4, dark) if kind == "out" else maxf(dark, 0.8)
		lamp.visible = amount > 0.02
		lamp.light_energy = float(lamp.get_meta("energy")) * amount
	for head: Node3D in _search:
		var beam := head.get_node("Beam") as SpotLight3D
		beam.visible = power and dark > 0.05
		beam.light_energy = 7.0 * dark


func _find_daylight() -> void:
	for node: Node in get_tree().root.find_children("*", "Daylight", true, false):
		_daylight = node as Daylight
		break
	_darkness = _daylight.night if _daylight else 0.0
	_set_lamps()


func _build_cameras() -> void:
	for i in _data.cameras.size():
		var spec: Array = _data.cameras[i]
		var camera := CameraHead.new()
		camera.name = "Camera_%d" % (i + 1)
		camera.transform = _turned(Vector3(spec[0], spec[1], spec[2]), spec[3])
		var head := Node3D.new()
		head.rotation_order = EULER_ORDER_YXZ
		head.rotation.x = 0.3
		camera.add_child(head)
		_instance(_model("camera_head").body, head, Transform3D.IDENTITY, SMALL_RANGE)
		camera.head = head
		camera.lamp = _camera_lamp(head)
		add_child(camera)
		_cameras.append(camera)


## The red light of a camera that is watching: it shows which way the head is turned.
func _camera_lamp(head: Node3D) -> MeshInstance3D:
	var dot := SphereMesh.new()
	dot.radius = 0.022
	dot.height = 0.044
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(2.5, 0.15, 0.1)
	dot.material = glow
	var view := _instance(dot, head, Transform3D(Basis.IDENTITY, Vector3(0.08, 0.06, 0.27)), INSIDE_RANGE)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return view


func _build_searchlights() -> void:
	for i in _data.searchlights.size():
		var spec: Array = _data.searchlights[i]
		var head := Node3D.new()
		head.name = "Searchlight_%d" % (i + 1)
		head.position = Vector3(spec[0], spec[1], spec[2])
		head.rotation.y = deg_to_rad(spec[3])
		head.set_meta("yaw", head.rotation.y)
		_instance(_model("searchlight").body, head, Transform3D(Basis(Vector3.RIGHT, -SEARCH_PITCH), Vector3.ZERO))
		var beam := SpotLight3D.new()
		beam.name = "Beam"
		beam.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, SEARCH_PITCH), Vector3(0, 0.55, 0.25))
		beam.light_color = Color(0.85, 0.9, 1.0)
		beam.spot_range = 55.0
		beam.spot_angle = 11.0
		beam.spot_attenuation = 0.6
		beam.light_volumetric_fog_energy = 5.0
		beam.shadow_enabled = Graphics.now.local_shadows and i < 2
		beam.distance_fade_enabled = true
		beam.distance_fade_begin = 160.0
		beam.distance_fade_length = 40.0
		beam.visible = false
		beam.add_child(_shaft(beam.spot_angle))
		head.add_child(beam)
		add_child(head)
		_search.append(head)


## What one sees of a searchlight beam: a faint cone along the way it shines, wide at the far end.
func _shaft(angle: float) -> MeshInstance3D:
	var cone := CylinderMesh.new()
	cone.height = 34.0
	cone.bottom_radius = 0.2
	cone.top_radius = tan(deg_to_rad(angle)) * cone.height * 0.8
	cone.radial_segments = 24
	cone.cap_top = false
	cone.cap_bottom = false
	var material := ShaderMaterial.new()
	material.shader = load(FOLDER + "beam.gdshader")
	cone.material = material
	var view := MeshInstance3D.new()
	view.mesh = cone
	view.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0, -cone.height / 2.0))
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = 220.0
	return view


func _build_sirens() -> void:
	for i in _data.sirens.size():
		var siren := Node3D.new()
		siren.name = "Siren_%d" % (i + 1)
		siren.position = _vector(_data.sirens[i])
		_instance(_model("siren").body, siren, Transform3D.IDENTITY, SMALL_RANGE)
		var turn := Node3D.new()
		turn.name = "Turn"
		turn.visible = false
		siren.add_child(turn)
		for side: float in [0.0, PI]:
			var beam := SpotLight3D.new()
			beam.transform = Transform3D(Basis(Vector3.UP, side) * Basis(Vector3.RIGHT, -0.3), Vector3(0, 0.15, 0))
			beam.light_color = Color(1.0, 0.08, 0.04)
			beam.light_energy = 6.0
			beam.spot_range = 22.0
			beam.spot_angle = 28.0
			beam.distance_fade_enabled = true
			beam.distance_fade_begin = 80.0
			beam.distance_fade_length = 30.0
			turn.add_child(beam)
		_beacon(turn)
		if i % 2 == 0:
			var voice := AudioStreamPlayer3D.new()
			voice.name = "Voice"
			voice.stream = load(FOLDER + "alarm.wav")
			voice.bus = &"Effects"
			voice.unit_size = 22.0
			voice.max_distance = 450.0
			voice.volume_db = 2.0
			voice.finished.connect(func() -> void:
				if alarmed:
					voice.play())
			siren.add_child(voice)
		add_child(siren)
		_sirens.append(siren)


func _build_dish() -> void:
	_dish = Node3D.new()
	_dish.name = "Dish"
	_dish.position = _vector(_data.dish)
	_instance(_model("radar_dish").body, _dish, Transform3D.IDENTITY)
	add_child(_dish)


## The lit red lens over a siren and its glow on the wall.
func _beacon(parent: Node3D) -> void:
	var dome := SphereMesh.new()
	dome.radius = 0.13
	dome.height = 0.24
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.05, 0.02)
	glow.emission_enabled = true
	glow.emission = glow.albedo_color
	glow.emission_energy_multiplier = 6.0
	dome.material = glow
	_instance(dome, parent, Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)), SMALL_RANGE)
	var light := OmniLight3D.new()
	light.position.y = 0.45
	light.light_color = Color(1.0, 0.08, 0.04)
	light.light_energy = 2.5
	light.omni_range = 9.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 80.0
	parent.add_child(light)


# ---------------------------------------------------------------- places
func _marker(id: String, at: Vector3, yaw := 0.0) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = id
	marker.transform = _turned(at, yaw)
	$Markers.add_child(marker)
	_markers[id] = marker
	return marker


func _build_markers() -> void:
	for spec: Array in _data.markers:
		_marker(spec[0], _vector(spec[1]))
	for i in _data.routes.size():
		var route: Array[Marker3D] = []
		for j in _data.routes[i].size():
			route.append(_marker("Route_%d_%d" % [i + 1, j + 1], _vector(_data.routes[i][j])))
		_routes.append(route)
	for names: Array in _data.named_routes:
		var route: Array[Marker3D] = []
		for id: String in names:
			route.append(_markers[id])
		_routes.append(route)


## All markers whose name starts with `stem`, in the order of their names.
func _numbered(stem: String) -> Array[Marker3D]:
	var names: Array = _markers.keys().filter(func(id: String) -> bool: return id.begins_with(stem))
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	var found: Array[Marker3D] = []
	for id: String in names:
		found.append(_markers[id])
	return found
