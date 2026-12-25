class_name FirstHints
extends HudCard
## A first evening's tips, one at a time, each when it is useful and only once for this player. It keeps
## to the bottom of the view and stays away in activities, fights and horror nights.

const LIFE := 14.0                     # seconds a tip is on screen before it counts as read
const GAP := 6.0                       # quiet between two tips
const CALM := 8.0                      # quiet after being hurt or shooting
const WALKED := 8.0                    # metres that show somebody can walk
const GUIDE_TIME := 120.0              # seconds the compass keeps pointing
const ARRIVED := 25.0                  # metres
const SKIP_KEY := KEY_BACKSPACE
## In the order they come. "use" and "car" jump the queue when such a thing is in reach.
const ORDER: Array[String] = ["move", "call", "map", "friends", "horror", "port", "race", "board", "help"]
## Every tip is pieces of [keys, words]; a second entry names the place the compass points to.
const TIPS := {
	"move": [[[["move"], "Walk"], [["sprint"], "Run"], [["jump"], "Jump"], [["mouse"], "Look around"]]],
	"use": [[[["use"], "opens doors and uses what has a gold mark"]]],
	"car": [[[["use"], "takes the wheel. Cars wait all over the island"]]],
	"call": [[[["car"], "hold it to call a car to you, or to put yours back on the road"]]],
	"map": [[[["map"], "Map"], [["rmb"], "on it pins a place for your friends"]]],
	"friends": [[[["scores"], "hold to see who is on the island"]]],
	"horror": [[[[], "Horror night: read a paper at the school gate"]], "Horror night"],
	"port": [[[[], "Port match: join at a team board by the port gate"]], "Port match"],
	"race": [[[[], "Car race: the start board stands by the bridge"]], "Car race"],
	"board": [[[[], "The notice board in the bazaar shows what you can do together"]]],
	"help": [[[["help"], "shows every key"]]],
}

## The compass shows this: {"at": Vector2, "label": String}, empty when there is nowhere to point.
var guide := {}
var _id := ""
var _seen_for := 0.0
var _quiet := 0.0
var _guide_left := 0.0
var _from := Vector3.INF
var _health := 0
var _note: Label


func _init() -> void:
	super(Vector2(0.5, 1), Vector2(0, -180), Vector2(0.5, 1))


func _ready() -> void:
	line.add_theme_constant_override("separation", 26)
	_note = IslandUI.label(box, "", 19, IslandUI.MUTED)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


static func done(id: String) -> void:
	Settings.keep_hint(id)


func update(player: Player, bare: bool, delta: float) -> void:
	_watch(player, delta)
	if bare or player.ghost or Activity.of(player.peer) != null or _quiet > 0.0 and _id == "" \
			or player.seat is VehicleSeat and player.seat.vehicle is Helicopter:
		set_shown(false)
		_id = ""
		return
	var next := _next(player)
	if next != _id:
		_id = next
		_seen_for = 0.0
		if _id:
			_build(_id)
	set_shown(_id != "")
	if _id == "":
		return
	_seen_for += delta
	if _seen_for > LIFE and _id != "move":
		_finish(_id)


func _unhandled_key_input(event: InputEvent) -> void:
	if _id and is_visible_in_tree() and event.is_pressed() and not event.is_echo() and event.physical_keycode == SKIP_KEY:
		_finish(_id)
		get_viewport().set_input_as_handled()


func _finish(id: String) -> void:
	done(id)
	_quiet = GAP


## Ticks the timers, and ends tips the player has already done by themselves.
func _watch(player: Player, delta: float) -> void:
	_quiet -= delta
	if player.health < _health or player.arms.drawn and Input.is_action_pressed("fire"):
		_quiet = CALM
		_id = ""
	_health = player.health
	var seen: Array = Settings.values.hints
	if _from == Vector3.INF:
		_from = player.global_position
	elif not "move" in seen and player.global_position.distance_to(_from) > WALKED and player.seat == null:
		_finish("move")
	if player.seat is VehicleSeat and player.seat.index == 0 and not "car" in seen:
		_finish("car")
	if player.nearest and not player.nearest is VehicleSide and Input.is_action_just_pressed("use") and not "use" in seen:
		_finish("use")
	if Input.is_action_pressed("scores") and Net.people.size() > 1 and not "friends" in seen:
		_finish("friends")
	if not guide.is_empty():
		_guide_left -= delta
		if _guide_left <= 0.0 or guide.at.distance_to(Vector2(player.global_position.x, player.global_position.z)) < ARRIVED \
				or Activity.of(player.peer) != null:
			guide = {}


func _next(player: Player) -> String:
	var seen: Array = Settings.values.hints
	if player.nearest:
		var id := "car" if player.nearest is VehicleSide else "use"
		if not id in seen:
			return id
	if _quiet > 0.0:
		return ""
	for id: String in ORDER:
		if not id in seen and (id != "friends" or Net.people.size() > 1):
			return id
	return ""


func _build(id: String) -> void:
	clear()
	for piece: Array in TIPS[id][0]:
		HudKey.add(line, piece[0], piece[1], 24)
	var pointing: bool = TIPS[id].size() > 1
	if pointing:
		var at := _spot_of(id)
		guide = {"at": at, "label": TIPS[id][1]} if at != Vector2.INF else {}
		_guide_left = GUIDE_TIME
	_note.text = ("Follow the gold mark on the compass   ·   " if pointing else "") + "%s skips" % HudKey.SHORT["Backspace"]


## Where the thing to start stands, so that moving a zone moves the pointer with it.
func _spot_of(id: String) -> Vector2:
	if id == "race":
		var board: Vector3 = Race.KINDS[&"car"].board
		return Vector2(board.x, board.y)
	var at: Node3D = null
	if id == "port":
		at = get_tree().root.find_child("Team_red", true, false) as Node3D
	else:
		for activity: Activity in Activity.all:
			if activity is HorrorNight:
				at = activity
	return Vector2(at.global_position.x, at.global_position.z) if at else Vector2.INF
