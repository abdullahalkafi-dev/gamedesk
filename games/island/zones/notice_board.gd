extends Interactable
## The notice board at the bazaar opens the list of things to do on the island.


func _ready() -> void:
	super()
	used.connect(func(peer: int) -> void:
		if peer == multiplayer.get_unique_id():
			Hud.open("notices"))
