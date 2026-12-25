class_name HorrorRules
extends RefCounted
## Every number of the horror night, and the generator that lays out the locks, tools and things of one night.

# ---------------------------------------------------------------- the table: metres and seconds
const COUNTDOWN := 20.0
const LENGTH := 900.0
const RESULTS := 15.0
const WANTED := 5                    # lost things for the altar way
const THINGS_LOCKED := 2             # at most this many of them lie behind a lock
const BATTERIES := 3
const BATTERY_LIFE := 110.0
const BATTERY_GRACE := 0.03          # the host lets a torch run so much longer than the own screen, for the delay
const FOCUS_COST := 4.0              # the battery drains so much faster while the beam is on her
const SALT_PILES := 4
const SALT_CARRIED := 2
const SALT_REACH := 4.0
const STUN := 5.0
const WARD := 25.0                   # salt on a doorway
const WARD_REACH := 0.9
const BELL_PAUSE := 90.0
const BELL_REST := 8.0
const BELL_KNOWS := 5.0
const BEAM_REACH := 13.0
const BEAM_AIM := 0.93               # how straight the torch must point at her
const BEAM_SLOW := 0.5
const FREEZE := 3.0
const FREEZE_SAFE := 9.0
const HOLY_REACH := 7.0              # the altar and both exits
const HOLY_LIMIT := 12.0
const HOLY_LEAVE := 15.0
const HOLY_PACE := 0.6
const EXTRA_LIVES := {1: 2, 2: 1}    # by number of seekers: times a caught one wakes at the start again
const FASTER_EACH_LIFE := 0.08       # alone: the ghost becomes so much faster after each catch
## The difficulty chosen at the board, for the computer ghost and, more gently, for a friend who is the ghost.
## pace: her speed; hearing: how far sounds reach her; grace: the quiet start; lose: seconds until she gives up a
## hunt; lives: extra chances added; breath: how fast a hider's breath runs out; battery: how long a torch lasts.
const LEVELS := {
	"calm": {"name": "Calm", "pace": 0.88, "hearing": 0.75, "grace": 40.0, "lose": 3.0, "lives": 1, "breath": 0.65, "battery": 1.35},
	"normal": {"name": "Normal", "pace": 1.0, "hearing": 1.0, "grace": 25.0, "lose": 4.5, "lives": 0, "breath": 1.0, "battery": 1.0},
	"nightmare": {"name": "Nightmare", "pace": 1.1, "hearing": 1.3, "grace": 15.0, "lose": 6.0, "lives": -1, "breath": 1.35, "battery": 0.75},
}
## What a level does to the pace of a friend who is the ghost.
const FRIEND_LEVEL_PACE := {"calm": 0.93, "normal": 1.0, "nightmare": 1.06}
const BLIND := 25.0                  # a friend who is the ghost waits so long
const GRAB_HOLD := 0.6
const GRAB_MISS := 2.0
const GRAB_REACH := 1.9
const HEART_REACH := 14.0
const UNSEEN := 6.0
const DOOR_HELD := 9.0
const POWER_PAUSE := {"unseen": 20.0, "door": 25.0, "call": 30.0}
## The computer ghost: she rests after each catch, and is this much faster the more friends play (by their number).
const REST := 8.0
const COMPUTER_PACE := {1: 0.90, 2: 0.95, 3: 1.0, 4: 1.04, 5: 1.08}
## A friend who is the ghost, by house (its ghost) and number of seekers, tuned with tests/horror_balance.gd:
## [her pace, seconds she rests after a catch, scale of the power pauses, minutes until dawn, extra chances of a seeker]
const FRIEND := {
	"onryo": {1: [0.66, 45.0, 1.4, 20, 4], 2: [0.72, 60.0, 1.2, 20, 1], 3: [0.66, 45.0, 1.0, 15, 0],
			4: [0.70, 28.0, 0.9, 13, 0], 5: [0.74, 14.0, 0.8, 12, 0]},
	"nishi": {1: [0.66, 24.0, 1.4, 15, 2], 2: [0.74, 14.0, 1.2, 9, 1], 3: [0.82, 8.0, 1.0, 8, 0],
			4: [0.84, 7.0, 0.9, 7, 0], 5: [0.86, 6.0, 0.8, 6, 0]},
}

