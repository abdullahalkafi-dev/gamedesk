extends Object
## What a guard can notice: sight depends on distance, light, stance, movement and clothes; sounds carry a set distance.

const RANGE := 65.0                  # metres in daylight
const ALARMED_RANGE := 85.0
const WIDE := 0.25                   # cosine: the edge of what is seen at all
const AHEAD := 0.7                   # cosine: inside this it is seen well
const TOUCH := 2.5                   # seen from any side
const UNIFORM_SEEN := 7.0            # closer than this a uniform does not fool anybody
const DARK := 0.25                   # light left at night away from lamps
const LAMP := 0.85                   # light under a lamp
## How fast each difficulty notices.
const NOTICE := {"Easy": 0.65, "Normal": 1.0, "Hard": 1.45}
## How far each sound carries, in metres.
const HEARD := {"shot": 75.0, "silenced": 12.0, "explosion": 160.0, "noise": 32.0, "run": 11.0, "walk": 4.0, "crouch": 1.5}


## 0 in full darkness to 1 in daylight.
static func light_at(night: float, under_lamp: bool) -> float:
	var sky := lerpf(1.0, DARK, clampf(night, 0.0, 1.0))
	return maxf(sky, LAMP) if under_lamp else sky


## How much of "now I am sure" a guard gains each second. 0 means it sees nothing.
## `facing` is the cosine between the guard's view and the way to the person, `speed` in metres a second.
static func notice_rate(distance: float, light: float, stance: StringName, speed: float, disguised: bool, facing: float, alarmed: bool) -> float:
	var reach := (ALARMED_RANGE if alarmed else RANGE) * lerpf(0.45, 1.0, light)
	if distance > reach or (facing < WIDE and distance > TOUCH):
		return 0.0
	if disguised and distance > UNIFORM_SEEN:
		return 0.0
	var rate := 1.0 / (0.35 + distance / 22.0)
	rate *= lerpf(0.4, 1.0, light)
	rate *= {&"crouch": 0.5, &"prone": 0.22}.get(stance, 1.0)
	rate *= 1.6 if speed > 3.5 else 1.0 if speed > 0.5 else 0.7
	if facing < AHEAD and distance > TOUCH:
		rate *= 0.55
	if disguised:
		rate *= 0.35
	return rate * (1.6 if alarmed else 1.0)


## The sound of somebody's feet, or "" when they make none.
static func step_sound(stance: StringName, speed: float) -> String:
	if speed < 0.5 or stance not in [&"ground", &"crouch"]:
		return ""
	if stance == &"crouch":
		return "crouch"
	return "run" if speed > 3.5 else "walk"
