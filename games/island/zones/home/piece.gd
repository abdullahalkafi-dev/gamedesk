extends "res://zones/japan/piece.gd"
## A model that also uses the materials of the shared house and the lighthouse.

const OwnMats := preload("res://zones/home/mats.gd")


func _show(source: Node) -> void:
	for found: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		OwnMats.apply(found.mesh)
	super(source)
