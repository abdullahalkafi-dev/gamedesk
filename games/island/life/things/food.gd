extends "res://life/thing.gd"
## Food at a stall: it is eaten from the hand and makes a hurt person a little better.

const Snack := preload("res://life/snack.gd")
const HEALS := 10

var dish := "food"
var colour := Color(0.8, 0.6, 0.3)


func _ready() -> void:
	prompt = "Eat %s" % dish
	super()
	rod(self, 0.17, 0.03, Vector3(0, 0.98, 0), Color(0.62, 0.62, 0.6))
	for i in 5:
		var ball := SphereMesh.new()
		ball.radius = 0.045
		ball.height = 0.07
		part(self, ball, Vector3(cos(i * TAU / 5.0) * 0.08, 1.025, sin(i * TAU / 5.0) * 0.08), colour)
	rod(self, 0.03, 0.97, Vector3(0, 0.49, 0), WOOD)
	rod(self, 0.19, 0.04, Vector3(0, 0.02, 0), WOOD)
	reach(Vector3(0, 1.05, 0), 0.4)
	used.connect(_serve)


func _serve(peer: int) -> void:
	var player: Player = Player.all.get(peer)
	if not player or player.human.has_node("TeaCup") or player.arms.drawn:
		return
	var snack := Snack.new()
	snack.name = "TeaCup"
	snack.colour = colour
	player.human.add_child(snack)
	if multiplayer.is_server() and player.health > 0 and player.health < Player.FULL_HEALTH:
		player.set_health(mini(player.health + HEALS, Player.FULL_HEALTH))
