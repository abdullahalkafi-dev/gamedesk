extends "res://zones/home/thing.gd"
## The wooden radio: players switch it on and off, its dial lights while it is on.


func _ready() -> void:
	states = 2
	prompt = "Turn radio on"
	super()
	var dial := BoxMesh.new()
	dial.size = Vector3(0.16, 0.05, 0.005)
	var glow := _glowing(dial, Color(1.0, 0.62, 0.2), 2.2, Vector3(0.09, 0.05, 0.111))
	glow.hide()
	state_changed.connect(func(value: int, _instant: bool) -> void:
		glow.visible = value == 1
		prompt = "Turn radio off" if value else "Turn radio on")
