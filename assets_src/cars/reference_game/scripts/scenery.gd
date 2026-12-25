class_name Scenery
extends Node3D
## Plants, landmarks, sea, loose leaves and wheel dust for the track's theme.
## Models come from assets/scenery/scenery.glb (made by scenery/build_scenery.py).

const NEAR := 150.0                   # beyond this the light versions of the trees are used
const BLOCK := 60.0                   # plants are drawn in blocks of this size
const LOOKS := {
	"cherry": {"parts": ["cherry_a", "cherry_b"], "leaf": "blossom", "bark": Color(0.30, 0.22, 0.20)},
	"broad": {"parts": ["broad_a", "broad_b"], "leaf": "leaves", "bark": Color(0.34, 0.27, 0.20)},
	"pine": {"parts": ["pine_a", "pine_b"], "leaf": "needles", "bark": Color(0.33, 0.23, 0.16)},
	"palm": {"parts": ["palm_a", "palm_b"], "leaf": "frond", "bark": Color(0.52, 0.43, 0.32)},
	"bush": {"parts": ["bush"], "leaf": "leaves", "bark": Color(0.3, 0.2, 0.1)},
	"rock": {"parts": ["rock_a", "rock_b"], "leaf": "", "bark": Color(0.52, 0.50, 0.47)}}

var track: Track
var car: Car
var leaves: GPUParticles3D
var _parts := {}
var _meshes := {}
var _textures := {}
var _rng := RandomNumberGenerator.new()
var _dust: Array[GPUParticles3D] = []


func _ready() -> void:
	_rng.seed = 21
	var file: Node = load("res://assets/scenery/scenery.glb").instantiate()
	for n in file.find_children("*", "MeshInstance3D", true, false):
		_parts[String(n.name)] = n.mesh
	file.free()
	for plan: Dictionary in track.theme.plants:
		_plant(plan)
	if track.theme.has("grass"):
		_grass()
	_landmarks()
	if track.theme.has("sea"):
		_sea()
	if track.theme.has("leaves"):
		_loose_leaves(track.theme.leaves)
	if track.theme.has("dust"):
		_wheel_dust(track.theme.dust)


# ---------------------------------------------------------------- plants
func _texture(file: String) -> Texture2D:
	if not _textures.has(file):
		var img: Image = load("res://assets/scenery/%s.png" % file).get_image()
		img.decompress()
		img.generate_mipmaps()
		_textures[file] = ImageTexture.create_from_image(img)
	return _textures[file]


func _mesh(part: String, kind: String, tint: Array) -> ArrayMesh:
	var key := part + str(tint)
	if _meshes.has(key):
		return _meshes[key]
	var from: Mesh = _parts[part]
	var mesh := ArrayMesh.new()
	for i in from.get_surface_count():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, from.surface_get_arrays(i))
		var name_ := from.surface_get_material(i).resource_name
		var m: ShaderMaterial
		if name_ == "FOLIAGE":
			m = track.load_shader("foliage")
			if LOOKS[kind].leaf != "":
				m.set_shader_parameter("leaf", _texture(LOOKS[kind].leaf))
			m.set_shader_parameter("tint_a", tint[0])
			m.set_shader_parameter("tint_b", tint[1])
			m.set_shader_parameter("hide_edges", 1.0 if kind in ["cherry", "broad", "bush"] else 0.0)
			m.set_shader_parameter("fill", {"palm": 0.12, "pine": 0.60}.get(kind, 0.25))
			m.set_shader_parameter("sway", {"palm": 0.16, "pine": 0.05}.get(kind, 0.09))
		else:
			m = track.load_shader("stone")
			m.set_shader_parameter("tint", LOOKS[kind].bark)
			m.set_shader_parameter("scale", 0.35 if kind == "rock" else 0.8)
		mesh.surface_set_material(i, m)
	_meshes[key] = mesh
	return mesh


