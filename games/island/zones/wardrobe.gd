extends Interactable
## The wardrobe at the bazaar opens the character screen for whoever uses it.


func _ready() -> void:
	super()
	used.connect(func(peer: int) -> void:
		if peer == multiplayer.get_unique_id():
			Hud.open("character"))
