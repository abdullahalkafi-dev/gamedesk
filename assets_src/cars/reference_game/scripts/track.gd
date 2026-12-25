class_name Track
extends Node3D
## Builds a closed road over hilly land: road, kerbs, guard rails, terrain and collision.
## The shape and the look come from themes.gd; plants and landmarks from scenery.gd.

const WIDTH := 12.0
const RAIL := 10.5
const STEP := 2.0
const CELL := 2.0                     # terrain grid near the road
const FAR_CELL := 30.0                # terrain grid far away
const FAR := 2400.0

var theme_name := "plain"
var theme := {}
var line := PackedVector3Array()      # centre line, one point about every STEP metres
var side := PackedVector3Array()      # unit vector towards the driver's left, tilted in banked bends
var up := PackedVector3Array()        # unit vector away from the road surface
var bend := PackedFloat32Array()      # curvature in 1/m, positive is a left turn
var length := 0.0
var steepest := 0.0
var origin := Vector2()               # corner of the fine terrain grid
var nx := 0
var nz := 0
var heights := PackedFloat32Array()   # true surface height, including the road
var road_dist := PackedFloat32Array() # metres to the centre line, 60 means far away
var ground_map: ImageTexture          # red: height, green: distance to the road
var grain: Texture2D
var bumps: Texture2D
var land := FastNoiseLite.new()


func _ready() -> void:
	theme = Themes.ALL[theme_name]
	land.seed = 5
	land.frequency = 0.0034
	land.fractal_octaves = 4
	land.fractal_gain = 0.42
	_noise_textures()
	_make_line()
	_make_grid()
	_terrain()
	var ground := ground_material()
	var solid := PackedVector3Array()
	solid += _strip([Vector2(-WIDTH / 2, 0.0), Vector2(WIDTH / 2, 0.0)], _road_material(), func(_i): return true)
	for s: float in [-1.0, 1.0]:
		var verge := [Vector2(s * (WIDTH / 2 - 0.05), -0.02), Vector2(s * (WIDTH / 2 + 1.2), -0.05), Vector2(s * (RAIL + 1.4), -0.05), Vector2(s * (RAIL + 3.2), -0.75)]
		solid += _strip(verge, ground, func(_i): return true)
		var kerb := [Vector2(s * (WIDTH / 2 - 0.1), 0.004), Vector2(s * (WIDTH / 2 + 0.25), 0.045),
			Vector2(s * (WIDTH / 2 + 0.75), 0.05), Vector2(s * (WIDTH / 2 + 1.0), -0.05)]
		solid += _strip(kerb, load_shader("kerb"), func(i): return absf(bend[i]) > 0.008)
		_rail(s)
	_solid(solid)
	_gantry()


# ---------------------------------------------------------------- the road line
func _make_line() -> void:
	var pts: Array = theme.points
	var dense := PackedVector3Array()
	var n := pts.size()
	for i in n:
		for k in 40:
			var v: Vector2 = pts[i].cubic_interpolate(pts[(i + 1) % n], pts[(i - 1 + n) % n], pts[(i + 2) % n], k / 40.0)
			dense.append(Vector3(v.x, 0, v.y))
	dense.append(dense[0])
	var at := PackedFloat32Array([0.0])
	for i in range(1, dense.size()):
		at.append(at[i - 1] + dense[i].distance_to(dense[i - 1]))
	length = at[at.size() - 1]
	var count := int(length / STEP)
	var gap := length / count
	var j := 0
	for i in count:
		var d := gap * i
		while at[j + 1] < d:
			j += 1
		line.append(dense[j].lerp(dense[j + 1], (d - at[j]) / (at[j + 1] - at[j])))
	for i in count:
		var a := (line[i] - line[(i - 4 + count) % count]).normalized()
		var b := (line[(i + 4) % count] - line[i]).normalized()
		bend.append(a.signed_angle_to(b, Vector3.UP) / (4.0 * STEP))
	# the road follows the land, smoothed until no part is steeper than the theme allows
	var y := PackedFloat32Array()
	for p in line:
		y.append(maxf(Themes.base_height(theme_name, Vector2(p.x, p.z), land, theme.hills), 1.9 if theme.has("sea") else -999.0))
	for pass_ in 400:
		steepest = 0.0
		for i in count:
			steepest = maxf(steepest, absf(y[(i + 1) % count] - y[i]) / gap)
		if pass_ >= 3 and steepest <= theme.slope:
			break
		y = _blur(y, 9)
	var tilt := _blur(_blur(bend, 6), 6)
	for i in count:
		line[i].y = y[i]
	for i in count:
		var ahead := (line[(i + 1) % count] - line[(i - 1 + count) % count]).normalized()
		var flat := Vector3.UP.cross(ahead).normalized()
		var s := flat.rotated(ahead, clampf(tilt[i] * theme.bank, -0.09, 0.09))
		if s.y * tilt[i] > 0:                                    # the inside of a bend is the low side
			s = flat.rotated(ahead, -clampf(tilt[i] * theme.bank, -0.09, 0.09))
		side.append(s)
		up.append(ahead.cross(s).normalized())


