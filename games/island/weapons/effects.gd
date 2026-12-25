class_name Effects
extends Node3D
## Everything short-lived: tracers, casings, impacts, bullet holes, explosions and their sounds.
## All of it is pooled, so long fights do not create new nodes all the time.

const MAX_HOLES := 60
const MAX_SCORCH := 8
const MAX_CASINGS := 30
const TRACERS := 24
const VOICES := 32
const LIGHTS := 6
const SOUND_SPEED := 340.0
const SOUND_DIR := "res://audio/weapons/"
const SURFACES: Array[StringName] = [&"metal", &"concrete", &"wood", &"earth", &"water", &"glass", &"cloth"]
const HOLES := {&"metal": "hole_metal", &"concrete": "bullet_hole", &"wood": "hole_wood", &"earth": "hole_earth", &"glass": "hole_glass", &"cloth": "hole_cloth"}
## Particles for each kind of burst: colour, count, speed, size, life, gravity, spread and glow.
const BURSTS := {
	&"sparks": [Color(1.0, 0.62, 0.2), 14, 6.0, 0.015, 0.35, -9.8, 55.0, true],
	&"dust": [Color(0.62, 0.6, 0.56, 0.6), 10, 1.4, 0.16, 0.9, -0.8, 40.0, false],
	&"grit": [Color(0.4, 0.38, 0.35), 8, 3.5, 0.018, 0.5, -9.8, 50.0, false],
	&"splinters": [Color(0.55, 0.38, 0.2), 12, 3.2, 0.022, 0.6, -9.8, 45.0, false],
	&"earth": [Color(0.3, 0.22, 0.13), 14, 3.2, 0.035, 0.7, -9.8, 35.0, false],
	&"spray": [Color(0.8, 0.9, 0.95, 0.75), 22, 3.8, 0.05, 0.7, -9.8, 20.0, false],
	&"shards": [Color(0.82, 0.92, 0.95, 0.9), 18, 3.6, 0.018, 0.6, -9.8, 55.0, false],
	&"fluff": [Color(0.66, 0.6, 0.5, 0.7), 10, 1.1, 0.05, 0.9, -1.6, 55.0, false],
	&"wisp": [Color(0.7, 0.7, 0.72, 0.16), 4, 0.5, 0.09, 0.8, 0.5, 12.0, false],
	&"fire": [Color(1.0, 0.48, 0.1, 0.95), 34, 8.0, 1.8, 0.6, 1.5, 180.0, true],
	&"blast_smoke": [Color(0.14, 0.12, 0.11, 0.85), 26, 4.5, 2.6, 3.6, 0.7, 180.0, false],
	&"debris": [Color(0.14, 0.12, 0.1), 30, 11.0, 0.07, 1.4, -9.8, 75.0, false],
	&"embers": [Color(1.0, 0.55, 0.15), 30, 10.0, 0.035, 0.9, -7.0, 90.0, true],
}
const IMPACTS := {&"metal": [&"sparks"], &"concrete": [&"dust", &"grit"], &"wood": [&"splinters", &"dust"], &"earth": [&"earth", &"dust"], &"water": [&"spray"], &"glass": [&"shards"], &"cloth": [&"fluff"]}

static var _current: Effects
static var _off := OS.has_feature("dedicated_server")     # nobody sees or hears a server

var _bursts := {}
static var _red: StandardMaterial3D
var _tracers: Array[MeshInstance3D] = []
var _flights: Array[Dictionary] = []
var _holes: Array[Decal] = []
var _scorches: Array[Decal] = []
var _casings: Array[Dictionary] = []
var _voices: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _lights: Array[OmniLight3D] = []
static var _streams := {}
static var _textures := {}
static var _shell: PackedScene
static var _burst_scenes := {}
static var _tracer_scene: PackedScene
var _next := {}
var _shake := 0.0
var _clock := 0.0
var _impact_times: Array[float] = []


## The one effects node of the running scene. It joins the tree at the end of the frame it is first asked for.
static func of(node: Node) -> Effects:
	if not is_instance_valid(_current) or _current.is_queued_for_deletion():
		var tree := node.get_tree()
		_current = Effects.new()
		var home: Node = tree.current_scene if tree.current_scene else tree.root
		# At once if it can: the caller uses it straight away.
		if home.is_node_ready():
			home.add_child(_current)
		else:
			home.add_child.call_deferred(_current)
	return _current


static func surface_of(collider: Object) -> StringName:
	if collider is Node:
		if collider.has_meta("surface"):
			return collider.get_meta("surface")
		for surface in SURFACES:
			if collider.is_in_group(surface):
				return surface
	return &"concrete"


