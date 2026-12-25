class_name PlayerMotion
extends Node
## Moves the own player: walk, sprint, crouch, slide, prone, jump, climb, swim and dive.

const WALK := 1.6
const RUN := 4.2
const SPRINT := 6.6
const CROUCH := 1.8
const PRONE := 0.8
const SWIM := 1.8
const SWIM_FAST := 2.8
const JUMP := 4.7
const STEP_HEIGHT := 0.42              # house plinths and stairs
const STEP_ONTO := 0.16                # metres past the edge, or the round body slips back down
const SLIDE_START := 8.2
const SWIM_DEPTH := 1.35               # deeper than this and the player floats
const SWIM_REACH := 2.9                # above the feet of a swimmer: banks and jetties up to 1.4 m over the water
const GHOST := 11.0
const GHOST_FAST := 20.0
const GHOST_HEIGHT := 60.0             # metres above the ground
const FLOAT := -1.42                   # feet below the surface while floating
const BREATH := 45.0
const WEDGED := 0.25                   # seconds in the air without moving: the feet hold on something
const HEIGHTS := {&"crouch": 1.25, &"prone": 0.75, &"swim": 1.2}

var breath := BREATH
var slide := 0.0                       # speed left in a slide
var climb_time := 0.0
var control := true                    # off while a menu, a seat or a cutscene has the player
var pace := 1.0                        # activities slow somebody down with it

var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _climb_length := 0.5
var _want_low := &""                   # crouch or prone, as chosen with the keys
var _fall_speed := 0.0
var _hanging := 0.0

@onready var player: Player = get_parent()


func _unhandled_input(event: InputEvent) -> void:
	if not player.is_mine() or not Controls.active() or player.seat or pace <= 0.0:
		return
	if event.is_action_pressed("crouch"):
		if Input.is_action_pressed("sprint") and _flat_speed() > 5.0 and player.is_on_floor():
			slide = SLIDE_START
			_want_low = &"crouch"
		else:
			_want_low = &"" if _want_low == &"crouch" else &"crouch"
	elif event.is_action_pressed("prone"):
		_want_low = &"" if _want_low == &"prone" else &"prone"


func _physics_process(delta: float) -> void:
	if pace <= 0.0 and player.health > 0 and not player.seat:
		player.velocity = Vector3.ZERO
		slide = 0.0
		climb_time = 0.0
		_fall_speed = 0.0
		return
	if player.ghost:
		_drift(delta)
		return
	if player.stance == &"dead":
		player.velocity = Vector3(0, player.velocity.y - 9.8 * delta, 0)
		player.move_and_slide()
		return
	if player.seat:
		player.global_position = player.seat.global_position
		player.velocity = Vector3.ZERO
		return
	if climb_time > 0.0:
		_climb(delta)
		return
	var wish := Vector2.ZERO
	if control and Controls.active():
		wish = Input.get_vector("left", "right", "forward", "back")
	var direction := Vector3(wish.x, 0, wish.y).rotated(Vector3.UP, player.yaw)
	_keep_on_island()
	if _swims():
		_swim(direction, wish, delta)
	else:
		_walk(direction, wish, delta)
	_set_height(HEIGHTS.get(player.stance, 1.8))


func _swims() -> bool:
	var depth := Water.depth_at(player.global_position.x, player.global_position.z)
	var under := Water.LEVEL - player.global_position.y        # how deep the feet are
	return depth > SWIM_DEPTH and under > SWIM_DEPTH - 0.1 or player.stance == &"swim" and under > 0.9 and depth > 1.0


## Nobody leaves the island's square. And the ground has no caves: feet below it are a mistake. A swimmer's body
## starts above the feet, so theirs may dip in the shallows, and come out again with the first step.
func _keep_on_island() -> void:
	var edge := Terrain.SIZE / 2 - 4.0
	player.global_position.x = clampf(player.global_position.x, -edge, edge)
	player.global_position.z = clampf(player.global_position.z, -edge, edge)
	var ground := Terrain.current.height_at(player.global_position.x, player.global_position.z)
	if player.global_position.y < ground - (0.5 if player.stance == &"swim" and _swims() else 0.2):
		player.global_position.y = ground
		player.velocity.y = 0.0
		_fall_speed = 0.0


