class_name RemoteTrack
extends RefCounted
## Remembers the last positions received for somebody else and plays them back a moment late, so motion stays smooth.

const DELAY := 0.12
const GUESS := 0.2                     # seconds it walks on when packets are missing
const KEEP := 12
const CLOCK_DRIFT := 0.0005            # seconds a packet, so that a changed connection is learnt again

var _spots: Array[Array] = []          # [time, position, turn, velocity]
var _offset := INF                     # from the sender's clock to this one, on the fastest way


## `sent` is the sender's clock; without it the time of arrival counts.
func add(at: Vector3, turn: Vector3, speed: Vector3, sent := -1.0) -> void:
	var now := Time.get_ticks_msec() * 0.001
	var time := now
	if sent >= 0.0:
		_offset = minf(now - sent, _offset + CLOCK_DRIFT)
		time = sent + _offset
	_spots.append([time, at, turn, speed])
	if _spots.size() > KEEP:
		_spots.pop_front()


## `person` is a Player or a Bot.
func sample(person: Node3D) -> void:
	if _spots.is_empty():
		return
	var now := Time.get_ticks_msec() * 0.001 - DELAY
	var i := _spots.size() - 1
	while i > 0 and _spots[i][0] > now:
		i -= 1
	var a: Array = _spots[i]
	var b: Array = _spots[mini(i + 1, _spots.size() - 1)]
	var span: float = b[0] - a[0]
	var t := clampf((now - a[0]) / span, 0.0, 1.0) if span > 0.001 else 1.0
	if a[1].distance_to(b[1]) > 8.0:   # a teleport is not a walk
		t = 1.0
	var at: Vector3 = a[1].lerp(b[1], t)
	if i == _spots.size() - 1:
		at += a[3] * clampf(now - a[0], 0.0, GUESS)
	person.global_position = at
	person.velocity = a[3].lerp(b[3], t)
	person.yaw = lerp_angle(a[2].x, b[2].x, t)
	person.pitch = lerpf(a[2].y, b[2].y, t)
	person.facing = lerp_angle(a[2].z, b[2].z, t)