func _blur(v: PackedFloat32Array, r: int) -> PackedFloat32Array:
	var n := v.size()
	var out := PackedFloat32Array()
	out.resize(n)
	var sum := 0.0
	for i in range(-r, r + 1):
		sum += v[posmod(i, n)]
	for i in n:
		out[i] = sum / (2 * r + 1)
		sum += v[(i + r + 1) % n] - v[posmod(i - r, n)]
	return out


func nearest(pos: Vector3) -> int:
	var best := 0
	var best_d := INF
	for i in line.size():
		var d := line[i].distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = i
	return best


func start_transform(index := 0) -> Transform3D:
	return Transform3D(Basis(side[index], up[index], side[index].cross(up[index])), line[index] + up[index] * 0.05)


# ---------------------------------------------------------------- the land
func _make_grid() -> void:
	var box := Rect2(line[0].x, line[0].z, 0, 0)
	for p in line:
		box = box.expand(Vector2(p.x, p.z))
	box = box.grow(66.0)
	origin = (box.position / FAR_CELL).floor() * FAR_CELL
	var far_corner := (box.end / FAR_CELL).ceil() * FAR_CELL
	nx = int((far_corner.x - origin.x) / CELL) + 1
	nz = int((far_corner.y - origin.y) / CELL) + 1
	heights.resize(nx * nz)
	road_dist.resize(nx * nz)
	road_dist.fill(3600.0)                                   # squared until the end
	var sum := PackedFloat32Array()
	var weight := PackedFloat32Array()
	sum.resize(nx * nz)
	weight.resize(nx * nz)
	var n := line.size()
	for i in n:
		var reach := 50.0 if i % 4 == 0 else 18.0
		var p := line[i]
		var ahead := side[i].cross(up[i])
		var u := up[i]
		var x0 := maxi(0, int((p.x - reach - origin.x) / CELL))
		var x1 := mini(nx - 1, int((p.x + reach - origin.x) / CELL) + 1)
		var z0 := maxi(0, int((p.z - reach - origin.y) / CELL))
		var z1 := mini(nz - 1, int((p.z + reach - origin.y) / CELL) + 1)
		for gz in range(z0, z1 + 1):
			var dz := origin.y + gz * CELL - p.z
			var at := gz * nx + x0
			for gx in range(x0, x1 + 1):
				var dx := origin.x + gx * CELL - p.x
				var d2 := dx * dx + dz * dz
				if d2 < reach * reach:
					var w := 1.0 / (d2 + 0.3)
					w = w * w * w
					var k := 1.0 if d2 < 196.0 else 14.0 / sqrt(d2)
					sum[at] += w * (p.y - (u.x * dx + u.z * dz) / u.y * k)     # the road's own plane, carried outwards
					weight[at] += w
					if d2 < road_dist[at]:
						road_dist[at] = d2
				at += 1
	for gz in nz:
		for gx in nx:
			var at := gz * nx + gx
			var d := sqrt(road_dist[at])
			road_dist[at] = d
			var h := 0.0
			if d > 14.0:
				h = Themes.base_height(theme_name, origin + Vector2(gx, gz) * CELL, land, theme.hills)
			if d < 48.0:
				h = lerpf(sum[at] / weight[at], h, smoothstep(14.0, 48.0, d))
			heights[at] = h
	var data := PackedFloat32Array()
	data.resize(nx * nz * 2)
	for i in nx * nz:
		data[i * 2] = heights[i]
		data[i * 2 + 1] = road_dist[i]
	ground_map = ImageTexture.create_from_image(Image.create_from_data(nx, nz, false, Image.FORMAT_RGF, data.to_byte_array()))


