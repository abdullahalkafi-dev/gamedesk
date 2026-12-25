extends Node
## Puts the small games on the island: fishing, the two races, football and ludo.


func _ready() -> void:
	for game: Array in [["Fishing", Fishing.new()], ["CarRace", Race.new(&"car")], ["BoatRace", Race.new(&"boat")],
			["Football", Football.new()], ["Ludo", BoardGame.new()]]:
		game[1].name = game[0]
		add_child(game[1])
