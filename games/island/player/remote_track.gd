class_name RemoteTrack
extends RefCounted
## Remembers the last positions received for somebody else and plays them back 0.1 s late, so motion stays smooth.

const DELAY := 0.1
const KEEP := 12

var _spots: Array[Array] = []          # [time, position, turn, velocity]


func add(at: Vector3, turn: Vector3, speed: Vector3) -> void:
	_spots.append([Time.get_ticks_msec() * 0.001, at, turn, speed])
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
	person.global_position = a[1].lerp(b[1], t)
	person.velocity = a[3].lerp(b[3], t)
	person.yaw = lerp_angle(a[2].x, b[2].x, t)
	person.pitch = lerpf(a[2].y, b[2].y, t)
	person.facing = lerp_angle(a[2].z, b[2].z, t)
