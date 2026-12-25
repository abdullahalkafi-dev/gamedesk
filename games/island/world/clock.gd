class_name IslandClock
extends Node
## Time of day and weather, the same for everybody. The host decides; the other PCs follow.

const DAY := 28.0                      # real minutes from sunrise to sunset
const NIGHT := 11.0
const SUNRISE := 5.5
const SUNSET := 18.5
const STEP := 0.2                      # seconds between two moves of the sun
const SEND_EVERY := 5.0
const DRY := Vector2(7.0, 15.0)        # real minutes, shortest and longest
const WET := Vector2(2.0, 4.5)
const TURN := 25.0                     # seconds a shower needs to begin or end

var running := true

var _daylight: Daylight
var _wanted_rain := 0.0
var _change := randf_range(DRY.x, DRY.y) * 60.0
var _wait := 0.0
var _send := 0.0


func _ready() -> void:
	_daylight = get_parent().get_node("Daylight")
	add_to_group("shared_state")


func _process(delta: float) -> void:
	if not running or not Net.online():
		return
	_daylight.rain = move_toward(_daylight.rain, _wanted_rain, delta / TURN) if _daylight.rain != _wanted_rain else _wanted_rain
	_wait += delta
	if _wait > STEP:
		_daylight.hour = fposmod(_daylight.hour + _wait * _hours_per_second(), 24.0)
		_wait = 0.0
	if not multiplayer.is_server():
		return
	_change -= delta
	if _change <= 0.0:
		var spell := WET if _wanted_rain == 0.0 else DRY
		_wanted_rain = randf_range(0.45, 1.0) if _wanted_rain == 0.0 else 0.0
		_change = randf_range(spell.x, spell.y) * 60.0
	_send -= delta
	if _send <= 0.0 and not multiplayer.get_peers().is_empty():
		_send = SEND_EVERY
		_follow.rpc(_daylight.hour, _wanted_rain)


func _hours_per_second() -> float:
	var hour := _daylight.hour
	if hour > SUNRISE and hour < SUNSET:
		return (SUNSET - SUNRISE) / (DAY * 60.0)
	return (24.0 - SUNSET + SUNRISE) / (NIGHT * 60.0)


func send_state_to(peer: int) -> void:
	_follow.rpc_id(peer, _daylight.hour, _wanted_rain)


@rpc("authority", "call_remote", "reliable")
func _follow(hour: float, rain: float) -> void:
	_wanted_rain = rain
	if absf(angle_difference(hour / 24.0 * TAU, _daylight.hour / 24.0 * TAU)) > 0.02:    # about 5 minutes on the clock
		_daylight.hour = hour