func _plant(plan: Dictionary) -> void:
	var spots: Array[Transform3D] = []
	var rock: bool = plan.kind == "rock"
	if plan.has("row"):                                       # a row on both sides of the road
		var gap := int(plan.row / Track.STEP)
		for s: float in [-1.0, 1.0]:
			for i in range(int(gap * (0.5 if s > 0 else 0.0)), track.line.size(), gap):
				var j := posmod(i + _rng.randi_range(-1, 1), track.line.size())
				var p: Vector3 = track.line[j] + track.side[j] * s * (plan.at + _rng.randf_range(-0.5, 1.4))
				if track.dist_at(p.x, p.z) > plan.at - 1.2 and _rng.randf() < 0.88:
					_spot(spots, p.x, p.z, plan)
	elif plan.has("far"):                                     # the hills around, light versions only
		var tries := 0
		while spots.size() < plan.count and tries < plan.count * 6:
			tries += 1
			var a := _rng.randf() * TAU
			var r: float = 230.0 + (plan.far - 230.0) * _rng.randf()
			var p := Vector2(130 + cos(a) * r, sin(a) * r)
			if not track.inside_grid(p.x, p.y) and track.land.get_noise_2d(p.x * 3, p.y * 3) > -0.25:
				_spot(spots, p.x, p.y, plan)
	else:
		var tries := 0
		var w := Vector2(track.nx, track.nz) * Track.CELL
		while spots.size() < plan.count and tries < plan.count * 14:
			tries += 1
			var p := track.origin + Vector2(_rng.randf(), _rng.randf()) * w
			var d := track.dist_at(p.x, p.y)
			if d < plan.from or (plan.to <= 60 and d > plan.to):
				continue
			if not rock and track.land.get_noise_2d(p.x * 5, p.y * 5) < _rng.randf_range(-0.6, 0.15):   # groves and clearings
				continue
			_spot(spots, p.x, p.y, plan)
	var parts: Array = LOOKS[plan.kind].parts
	var blocks := {}
	for t in spots:
		var part: String = parts[_rng.randi() % parts.size()]
		var size: float = BLOCK if not plan.has("far") else BLOCK * 5
		var key := [part, floori(t.origin.x / size), floori(t.origin.z / size)]
		if not blocks.has(key):
			blocks[key] = []
		blocks[key].append(t)
	for key: Array in blocks:
		if rock or plan.kind == "bush":
			_block(_mesh(key[0], plan.kind, plan.get("tint", [Color.WHITE, Color.WHITE])), blocks[key], 0, 260 if rock else 170, rock)
		else:
			if not plan.has("far"):
				_block(_mesh(key[0], plan.kind, plan.tint), blocks[key], 0, NEAR, true)
			_block(_mesh(key[0] + "_low", plan.kind, plan.tint), blocks[key], 0 if plan.has("far") else NEAR, 0, false)


func _spot(spots: Array[Transform3D], x: float, z: float, plan: Dictionary) -> void:
	var y := track.height_at(x, z)
	var steep := absf(track.height_at(x + 2, z) - y) + absf(track.height_at(x, z + 2) - y)
	var rock: bool = plan.kind == "rock"
	if not rock and (steep > 1.9 or (track.theme.has("sea") and y < (2.0 if plan.kind == "palm" else 2.7)) or y > 230):
		return
	if track.theme.has("sea") and y < -2.5:
		return
	var size := _rng.randf_range(plan.size[0], plan.size[1])
	var b := Basis(Vector3.UP, _rng.randf() * TAU)
	if rock:
		size = plan.size[0] + (plan.size[1] - plan.size[0]) * pow(_rng.randf(), 2.5)
		b = b * Basis(Vector3.RIGHT, _rng.randf_range(-0.3, 0.3))
		if track.dist_at(x, z) < 13.0 + size:
			return
	b = b.scaled(Vector3(size, size * _rng.randf_range(0.9, 1.15), size))
	spots.append(Transform3D(b, Vector3(x, y - 0.12, z)))


func _block(mesh: Mesh, list: Array, from: float, to: float, shadow: bool) -> void:
	var mid := Vector3.ZERO
	for t: Transform3D in list:
		mid += t.origin / list.size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, Transform3D(list[i].basis, list[i].origin - mid))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = mid
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _grass() -> void:
	var plan: Array = track.theme.grass
	var m: ShaderMaterial = track.load_shader("foliage")
	var white := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	m.set_shader_parameter("leaf", ImageTexture.create_from_image(white))
	m.set_shader_parameter("tint_a", plan[0])
	m.set_shader_parameter("tint_b", plan[1])
	m.set_shader_parameter("sway", 0.05)
	m.set_shader_parameter("bend_away", 0.35)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _parts["grass"].surface_get_arrays(0))
	mesh.surface_set_material(0, m)
	var n := track.line.size()
	for start in range(0, n, 24):
		var list := []
		for i in range(start, mini(start + 24, n)):
			for s: float in [-1.0, 1.0]:
				for k: int in plan[2]:
					var out := 7.6 + 13.0 * pow(_rng.randf(), 1.5)
					var p: Vector3 = track.line[i] + track.side[i] * s * out + track.side[i].cross(track.up[i]) * _rng.randf_range(-1, 1)
					if track.dist_at(p.x, p.z) < 7.3 or (track.theme.has("sea") and track.height_at(p.x, p.z) < 2.2 and _rng.randf() < 0.8):
						continue
					var size := _rng.randf_range(0.6, 1.35) * (0.75 if out < RAIL_GRASS else 1.2)
					list.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size * 1.3, size, size * 1.3)), Vector3(p.x, track.height_at(p.x, p.z) - 0.05, p.z)))
		if list.size():
			_block(mesh, list, 0, 105, false)

