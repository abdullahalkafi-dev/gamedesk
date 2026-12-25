extends "res://zones/japan/piece.gd"
## A vermilion gate in one of three sizes, for shrine paths and the bazaar.

@export_enum("small", "medium", "large") var size := "medium"


func _ready() -> void:
	model = "shrine/torii_" + size
	super()
