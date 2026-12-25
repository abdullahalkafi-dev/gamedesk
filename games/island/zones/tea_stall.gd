extends Interactable
## The village tea stall: whoever asks gets a cup in the hand and drinks it.


func _ready() -> void:
	super()
	used.connect(_serve)


func _serve(peer: int) -> void:
	var player: Player = Player.all.get(peer)
	if not player or player.human.has_node("TeaCup") or player.arms.drawn:
		return
	ThingSound.play(self, "tea_pour", -6.0)
	var cup := TeaCup.new()
	cup.name = "TeaCup"
	player.human.add_child(cup)
