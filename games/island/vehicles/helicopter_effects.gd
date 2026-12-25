class_name HelicopterEffects
extends Node3D
## Everything seen and heard of a helicopter: rotors, doors, lamps, rotor wash, smoke, fire and sound.

const MODEL := preload("res://vehicles/models/helicopter.glb")
const DISC := preload("res://vehicles/rotor_disc.gdshader")
const DOOR_SLIDE := 1.28
const WASH_HEIGHT := 16.0
const BURNS := ["TRIM", "SEAT", "PETAL_WHITE", "LILY_LEAF", "POLLEN"]
const SOUND := "res://audio/vehicles/%s.%s"
const GRIPS := {"STICK": Vector3(0, 0.65, -0.115), "COLLECTIVE": Vector3(0, 0.31, 0.43)}   # from the lever's foot

var helicopter: Helicopter

static var _wash_owner: Node                      # the one whose wash bends the grass

var _parts := {}
var _home := {}
var _materials := {}
var _colours := {}                                 # of each puff, by day
var _fresh := {}                                   # paint and cloth colours, before any fire
var _spin := 0.0
var _door := 1.0
var _discs: Array[ShaderMaterial] = []
var model: Node3D
var _search: SpotLight3D
var _cabin: OmniLight3D
var _fire: OmniLight3D
var _dust: CPUParticles3D
var _spray: CPUParticles3D
var _smoke: CPUParticles3D
var _flames: CPUParticles3D
var _engine: AudioStreamPlayer3D
var _starting: AudioStreamPlayer3D
var _stopping: AudioStreamPlayer3D
var _daylight: Daylight
var _burnt := false
var _was_on := false


static func sound(id: String, loop: bool) -> AudioStreamPlayer3D:
	for type: String in ["wav", "ogg"]:
		var path := SOUND % [id, type]
		if not ResourceLoader.exists(path):
			continue
		var stream: AudioStream = load(path).duplicate()
		if loop and stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		elif loop:
			stream.set("loop", true)
		var voice := AudioStreamPlayer3D.new()
		voice.stream = stream
		voice.bus = &"Effects"
		voice.unit_size = 14.0
		voice.max_distance = 420.0
		return voice
	return null


func paint() -> StandardMaterial3D:
	return _materials.get("PAINT")