## Where a shot from `from` to `to` goes into the river or the sea; Vector3.INF when it does not.
static func water_point(from: Vector3, to: Vector3) -> Vector3:
	if from.y <= Water.LEVEL or to.y >= Water.LEVEL or Terrain.current == null:
		return Vector3.INF
	var at := from.lerp(to, (from.y - Water.LEVEL) / (from.y - to.y))
	return at if Terrain.current.height_at(at.x, at.z) < Water.LEVEL - 0.1 else Vector3.INF


## Loads what the first shot and the first explosion need, so neither stutters.
func _ready() -> void:
	if _off:
		set_process(false)
		return
	prepare()


static func prepare() -> void:
	if _off or _shell != null:
		return
	Grenade.prepare()
	FirePatch.prepare()
	SmokeCloud.prepare()
	for sound_name in ["shot_rifle", "shot_smg", "shot_pistol", "shot_shotgun", "shot_sniper", "explosion", "burn", "bounce", "hit", "headshot",
			"impact_metal", "impact_concrete", "impact_wood", "impact_earth", "impact_water", "impact_glass", "impact_cloth", "crack", "shell_casing", "shell_shot", "pin", "throw", "flash_bang", "flash_ring", "smoke_hiss"]:
		_stream(sound_name)
	for file: String in ["puff", "scorch", "muzzle_flash", "bullet_hole", "hole_metal", "hole_wood", "hole_earth", "hole_glass", "hole_cloth"]:
		_textures[file] = load("res://textures/fx/%s.png" % file)
	_shell = load("res://gear/shell.glb")
	_red_case()
	_tracer_scene = _pack_node(_make_tracer())
	for kind: StringName in BURSTS:
		_burst_scenes[kind] = _pack_node(_make_burst(BURSTS[kind]))


static func _pack_node(node: Node) -> PackedScene:
	var scene := PackedScene.new()
	scene.pack(node)
	node.free()
	return scene


# --- Sound ---

## Plays `name` or one of name_0, name_1 ... At a position in the world, or straight to the ears.
func sound(sound_name: String, at: Variant = null, volume := 0.0, pitch := 1.0) -> void:
	if _off or not is_inside_tree():
		return
	var stream := _stream(sound_name)
	if stream == null:
		return
	var voice: Node
	if at == null:
		voice = _pooled(_flat, "flat", VOICES, func() -> Node: return AudioStreamPlayer.new())
	else:
		voice = _pooled(_voices, "voice", VOICES, func() -> Node: return AudioStreamPlayer3D.new())
		voice.position = at
		voice.unit_size = 12.0
		voice.max_distance = 400.0
	voice.stream = stream
	voice.volume_db = volume
	voice.pitch_scale = pitch * randf_range(0.97, 1.03)
	voice.play()


## A sound from far away arrives late.
func sound_from_afar(sound_name: String, at: Vector3, volume: float, pitch: float) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if _off or camera == null:
		return
	get_tree().create_timer(camera.global_position.distance_to(at) / SOUND_SPEED, false).timeout.connect(sound.bind(sound_name, at, volume, pitch))


static func _stream(sound_name: String) -> AudioStream:
	if not _streams.has(sound_name):
		var found: Array[AudioStream] = []
		for file: String in [sound_name, sound_name + "_0", sound_name + "_1", sound_name + "_2"]:
			var path := SOUND_DIR + file + ".wav"
			if ResourceLoader.exists(path):
				found.append(load(path))
		_streams[sound_name] = found
	var list: Array[AudioStream] = _streams[sound_name]
	return list.pick_random() if not list.is_empty() else null


## Reuses the oldest node of a pool once it is full.
func _pooled(pool: Array, key: String, limit: int, create: Callable) -> Node:
	if pool.size() < limit:
		var node: Node = create.call()
		pool.append(node)
		add_child(node)
		return node
	_next[key] = (_next.get(key, -1) + 1) % limit
	return pool[_next[key]]


# --- Light and shake ---

func flash_light(at: Vector3, energy: float, time: float, color := Color(1.0, 0.72, 0.4), reach := 9.0) -> void:
	if _off or not is_inside_tree():
		return
	var light: OmniLight3D = _pooled(_lights, "light", LIGHTS, func() -> Node: return OmniLight3D.new())
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.visible = true
	light.set_meta("fade", energy / time)


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


# --- Shots ---

func tracer(from: Vector3, to: Vector3) -> void:
	if _off or not is_inside_tree():
		return
	var length := from.distance_to(to)
	if length < 3.0:
		return
	var mesh: MeshInstance3D = _pooled(_tracers, "tracer", TRACERS, _tracer_scene.instantiate)
	_flights = _flights.filter(func(f: Dictionary) -> bool: return f.node != mesh)
	_flights.append({"node": mesh, "from": from, "direction": from.direction_to(to), "length": length, "at": 1.5})
	_place_tracer(_flights.back())