const TOOLS: Array[String] = ["crowbar", "pliers", "key", "fuse"]
const TOOL_NAMES := {"crowbar": "crowbar", "pliers": "bolt cutter", "key": "old keys", "fuse": "fuse"}
const LOCKS := {"crowbar": "planks", "pliers": "chain", "key": "lock"}
const BACK_WAY: Array[String] = ["fuse", "pliers", "key"]


static func friend(ghost_kind: String, seekers: int, level := "normal") -> Array:
	var rules: Array = FRIEND[ghost_kind][clampi(seekers, 1, 5)].duplicate()
	rules[0] *= FRIEND_LEVEL_PACE[level]
	rules[4] = maxi(rules[4] + LEVELS[level].lives, 0)
	return rules


static func extra_lives(seekers: int, level: String) -> int:
	return maxi(EXTRA_LIVES.get(seekers, 0) + LEVELS[level].lives, 0)


# ---------------------------------------------------------------- one night
## Lays out a night. `places` are the names of the item markers, `rooms` the doors that shut places off
## ([{door, behind}]), `back_exits` how many back ways the house has. Returns:
##   locks: [{tool, door, places}]     a door with its places, or door "" and one place that is a locked chest
##   tools: {tool: place}, things: [place], batteries: [place], salt: [place]
##   boxes: [place]                    places that are a chest or a drawer that must be opened
##   back: int                         which back exit is the other way out
static func plan(places: Array, rooms: Array, back_exits: int, rng: RandomNumberGenerator) -> Dictionary:
	var order: Array = _shuffled(TOOLS, rng)
	var locked_rooms := _shuffled(rooms.filter(func(r: Dictionary) -> bool: return r.behind.any(func(n: String) -> bool: return n in places)), rng)
	var open: Array = _shuffled(places, rng)
	for room: Dictionary in locked_rooms.slice(0, LOCKS.size()):
		for name: String in room.behind:
			open.erase(name)
	var night := {"locks": [], "tools": {}, "things": [], "batteries": [], "salt": [], "boxes": [], "back": rng.randi() % maxi(back_exits, 1)}
	var behind := {}                   # tool that opens -> places still free behind it
	var i := 0
	for tool: String in LOCKS:
		if i < locked_rooms.size():
			var inside: Array = locked_rooms[i].behind.filter(func(n: String) -> bool: return n in places)
			night.locks.append({"tool": tool, "door": locked_rooms[i].door, "places": inside})
			behind[tool] = _shuffled(inside, rng)
		else:
			var box: String = open.pop_back()
			night.locks.append({"tool": tool, "door": "", "places": [box]})
			behind[tool] = [box]
		i += 1
	# A tool may only lie behind a lock whose own tool comes earlier in the order: then there is never a circle.
	for at in order.size():
		var tool: String = order[at]
		var earlier := order.slice(0, at).filter(func(t: String) -> bool: return behind.has(t) and not behind[t].is_empty())
		var place: String = behind[earlier[rng.randi() % earlier.size()]].pop_back() if not earlier.is_empty() and rng.randf() < 0.6 else open.pop_back()
		night.tools[tool] = place
		night.boxes.append(place)
	var hidden := 0
	for tool: String in _shuffled(behind.keys(), rng):
		if hidden < THINGS_LOCKED and not behind[tool].is_empty():
			night.things.append(behind[tool].pop_back())
			hidden += 1
	while night.things.size() < WANTED:
		night.things.append(open.pop_back())
	night.boxes.append_array(night.things)
	for n in BATTERIES:
		night.batteries.append(open.pop_back())
	for n in SALT_PILES:
		night.salt.append(open.pop_back())
	for lock: Dictionary in night.locks:
		if lock.door == "" and not lock.places[0] in night.boxes:
			night.boxes.append(lock.places[0])      # a locked chest with nothing in it
	return night


## Which tools somebody who starts with nothing can get, one after the other.
static func reachable_tools(night: Dictionary) -> Array:
	var got := []
	var more := true
	while more:
		more = false
		for tool: String in night.tools:
			if tool not in got and can_reach(night, night.tools[tool], got):
				got.append(tool)
				more = true
	return got


static func can_reach(night: Dictionary, place: String, tools: Array) -> bool:
	return night.locks.all(func(lock: Dictionary) -> bool: return place not in lock.places or lock.tool in tools)


static func _shuffled(list: Array, rng: RandomNumberGenerator) -> Array:
	var copy := list.duplicate()
	for i in range(copy.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var held: Variant = copy[i]
		copy[i] = copy[j]
		copy[j] = held
	return copy