func _walk(direction: Vector3, wish: Vector2, delta: float) -> void:
	breath = minf(breath + delta * 12.0, BREATH)
	var on_floor := player.is_on_floor() or _hanging > WEDGED
	var stance := _want_low if _want_low else &"ground"
	if stance == &"ground" and player.stance in [&"crouch", &"prone"] and not _has_room(1.8):
		stance = &"crouch"
	var speed := RUN
	if player.arms.aims() or player.aiming and not player.arms.drawn:
		speed = 2.4
	elif Input.is_action_pressed("sprint") and wish.y < -0.3 and control:
		speed = SPRINT
		if stance != &"ground" and slide <= 0.0 and _has_room(1.8):
			_want_low = &""
			stance = &"ground"
	if stance == &"crouch":
		speed = CROUCH
	elif stance == &"prone":
		speed = PRONE
	speed *= pace
	speed *= lerpf(1.0, 0.55, clampf((Water.LEVEL - player.global_position.y) / 1.2, 0.0, 1.0))   # wading

	var flat := Vector3(player.velocity.x, 0, player.velocity.z)
	if slide > 0.0:
		slide -= delta * (6.5 if on_floor else 1.0)
		var ahead := flat.normalized() if flat.length() > 0.5 else direction
		flat = (ahead + direction * delta * 1.2).normalized() * maxf(slide, CROUCH)
		if slide < 2.2:
			slide = 0.0
	else:
		var grip := 11.0 if on_floor else 2.2
		flat = flat.lerp(direction * speed, 1.0 - exp(-grip * delta))
	player.velocity.x = flat.x
	player.velocity.z = flat.z

	if on_floor:
		if _fall_speed < -13.0:
			player.take_fall(-_fall_speed)
		_fall_speed = 0.0
		if control and Controls.active() and Input.is_action_just_pressed("jump"):
			if _want_low:
				_want_low = &""
			elif not _try_climb():
				player.velocity.y = JUMP
				stance = &"air"
	else:
		player.velocity.y -= 12.5 * delta
		_fall_speed = player.velocity.y
		if Input.is_action_pressed("jump") and control and player.velocity.y < 1.5 and _try_climb():
			return
		if player.velocity.y < -2.5 or player.velocity.y > 1.0:
			stance = &"air"
	player.stance = stance
	var height := player.global_position.y
	_move(delta)
	# Jammed between two steep faces: not on a floor, not falling either. Jumping must still work there.
	_hanging = _hanging + delta if not player.is_on_floor() and absf(player.global_position.y - height) < 0.2 * delta else 0.0
	if _hanging > WEDGED:
		player.velocity.y = 0.0
		_fall_speed = 0.0


func _swim(direction: Vector3, wish: Vector2, delta: float) -> void:
	_want_low = &""
	slide = 0.0
	_fall_speed = 0.0
	player.stance = &"swim"
	var fast := Input.is_action_pressed("sprint")
	var target := direction * (SWIM_FAST if fast else SWIM)
	var surface := Water.height_at(player.global_position.x, player.global_position.z) + FLOAT
	var at_surface := player.global_position.y > surface - 0.25
	var sink := 0.0
	if wish.y < 0.0 and player.pitch < -0.45:                  # look down and swim to dive
		sink = player.pitch * 1.6
	if Input.is_action_pressed("crouch"):
		sink = -1.7
	if Input.is_action_pressed("jump") and control:
		sink = 1.8
	if at_surface and sink >= 0.0:
		target.y = (surface - player.global_position.y) * 5.0
	else:
		target.y = sink if sink != 0.0 else player.pitch * -1.2 * wish.y + 1.5 * float(player.pitch > -0.45 or wish == Vector2.ZERO)
		if player.global_position.y > surface and target.y > 0.0:
			target.y = 0.0
	player.velocity = player.velocity.lerp(target, 1.0 - exp(-3.0 * delta))
	var head_under := player.global_position.y + 1.6 < Water.LEVEL
	breath = maxf(breath - delta, 0.0) if head_under else minf(breath + delta * 12.0, BREATH)
	if control and Input.is_action_pressed("jump") and at_surface and _try_climb():
		return
	_move(delta)