static func _make_tracer() -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.012, 0.012, 1.0)
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(2.4, 1.5, 0.55, 0.8)
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh


func _place_tracer(flight: Dictionary) -> void:
	var streak := minf(5.0, flight.at)
	var head: float = minf(flight.at, flight.length)
	var tail := maxf(flight.at - streak, 0.0)
	var node: MeshInstance3D = flight.node
	node.visible = head > tail
	if not node.visible:
		return
	var direction: Vector3 = flight.direction
	var up := Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT
	node.global_transform = Transform3D(Basis.looking_at(direction, up).scaled_local(Vector3(1, 1, head - tail)),
		flight.from + direction * (head + tail) * 0.5)
	node.reset_physics_interpolation()


func wisp(at: Vector3, direction: Vector3) -> void:
	if _off or not is_inside_tree():
		return
	_burst(&"wisp", at, direction)


func casing(gun_transform: Transform3D, port: Vector3, shotgun: bool) -> void:
	if _off or not is_inside_tree():
		return
	var item: Dictionary
	if _casings.size() < MAX_CASINGS:
		var mesh: Node3D = _shell.instantiate()
		add_child(mesh)
		item = {"node": mesh}
		_casings.append(item)
	else:
		item = _casings.pop_front()
		_casings.append(item)
	var node: Node3D = item.node
	var basis_now := gun_transform.basis.orthonormalized()
	node.global_transform = Transform3D(basis_now, gun_transform * port)
	node.scale = Vector3(1.8, 1.8, 1.5) if shotgun else Vector3.ONE
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _red_case() if shotgun else null
	node.visible = true
	node.reset_physics_interpolation()
	item.velocity = basis_now * Vector3(randf_range(1.2, 2.0), randf_range(1.0, 2.0), randf_range(0.0, 0.5))
	item.spin = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-10, 10))
	item.life = 6.0
	item.bounces = 0
	item.sound = "shell_shot" if shotgun else "shell_casing"
	var from := node.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 8.0, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	item.floor = hit.position.y + 0.006 if hit else from.y - 1.7


static func _red_case() -> StandardMaterial3D:
	if _red == null:
		_red = StandardMaterial3D.new()
		_red.albedo_color = Color(0.55, 0.05, 0.03)
		_red.roughness = 0.4
	return _red


func impact(at: Vector3, normal: Vector3, surface: StringName, collider: Object = null) -> void:
	if _off or not is_inside_tree():
		return
	if not IMPACTS.has(surface):
		surface = &"concrete"
	for burst: StringName in IMPACTS[surface]:
		_burst(burst, at + normal * 0.03, normal)
	# A shotgun hits with many pellets at once; a few sounds are enough.
	while not _impact_times.is_empty() and _clock - _impact_times[0] > 0.08:
		_impact_times.pop_front()
	if _impact_times.size() < 3:
		_impact_times.append(_clock)
		sound("impact_%s" % surface, at, -2.0)
	if collider and collider.has_method("take_hit") and not collider.has_meta("keeps_holes"):
		return
	if surface != &"water":
		_hole(at, normal, surface, collider)


func _hole(at: Vector3, normal: Vector3, surface: StringName, collider: Object) -> void:
	var size: float = {&"wood": 0.085, &"glass": 0.16}.get(surface, 0.075)
	var hole := _decal(_holes, MAX_HOLES, HOLES[surface], Vector3(size, 0.1, size))
	_stick(hole, at, normal, collider)


func _decal(pool: Array[Decal], limit: int, texture: String, size: Vector3) -> Decal:
	pool.assign(pool.filter(func(d: Variant) -> bool: return is_instance_valid(d)))
	var decal: Decal = pool.pop_front() if pool.size() >= limit else Decal.new()
	decal.texture_albedo = _textures[texture]
	decal.size = size
	decal.cull_mask = Layers.RENDER_WORLD
	decal.distance_fade_enabled = true
	decal.distance_fade_begin = 50.0
	pool.append(decal)
	return decal


## Holes follow things that move, such as targets and doors.
func _stick(decal: Decal, at: Vector3, normal: Vector3, collider: Object) -> void:
	var home: Node = collider if collider is Node3D else self
	if decal.get_parent() == null:
		home.add_child(decal)
	elif decal.get_parent() != home:
		decal.reparent(home, false)
	var side := normal.cross(Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.UP).normalized()
	decal.global_transform = Transform3D(Basis(side, normal, side.cross(normal)).rotated(normal, randf() * TAU), at)
	decal.reset_physics_interpolation()


# --- Explosions ---

