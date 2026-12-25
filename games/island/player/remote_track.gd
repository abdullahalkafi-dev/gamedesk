class_name RemoteTrack
extends RefCounted
## Remembers the last positions received for somebody else and plays them back a little late, so motion stays smooth.
## On a steady connection the delay is little more than the time between two packets; it grows when packets come unevenly.
## When a packet is late, the person walks on for a moment instead of standing still.

const LEAST := 0.045
const MOST := 0.16
const GUESS := 0.12                    # seconds to walk on without news
const KEEP := 12

var delay := 0.1

var _spots: Array[Array] = []          # [time, position, turn, velocity]
var _gap := 0.033                      # usual seconds between two packets
var _uneven := 0.015                   # how far they are from that


func add(at: Vector3, turn: Vector3, speed: Vector3) -> void:
	var now := Time.get_ticks_usec() * 0.000001
	if not _spots.is_empty():
		var gap: float = minf(now - _spots.back()[0], 0.3)
		_uneven = lerpf(_uneven, absf(gap - _gap), 0.06)
		_gap = lerpf(_gap, gap, 0.06)
		delay = move_toward(delay, clampf(_gap * 1.1 + _uneven * 2.0, LEAST, MOST), 0.001)
	_spots.append([now, at, turn, speed])
	if _spots.size() > KEEP:
		_spots.pop_front()


## `person` is a Player or a Bot.
func sample(person: Node3D) -> void:
	if _spots.is_empty():
		return
	var now := Time.get_ticks_usec() * 0.000001 - delay
	var i := _spots.size() - 1
	while i > 0 and _spots[i][0] > now:
		i -= 1
	var a: Array = _spots[i]
	var b: Array = _spots[mini(i + 1, _spots.size() - 1)]
	var span: float = b[0] - a[0]
	var t := clampf((now - a[0]) / span, 0.0, 1.0) if span > 0.001 else 1.0
	if a[1].distance_to(b[1]) > 8.0:   # a teleport is not a walk
		t = 1.0
	var walked_on := Vector3(b[3].x, 0.0, b[3].z) * clampf(now - b[0], 0.0, GUESS)
	person.global_position = a[1].lerp(b[1], t) + walked_on
	person.velocity = a[3].lerp(b[3], t)
	person.yaw = lerp_angle(a[2].x, b[2].x, t)
	person.pitch = lerpf(a[2].y, b[2].y, t)
	person.facing = lerp_angle(a[2].z, b[2].z, t)
