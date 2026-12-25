extends Control
## Welcomes players and starts or joins a session.

signal open_panel(panel: String)

const SHEET := Vector2(620, 890)
const TITLE_SIZE := 54
const CONNECT_SECONDS := 12.0

var _name: LineEdit
var _address: LineEdit
var _recent: OptionButton
var _notice: Label
var _actions: VBoxContainer
var _host_info: VBoxContainer
var _waiting := false
var _attempt := 0
var _cancel: Button


func _ready() -> void:
	var box := IslandUI.sheet(self, SHEET.x, SHEET.y, true)
	IslandUI.label(box, "GameDesk Island", TITLE_SIZE, IslandUI.PINK)
	IslandUI.label(box, "A little world for friends", 22, IslandUI.MUTED)
	IslandUI.label(box, "Your name", 20, IslandUI.MUTED)
	_name = IslandUI.edit(box, "Name", 20)
	_name.text = Settings.values.name
	_name.focus_exited.connect(_identity)
	_actions = VBoxContainer.new()
	box.add_child(_actions)
	IslandUI.button(_actions, "Play alone", _alone, true)
	IslandUI.button(_actions, "Host for friends", _toggle_host)
	_host_info = VBoxContainer.new()
	_actions.add_child(_host_info)
	var line := IslandUI.row(_host_info)
	var local := OptionButton.new()
	for address: String in IslandUI.addresses().split("\n"):
		local.add_item(address)
	local.custom_minimum_size.y = IslandUI.ROW
	local.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(local)
	var copy := IslandUI.button(line, "Copy", func() -> void: DisplayServer.clipboard_set(local.get_item_text(local.selected)))
	copy.icon = load("res://ui/icons/copy.svg")
	copy.size_flags_horizontal = Control.SIZE_SHRINK_END
	IslandUI.button(_host_info, "Start hosting", _host)
	_host_info.hide()
	IslandUI.label(_actions, "Join a friend", 20, IslandUI.MUTED)
	var join_row := IslandUI.row(_actions)
	_address = IslandUI.edit(join_row, "Address", 128)
	_address.text_submitted.connect(func(_text: String) -> void: _join())
	var join := IslandUI.button(join_row, "Join", _join, true)
	join.size_flags_horizontal = Control.SIZE_SHRINK_END
	_recent = OptionButton.new()
	_recent.custom_minimum_size.y = IslandUI.ROW
	_recent.item_selected.connect(_pick_recent)
	_actions.add_child(_recent)
	_refresh_recent()
	var lower := IslandUI.row(_actions)
	IslandUI.button(lower, "Character", _open.bind("character"))
	IslandUI.button(lower, "Settings", _open.bind("settings"))
	IslandUI.spacer(box)
	_notice = IslandUI.label(box, "", 22, IslandUI.TEAL)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.custom_minimum_size.y = 58
	_cancel = IslandUI.button(box, "Cancel connection", func() -> void: Net.leave("Connection cancelled."))
	_cancel.hide()
	IslandUI.button(box, "Quit", func() -> void: get_tree().quit())
	Net.closed.connect(_closed)
	Net.joined.connect(_connected)
	IslandUI.appear(self)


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
	_notice.text = ""


func _alone() -> void:
	_identity()
	Net.play_alone()


func _toggle_host() -> void:
	_host_info.visible = not _host_info.visible


func _host() -> void:
	_identity()
	if Net.host() != OK:
		_closed("Could not host. The port may be in use.")


func _join() -> void:
	var address := _address.text.strip_edges()
	if address.is_empty():
		_notice.text = "Enter your friend's address."
		return
	_identity()
	if Net.join(address) != OK:
		_closed("Could not connect to that address.")
		return
	Settings.remember_address(address)
	_refresh_recent()
	_waiting = true
	_attempt += 1
	var attempt := _attempt
	_actions.hide()
	_cancel.show()
	_notice.text = "Connecting…"
	_notice.add_theme_color_override("font_color", IslandUI.TEAL)
	await get_tree().create_timer(CONNECT_SECONDS).timeout
	if _waiting and attempt == _attempt:
		Net.leave("Connection timed out. Check the address and try again.")


func _closed(reason: String) -> void:
	_waiting = false
	_actions.show()
	_cancel.hide()
	_notice.text = reason
	_notice.add_theme_color_override("font_color", IslandUI.PINK)


func _refresh_recent() -> void:
	_recent.clear()
	_recent.add_item("Recent addresses")
	for address: String in Settings.values.addresses:
		_recent.add_item(address)
	_recent.disabled = _recent.item_count == 1


func _pick_recent(index: int) -> void:
	if index > 0:
		_address.text = _recent.get_item_text(index)
