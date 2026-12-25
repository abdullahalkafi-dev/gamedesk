class_name ExplosiveBarrel
extends StaticBody3D
## A red barrel: a few hits set it on fire, then it explodes, and later it is back.
## The host counts the hits; every PC shows the same. The PC of whoever hit it last deals the blast damage.

signal exploded

const HEALTH := 75
const BURN_BELOW := 40
const BURN_TIME := 2.6
const RETURN_TIME := 25.0
const BLAST_RADIUS := 7.0
const BLAST_DAMAGE := 120.0

var health := HEALTH
var burning := false
var gone := false
var _last := 1                         # who hit it last
var _fire: CPUParticles3D
var _light: OmniLight3D


func _ready() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = load("res://weapons/explosive_barrel.tres")
	add_to_group("shared_state")
	Net.closed.connect(func(_reason: String) -> void: restore())


func take_hit(damage: int, _part: StringName, _direction: Vector3) -> bool:
	if not gone:
		_hit.rpc_id(1, damage)
	return false


@rpc("any_peer", "call_local", "reliable")
func _hit(damage: int) -> void:
	if gone or not multiplayer.is_server():
		return
	_last = multiplayer.get_remote_sender_id()
	health -= damage
	if health <= 0:
		# A short wait, so barrels in a row go off one after another.
		health = 0
		_after(randf_range(0.12, 0.3), _end)
	elif health < BURN_BELOW and not burning:
		_burn.rpc()
		_after(BURN_TIME, _end)


func _end() -> void:
	if not gone:
		explode.rpc(_last)


@rpc("authority", "call_local", "reliable")
func _burn() -> void:
	_set_burning(true)


## Host only: tells a player who just joined.
func send_state_to(peer: int) -> void:
	if gone:
		_vanish.rpc_id(peer)
	elif burning:
		_burn.rpc_id(peer)


@rpc("authority", "call_remote", "reliable")
func _vanish() -> void:
	gone = true
	_set_burning(false)
	visible = false
	collision_layer = 0


@rpc("authority", "call_local", "reliable")
func explode(by: int) -> void:
	_vanish()
	var at := global_position + Vector3.UP * 0.45
	Effects.of(self).explosion(at)
	if by == multiplayer.get_unique_id():
		Grenade.blast(get_world_3d(), at, BLAST_RADIUS, BLAST_DAMAGE, [get_rid()], func(_t: Object, _k: bool) -> void: pass)
	exploded.emit()
	if multiplayer.is_server():
		_after(RETURN_TIME, restore.rpc)


@rpc("authority", "call_local", "reliable")
func restore() -> void:
	gone = false
	health = HEALTH
	visible = true
	collision_layer = Layers.WORLD | Layers.HIT


func _after(time: float, action: Callable) -> void:
	get_tree().create_timer(time, false).timeout.connect(action)


func _set_burning(on: bool) -> void:
	burning = on
	if on and _fire == null:
		_make_fire()
	if _fire:
		_fire.emitting = on
		_light.visible = on
	if on:
		Effects.of(self).sound("burn", global_position + Vector3.UP, 0.0)


func _make_fire() -> void:
	_fire = CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.45
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = load("res://textures/fx/puff.png")
	quad.material = material
	_fire.mesh = quad
	_fire.amount = maxi(int(24 * Graphics.now.crowd), 8)
	_fire.lifetime = 0.6
	_fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_fire.emission_sphere_radius = 0.18
	_fire.direction = Vector3.UP
	_fire.spread = 12.0
	_fire.gravity = Vector3(0, 2.0, 0)
	_fire.initial_velocity_min = 0.4
	_fire.initial_velocity_max = 1.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.65, 0.2, 0.9))
	ramp.set_color(1, Color(0.6, 0.1, 0.02, 0.0))
	_fire.color_ramp = ramp
	_fire.position = Vector3(0, 0.92, 0)
	_fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fire)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.light_energy = 2.0
	_light.omni_range = 5.0
	_light.position = Vector3(0, 1.2, 0)
	add_child(_light)
