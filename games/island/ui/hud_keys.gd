class_name HudKeys
extends HudCard
## The few keys that matter just now. Shown for the first minutes of an evening, for a while when the
## situation changes and after the key page, then it gets out of the way.

const FIRST := 180.0                   # seconds after coming to the island
const CHANGED := 15.0                  # after getting into a car, drawing a gun and so on
const ASKED := 30.0                    # after the key page was closed
## Per situation: [action or "lmb"/"rmb"/"wheel", words]. Keep each to the three or four that matter.
const KEYS := {
	"foot": [["map", "Map"], ["car", "Hold: call a car"], ["scores", "Friends"], ["help", "All keys"]],
	"drive": [["use", "Get out"], ["handbrake", "Brake, drift"], ["sprint", "Boost"], ["car", "Hold: back on the road"]],
	"ride": [["use", "Get out"], ["next_seat", "Other seat"], ["view", "View"]],
	"boat": [["use", "Get out"], ["torch", "Lamp"], ["view", "View"]],
	"gun": [["rmb", "Aim"], ["reload", "Reload"], ["grenade", "Throw"], ["holster", "Put away"]],
	"match": [["scores", "Scores"], ["reload", "Reload"], ["grenade", "Throw"], ["sight", "Sight"]],
	"night": [["torch", "Torch"], ["sprint", "Run"], ["crouch", "Crouch"]],
}

var _age := 0.0
var _left := 0.0
var _situation := ""
var _built := ""


func _init() -> void:
	super(Vector2(0, 1), Vector2(24, -24), Vector2(0, 1))


func _ready() -> void:
	line.add_theme_constant_override("separation", 20)
	Settings.changed.connect(func(id: String) -> void:
		if id == "keys":
			_built = "")
	Net.joined.connect(func() -> void: _age = 0.0)


## The key page was looked at, so the reminder is wanted for a while.
func ask() -> void:
	_left = ASKED


func update(player: Player, bare: bool, delta: float) -> void:
	_age += delta
	_left -= delta
	var now := "" if bare else _now(player)
	if now != _situation:
		if _situation and now:
			_left = maxf(_left, CHANGED)
		_situation = now
	if now and now != _built:
		_build(now)
	set_shown(now != "" and (_age < FIRST or _left > 0.0))


## A helicopter lists its own keys, so nothing is said there.
func _now(player: Player) -> String:
	if player.seat is VehicleSeat:
		var vehicle: Vehicle = player.seat.vehicle
		if vehicle is Helicopter:
			return ""
		return "boat" if vehicle is Boat else "drive" if player.seat.index == 0 else "ride"
	if player.seat:
		return ""
	var activity := Activity.of(player.peer)
	if activity is HorrorNight:
		return "night"
	if activity is PortMatch or activity is CampRaid or activity is IslandHunt:
		return "match"
	return "gun" if player.arms.drawn else "foot"


func _build(id: String) -> void:
	_built = id
	clear()
	for entry: Array in KEYS[id]:
		HudKey.add(line, [entry[0]], entry[1], 22)