func _sample(grid: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf((x - origin.x) / CELL, 0, nx - 1.001)
	var fz := clampf((z - origin.y) / CELL, 0, nz - 1.001)
	var i := int(fz) * nx + int(fx)
	fx -= floorf(fx)
	fz -= floorf(fz)
	return lerpf(lerpf(grid[i], grid[i + 1], fx), lerpf(grid[i + nx], grid[i + nx + 1], fx), fz)


func inside_grid(x: float, z: float) -> bool:
	return x >= origin.x and z >= origin.y and x <= origin.x + (nx - 1) * CELL and z <= origin.y + (nz - 1) * CELL


func height_at(x: float, z: float) -> float:
	if inside_grid(x, z):
		return _sample(heights, x, z)
	return Themes.base_height(theme_name, Vector2(x, z), land, theme.hills)


func dist_at(x: float, z: float) -> float:
	return _sample(road_dist, x, z) if inside_grid(x, z) else 60.0


func _terrain() -> void:
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var idx := PackedInt32Array()
	v.resize(nx * nz)
	nrm.resize(nx * nz)
	var solid := PackedVector3Array()
	for gz in nz:
		for gx in nx:
			var i := gz * nx + gx
			var d := road_dist[i]
			v[i] = Vector3(origin.x + gx * CELL, heights[i] - 0.05 - 0.45 * (1.0 - smoothstep(RAIL + 0.6, RAIL + 3.4, d)), origin.y + gz * CELL)
			var l := heights[i - 1] if gx > 0 else heights[i]
			var r := heights[i + 1] if gx < nx - 1 else heights[i]
			var b := heights[i - nx] if gz > 0 else heights[i]
			var f := heights[i + nx] if gz < nz - 1 else heights[i]
			nrm[i] = Vector3(l - r, 2.0 * CELL, b - f).normalized()
	for gz in nz - 1:
		for gx in nx - 1:
			var i := gz * nx + gx
			idx.append_array([i, i + 1, i + nx, i + 1, i + nx + 1, i + nx])
			if road_dist[i] < 40.0:
				solid.append_array([v[i], v[i + 1], v[i + nx], v[i + 1], v[i + nx + 1], v[i + nx]])
	# a wall down around the edge hides the joint with the coarse land
	for e: Array in [[0, 1, nx, false], [(nz - 1) * nx, 1, nx, true], [0, nx, nz, true], [nx - 1, nx, nz, false]]:
		for k: int in e[2] - 1:
			var a: int = e[0] + k * e[1]
			var b: int = a + e[1]
			var c := v.size()
			v.append_array([v[a] + Vector3.DOWN * 9, v[b] + Vector3.DOWN * 9])
			nrm.append_array([nrm[a], nrm[b]])
			idx.append_array([a, c, b, b, c, c + 1] if e[3] else [a, b, c, b, c + 1, c])
	_land_mesh(v, nrm, idx, true)
	_solid(solid)
	# coarse land around it, up to the horizon
	v = PackedVector3Array()
	nrm = PackedVector3Array()
	idx = PackedInt32Array()
	var m := int(FAR * 2 / FAR_CELL) + 1
	var corner := origin - Vector2.ONE * (floorf((FAR - 200.0) / FAR_CELL) * FAR_CELL)
	var last := origin + Vector2(nx - 1, nz - 1) * CELL
	for gz in m:
		for gx in m:
			var p := corner + Vector2(gx, gz) * FAR_CELL
			v.append(Vector3(p.x, Themes.base_height(theme_name, p, land, theme.hills) - 0.05, p.y))
	for gz in m:
		for gx in m:
			var i := gz * m + gx
			nrm.append(Vector3(v[maxi(i - 1, gz * m)].y - v[mini(i + 1, gz * m + m - 1)].y, 2 * FAR_CELL, v[maxi(gz - 1, 0) * m + gx].y - v[mini(gz + 1, m - 1) * m + gx].y).normalized())
			var p := corner + Vector2(gx + 0.5, gz + 0.5) * FAR_CELL
			var over := p.x > origin.x and p.y > origin.y and p.x < last.x and p.y < last.y
			if gx < m - 1 and gz < m - 1 and not over:
				idx.append_array([i, i + 1, i + m, i + 1, i + m + 1, i + m])
	_land_mesh(v, nrm, idx, false)
	if theme.hills == 0.0:                                    # flat test ground: drive anywhere
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1600, 2, 1600)
		shape.shape = box
		shape.position = Vector3(85, -1.0, 0)
		body.add_child(shape)
		add_child(body)