func explosion(at: Vector3) -> void:
	if _off or not is_inside_tree():
		return
	for burst: StringName in [&"fire", &"blast_smoke", &"debris", &"embers"]:
		_burst(burst, at + Vector3.UP * 0.3, Vector3.UP)
	flash_light(at + Vector3.UP * 1.0, 9.0, 0.45, Color(1.0, 0.6, 0.25), 22.0)
	_fireball(at + Vector3.UP * 0.8)
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 1.5, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		var scorch := _decal(_scorches, MAX_SCORCH, "scorch", Vector3(4.0, 1.0, 4.0))
		_stick(scorch, hit.position, hit.normal, null)
	sound("explosion", at, 8.0)
	var camera := get_viewport().get_camera_3d()
	if camera:
		shake(clampf(1.0 - camera.global_position.distance_to(at) / 30.0, 0.0, 1.0))


## The white-hot middle of the first moment.
func _fireball(at: Vector3) -> void:
	var ball := Sprite3D.new()
	ball.texture = _textures["muzzle_flash"]
	ball.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ball.shaded = false
	ball.modulate = Color(3.0, 2.2, 1.4)
	ball.pixel_size = 0.008
	ball.position = at
	ball.rotation.z = randf() * TAU
	add_child(ball)
	var tween := ball.create_tween().set_parallel()
	tween.tween_property(ball, "pixel_size", 0.028, 0.16)
	tween.tween_property(ball, "modulate:a", 0.0, 0.18)
	tween.chain().tween_callback(ball.queue_free)


# --- Particles ---

func _burst(kind: StringName, at: Vector3, direction: Vector3) -> void:
	var spec: Array = BURSTS[kind]
	if not _bursts.has(kind):
		_bursts[kind] = []
	var big: bool = kind in [&"fire", &"blast_smoke", &"debris", &"embers"]
	var particles: CPUParticles3D = _pooled(_bursts[kind], String(kind), 4 if big else 8, (_burst_scenes[kind] as PackedScene).instantiate)
	particles.position = at
	particles.direction = direction
	particles.amount = maxi(int(spec[1] * Graphics.now.crowd), 3)
	particles.reset_physics_interpolation()
	particles.restart()


static func _make_burst(spec: Array) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	var soft: bool = spec[3] > 0.04 or spec[0].a < 1.0
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * spec[3]
	var material := StandardMaterial3D.new()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if spec[7]:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	else:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		material.roughness = 1.0
	if soft or spec[7]:
		material.albedo_texture = _textures["puff"]
	quad.material = material
	particles.mesh = quad
	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.lifetime = spec[4]
	particles.spread = spec[6]
	particles.initial_velocity_min = spec[2] * 0.35
	particles.initial_velocity_max = spec[2]
	particles.damping_min = spec[2] * 0.6 if soft else 0.0
	particles.damping_max = spec[2] * 1.1 if soft else 0.0
	particles.gravity = Vector3(0, spec[5], 0)
	particles.angle_min = -180.0
	particles.angle_max = 180.0
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.3
	var color: Color = spec[0]
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color.r * 0.7, color.g * 0.55, color.b * 0.5, 0.0))
	particles.color_ramp = ramp
	if soft:
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.45))
		grow.add_point(Vector2(1, 1.6))
		grow.max_value = 2.0
		particles.scale_amount_curve = grow
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particles


# --- Frame ---

func _process(delta: float) -> void:
	_clock += delta
	for flight in _flights:
		flight.at += 380.0 * delta
		_place_tracer(flight)
	for i in range(_flights.size() - 1, -1, -1):
		if _flights[i].at >= _flights[i].length + 5.0:
			_flights.remove_at(i)
	for light in _lights:
		if light.visible:
			light.light_energy -= light.get_meta("fade") * delta
			light.visible = light.light_energy > 0.0
	for item in _casings:
		_move_casing(item, delta)
	_apply_shake(delta)


func _move_casing(item: Dictionary, delta: float) -> void:
	var node: Node3D = item.node
	if not node.visible:
		return
	item.life -= delta
	if item.life <= 0.0:
		node.visible = false
		return
	if item.bounces > 2:
		return
	item.velocity.y -= 9.8 * delta
	node.global_position += item.velocity * delta
	node.rotate_x(item.spin.x * delta)
	node.rotate_y(item.spin.y * delta)
	if node.global_position.y < item.floor:
		node.global_position.y = item.floor
		item.velocity = item.velocity * Vector3(0.5, -0.35, 0.5)
		item.spin *= 0.4
		item.bounces += 1
		if item.bounces == 1:
			sound(item.sound, node.global_position, -8.0)
		if item.bounces > 2:
			node.rotation = Vector3(0, node.rotation.y, 0)


func _apply_shake(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or (_shake <= 0.0 and camera.h_offset == 0.0):
		return
	_shake = maxf(_shake - delta * 1.6, 0.0)
	var size: float = _shake * _shake * 0.09 * Settings.values.shake
	camera.h_offset = randf_range(-size, size)
	camera.v_offset = randf_range(-size, size)
