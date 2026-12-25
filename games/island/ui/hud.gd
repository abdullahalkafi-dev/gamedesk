class_name Hud
extends CanvasLayer
## Owns the island screens, mouse focus and live on-screen display.

const START := preload("res://ui/start_menu.tscn")
const PAUSE := preload("res://ui/pause_menu.tscn")
const PANELS := {"character": preload("res://ui/character_menu.tscn"), "settings": preload("res://ui/settings_menu.tscn"), "map": preload("res://ui/map.tscn"),
	"journal": preload("res://ui/journal.tscn"), "help": preload("res://ui/help.tscn"), "notices": preload("res://zones/bazaar/notice_panel.tscn")}
const COMPASS := preload("res://ui/compass.gd")
const EMOTES := preload("res://ui/emotes.gd")
const STATUS_EVERY := 0.1
const TOAST_TIME := 6.0
const MAX_TOASTS := 4
const TOAST_LENGTH := 160

static var current: Hud

var social: IslandSocial
## A horror night wants a bare screen: no compass, no key bar and no health.
var bare := false
var _compass: PanelContainer
var _root: Control
var _game: Control
var _start: Control
var _stack: Array[Control] = []
var _ring: Control
var _chat: LineEdit
var _toasts: VBoxContainer
var _friends: PanelContainer
var _friend_text: Label
var _voice: Label
var _fps: Label
var _hints: PanelContainer
var _tips: FirstHints
var _prompt: Label
var _stance: Label
var _stance_icon: TextureRect
var _last_stance := &""
var _status_wait := 0.0
var _health: ProgressBar
var _breath: ProgressBar


func _ready() -> void:
	current = self
	layer = 10
	# Build the terrain picture while the island loads, before the map is requested.
	IslandMapCanvas.prepare()
	social = IslandSocial.new()
	social.name = "Social"
	add_child(social)
	social.message.connect(_toast)
	Net.router.changed.connect(func() -> void:
		if Net.router.message and not Net.router.message.begins_with("Asking"):
			_toast(Net.router.message))
	_root = Control.new()
	_root.theme = IslandUI.THEME
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	IslandUI.fill(_root)
	_game = Control.new()
	_game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_game)
	IslandUI.fill(_game)
	_build_game()
	_start = START.instantiate()
	_start.connect("open_panel", _open)
	_root.add_child(_start)
	Net.joined.connect(_joined)
	Net.closed.connect(_closed)
	if Net.online():
		_joined()
	else:
		_closed("")


func _exit_tree() -> void:
	if current == self:
		current = null


## Opens the journal on one relic, to turn it in the hand.
func open_relic(id: String) -> void:
	if _stack.is_empty():
		_open("journal")
		_stack.back().call("show_relic", id)


## Whether a full screen is open, so that activity texts make room for it.
static func covered() -> bool:
	return is_instance_valid(current) and not current._stack.is_empty()


static func say(text: String) -> void:
	if is_instance_valid(current):
		current._toast(text)


static func open(id: String) -> void:
	if is_instance_valid(current):
		current._open(id)


func _build_game() -> void:
	var compass_panel := _panel(Vector2(760, 88), Vector2(0.5, 0), Vector2(0, 28))
	compass_panel.clip_contents = true
	var compass := COMPASS.new()
	compass.custom_minimum_size = Vector2(680, 76)
	compass.social = social
	compass_panel.add_child(compass)
	_compass = compass_panel
	var status := _panel(Vector2(330, 70), Vector2(0, 1), Vector2(32, -32))
	var box := IslandUI.padded(status, 18)
	var stance_row := IslandUI.row(box)
	_stance_icon = IslandUI.icon(stance_row, "person", IslandUI.PINK)
	_stance = IslandUI.label(stance_row, "Standing", 23)
	_health = _bar(box, "heart", Player.FULL_HEALTH)
	_breath = _bar(box, "breath", PlayerMotion.BREATH)
	var prompt_panel := _panel(Vector2(300, 54), Vector2(0.5, 0.62), Vector2.ZERO)
	_prompt = IslandUI.label(prompt_panel, "", 25)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var mic := _panel(Vector2(280, 54), Vector2(0, 0), Vector2(32, 70))
	var mic_line := IslandUI.row(mic)
	IslandUI.icon(mic_line, "mic", IslandUI.TEAL)
	_voice = IslandUI.label(mic_line, "", 21)
	_voice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_voice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fps = IslandUI.label(_game, "", 21, IslandUI.TEAL)
	_fps.position = Vector2(32, 30)
	_hints = _panel(Vector2(0, 48), Vector2(1, 1), Vector2(-32, -32))
	var help := IslandUI.row(IslandUI.padded(_hints, 8))
	_update_hints(help)
	Settings.changed.connect(func(key: String) -> void:
		if key == "keys":
			_update_hints(help))
	_tips = FirstHints.new()
	_tips.anchor_left = 0.5
	_tips.anchor_right = 0.5
	_tips.anchor_top = 1.0
	_tips.anchor_bottom = 1.0
	_tips.offset_top = -168.0
	_tips.offset_bottom = -108.0
	_tips.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tips.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_game.add_child(_tips)
	var messages := _panel(Vector2(560, 70), Vector2(0, 1), Vector2(32, -250))
	messages.self_modulate.a = 0.0
	var message_box := IslandUI.padded(messages, 8)
	_toasts = VBoxContainer.new()
	message_box.add_child(_toasts)
	_chat = IslandUI.edit(message_box, "Say something…", IslandSocial.CHAT_LIMIT)
	_chat.text_submitted.connect(_send_chat)
	_chat.hide()
	_friends = _panel(Vector2(420, 380), Vector2(1, 0.5), Vector2(-32, 0))
	var friends_box := IslandUI.padded(_friends, 24)
	IslandUI.title(friends_box, "Friends", "Who is on the island", 30)
	_friend_text = IslandUI.label(friends_box, "", 22)
	_friends.hide()


