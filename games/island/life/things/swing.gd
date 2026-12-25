extends "res://life/thing.gd"
## A rope swing on a bamboo frame. F sits on the plank, which then swings higher; F again gets off.

const HEIGHT := 2.7
const ROPE := 2.2
const PUSHED := 0.55                   # radians to each side while somebody sits
const PACE := 2.15

var seat := SitSpot.new()

var _pivot := Node3D.new()
var _swing := 0.0
var _time := 0.0


func _ready() -> void:
	enabled = false                    # the plank is what F reaches, not the frame
	super()
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.7, 0.7]:
			rod(self, 0.055, HEIGHT + 0.12, Vector3(x, HEIGHT / 2.0, z / 2.0), BAMBOO, Vector3(-atan(z / HEIGHT), 0, 0))
			solid(Vector3(0.16, 1.2, 0.16), Vector3(x, 0.6, z * 0.78))
	rod(self, 0.06, 2.3, Vector3(0, HEIGHT, 0), BAMBOO, Vector3(0, 0, PI / 2))
	_pivot.position.y = HEIGHT
	add_child(_pivot)
	for x: float in [-0.33, 0.33]:
		rod(_pivot, 0.015, ROPE, Vector3(x, -ROPE / 2.0, 0), Color(0.55, 0.42, 0.25))
	box(_pivot, Vector3(0.78, 0.05, 0.3), Vector3(0, -ROPE, 0), WOOD)
	seat.name = "Seat"
	seat.position.y = -ROPE - SitSpot.SEAT_HEIGHT
	seat.drop = SitSpot.SEAT_HEIGHT
	_pivot.add_child(seat)


func _process(delta: float) -> void:
	_swing = move_toward(_swing, PUSHED if seat.state != 0 else 0.0, delta * (0.12 if seat.state != 0 else 0.18))
	_time += delta
	_pivot.rotation.x = sin(_time * PACE) * _swing
	seat.prompt = "Sit on the swing" if seat.state == 0 else "Swing taken"