## Ghosts fly where they look, through walls but not into the ground.
func _drift(delta: float) -> void:
	var wish := Vector2.ZERO
	var rise := 0.0
	if control and Controls.active():
		wish = Input.get_vector("left", "right", "forward", "back")
		rise = Input.get_axis("crouch", "jump")
	var way := Basis.from_euler(Vector3(player.pitch, player.yaw, 0)) * Vector3(wish.x, 0, wish.y) + Vector3.UP * rise
	player.velocity = player.velocity.lerp(way.limit_length() * (GHOST_FAST if Input.is_action_pressed("sprint") else GHOST), 1.0 - exp(-5.0 * delta))
	var at := player.global_position + player.velocity * delta
	var edge := Terrain.SIZE / 2 - 20.0
	at.x = clampf(at.x, -edge, edge)
	at.z = clampf(at.z, -edge, edge)
	var ground := maxf(Terrain.current.height_at(at.x, at.z), Water.LEVEL - 1.0)
	at.y = clampf(at.y, ground + 0.1, ground + GHOST_HEIGHT)
	player.global_position = at
	player.stance = &"swim"
	breath = BREATH


func _move(delta: float) -> void:
	var before := player.global_position
	var wanted := Vector3(player.velocity.x, 0, player.velocity.z)
	var speed := player.velocity
	player.move_and_slide()
	var moved := player.global_position - before
	moved.y = 0.0
	if wanted.length() > 0.1 and moved.length() < wanted.length() * delta * 0.7 and player.stance != &"prone":
		_step_up(wanted * delta - moved, speed)


## Walks up steps and plinths: if there is flat ground a little higher right ahead, stand on it.
func _step_up(rest: Vector3, speed: Vector3) -> void:
	var ahead := rest.normalized()
	var probe := player.global_position + ahead * 0.42
	var ask := PhysicsRayQueryParameters3D.create(probe + Vector3.UP * (STEP_HEIGHT + 0.05), probe + Vector3.UP * 0.04, player.collision_mask, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ask)
	if not hit or hit.normal.y < 0.7:
		return
	var lift: Vector3 = Vector3.UP * (hit.position.y - player.global_position.y + 0.01)
	var start := player.global_transform
	if player.test_move(start, lift) or player.test_move(start.translated(lift), ahead * STEP_ONTO):
		return
	player.global_position += lift + ahead * STEP_ONTO
	player.velocity = Vector3(speed.x, 0, speed.z)


# ---------------------------------------------------------------- climbing
## Looks for an edge between knee and just above head height right in front, with room on top.
func _try_climb() -> bool:
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, player.yaw)
	var space := player.get_world_3d().direct_space_state
	var feet := player.global_position
	var swimming := player.stance == &"swim"
	var reach := SWIM_REACH if swimming else 2.35
	var top := feet + ahead * 0.75 + Vector3.UP * reach
	var ask := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * (reach - 0.4), Layers.WORLD, [player.get_rid()])
	var edge := space.intersect_ray(ask)
	if not edge or edge.normal.y < 0.75:
		return false
	var height: float = edge.position.y - feet.y
	if height < 0.5:
		return false
	var wall := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * height * 0.8, feet + Vector3.UP * height * 0.8 + ahead * 0.9, Layers.WORLD, [player.get_rid()])
	if not swimming and not space.intersect_ray(wall):      # a jetty's deck has nothing under it
		return false
	var room := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.28
	body.height = 1.2
	room.shape = body
	room.transform.origin = edge.position + Vector3.UP * 0.66
	room.collision_mask = Layers.WORLD
	if not space.intersect_shape(room, 1).is_empty():
		return false
	_climb_from = feet
	_climb_to = edge.position + ahead * 0.12
	_climb_length = lerpf(0.35, 0.8, clampf(height / 2.0, 0.0, 1.0))
	climb_time = _climb_length
	player.velocity = Vector3.ZERO
	player.human.play_gesture(&"climb_up")
	return true


func _climb(delta: float) -> void:
	climb_time = maxf(climb_time - delta, 0.0)
	var t := 1.0 - climb_time / _climb_length
	var at := _climb_from.lerp(_climb_to, smoothstep(0.35, 1.0, t))
	at.y = lerpf(_climb_from.y, _climb_to.y, smoothstep(0.0, 0.75, t))
	player.global_position = at
	player.stance = &"air"
	if climb_time == 0.0:
		player.stance = &"ground"


func _has_room(height: float) -> bool:
	return not player.test_move(player.global_transform, Vector3.UP * (height - player.shape.shape.height))


func _set_height(height: float) -> void:
	var body: CapsuleShape3D = player.shape.shape
	if not is_equal_approx(body.height, height):
		body.height = height
		player.shape.position.y = height / 2.0
	if player.stance == &"swim":
		player.shape.position.y = 1.05


func _flat_speed() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()
