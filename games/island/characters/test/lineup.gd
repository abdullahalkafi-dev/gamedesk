extends Node3D
## Eight people with different looks side by side, facing +Z.

const PEOPLE := [
	["m", 0, 0, 1, "casual", 0, 0, 0], ["f", 0, 0, 1, "bangla", 1, 4, 0], ["m", 1, 1, 3, "bangla", 2, 0, 0], ["f", 1, 2, 0, "japan", 7, 0, 1],
	["m", 2, 2, 0, "japan", 6, 1, 2], ["f", 2, 1, 4, "casual", 4, 3, 0], ["m", 0, 1, 4, "port", 0, 0, 0], ["f", 0, 1, 2, "swim", 2, 2, 1]]
const APART := 0.78


func _ready() -> void:
	for i in PEOPLE.size():
		var p: Array = PEOPLE[i]
		var person := Human.new()
		person.set_look({"body": p[0], "face": p[1], "hair": p[2], "skin": p[3], "outfit": p[4], "top_color": HumanLooks.TOP_COLORS[p[5]],
				"bottom_color": HumanLooks.BOTTOM_COLORS[p[6]], "hair_color": HumanLooks.HAIR_COLORS[p[7]], "team_color": Color(0.75, 0.14, 0.12)})
		add_child(person)
		person.position.x = (i - (PEOPLE.size() - 1) * 0.5) * APART
