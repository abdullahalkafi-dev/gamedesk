class_name Player
extends CharacterBody3D
## First-person walker for the look test. The real movement system comes in phase 1b.

const WALK_SPEED := 4.2
const SPRINT_SPEED := 6.6
const ACCELERATION := 12.0
const JUMP_SPEED := 4.4
const MOUSE_SENSITIVITY := 0.0021

@onready var camera: Camera3D = $Camera
@onready var gun: Gun = $Camera/Gun


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var zoom := camera.fov / Gun.HIP_FOV
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY * zoom)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * MOUSE_SENSITIVITY * zoom, -1.45, 1.45)
		gun.add_sway(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var direction := (basis * Vector3(input.x, 0, input.y)).normalized()
	var speed := SPRINT_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) and not gun.aiming else WALK_SPEED
	var target := direction * speed
	velocity.x = move_toward(velocity.x, target.x, ACCELERATION * speed * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCELERATION * speed * delta)
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif Input.is_physical_key_pressed(KEY_SPACE):
		velocity.y = JUMP_SPEED
	move_and_slide()


func _process(delta: float) -> void:
	var active := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	gun.update(delta, active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
		active and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT), Vector2(velocity.x, velocity.z).length())
