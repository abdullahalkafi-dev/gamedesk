class_name Grenade
extends RigidBody3D
## A thrown frag, smoke or flash grenade. A "live" one does damage; copies on other PCs only show it.

signal exploded(kind: StringName, at: Vector3)
signal damaged(target: Object, killed: bool)

const KINDS: Array[StringName] = [&"frag", &"smoke", &"flash", &"fire"]
const FUSE := {&"frag": 3.5, &"smoke": 2.0, &"flash": 2.0, &"fire": 3.0}
const COOKABLE: Array[StringName] = [&"frag", &"flash"]
const BOUNCE := 0.35
const FRICTION := 0.9
const ARM_TIME := 0.25               # a fire grenade breaks on the first thing it hits after this
const FIRE_PAINT := Color(0.62, 0.1, 0.04)
const FRAG_RADIUS := 8.0
const FRAG_DAMAGE := 130.0
const FULL_DAMAGE_RADIUS := 1.5
const FLASH_RANGE := 20.0
const RADIUS := 0.035

static var _models := {}
static var _paint: StandardMaterial3D

var kind: StringName = &"frag"
var live := true
var _time := 0.0
var _bounce_wait := 0.0
var _fuse := 3.5


static func throw(parent: Node, grenade_kind: StringName, from: Vector3, velocity: Vector3, is_live := true, fuse := -1.0) -> Grenade:
	var grenade := Grenade.new()
	grenade.kind = grenade_kind
	grenade._fuse = fuse if fuse >= 0.0 else FUSE[grenade_kind]
	grenade.live = is_live
	grenade.collision_layer = Layers.LOOSE
	grenade.collision_mask = Layers.WORLD | Layers.VEHICLE
	grenade.mass = 0.4
	grenade.continuous_cd = true
	grenade.contact_monitor = true
	grenade.max_contacts_reported = 1
	grenade.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	grenade.angular_damp = 1.5
	var material := PhysicsMaterial.new()
	material.bounce = BOUNCE
	material.friction = FRICTION
	grenade.physics_material_override = material
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = RADIUS
	grenade.add_child(shape)
	grenade.add_child(model_of(grenade_kind))
	grenade.position = from
	grenade.linear_velocity = velocity
	grenade.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	parent.add_child(grenade)
	return grenade


static func prepare() -> void:
	if not _models.is_empty():
		return
	for grenade_kind in KINDS:
		_models[grenade_kind] = load(model_path(grenade_kind))
	_paint = StandardMaterial3D.new()
	_paint.albedo_color = FIRE_PAINT
	_paint.roughness = 0.45


static func model_path(grenade_kind: StringName) -> String:
	return "res://gear/grenade_%s.glb" % ("smoke" if grenade_kind == &"fire" else String(grenade_kind))


## The fire grenade is the canister of the smoke grenade, painted red.
static func paint(model: Node3D, grenade_kind: StringName) -> Node3D:
	if grenade_kind == &"fire":
		prepare()
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = _paint
	return model


static func model_of(grenade_kind: StringName) -> Node3D:
	prepare()
	return paint((_models[grenade_kind] as PackedScene).instantiate(), grenade_kind)


func _ready() -> void:
	body_entered.connect(_bounced)


func _bounced(_body: Node) -> void:
	if kind == &"fire" and _time > ARM_TIME:
		_go_off.call_deferred()
	elif _bounce_wait <= 0.0 and linear_velocity.length() > 1.2:
		_bounce_wait = 0.18
		Effects.of(self).sound("bounce", global_position, -4.0)


func _physics_process(delta: float) -> void:
	_time += delta
	_bounce_wait -= delta
	if _time >= _fuse:
		_go_off()