func _ready() -> void:
	model = MODEL.instantiate()
	add_child(model)
	for id: String in ["ROTOR_MAIN", "ROTOR_TAIL", "DOOR_L", "DOOR_R", "STICK", "COLLECTIVE", "BODY", "CABIN_shell", "CABIN_seats", "CABIN_dash"]:
		var part: Node3D = model.find_child(id, true, false)
		part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_parts[id] = part
		_home[id] = part.transform
		if id.begins_with("CABIN") or id in ["STICK", "COLLECTIVE"]:
			(part as GeometryInstance3D).visibility_range_end = 70.0
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = Layers.RENDER_CAR
		for i in mesh.mesh.get_surface_count():
			var shared: StandardMaterial3D = mesh.mesh.surface_get_material(i)
			if not _materials.has(shared.resource_name):
				_materials[shared.resource_name] = shared.duplicate()
				if shared.resource_name.begins_with("PAINT") or shared.resource_name in BURNS:
					_fresh[shared.resource_name] = shared.albedo_color
			mesh.set_surface_override_material(i, _materials[shared.resource_name])
	_add_disc(Helicopter.ROTOR_HUB, 5.0, Basis.IDENTITY)
	_add_disc(Vector3(0.27, 2.06, -6.2), 0.9, Basis(Vector3.BACK, PI / 2))
	_search = SpotLight3D.new()
	_search.position = Vector3(0, 0.5, 2.05)
	_search.spot_range = 140.0
	_search.spot_angle = 17.0
	_search.spot_attenuation = 0.6
	_search.light_energy = 60.0
	_search.light_color = Color(0.93, 0.95, 1.0)
	_search.light_cull_mask = 0xFFFFF ^ Layers.RENDER_CAR
	_search.visible = false
	add_child(_search)
	_cabin = _omni(Vector3(0, 2.25, 0.4), Color(1.0, 0.85, 0.7), 2.2)
	_cabin.light_energy = 0.2
	_fire = _omni(Vector3(0, 2.6, -0.5), Color(1.0, 0.45, 0.12), 14.0)
	_dust = _wash(Color(0.66, 0.57, 0.42, 0.5), 2.4)
	_spray = _wash(Color(0.94, 0.98, 1.0, 0.75), 1.3)
	_smoke = _plume(Color(0.06, 0.06, 0.07, 0.85), 60, 4.5, 1.7, 3.0)
	_flames = _plume(Color(1.0, 0.42, 0.05, 0.9), 70, 0.9, 1.3, 2.2)
	(_flames.mesh.surface_get_material(0) as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_engine = _voice("engine_helicopter", true)
	_starting = _voice("helicopter_start", false)
	_stopping = _voice("helicopter_stop", false)
	_daylight = get_tree().root.find_child("Daylight", true, false) as Daylight


## Where a hand holds the stick or the collective, in the helicopter's space.
func grip(id: String) -> Vector3:
	var part: Node3D = _parts[id]
	return part.transform * (GRIPS[id] as Vector3)


func update(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var away := camera.global_position.distance_to(helicopter.global_position) if camera else 0.0
	var rotor := helicopter.rotor
	_spin = wrapf(_spin + rotor * rotor * 38.0 * delta, -PI, PI)
	_parts.ROTOR_MAIN.basis = Basis(Vector3.UP, _spin)
	_parts.ROTOR_TAIL.basis = Basis(Vector3.RIGHT, _spin * 2.0)
	_parts.ROTOR_MAIN.visible = rotor < 0.75
	_parts.ROTOR_TAIL.visible = rotor < 0.75
	for material in _discs:
		material.set_shader_parameter("strength", smoothstep(0.45, 0.95, rotor))
		material.set_shader_parameter("turn", _spin * 0.13)
	_door = move_toward(_door, float(helicopter.doors_open), delta * 1.2)
	for side: Array in [["DOOR_L", 1.0], ["DOOR_R", -1.0]]:
		var out := minf(_door * 5.0, 1.0) * 0.07
		_parts[side[0]].position = _home[side[0]].origin + Vector3(side[1] * out, 0, -DOOR_SLIDE * smoothstep(0.1, 1.0, _door))
	var stick := helicopter.stick
	_parts.STICK.basis = _home.STICK.basis * Basis.from_euler(Vector3(stick.y * 0.16, 0, stick.x * 0.14))
	_parts.COLLECTIVE.basis = _home.COLLECTIVE.basis * Basis(Vector3.RIGHT, -0.12 * rotor)
	var night := _daylight.night if _daylight else 0.0
	_update_lamps(night, rotor)
	_update_search()
	_cabin.visible = night > 0.3 and rotor > 0.05 and away < 60.0
	_update_wash(away, rotor)
	_update_damage(away)
	var daylit := Color.WHITE.darkened(0.8 * night)
	for puff: CPUParticles3D in [_dust, _spray, _smoke]:
		puff.color = Color(_colours[puff] * daylit, _colours[puff].a)
	_update_sound(rotor)


func _update_lamps(night: float, rotor: float) -> void:
	var on := helicopter.lights_on or rotor > 0.05
	var beat := fmod(Time.get_ticks_msec() * 0.001, 1.2)
	_glow("LAMP_RED", 6.0 if on else 0.2)
	_glow("LAMP_GREEN", 6.0 if on else 0.2)
	_glow("LAMP_WHITE", 12.0 if on and (beat < 0.07 or helicopter.lights_on) else 0.2)
	_glow("LAMP_BEACON", 14.0 if on and beat > 0.55 and beat < 0.68 else 0.2)
	_glow("GAUGE", 0.15 + 2.0 * night * float(rotor > 0.05))
	_glow("SCREEN", 0.2 + 1.2 * night * float(rotor > 0.05))


func _glow(id: String, energy: float) -> void:
	_materials[id].emission_energy_multiplier = energy


## The search light looks where the pilot looks, within a cone below the nose.
func _update_search() -> void:
	_search.visible = helicopter.lights_on and helicopter.condition > 0.0
	var pilot: Player = Player.all.get(helicopter.pilot_id())
	var yaw := clampf(wrapf(pilot.yaw, -PI, PI), -1.2, 1.2) if pilot else 0.0
	var pitch := clampf(pilot.pitch - 0.15, -1.3, 0.0) if pilot else -0.4
	_search.basis = Basis(Vector3.UP, PI + yaw) * Basis(Vector3.RIGHT, pitch)


func _update_wash(away: float, rotor: float) -> void:
	var height := helicopter.height_above_ground() if rotor > 0.6 and away < 260.0 else WASH_HEIGHT
	var ground := helicopter.global_position + Vector3.DOWN * height
	var over_water := Water.depth_at(ground.x, ground.z) > 0.0
	var strength := clampf(1.0 - height / WASH_HEIGHT, 0.0, 1.0) * smoothstep(0.6, 1.0, rotor)
	for puff: CPUParticles3D in [_dust, _spray]:
		puff.emitting = strength > 0.05 and (puff == _spray) == over_water
		puff.global_position = ground + Vector3.UP * 0.2
		puff.initial_velocity_max = 4.0 + 10.0 * strength
	if strength > 0.0 and (not is_instance_valid(_wash_owner) or _wash_owner == self):
		_wash_owner = self
	if _wash_owner == self:
		RenderingServer.global_shader_parameter_set("wash", Vector4(ground.x, ground.y, ground.z, strength))
		if strength == 0.0:
			_wash_owner = null


func _update_damage(away: float) -> void:
	var wreck := helicopter.condition <= 0.0
	var burning := wreck and not helicopter.submerged
	_smoke.emitting = away < 700.0 and not helicopter.submerged and helicopter.condition < Helicopter.SMOKING
	_flames.emitting = burning and away < 400.0
	_fire.visible = burning
	_fire.light_energy = 5.0 + 1.5 * sin(Time.get_ticks_msec() * 0.021) + sin(Time.get_ticks_msec() * 0.047)
	if wreck == _burnt:
		return
	_burnt = wreck
	for id: String in _fresh:
		var colour: Color = _fresh[id]
		_materials[id].albedo_color = colour.darkened(0.88) if wreck else colour


func _update_sound(rotor: float) -> void:
	var on := helicopter.pilot_id() != 0 and helicopter.condition > Helicopter.FAILING
	if on != _was_on:
		_was_on = on
		var cue := _starting if on else _stopping
		if cue and (on and rotor < 0.3 or not on and rotor > 0.5):
			cue.play()
	if not _engine:
		return
	if rotor > 0.02 and not _engine.playing:
		_engine.play()
	elif rotor <= 0.02 and _engine.playing:
		_engine.stop()
	_engine.pitch_scale = 0.45 + 0.55 * rotor + 0.001 * absf(helicopter.speed)
	_engine.volume_db = lerpf(-24.0, -3.0, rotor)


func _voice(id: String, loop: bool) -> AudioStreamPlayer3D:
	var voice := sound(id, loop)
	if voice:
		add_child(voice)
	return voice


func _omni(at: Vector3, colour: Color, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = colour
	light.omni_range = reach
	light.distance_fade_enabled = true
	light.distance_fade_begin = 150.0
	light.visible = false
	add_child(light)
	return light


func _add_disc(at: Vector3, radius: float, turn: Basis) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * radius * 2.0
	var material := ShaderMaterial.new()
	material.shader = DISC
	_discs.append(material)
	var disc := MeshInstance3D.new()
	disc.mesh = mesh
	disc.material_override = material
	disc.transform = Transform3D(turn, at)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)


## A round, soft puff that always faces the camera.
func _puffs(colour: Color, count: int, life: float, size: float) -> CPUParticles3D:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * size
	mesh.material = material
	var particles := CPUParticles3D.new()
	particles.mesh = mesh
	particles.color = colour
	_colours[particles] = colour
	var out := Gradient.new()
	out.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	particles.color_ramp = out
	particles.amount = count
	particles.lifetime = life
	particles.local_coords = false
	particles.emitting = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
	return particles


func _wash(colour: Color, size: float) -> CPUParticles3D:
	var particles := _puffs(colour, 140, 1.3, size)
	particles.top_level = true
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	particles.emission_ring_axis = Vector3.UP
	particles.emission_ring_radius = 4.6
	particles.emission_ring_inner_radius = 2.2
	particles.emission_ring_height = 0.1
	particles.direction = Vector3.UP
	particles.spread = 20.0
	particles.radial_accel_min = 5.0
	particles.radial_accel_max = 12.0
	particles.initial_velocity_min = 0.5
	particles.gravity = Vector3(0, -1.0, 0)
	particles.damping_min = 1.0
	particles.damping_max = 3.0
	return particles


func _plume(colour: Color, count: int, life: float, size: float, rise: float) -> CPUParticles3D:
	var particles := _puffs(colour, count, life, size)
	particles.position = Vector3(0, 2.7, -1.0)
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.6
	particles.direction = Vector3.UP
	particles.spread = 18.0
	particles.initial_velocity_min = rise * 0.6
	particles.initial_velocity_max = rise * 1.3
	particles.gravity = Vector3(0.6, 1.2, 0.3)
	particles.scale_amount_min = 0.7
	particles.scale_amount_max = 1.8
	return particles
