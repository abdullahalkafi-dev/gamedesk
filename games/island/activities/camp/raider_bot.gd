class_name RaiderBot
extends Bot
## A computer raider in the secrets game: it goes for a secret, brings it out and fights what stands in the way.

const RAIDER_GUNS: Array[StringName] = [&"ump", &"mac10", &"bizon", &"ump"]
const THINK_AGAIN := 1.0

var _goal_wait := 0.0


func _gun_id() -> StringName:
	return RAIDER_GUNS[absi(peer) % RAIDER_GUNS.size()]


## Its guns are short and it came for the secrets: it keeps going until the enemy is near.
func _fight_range() -> float:
	return 18.0


func _choose_way() -> void:
	_goal_wait -= THINK_EVERY
	if _goal_wait <= 0.0 or _stuck > 1.5 or _agent.is_navigation_finished():
		_goal_wait = THINK_AGAIN
		_stuck = 0.0
		_agent.target_position = match_.roam_point(self)