func _panel(dimensions: Vector2, anchor: Vector2, offset: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(panel)
	panel.anchor_left = anchor.x
	panel.anchor_right = anchor.x
	panel.anchor_top = anchor.y
	panel.anchor_bottom = anchor.y
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if anchor.x == 1 else Control.GROW_DIRECTION_BOTH if anchor.x == 0.5 else Control.GROW_DIRECTION_END
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN if anchor.y == 1 else Control.GROW_DIRECTION_BOTH if anchor.y == 0.5 else Control.GROW_DIRECTION_END
	panel.offset_left = offset.x - dimensions.x * anchor.x
	panel.offset_right = panel.offset_left + dimensions.x
	panel.offset_top = offset.y - dimensions.y * (1.0 if anchor.y == 1 else 0.5 if anchor.y == 0.5 else 0.0)
	panel.offset_bottom = panel.offset_top + dimensions.y
	return panel


func _bar(box: VBoxContainer, icon: String, maximum: float) -> ProgressBar:
	var line := IslandUI.row(box)
	IslandUI.icon(line, icon, IslandUI.TEAL if icon == "breath" else IslandUI.PINK)
	var bar := ProgressBar.new()
	bar.max_value = maximum
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size.y = 12
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if icon == "heart":
		var fill := IslandUI.THEME.get_stylebox("fill", "ProgressBar").duplicate() as StyleBoxFlat
		fill.bg_color = IslandUI.PINK
		bar.add_theme_stylebox_override("fill", fill)
	line.add_child(bar)
	line.hide()
	return bar


## A key cap with what it does, close together.
func _update_hints(line: HBoxContainer) -> void:
	for old: Node in line.get_children():
		line.remove_child(old)
		old.queue_free()
	for hint: Array in [["map", "Map"], ["journal", "Journal"], ["scores", "Friends"], ["emote", "Gestures"], ["help", "Keys"], ["menu", "Menu"]]:
		var cap := IslandUI.label(line, Settings.key_name(hint[0]).replace("Escape", "Esc"), IslandUI.SMALL, IslandUI.INK)
		var box := StyleBoxFlat.new()
		box.bg_color = IslandUI.CREAM
		box.set_corner_radius_all(6)
		box.content_margin_left = 8
		box.content_margin_right = 8
		cap.add_theme_stylebox_override("normal", box)
		IslandUI.label(line, hint[1] + "  ", IslandUI.SMALL)


func _process(delta: float) -> void:
	var player := Player.mine
	if not player or not _game.visible:
		_status_wait = 0.0
		return
	_compass.visible = not bare
	_hints.visible = not bare and not player.arms.drawn       # the ammunition stands there
	_health.value = player.health
	_health.get_parent().visible = not bare and not player.ghost and (player.health < Player.FULL_HEALTH or Activity.of(player.peer) != null)
	_breath.value = player.motion.breath
	_breath.get_parent().visible = player.stance == &"swim" and not player.ghost
	_prompt.get_parent().visible = is_instance_valid(player.nearest)
	if player.nearest:
		_prompt.text = "%s   %s" % [Settings.key_name("use"), player.nearest.prompt]
	if player.stance != _last_stance:
		_last_stance = player.stance
		_stance.text = "Ghost" if player.ghost else "Standing" if player.stance == &"ground" else String(player.stance).capitalize()
		var icon: String = {&"swim": "wave", &"crouch": "crouch", &"prone": "prone"}.get(player.stance, "person")
		_stance_icon.texture = load("res://ui/icons/%s.svg" % icon)
	_fps.visible = Settings.values.show_fps
	_status_wait -= delta
	if _status_wait > 0.0:
		return
	_status_wait = STATUS_EVERY
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()
	var speakers: PackedStringArray = []
	for peer: int in Player.all:
		if Player.all[peer].talking > 0.05:
			speakers.append(Net.people.get(peer, {}).get("name", "Player"))
	_voice.text = ", ".join(speakers)
	_voice.get_parent().get_parent().visible = not speakers.is_empty()
	if _friends.visible:
		_update_friends()


func _update_friends() -> void:
	var lines: PackedStringArray = []
	for peer: int in Net.people:
		var ping := "%d ms" % social.pings[peer] if social.pings.has(peer) else "…"
		if peer == Net.my_id():
			ping = "You"
		lines.append("%s  ·  %s" % [Net.people[peer].name, ping])
	_friend_text.text = "\n".join(lines)


func _toast(text: String) -> void:
	if _toasts.get_child_count() >= MAX_TOASTS:
		var oldest := _toasts.get_child(0)
		_toasts.remove_child(oldest)
		oldest.queue_free()
	IslandUI.sound("message")
	var panel := PanelContainer.new()
	_toasts.add_child(panel)
	var label := IslandUI.label(IslandUI.padded(panel, 10), text.left(TOAST_LENGTH), 21)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = 3
	label.custom_minimum_size.x = 490
	IslandUI.appear(panel)
	var tween := panel.create_tween()
	tween.tween_interval(TOAST_TIME)
	tween.tween_property(panel, "modulate:a", 0.0, 0.6)
	tween.tween_callback(panel.queue_free)


func _send_chat(text: String) -> void:
	social.send_chat(text)
	_chat.clear()
	_close_chat()


func _close_chat() -> void:
	_chat.release_focus()
	_chat.hide()
	_capture()


func _joined() -> void:
	_start.hide()
	_game.show()
	_capture()


func _closed(_reason: String) -> void:
	while not _stack.is_empty():
		_pop()
	if is_instance_valid(_ring):
		_ring.queue_free()
		_ring = null
	_chat.hide()
	_chat.clear()
	_friends.hide()
	for toast: Node in _toasts.get_children():
		_toasts.remove_child(toast)
		toast.queue_free()
	_game.hide()
	_start.show()
	_capture()


func _capture() -> void:
	var playing := Net.online() and _stack.is_empty() and not _chat.visible and not is_instance_valid(_ring)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if playing else Input.MOUSE_MODE_VISIBLE


func _open(id: String) -> void:
	if not _stack.is_empty():
		_stack.back().hide()
	else:
		_start.hide()
		_game.hide()
	IslandUI.sound("open")
	if id in ["map", "help", "notices"]:
		FirstHints.done("board" if id == "notices" else id)
	var scene: PackedScene = PAUSE if id == "pause" else PANELS[id]
	var screen: Control = scene.instantiate()
	screen.set_meta("screen", id)
	if id == "map":
		screen.set("social", social)
	_stack.append(screen)
	screen.connect("close_panel", _pop)
	if screen.has_signal("open_panel"):
		screen.connect("open_panel", _open)
	_root.add_child(screen)
	_capture()


func _pop() -> void:
	if _stack.is_empty():
		return
	var screen: Control = _stack.pop_back()
	screen.hide()
	screen.queue_free()
	if not _stack.is_empty():
		_stack.back().show()
	else:
		_start.visible = not Net.online()
		_game.visible = Net.online()
	_capture()


func _input(event: InputEvent) -> void:
	if event.is_action_released("scores"):
		_friends.hide()
	if event.is_action_released("emote") and is_instance_valid(_ring):
		_ring.call("choose")
		_ring.queue_free()
		_ring = null
		_capture()
		get_viewport().set_input_as_handled()
	if event.is_action_pressed("menu") and _chat.visible:
		_close_chat()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		if is_instance_valid(_ring):
			_ring.queue_free()
			_ring = null
			_capture()
		elif not _stack.is_empty():
			_pop()
		elif Net.online():
			_open("pause")
		get_viewport().set_input_as_handled()
		return
	for screen: String in ["map", "journal", "help"]:
		if event.is_action_pressed(screen) and not _stack.is_empty() and _stack.back().get_meta("screen") == screen:
			_pop()
			get_viewport().set_input_as_handled()
			return
	# The key page opens from the game and from the pause menu.
	if event.is_action_pressed("help") and Net.online() and not _chat.visible and (Controls.active() if _stack.is_empty() else _stack.back().get_meta("screen") == "pause"):
		_open("help")
		get_viewport().set_input_as_handled()
		return
	if not Net.online() or not Controls.active() or not _stack.is_empty() or _chat.visible:
		return
	if event.is_action_pressed("map"):
		_open("map")
	elif event.is_action_pressed("journal"):
		_open("journal")
	elif event.is_action_pressed("scores") and Activity.of(Net.my_id()) == null:
		_update_friends()
		_friends.show()
	elif event.is_action_pressed("chat"):
		_chat.show()
		_chat.grab_focus()
		_capture()
	elif event.is_action_pressed("emote") and not is_instance_valid(_ring):
		_ring = EMOTES.new()
		_ring.set("social", social)
		_root.add_child(_ring)
		_ring.theme = IslandUI.THEME
		IslandUI.fill(_ring)
		_capture()
		get_viewport().warp_mouse(_root.size / 2)
	else:
		return
	get_viewport().set_input_as_handled()
