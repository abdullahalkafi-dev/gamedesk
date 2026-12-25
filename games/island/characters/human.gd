class_name Human
extends Node3D
## Stand-in until the real people arrive: a grey body with the same functions.


func set_look(_look: Dictionary) -> void: pass
static func random_look(_seed: int) -> Dictionary: return {}
func set_motion(_state: StringName, _velocity: Vector2, _speed := 1.0) -> void: pass
func set_aim(_pitch: float) -> void: pass
func set_talking(_level: float) -> void: pass
func set_weapon(_kind: StringName) -> void: pass
func play_gesture(_name: StringName) -> void: pass
func set_first_person(on: bool) -> void: visible = not on
