extends TeaCup
## Something to eat from the right hand; it is gone after three bites.

const Synth := preload("res://life/synth.gd")

var colour := Color(0.8, 0.6, 0.3)


func _ready() -> void:
	super()
	var shape := SphereMesh.new()
	shape.radius = 0.04
	shape.height = 0.06
	var look := StandardMaterial3D.new()
	look.albedo_color = colour
	look.roughness = 0.6
	shape.material = look
	_glass.mesh = shape


func _taste() -> void:
	Synth.play(_glass, "crunch", -6.0, Vector3.ZERO, 20.0)
