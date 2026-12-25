class_name MiniGame
extends Activity
## Base of the small games: shared game data, the on-screen text, Esc to stop, guns put away while playing,
## and the best results, which the host keeps.

static var records_file := "user://games_records.cfg"

var data := {}                         # everything shared besides the members and the phase
var records: Variant                   # the host's best results for this game

var _playing := false
var _armed := false
var _ui: CanvasLayer
var _headline: Label
var _hint: Label
var _bars: Array[ProgressBar] = []


func _ready() -> void:
	_load_records()
	data = fresh()
	members_changed.connect(_follow_me)
	members_changed.connect(_applied)
	multiplayer.peer_disconnected.connect(func(peer: int) -> void:
		if multiplayer.is_server():
			drop(peer))
	Net.closed.connect(func(_reason: String) -> void:
		members = {}
		data = fresh()
		phase = &"open"
		_load_records()                      # not the ones of the friend who was host
		_follow_me()
		_applied())
	_build_ui()


func _load_records() -> void:
	var file := ConfigFile.new()
	file.load(records_file)
	records = file.get_value("records", title, {})


## The shared data of a game nobody has touched.
func fresh() -> Dictionary:
	return {}


## Host only: sends everything to everybody after a change.
func sync() -> void:
	_game.rpc(members, phase, data, records)


func send_state_to(peer: int) -> void:
	_game.rpc_id(peer, members, phase, data, records)


@rpc("authority", "call_local", "reliable")
func _game(members_: Dictionary, phase_: StringName, data_: Dictionary, records_: Variant) -> void:
	data = data_
	records = records_
	_share(members_, phase_)
	_applied()


## Runs on every PC after members or data changed.
func _applied() -> void:
	pass


## Host only.
func drop(peer: int) -> void:
	if members.erase(peer):
		sync()


## Host only: a friend who gives up leaves the same way as one who walks off.
func quit_member(peer: int) -> void:
	drop(peer)


func time_left() -> float:
	return data.get("left", -1.0)


func set_time_left(seconds: float) -> void:
	data.left = seconds


## Whether this one won the game that just ended; the music asks.
func won(_peer: int) -> bool:
	return false


## Host only: true when a member can no longer play, for example because they walked away.
func gone(peer: int) -> bool:
	var player: Player = Player.all.get(peer)
	return player == null or player.health <= 0 or player.ghost


func _physics_process(_delta: float) -> void:
	if multiplayer.is_server():
		for peer: int in members.keys():
			if gone(peer):
				drop(peer)


## The own player stops playing.
func stop() -> void:
	ask_leave()


func _unhandled_input(event: InputEvent) -> void:
	if _playing and event.is_action_pressed("menu") and Controls.active():
		stop()
		get_viewport().set_input_as_handled()


func save_records() -> void:
	var file := ConfigFile.new()
	file.load(records_file)
	file.set_value("records", title, records)
	file.save(records_file)


## Lines for the notice board.
func record_lines() -> PackedStringArray:
	return PackedStringArray()


func player_name(peer: int) -> String:
	return Net.people.get(peer, {}).get("name", "Player")


func playing() -> bool:
	return _playing


static func key(action: String) -> String:
	return {"fire": "the left mouse button", "aim": "the right mouse button"}.get(action, Settings.key_name(action))


## The guns go away while you play and come back after.
func _follow_me() -> void:
	var on := Player.mine != null and members.has(Player.mine.peer)
	if on == _playing:
		return
	_playing = on
	if not is_instance_valid(Player.mine):
		return
	if on:
		_armed = Player.mine.arms.drawn
		Player.mine.arms.draw(false)
	elif _armed:
		Player.mine.arms.draw(true)


# ---------------------------------------------------------------- on screen
## What to show: {"headline": String, "big": bool, "hint": String, "bars": [[name, 0 to 1], ...]}; empty shows nothing.
func screen() -> Dictionary:
	return {}


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 11
	add_child(_ui)
	var root := Control.new()
	root.theme = IslandUI.THEME
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	IslandUI.fill(root)
	_headline = IslandUI.headline(root, 34, 130)
	_hint = IslandUI.headline(root, 23, 0)
	_hint.anchor_top = 0.83
	_hint.anchor_bottom = 0.83
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	for i in 2:
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.step = 0.01
		bar.show_percentage = false
		var back := StyleBoxFlat.new()
		back.bg_color = Color(0.03, 0.04, 0.06, 0.75)
		back.set_corner_radius_all(6)
		back.set_expand_margin_all(4.0)
		bar.add_theme_stylebox_override("background", back)
		root.add_child(bar)
		bar.set_anchors_preset(Control.PRESET_CENTER)
		bar.anchor_top = 0.77
		bar.anchor_bottom = 0.77
		bar.offset_left = -220.0
		bar.offset_right = 220.0
		bar.offset_top = -36.0 * i
		bar.offset_bottom = -36.0 * i + 24.0
		var caption := IslandUI.label(bar, "", 18)
		caption.position = Vector2(-150, -1)
		caption.custom_minimum_size.x = 138
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		caption.add_theme_constant_override("outline_size", 6)
		caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		_bars.append(bar)


func _process(_delta: float) -> void:
	var shown := screen() if Player.mine else {}
	_ui.visible = not shown.is_empty()
	if shown.is_empty():
		return
	_headline.text = shown.get("headline", "")
	_headline.add_theme_font_size_override("font_size", 90 if shown.get("big", false) else 34)
	_hint.text = shown.get("hint", "")
	var bars: Array = shown.get("bars", [])
	for i in _bars.size():
		_bars[i].visible = i < bars.size()
		if i < bars.size():
			(_bars[i].get_child(0) as Label).text = bars[i][0]
			_bars[i].value = bars[i][1]
			_bars[i].modulate = Color(1.0, 0.35, 0.3) if bars[i][0] == "Line tension" and bars[i][1] > 0.75 else Color.WHITE
