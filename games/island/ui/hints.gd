class_name FirstHints
extends PanelContainer
## Short tips for a first evening. Each one goes away for good once the player has done what it says.

const WALKED := 8.0                    # metres that show somebody can walk
## In the order they are shown. "use" jumps the queue when something can be used.
const ORDER: Array[String] = ["move", "car", "map", "board", "help"]

var _text: Label
var _from := Vector3.INF


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text = IslandUI.label(IslandUI.padded(self, 14), "", 23)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hide()


static func done(id: String) -> void:
	Settings.keep_hint(id)


func _process(_delta: float) -> void:
	var player := Player.mine
	if player == null:
		_from = Vector3.INF
		hide()
		return
	if _from == Vector3.INF:
		_from = player.global_position
	elif player.global_position.distance_to(_from) > WALKED and player.seat == null:
		done("move")
	if player.nearest and Input.is_action_just_pressed("use"):
		done("use")
	var id := _next(player)
	visible = id != ""
	if visible:
		_text.text = _words(id)


func _next(player: Player) -> String:
	if Activity.of(player.peer) != null:
		return ""
	var seen: Array = Settings.values.hints
	if player.nearest and not "use" in seen:
		return "use"
	for id in ORDER:
		if not id in seen:
			return id
	return ""


func _words(id: String) -> String:
	var keys := func(actions: Array) -> String: return HelpKeys.keys(actions)
	match id:
		"move": return "%s walk   ·   %s run   ·   %s jump   ·   move the mouse to look" % [keys.call(["forward", "left", "back", "right"]), keys.call(["sprint"]), keys.call(["jump"])]
		"car": return "Cars are everywhere: %s gets in. Hold %s to call one to the road beside you." % [keys.call(["use"]), keys.call(["car"])]
		"map": return "%s opens the map. Right click there to put a pin for your friends." % keys.call(["map"])
		"board": return "The notice board in the bazaar shows what you can do together."
		"use": return "Press %s to do what the words in the middle say." % keys.call(["use"])
	return "%s shows every key." % keys.call(["help"])