const RAIL_GRASS := 10.0


# ---------------------------------------------------------------- landmarks
func _put(part: String, at: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _parts[part]
	mi.transform = at
	if track.theme.has("snow"):                               # snow on roofs and ledges
		for i in mi.mesh.get_surface_count():
			var from: BaseMaterial3D = mi.mesh.surface_get_material(i)
			if not from.emission_enabled:
				var m := track.load_shader("stone")
				m.set_shader_parameter("tint", from.albedo_color)
				mi.set_surface_override_material(i, m)
	add_child(mi)


func _landmarks() -> void:
	var n := track.line.size()
	for prop: Array in track.theme.get("props", []):
		var gap := int(prop[1] / Track.STEP)
		for i in range(gap, n - gap / 2, gap):
			for s: float in [-1.0, 1.0]:
				var p: Vector3 = track.line[i] + track.side[i] * s * prop[2]
				_put(prop[0], Transform3D(Basis(Vector3.UP, atan2(track.side[i].x, track.side[i].z)), Vector3(p.x, track.height_at(p.x, p.z) - 0.05, p.z)))
	for f: float in track.theme.get("gates", []):
		var i := int(f * n)
		var t := track.start_transform(i)
		_put("torii", Transform3D(Basis(track.side[i], Vector3.UP, t.basis.z).orthonormalized(), track.line[i] + Vector3.DOWN * 0.1))
	if track.theme.has("lighthouse"):
		var p := Vector2(Themes.shore(330) + 14, 345)
		_put("lighthouse", Transform3D(Basis(), Vector3(p.x, track.height_at(p.x, p.y) - 0.3, p.y)))
	for k: int in track.theme.get("umbrellas", 0):
		var z := _rng.randf_range(-230, 250)
		var x := Themes.shore(z) + _rng.randf_range(9, 17)
		if track.dist_at(x, z) > 14:
			_put(["umbrella_a", "umbrella_b"][k % 2], Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.5, 0.5) + PI / 2), Vector3(x, track.height_at(x, z) - 0.05, z)))
	var built := 0
	var tries := 0
	while built < track.theme.get("cabins", 0) and tries < 400:      # cabins on flat places close to the road
		tries += 1
		var i := _rng.randi() % n
		var s := 1.0 if _rng.randf() < 0.5 else -1.0
		var p: Vector3 = track.line[i] + track.side[i] * s * _rng.randf_range(24, 32)
		var y := track.height_at(p.x, p.z)
		if track.dist_at(p.x, p.z) < 22 or absf(track.height_at(p.x + 5, p.z) - y) + absf(track.height_at(p.x, p.z + 5) - y) > 1.6:
			continue
		built += 1
		var to_road := (track.line[i] - p) * Vector3(1, 0, 1)
		_put("cabin", Transform3D(Basis(Vector3.UP, atan2(to_road.x, to_road.z)), Vector3(p.x, y + 0.1, p.z)))
		_clear(p, 8.0)


func _clear(p: Vector3, r: float) -> void:
	## Removes plants that would stand inside a building.
	for c in get_children():
		if c is MultiMeshInstance3D and c.position.distance_to(p) < 120:
			for i in c.multimesh.instance_count:
				var t: Transform3D = c.multimesh.get_instance_transform(i)
				if (t.origin + c.position - p).length() < r:
					c.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), t.origin + Vector3.DOWN * 5))


func _sea() -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(7000, 7000)
	mi.mesh = plane
	mi.material_override = track.load_shader("sea")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(-3400, 0, 0)
	add_child(mi)


