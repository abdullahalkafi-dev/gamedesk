class_name PlayerArms
extends Node
## Guns and grenades of one player. The owner has the first-person gun and decides what was hit;
## the others see a gun in the hand, shots and flying grenades.

## Where this player's shots ended, on the owner's PC and on every other one.
signal shot(points: PackedVector3Array)

const INHERIT := 0.6      # share of the walking speed a thrown grenade keeps

var drawn := false
var gun: Gun
var thrower: GrenadeThrower
var hud: GunHud
var gun_id := &""
var loadout: Array[StringName] = []      # the guns an activity allows; empty means all
var quiet := false                       # silenced guns

var _view: GunView
var _skin := 0
var _sight := &"iron"
var _look := Vector2.ZERO

@onready var player: Player = get_parent()


func _ready() -> void:
	add_to_group("shared_state")
	set_process(false)
	set_process_unhandled_input(false)


## Owner only: takes out the guns or puts them away.
func draw(on: bool) -> void:
	if on == drawn:
		return
	drawn = on
	if on:
		_make_gun()
		player.view.set_first_person(true)
		_tell()
	else:
		for node: Node in [gun, thrower, hud]:
			node.queue_free()
		gun = null
		player.view.set_first_person(false)
		_show_gun.rpc(&"", 0, &"iron")
	player.show_body(not on)
	player.aiming = on
	set_process(on)
	set_process_unhandled_input(on)


## True while the gun is held to the eye.
func aims() -> bool:
	return gun != null and gun.aiming


func refill() -> void:
	if gun:
		gun.refill()
		thrower.refill()


func _make_gun() -> void:
	var camera := player.view.camera
	gun = Gun.new()
	gun.hip_fov = Settings.values.fov
	gun.exclude = [player.get_rid(), player.hit_boxes.get_rid()]
	gun.silenced = quiet
	for id in loadout:
		gun.guns.append(load("res://weapons/%s.tres" % id))
	camera.add_child(gun)
	thrower = GrenadeThrower.new()
	camera.add_child(thrower)
	gun.arms.setup(player.human.look)
	gun.arms.thrower = thrower
	hud = load("res://weapons/gun_hud.tscn").instantiate()
	add_child(hud)
	hud.bind(gun, thrower)
	gun.kicked.connect(func(up: float, left: float) -> void:
		player.pitch = clampf(player.pitch + up, -1.45, 1.4)
		player.yaw = wrapf(player.yaw + left, -PI, PI))
	gun.switched.connect(func(_id: StringName) -> void: _tell())
	gun.reload_started.connect(func() -> void: _gesture.rpc(&"reload"))
	gun.fired.connect(_on_fired)
	thrower.thrown.connect(func(kind: StringName, from: Vector3, velocity: Vector3, fuse: float) -> void: _throw.rpc(kind, from, velocity, fuse))


func _process(delta: float) -> void:
	var free := Controls.active() and player.stance != &"dead" and not player.seat
	gun.visible = player.seat == null and player.stance != &"dead"
	var flat := Vector2(player.velocity.x, player.velocity.z)
	gun.update(delta, {
		"trigger": free and Input.is_action_pressed("fire") and not thrower.holding, "aim": free and Input.is_action_pressed("aim"),
		"reload": free and Input.is_action_pressed("reload"), "sprint": Input.is_action_pressed("sprint"),
		"speed": flat.length(), "grounded": player.is_on_floor(), "crouched": player.stance in [&"crouch", &"prone"], "look": _look,
	})
	_look = Vector2.ZERO
	thrower.update(free and Input.is_action_pressed("grenade"), Vector3(flat.x, 0, flat.y) * INHERIT, free and Input.is_action_just_pressed("fire"), delta)


func _unhandled_input(event: InputEvent) -> void:
	if not Controls.active() or player.stance == &"dead" or player.seat:
		return
	if event is InputEventMouseMotion:
		_look += event.relative
		return
	if not event.is_pressed() or event.is_echo():
		return
	for i in Gun.IDS.size():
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


# ---------------------------------------------------------------- network
func _tell() -> void:
	_show_gun.rpc(gun.id, gun.skin, gun.sight)


func _on_fired(_from: Vector3, _direction: Vector3, hits: Array) -> void:
	var points := PackedVector3Array()
	for hit: Dictionary in hits:
		points.append(hit.position)
	shot.emit(points)
	_shot.rpc(points)


## The host tells newcomers what everybody holds.
func send_state_to(peer: int) -> void:
	if gun_id != &"":
		_show_gun.rpc_id(peer, gun_id, _skin, _sight)


@rpc("any_peer", "call_local", "reliable")
func _show_gun(id: StringName, skin: int, sight: StringName) -> void:
	if not multiplayer.get_remote_sender_id() in [1, player.peer]:
		return
	gun_id = id
	_skin = skin
	_sight = sight
	var held: GunData = null if id == &"" else load("res://weapons/%s.tres" % id)
	player.human.set_weapon(held.kind if held else &"none", held)
	if player.is_mine():
		return
	if not is_instance_valid(_view):
		_view = GunView.new()
		player.human.hand_socket().add_child(_view)
	_view.show_gun(id, skin, sight)


@rpc("any_peer", "call_remote", "unreliable")
func _shot(points: PackedVector3Array) -> void:
	if multiplayer.get_remote_sender_id() == player.peer and is_instance_valid(_view):
		_view.silenced = quiet
		_view.play_shot(points)
		shot.emit(points)


@rpc("any_peer", "call_local", "unreliable")
func _gesture(clip: StringName) -> void:
	if multiplayer.get_remote_sender_id() == player.peer:
		player.human.play_gesture(clip)


@rpc("any_peer", "call_remote", "reliable")
func _throw(kind: StringName, from: Vector3, velocity: Vector3, fuse: float) -> void:
	if multiplayer.get_remote_sender_id() == player.peer and kind in Grenade.KINDS:
		Grenade.throw(get_tree().current_scene, kind, from, velocity, false, clampf(fuse, 0.0, Grenade.FUSE[kind]))
		player.human.play_gesture(&"throw")
