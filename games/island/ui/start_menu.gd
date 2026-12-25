extends Control
## Welcomes players and starts or joins a session.

signal open_panel(panel: String)

const WIDTH := 480.0
const TITLE_SIZE := 48
const CONNECT_SECONDS := 18.0

var _name: LineEdit
var _address: LineEdit
var _recent: OptionButton
var _notice: Label
var _actions: VBoxContainer
var _host_info: VBoxContainer
var _router: CheckBox
var _waiting := false
var _attempt := 0
var _cancel: Button


func _ready() -> void:
	var box := IslandUI.sheet(self, WIDTH, 0.0, true)
	IslandUI.title(box, "GameDesk Island", "A little world for friends", TITLE_SIZE)
	IslandUI.label(box, "Your name", IslandUI.SMALL, IslandUI.MUTED)
	_name = IslandUI.edit(box, "Name", 20)
	_name.text = Settings.values.name
	_name.focus_exited.connect(_identity)
	_actions = VBoxContainer.new()
	box.add_child(_actions)
	var alone := IslandUI.button(_actions, "Play alone", _alone, true)
	IslandUI.button(_actions, "Host for friends", _toggle_host)
	_host_info = VBoxContainer.new()
	_actions.add_child(_host_info)
	_build_host(_host_info)
	_host_info.hide()
	var home := Settings.home_address()
	IslandUI.label(_actions, "Join our server, or a friend" if home else "Join a friend", IslandUI.SMALL, IslandUI.MUTED)
	var join_row := IslandUI.row(_actions)
	_address = IslandUI.edit(join_row, "Your friend's address", 128)
	_address.text_submitted.connect(func(_text: String) -> void: _join())
	var join := IslandUI.button(join_row, "Join", _join)
	join.size_flags_horizontal = Control.SIZE_SHRINK_END
	join.custom_minimum_size.x = 96
	_recent = OptionButton.new()
	_recent.custom_minimum_size.y = IslandUI.ROW
	_recent.item_selected.connect(_pick_recent)
	IslandUI.clicks(_recent)
	_actions.add_child(_recent)
	_refresh_recent()
	if home:
		_address.text = home
	elif not Settings.values.addresses.is_empty():
		_address.text = Settings.values.addresses[0]
	var lower := IslandUI.row(_actions)
	IslandUI.button(lower, "Character", _open.bind("character"))
	IslandUI.button(lower, "Settings", _open.bind("settings"))
	_notice = IslandUI.note(box, "", IslandUI.TEAL)
	_notice.hide()
	_cancel = IslandUI.button(box, "Cancel connection", func() -> void: Net.leave("Connection cancelled."))
	_cancel.hide()
	IslandUI.button(box, "Quit", func() -> void: get_tree().quit())
	Net.closed.connect(_closed)
	Net.joined.connect(_connected)
	IslandUI.focus_on(self, alone)
	IslandUI.appear(self)


func _build_host(box: VBoxContainer) -> void:
	IslandUI.note(box, "Friends on the same Wi-Fi join with this address:")
	var line := IslandUI.row(box)
	var local := OptionButton.new()
	for address: String in IslandUI.addresses().split("\n"):
		local.add_item(address)
	local.custom_minimum_size.y = IslandUI.ROW
	local.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	IslandUI.clicks(local)
	line.add_child(local)
	var copy := IslandUI.button(line, "Copy", func() -> void: DisplayServer.clipboard_set(local.get_item_text(local.selected)))
	copy.icon = load("res://ui/icons/copy.svg")
	copy.size_flags_horizontal = Control.SIZE_SHRINK_END
	_router = CheckBox.new()
	_router.text = "Let friends join over the internet"
	_router.tooltip_text = "Asks your router to open the game (UPnP) while you host."
	_router.button_pressed = true
	IslandUI.clicks(_router)
	box.add_child(_router)
	IslandUI.note(box, "If Windows asks about the firewall, allow the game.")
	IslandUI.button(box, "Start hosting", _host, true)


func _identity() -> void:
	Settings.set_identity(_name.text, Settings.values.look)
	_name.text = Settings.values.name


func _open(panel: String) -> void:
	_identity()
	open_panel.emit(panel)


func _connected() -> void:
	_waiting = false
	_actions.show()
	_cancel.hide()
	_say("", IslandUI.TEAL)


func _say(text: String, tint: Color) -> void:
	_notice.text = text
	_notice.visible = not text.is_empty()
	_notice.add_theme_color_override("font_color", tint)


func _alone() -> void:
	_identity()
	Net.play_alone()


func _toggle_host() -> void:
	_host_info.visible = not _host_info.visible


func _host() -> void:
	_identity()
	if Net.host() != OK:
		_closed("Could not host. Is another copy of the game already hosting on this PC? Close it and try again.")
	elif _router.button_pressed and not Settings.testing:
		Net.router.open(Net.port)


func _join() -> void:
	var address := _address.text.strip_edges()
	if address.is_empty():
		_say("Type your friend's address first. Your friend sees it under \"Host for friends\".", IslandUI.PINK)
		return
	_identity()
	_waiting = true
	_attempt += 1
	var attempt := _attempt
	_actions.hide()
	_cancel.show()
	# Connected while the game still stutters, the line would count as very slow for its first seconds.
	while Places.current and Places.current.loading:
		_say("One moment, the island is still loading…", IslandUI.TEAL)
		await get_tree().process_frame
		if not _waiting or attempt != _attempt:
			return
	if Net.join(address) != OK:
		_closed("That is not an address. It looks like 192.168.0.12, with :port behind it if your friend says so.")
		return
	Settings.remember_address(address)
	_refresh_recent()
	_say("Connecting…", IslandUI.TEAL)
	await get_tree().create_timer(CONNECT_SECONDS).timeout
	if _waiting and attempt == _attempt:
		Net.leave(Net.NO_ANSWER)


func _closed(reason: String) -> void:
	_waiting = false
	_actions.show()
	_cancel.hide()
	_say(reason, IslandUI.PINK)


func _refresh_recent() -> void:
	_recent.clear()
	_recent.add_item("Recent addresses")
	for address: String in Settings.values.addresses:
		_recent.add_item(address)
	_recent.visible = _recent.item_count > 1


func _pick_recent(index: int) -> void:
	if index > 0:
		_address.text = _recent.get_item_text(index)
