class_name HudPrompt
extends Control
## What the use key would do now: key, verb and thing below the middle of the view, and a small mark on the
## thing itself. A thing that cannot be used now is grey and says why.

const HEIGHT := 0.63                   # share of the screen from the top: below the crosshair and the head
const SCAN_EVERY := 0.1
const FACING := 0.35                   # as the player picks what to use
const NEEDS := " (needs the "          # what a locked thing's words end with

var card: HudCard
var _key: HudKey
var _verb: Label
var _thing: Label
var _why: Label
var _mark: Control
var _shown := ""
var _taken: VehicleSeat                # a seat somebody else has, when nothing else is near
var _scan_wait := 0.0
var _held := 0.0
var _held_key := ""
var _held_words := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark = Control.new()
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.draw.connect(_draw_mark)
	add_child(_mark)
	card = HudCard.new(Vector2(0.5, HEIGHT), Vector2.ZERO, Vector2(0.5, 0.5))
	add_child(card)
	card.line.add_theme_constant_override("separation", 14)
	_key = HudKey.new("use", 28)
	card.line.add_child(_key)
	_verb = IslandUI.label(card.line, "", 30)
	_thing = IslandUI.label(card.line, "", 26, IslandUI.GOLD)
	_why = IslandUI.label(card.box, "", 22, IslandUI.PINK)
	_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_why.hide()
	Settings.changed.connect(func(id: String) -> void:
		if id == "keys":
			_shown = "")


## For a key that is held: `amount` from 0 to 1 fills the ring, 0 or less ends it.
func hold(action: String, words: String, amount: float) -> void:
	_held = amount
	_held_key = action
	_held_words = words


func update(player: Player, delta: float) -> void:
	if _held > 0.0:
		_show(_held_key, "Hold", _held_words, "")
		_key.progress = _held
		_mark.hide()
		return
	_key.progress = 0.0
	var thing: Interactable = player.nearest
	_scan_wait -= delta
	if _scan_wait <= 0.0:
		_scan_wait = SCAN_EVERY
		_taken = _taken_seat(player) if thing == null else null
	if thing == null and is_instance_valid(_taken):
		thing = _taken
	if thing == null:
		card.set_shown(false)
		_mark.hide()
		return
	var words := thing.prompt
	var name_ := ""
	var why := "Seat taken" if thing == _taken else str(thing.get("blocked") if "blocked" in thing else "")
	var needs := words.find(NEEDS)
	if needs >= 0:
		name_ = "needs the " + words.substr(needs + NEEDS.length()).trim_suffix(")")
		words = words.left(needs)
	elif thing is VehicleSeat:
		name_ = VehicleList.ALL.get(thing.vehicle.kind, {}).get("title", "")
	_show("use", words, name_, why)
	_place_mark(thing.global_position, not why.is_empty())


func _show(action: String, verb: String, thing: String, why: String) -> void:
	card.set_shown(true)
	var all := "%s|%s|%s|%s" % [action, verb, thing, why]
	if all == _shown:
		return
	_shown = all
	_key.set_key(action)
	_key.dimmed = not why.is_empty()
	_verb.text = verb
	_verb.add_theme_color_override("font_color", IslandUI.MUTED if why else IslandUI.CREAM)
	_thing.text = thing
	_thing.visible = not thing.is_empty()
	_why.text = why
	_why.visible = not why.is_empty()


## The seat in view that somebody sits on: the player cannot pick it, but should learn why.
func _taken_seat(player: Player) -> VehicleSeat:
	if player.seat or player.ghost or player.health <= 0:
		return null
	var camera := player.view.camera
	var forward := -camera.global_basis.z
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		if vehicle.global_position.distance_squared_to(player.global_position) > 100.0:
			continue
		for seat: VehicleSeat in vehicle.seats:
			if seat.occupant != 0 and seat.global_position.distance_to(player.global_position + Vector3.UP) < Player.REACH \
					and forward.dot((seat.global_position - camera.global_position).normalized()) > FACING:
				return seat
	return null


func _place_mark(at: Vector3, grey: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	_mark.visible = camera != null and not camera.is_position_behind(at)
	if not _mark.visible:
		return
	_mark.position = camera.unproject_position(at)
	_mark.modulate = Color(0.65, 0.68, 0.75) if grey else Color.WHITE


## A gold diamond with a dark edge, to be seen on sand and in a dark room alike.
func _draw_mark() -> void:
	var points := PackedVector2Array([Vector2(0, -10), Vector2(10, 0), Vector2(0, 10), Vector2(-10, 0), Vector2(0, -10)])
	_mark.draw_polyline(points, Color(0, 0, 0, 0.75), 6.0, true)
	_mark.draw_polyline(points, IslandUI.GOLD, 2.5, true)
	_mark.draw_circle(Vector2.ZERO, 2.5, IslandUI.GOLD)