func _land_mesh(v: PackedVector3Array, nrm: PackedVector3Array, idx: PackedInt32Array, shadow: bool) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = ground_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _solid(faces: PackedVector3Array) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var tri := ConcavePolygonShape3D.new()
	tri.backface_collision = true
	tri.set_faces(faces)
	shape.shape = tri
	body.add_child(shape)
	add_child(body)


# ---------------------------------------------------------------- materials
func _noise_textures() -> void:
	var fn := FastNoiseLite.new()
	fn.frequency = 0.03
	fn.fractal_octaves = 5
	for bump in [false, true]:
		var t := NoiseTexture2D.new()
		t.width = 512
		t.height = 512
		t.seamless = true
		t.generate_mipmaps = true
		t.as_normal_map = bump
		t.bump_strength = 6.0
		t.noise = fn
		if bump:
			bumps = t
		else:
			grain = t


func load_shader(file: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % file)
	m.set_shader_parameter("grain", grain)
	m.set_shader_parameter("bumps", bumps)
	m.set_shader_parameter("snow", theme.get("snow", 0.0))
	return m


var _ground: ShaderMaterial
func ground_material() -> ShaderMaterial:
	if _ground == null:
		_ground = load_shader("ground")
		_ground.set_shader_parameter("low", theme.ground[0])
		_ground.set_shader_parameter("high", theme.ground[1])
		_ground.set_shader_parameter("rock", theme.ground[2])
		_ground.set_shader_parameter("sand", theme.get("sand", Color.BLACK))
		_ground.set_shader_parameter("sand_level", 3.0 if theme.has("sand") else -999.0)
		_ground.set_shader_parameter("litter", theme.get("litter", Color.BLACK))
		_ground.set_shader_parameter("litter_amount", 0.75 if theme.has("litter") else 0.0)
		_ground.set_shader_parameter("snow_line", 235.0 if theme_name == "sakura" else 9999.0)
		_ground.set_shader_parameter("forest", theme.get("forest", Color.BLACK))
		_ground.set_shader_parameter("forest_amount", 0.85 if theme.has("forest") else 0.0)
		_ground.set_shader_parameter("ground_map", ground_map)
		_ground.set_shader_parameter("map_origin", origin)
		_ground.set_shader_parameter("map_size", Vector2(nx, nz))
		_ground.set_shader_parameter("map_cell", CELL)
	return _ground


func _road_material() -> ShaderMaterial:
	return load_shader("road")


