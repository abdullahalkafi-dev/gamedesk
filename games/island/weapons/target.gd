class_name RangeTarget
extends Node3D
## A pop-up target on a stand. It falls when it has taken enough damage; it can also slide sideways.

signal hit(part: StringName, damage: int)
signal knocked(part: StringName)

const HEALTH := 40
const SWING_TIME := 0.22

## Metres the target slides to each side; 0 stands still.
@export var slide := 0.0
@export var slide_speed := 1.4
## Stands up again by itself this many seconds after falling; 0 leaves it down.
@export var comes_back := 2.5
@export var standing := true

var health := HEALTH
var _angle := 0.0
var _clock := 0.0
var _down_for := 0.0
var _home := Vector3.ZERO

@onready var pivot: Node3D = $Pivot
@onready var carriage: Node3D = $Stand


func _ready() -> void:
	_home = position
	_clock = randf() * TAU
	_angle = 0.0 if standing else -PI / 2.0
	pivot.rotation.x = _angle
	_set_solid(standing)
	for zone: TargetZone in pivot.find_children("*", "TargetZone"):
		zone.set_meta("body_id", get_instance_id())
		zone.set_meta("keeps_holes", true)


func take_hit(damage: int, part: StringName, _direction: Vector3) -> bool:
	if not standing:
		return false
	health -= damage
	hit.emit(part, damage)
	Effects.of(self).sound("target_clang", pivot.global_position + Vector3.UP * 0.6, -4.0)
	if health > 0:
		return false
	drop()
	knocked.emit(part)
	return true


func raise() -> void:
	standing = true
	health = HEALTH
	_set_solid(true)


func drop() -> void:
	standing = false
	_down_for = 0.0
	_set_solid(false)


func _physics_process(delta: float) -> void:
	if slide > 0.0:
		_clock += delta * slide_speed / slide
		position = _home + basis.x * sin(_clock) * slide
	_angle = move_toward(_angle, 0.0 if standing else -PI / 2.0, delta * PI / 2.0 / SWING_TIME)
	pivot.rotation.x = _angle
	if not standing and comes_back > 0.0:
		_down_for += delta
		if _down_for >= comes_back:
			raise()


func _set_solid(on: bool) -> void:
	for zone: TargetZone in pivot.find_children("*", "TargetZone"):
		zone.collision_layer = Layers.HIT if on else 0