func _go_off() -> void:
	if is_queued_for_deletion():
		return
	var at := global_position
	var effects := Effects.of(self)
	match kind:
		&"frag":
			effects.explosion(at)
			if live:
				blast(get_world_3d(), at, FRAG_RADIUS, FRAG_DAMAGE, [get_rid()], func(t: Object, k: bool) -> void: damaged.emit(t, k))
		&"smoke":
			var cloud := SmokeCloud.new()
			cloud.position = at
			get_parent().add_child(cloud)
		&"flash":
			_flash(at, effects)
		&"fire":
			_ignite(at, effects)
	exploded.emit(kind, at)
	set_physics_process(false)
	queue_free()


## The flames lie on the ground below the burst; the copy that is live deals their harm.
func _ignite(at: Vector3, effects: Effects) -> void:
	var down := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.1, at + Vector3.DOWN * 4.0, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(down)
	var fire := FirePatch.new()
	fire.live = live
	fire.position = hit.position if hit else at
	# Passed on from here, because this grenade is gone while the fire still burns.
	var thrower_hears := damaged.get_connections().map(func(c: Dictionary) -> Callable: return c.callable)
	fire.report = func(target: Object, killed: bool) -> void:
		for call: Callable in thrower_hears:
			if call.is_valid():
				call.call(target, killed)
	get_parent().add_child(fire)
	effects.sound("impact_glass", at, 4.0)


## Blind the player at this PC, more when close and looking at it, not at all behind a wall.
func _flash(at: Vector3, effects: Effects) -> void:
	get_tree().call_group("blindable", "blind", at)
	effects.flash_light(at + Vector3.UP * 0.3, 16.0, 0.25, Color(0.95, 0.97, 1.0), 25.0)
	effects.sound("flash_bang", at, 8.0)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.15, eye, Layers.WORLD)
	if get_world_3d().direct_space_state.intersect_ray(query):
		return
	var near := clampf((FLASH_RANGE - eye.distance_to(at)) / (FLASH_RANGE - 4.0), 0.0, 1.0)
	var facing := smoothstep(-0.2, 0.75, -camera.global_basis.z.dot(eye.direction_to(at)))
	var strength := near * lerpf(0.25, 1.0, facing)
	if strength > 0.05:
		get_tree().call_group("flash_view", "flash", strength)
		effects.sound("flash_ring", null, linear_to_db(strength) - 4.0)


## Explosion damage: falls with distance, walls block it, and each body is hit once.
## Hit boxes that belong to one body share the meta "body_id".
static func blast(world: World3D, at: Vector3, radius: float, damage: float, exclude: Array[RID], report: Callable) -> void:
	var space := world.direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = Layers.HIT | Layers.LOOSE | Layers.PLAYER | Layers.VEHICLE
	query.collide_with_areas = true
	query.exclude = exclude
	var done := {}
	for found in space.intersect_shape(query, 64):
		var body: Object = found.collider
		if body is RigidBody3D:
			body.apply_central_impulse(at.direction_to(body.global_position + Vector3.UP * 0.3) * 5.0 * body.mass)
		if not body.has_method("take_hit"):
			continue
		var id: Variant = body.get_meta("body_id", body.get_instance_id())
		var shape_node: Node3D = body.shape_owner_get_owner(body.shape_find_owner(found.shape))
		var point: Vector3 = shape_node.global_position
		if done.has(id) or _covered(space, at, point, body):
			continue
		done[id] = true
		var share := clampf((radius - at.distance_to(point)) / (radius - FULL_DAMAGE_RADIUS), 0.0, 1.0)
		if share > 0.0:
			var killed: Variant = body.take_hit(maxi(roundi(damage * share), 1), &"body", at.direction_to(point))
			report.call(body, killed == true)


static func _covered(space: PhysicsDirectSpaceState3D, at: Vector3, point: Vector3, body: CollisionObject3D) -> bool:
	for height: float in [0.0, 0.5]:
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, point + Vector3.UP * height, Layers.WORLD, [body.get_rid()])
		if space.intersect_ray(ray).is_empty():
			return false
	return true
