extends Control
## Edits the live preferences and captures new key bindings.

signal close_panel

const SHEET := Vector2(1000, 880)
const SETTING_WIDTH := 300.0
const KEY_WIDTH := 170.0
const SHOWN := {"fov": "%.0f°", "sensitivity": "%.2f"}       # the others are shown in percent

var _tabs: TabContainer
var _scale: HSlider
var _binding := ""
var _key_buttons: Dictionary = {}


func _ready() -> void:
	var box := IslandUI.sheet(self, SHEET.x, SHEET.y)
	IslandUI.title(box, "Settings", "Make the island feel like home")
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_tabs)
	_display(_page("Display"))
	_sound(_page("Sound & voice"))
	_controls(_page("Controls"))
	IslandUI.button(box, "Done", func() -> void: close_panel.emit(), true)
	_tabs.tab_changed.connect(func(_tab: int) -> void: IslandUI.sound("click"))
	IslandUI.focus_on(self, _tabs.get_tab_bar())
	IslandUI.appear(self)


func _page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var box := IslandUI.padded(scroll, 20)
	box.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return box


func _display(box: VBoxContainer) -> void:
	_choice(box, "Graphics quality", "preset", Graphics.NAMES)
	_scale = _slider(box, "Render scale", "render_scale", 0.5, 1.0, 0.05)
	_choice(box, "Keep frame rate", "keep_fps", Graphics.KEEP_FPS)
	_choice(box, "Frame rate limit", "fps", Settings.FPS_NAMES)
	_toggle(box, "Vertical sync", "vsync")
	_choice(box, "Window mode", "window", Settings.WINDOW_NAMES)
	_slider(box, "Field of view", "fov", 55.0, 110.0, 1.0)
	_slider(box, "Screen shake", "shake", 0.0, 1.0, 0.05)
	_toggle(box, "Show FPS", "show_fps")
	Settings.changed.connect(_on_changed)


## Every quality level brings its own render scale.
func _on_changed(key: String) -> void:
	if key == "preset":
		_scale.value = Settings.values.render_scale


func _sound(box: VBoxContainer) -> void:
	for bus: String in Settings.BUS_NAMES:
		_slider(box, {"Voice": "Voice chat", "Voices": "Characters"}.get(bus, bus), bus, 0.0, 1.0, 0.05)
	var devices: Array[String] = ["Default"]
	for device: String in AudioServer.get_input_device_list():
		if device not in devices:
			devices.append(device)
	_choice(box, "Microphone", "microphone", devices)
	_choice(box, "Voice activation", "voice_mode", ["Push to talk", "Open mic"])


func _controls(box: VBoxContainer) -> void:
	_slider(box, "Mouse sensitivity", "sensitivity", 0.25, 3.0, 0.05)
	IslandUI.label(box, "Keyboard", 28, IslandUI.PINK).theme_type_variation = &"TitleLabel"
	IslandUI.note(box, "Click a key, then press the new one.")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for action: String in Controls.KEYS:
		var label := IslandUI.label(grid, action.replace("_", " ").capitalize())
		label.custom_minimum_size.x = KEY_WIDTH
		var button := IslandUI.button(grid, Settings.key_name(action), _capture.bind(action))
		_key_buttons[action] = button
	IslandUI.button(box, "Reset keys", _reset)


func _setting_row(box: VBoxContainer, text: String) -> HBoxContainer:
	var line := IslandUI.row(box)
	var label := IslandUI.label(line, text)
	label.custom_minimum_size.x = SETTING_WIDTH
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return line


func _choice(box: VBoxContainer, label: String, key: String, choices: Array) -> void:
	var line := _setting_row(box, label)
	var item := OptionButton.new()
	item.fit_to_longest_item = false
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item.custom_minimum_size.y = IslandUI.ROW
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for choice: String in choices:
		item.add_item(choice)
	item.select(maxi(0, choices.find(Settings.values[key])))
	item.item_selected.connect(func(index: int) -> void: Settings.set_value(key, choices[index]))
	IslandUI.clicks(item)
	line.add_child(item)


func _slider(box: VBoxContainer, label: String, key: String, low: float, high: float, step: float) -> HSlider:
	var line := _setting_row(box, label)
	var slider := HSlider.new()
	slider.custom_minimum_size.y = IslandUI.ROW
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = Settings.values[key]
	line.add_child(slider)
	var shown := func(amount: float) -> String:
		return SHOWN[key] % amount if SHOWN.has(key) else "%d %%" % roundi(amount * 100.0)
	var value := IslandUI.label(line, shown.call(slider.value), IslandUI.SMALL, IslandUI.TEAL)
	value.custom_minimum_size.x = 85
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(amount: float) -> void:
		value.text = shown.call(amount)
		Settings.set_value(key, amount))
	return slider


func _toggle(box: VBoxContainer, label: String, key: String) -> void:
	var line := _setting_row(box, label)
	var toggle := Button.new()
	toggle.theme_type_variation = &"ChoiceButton"
	toggle.toggle_mode = true
	toggle.custom_minimum_size = Vector2(120, IslandUI.ROW)
	toggle.button_pressed = Settings.values[key]
	toggle.text = "On" if toggle.button_pressed else "Off"
	toggle.toggled.connect(func(on: bool) -> void:
		toggle.text = "On" if on else "Off"
		Settings.set_value(key, on))
	IslandUI.clicks(toggle)
	line.add_child(toggle)


func _capture(action: String) -> void:
	if not _binding.is_empty():
		_key_buttons[_binding].text = Settings.key_name(_binding)
	_binding = action
	_key_buttons[action].text = "Press a key · Esc cancels"


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _binding.is_empty() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode != KEY_ESCAPE:
		Settings.bind_key(_binding, event.physical_keycode)
	_key_buttons[_binding].text = Settings.key_name(_binding)
	_binding = ""
	get_viewport().set_input_as_handled()


func _reset() -> void:
	_binding = ""
	for action: String in Controls.KEYS:
		Settings.bind_key(action, Controls.KEYS[action])
		_key_buttons[action].text = Settings.key_name(action)
