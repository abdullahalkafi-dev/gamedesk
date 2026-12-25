class_name GhostWeakness
extends RefCounted
## What holds a ghost back, the same for the computer ghost and a friend: torches, salt, the bell, rest and holy ground.

const SLOWED := 16
const STUNNED := 32
const RESTING := 64
const WEAK := 128
const STILL := 8                     # frozen by two beams

var stun := 0.0
var rest := 0.0
var safe := 0.0                      # seconds in which torches do nothing
var frozen := 0.0
var holy := 0.0                      # seconds spent on holy ground
var weak := false
var flags := 0


## Returns how fast she may go now, from 0 to 1. `beams` torches shine in her face; `holy_distance` is to the nearest holy place.
func step(delta: float, beams: int, holy_distance: float) -> float:
	stun = maxf(stun - delta, 0.0)
	rest = maxf(rest - delta, 0.0)
	safe = maxf(safe - delta, 0.0)
	var pace := 1.0
	flags = 0
	if holy_distance < HorrorRules.HOLY_REACH:
		holy += delta
		weak = weak or holy > HorrorRules.HOLY_LIMIT
	elif holy_distance > HorrorRules.HOLY_LEAVE:
		holy = 0.0
		weak = false
	if weak:
		pace = HorrorRules.HOLY_PACE
		flags |= WEAK
	if safe <= 0.0 and beams >= 2:
		frozen += delta
		pace = 0.0
		flags |= STILL
		if frozen >= HorrorRules.FREEZE:
			frozen = 0.0
			safe = HorrorRules.FREEZE_SAFE
	else:
		frozen = 0.0
		if safe <= 0.0 and beams == 1:
			pace *= HorrorRules.BEAM_SLOW
			flags |= SLOWED
	if stun > 0.0:
		pace = 0.0
		flags |= STUNNED
	if rest > 0.0:
		pace = 0.0
		flags |= RESTING
	return pace


func can_catch() -> bool:
	return flags & (STILL | STUNNED | RESTING | WEAK) == 0 and stun <= 0.0 and rest <= 0.0