# ---------------------------------------------------------------- parts along the road
## Sweeps a cross-section (x to the left, y up) along the road. Returns its triangles.
func _strip(section: Array, mat: Material, wanted: Callable) -> PackedVector3Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var n := line.size()
	var sect := section.duplicate()
	if sect[0].x > sect[-1].x:
		sect.reverse()
	for i in n:
		if not wanted.call(i):
			continue
		var j := (i + 1) % n
		for k in sect.size() - 1:
			for q: Array in [[i, k, 0], [i, k + 1, 0], [j, k + 1, 1], [i, k, 0], [j, k + 1, 1], [j, k, 1]]:
				var c: Vector2 = sect[q[1]]
				var p: Vector3 = line[q[0]] + side[q[0]] * c.x + up[q[0]] * c.y
				st.set_uv(Vector2(float(q[1]) / (sect.size() - 1), (i + q[2]) * length / n))
				st.set_smooth_group(k)                          # smooth along the road, sharp across it
				st.add_vertex(p)
				faces.append(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	return faces


func _rail(s: float) -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.62, 0.64, 0.67)
	metal.metallic = 0.8
	metal.roughness = 0.42
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	var x := s * RAIL
	_strip([Vector2(x, 0.42), Vector2(x - s * 0.05, 0.50), Vector2(x, 0.58), Vector2(x - s * 0.05, 0.68),
		Vector2(x, 0.76)] if s > 0 else [Vector2(x, 0.42), Vector2(x + 0.05, 0.50), Vector2(x, 0.58),
		Vector2(x + 0.05, 0.68), Vector2(x, 0.76)], metal, func(_i): return true)
	var posts := MultiMesh.new()
	posts.transform_format = MultiMesh.TRANSFORM_3D
	var post := BoxMesh.new()
	post.size = Vector3(0.09, 0.8, 0.12)
	post.material = metal
	posts.mesh = post
	posts.instance_count = line.size() / 2
	var body := StaticBody3D.new()
	add_child(body)
	for i in line.size():
		var j := (i + 1) % line.size()
		var a := line[i] + side[i] * x
		var b := line[j] + side[j] * x
		var ahead := (b - a).normalized()
		var left := Vector3.UP.cross(ahead).normalized()
		var basis_ := Basis(left, ahead.cross(left), ahead)
		if i % 2 == 0 and i / 2 < posts.instance_count:
			posts.set_instance_transform(i / 2, Transform3D(basis_, a + side[i] * s * 0.08 + Vector3.UP * 0.38))
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.3, 1.6, a.distance_to(b) + 0.15)
		shape.shape = box
		shape.transform = Transform3D(basis_, (a + b) / 2 + side[i] * s * 0.15 + Vector3.UP * 0.8)
		body.add_child(shape)
	var mm := MultiMeshInstance3D.new()
	mm.multimesh = posts
	add_child(mm)


func _gantry() -> void:
	var at := start_transform(12)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.05, 0.07)
	dark.roughness = 0.5
	var bright := StandardMaterial3D.new()
	bright.albedo_color = Color(1.0, 0.35, 0.05)
	bright.emission_enabled = true
	bright.emission = Color(1.0, 0.30, 0.04)
	bright.emission_energy_multiplier = 0.6
	for part: Array in [[Vector3(8.4, 2.5, 0), Vector3(0.5, 7, 0.5), dark], [Vector3(-8.4, 2.5, 0), Vector3(0.5, 7, 0.5), dark],
			[Vector3(0, 5.9, 0), Vector3(17.3, 1.3, 0.6), dark], [Vector3(0, 5.15, 0), Vector3(17.3, 0.12, 0.66), bright],
			[Vector3(0, 6.65, 0), Vector3(17.3, 0.12, 0.66), bright]]:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[1]
		box.material = part[2]
		mi.mesh = box
		mi.transform = at.translated_local(part[0])
		add_child(mi)
	var sign_ := Label3D.new()
	sign_.text = "START"
	sign_.font_size = 200
	sign_.pixel_size = 0.005
	sign_.outline_size = 0
	sign_.transform = at.translated_local(Vector3(0, 5.9, -0.32)).rotated_local(Vector3.UP, PI)
	add_child(sign_)
	for i in 24:
		for k in 2:
			var tile := MeshInstance3D.new()
			var quad := PlaneMesh.new()
			quad.size = Vector2(0.5, 0.5)
			var m := StandardMaterial3D.new()
			m.albedo_color = Color.WHITE if (i + k) % 2 == 0 else Color(0.02, 0.02, 0.02)
			quad.material = m
			tile.mesh = quad
			tile.transform = at.translated_local(Vector3(-5.75 + i * 0.5, -0.04, k * 0.5))
			add_child(tile)
