extends CharacterBody3D
## The test range's own simple player: walks, looks around and drives the gun, grenades and HUD.

const SPEED := 3.6
const SPRINT := 6.2
const JUMP := 4.2
const LOOK := 0.0022
const EYE := 1.65

var pitch := 0.0
var camera: Camera3D
var gun: Gun
var thrower: GrenadeThrower
var hud: GunHud
var _look := Vector2.ZERO
var _prompt: Label


func _ready() -> void:
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.VEHICLE
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.35
	shape.shape.height = 1.8
	shape.position.y = 0.9
	add_child(shape)
	camera = Camera3D.new()
	camera.position.y = EYE
	camera.near = 0.03
	camera.far = 3000.0
	add_child(camera)
	camera.make_current()
	gun = Gun.new()
	gun.exclude = [get_rid()]
	camera.add_child(gun)
	thrower = GrenadeThrower.new()
	camera.add_child(thrower)
	gun.arms.thrower = thrower
	hud = load("res://weapons/gun_hud.tscn").instantiate()
	add_child(hud)
	hud.bind(gun, thrower)
	_prompt = Label.new()
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_prompt.position += Vector2(-160, 70)
	_prompt.add_theme_constant_override("outline_size", 6)
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	hud.add_child(_prompt)
	gun.kicked.connect(_turn)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _turn(up: float, left: float) -> void:
	rotation.y += left
	pitch = clampf(pitch + up, -1.5, 1.5)
	camera.rotation.x = pitch


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Controls.active():
		_look += event.relative
		var turn: Vector2 = -event.relative * LOOK * gun.sensitivity()
		_turn(turn.y, turn.x)
		return
	if not event.is_pressed() or event.is_echo():
		return
	for i in 10:
		if event.is_action("slot_%d" % (i + 1)):
			gun.select(i)
	if event.is_action("next"):
		gun.next(1)
	elif event.is_action("previous"):
		gun.next(-1)
	elif event.is_action("sight"):
		gun.next_sight()
	elif event.is_action("skin"):
		gun.next_skin()
	elif event.is_action("inspect"):
		gun.inspect()
	elif event.is_action("holster"):
		gun.holster(not gun.holstered)
	elif event.is_action("grenade_kind"):
		thrower.next_kind()
	elif event.is_action("use"):
		var thing := _looked_at()
		if thing:
			thing.use()
	elif event.is_action("menu"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Controls.active() else Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var move := Input.get_vector("left", "right", "forward", "back")
	var sprinting := Input.is_action_pressed("sprint") and move.y < 0.0
	var speed := SPRINT if sprinting else SPEED
	if Input.is_action_pressed("crouch"):
		speed *= 0.5
	var way := basis * Vector3(move.x, 0, move.y)
	velocity.x = move_toward(velocity.x, way.x * speed, delta * 40.0)
	velocity.z = move_toward(velocity.z, way.z * speed, delta * 40.0)
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP
	move_and_slide()


func _process(delta: float) -> void:
	var crouched := Input.is_action_pressed("crouch")
	camera.position.y = lerpf(camera.position.y, 1.1 if crouched else EYE, 1.0 - exp(-12.0 * delta))
	gun.update(delta, {
		"trigger": Input.is_action_pressed("fire") and not thrower.holding, "aim": Input.is_action_pressed("aim"),
		"reload": Input.is_action_pressed("reload"), "sprint": Input.is_action_pressed("sprint"),
		"speed": Vector2(velocity.x, velocity.z).length(), "grounded": is_on_floor(), "crouched": crouched, "look": _look,
	})
	_look = Vector2.ZERO
	thrower.update(Input.is_action_pressed("grenade"), Vector3(velocity.x, 0, velocity.z) * 0.6, Input.is_action_just_pressed("fire"), delta)
	var thing := _looked_at()
	_prompt.text = "%s: %s" % [Controls.key_name("use"), thing.prompt] if thing else ""


func _looked_at() -> Interactable:
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * 2.2, Layers.INTERACT)
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.collider as Interactable if hit else null