# ---------------------------------------------------------------- things that react to the car
func _loose_leaves(plan: Dictionary) -> void:
	leaves = GPUParticles3D.new()
	leaves.amount = plan.count
	leaves.lifetime = 600.0
	leaves.explosiveness = 1.0
	leaves.fixed_fps = 0
	leaves.interpolate = false
	leaves.local_coords = false
	leaves.custom_aabb = AABB(Vector3(-3000, -500, -3000), Vector3(6000, 1500, 6000))
	leaves.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var move := ShaderMaterial.new()
	move.shader = load("res://shaders/leaves_move.gdshader")
	for p: Array in [["ground", track.ground_map], ["map_origin", track.origin], ["map_size", Vector2(track.nx, track.nz)],
			["map_cell", Track.CELL], ["size", plan.size], ["road_cover", plan.road], ["fall", plan.fall], ["fall_speed", plan.speed],
			["color_a", plan.colors[0]], ["color_b", plan.colors[1]], ["rest", 0.15 if plan.fall >= 1.0 else 6.0],
			["window", 26.0 if plan.fall >= 1.0 else 32.0]]:
		move.set_shader_parameter(p[0], p[1])
	leaves.process_material = move
	var quad := PlaneMesh.new()
	quad.size = Vector2(1, 1)
	quad.subdivide_width = 2
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/leaves_look.gdshader")
	look.set_shader_parameter("flake", plan.file == "")
	if plan.file != "":
		look.set_shader_parameter("leaf", _texture(plan.file))
	quad.material = look
	leaves.draw_pass_1 = quad
	add_child(leaves)


func _wheel_dust(color: Color) -> void:
	var blob := GradientTexture2D.new()
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(0.5, 0.0)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.30))
	g.set_color(1, Color(1, 1, 1, 0))
	blob.gradient = g
	for x: float in [1.0, -1.0]:
		var d := GPUParticles3D.new()
		d.amount = 220
		d.fixed_fps = 0
		d.randomness = 1.0
		d.lifetime = 1.1
		d.position = car.spec.dust[0] * Vector3(x, 1, 1)
		d.emitting = false
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ParticleProcessMaterial.new()
		m.direction = Vector3(0, 0.55, -1)
		m.spread = 24
		m.initial_velocity_min = 1.0
		m.initial_velocity_max = 3.2
		m.gravity = Vector3(0, -0.6, 0)
		m.damping_min = 1.0
		m.damping_max = 2.5
		m.inherit_velocity_ratio = 0.35
		m.scale_min = 0.35
		m.scale_max = 1.5
		m.lifetime_randomness = 0.5
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(0.12, 0.05, 0.6)
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.25))
		grow.add_point(Vector2(1, 1))
		var gt := CurveTexture.new()
		gt.curve = grow
		m.scale_curve = gt
		var fade := Gradient.new()
		fade.set_color(0, Color(color, 0.26))
		fade.set_color(1, Color(color, 0.0))
		var ft := GradientTexture1D.new()
		ft.gradient = fade
		m.color_ramp = ft
		d.process_material = m
		var quad := QuadMesh.new()
		quad.size = Vector2(1.3, 1.3) * car.spec.dust[1]
		var look := StandardMaterial3D.new()
		look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.vertex_color_use_as_albedo = true
		look.albedo_texture = blob
		look.roughness = 1.0
		look.proximity_fade_enabled = true
		look.proximity_fade_distance = 0.4
		quad.material = look
		d.draw_pass_1 = quad
		car.add_child(d)
		_dust.append(d)


func _process(_delta: float) -> void:
	var t := car.get_global_transform_interpolated()
	var v := car.linear_velocity
	RenderingServer.global_shader_parameter_set("car_pos", t.origin)
	RenderingServer.global_shader_parameter_set("car_vel", v)
	if leaves:
		var ahead := t.basis.z * 14.0 if track.theme.leaves.fall < 1.0 else t.basis.z * 6.0
		leaves.process_material.set_shader_parameter("center", t.origin + ahead)
	for d in _dust:
		var p := car.global_transform * d.position
		var off := track.dist_at(p.x, p.z) > Track.WIDTH / 2 + 0.4
		d.emitting = v.length() > 4.0 and (off or track.theme.has("snow"))
		d.amount_ratio = clampf(v.length() / 28.0, 0.15, 1.0) * (1.0 if off else 0.6)
