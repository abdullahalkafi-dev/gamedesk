extends Node
## Stores local preferences and applies the settings shared by all screens.

signal changed(key: String)

const FILE := "user://settings.cfg"
const BUS_NAMES: Array[String] = ["Master", "Effects", "Ambience", "Music", "Voice", "Voices"]
const FPS_NAMES: Array[String] = ["Off", "60", "100", "144", "Monitor"]
const WINDOW_NAMES: Array[String] = ["Windowed", "Borderless", "Fullscreen"]
const DEFAULTS := {
	"preset": "", "render_scale": 1.0, "fps": "Off", "keep_fps": "Off", "vsync": false,
	"window": "Borderless", "fov": 74.0, "sensitivity": 1.0, "show_fps": false, "shake": 1.0,
	"Master": 1.0, "Effects": 0.8, "Ambience": 0.8, "Music": 0.7, "Voice": 1.0, "Voices": 0.9,
	"microphone": "Default", "voice_mode": "Push to talk", "name": "Player",
	"look": {}, "addresses": [], "keys": {}, "rewards": [], "hints": [],
}

var values: Dictionary = DEFAULTS.duplicate(true)
var testing := false


func _ready() -> void:
	testing = "--ui-test" in OS.get_cmdline_user_args()
	for argument: String in OS.get_cmdline_args():
		if "tests/" in argument.replace("\\", "/") and argument.ends_with(".gd"):
			testing = true
	values.preset = Graphics.preset
	values.render_scale = Graphics.now.scale
	if not testing:
		var config := ConfigFile.new()
		if config.load(FILE) == OK:
			for key: String in DEFAULTS:
				var saved: Variant = config.get_value("settings", key, values[key])
				if typeof(saved) == typeof(values[key]):
					values[key] = saved
	if values.preset not in Graphics.NAMES:
		values.preset = Graphics.suggested()
	if values.fps not in FPS_NAMES:
		values.fps = "Off"
	if values.keep_fps not in Graphics.KEEP_FPS:
		values.keep_fps = "Off"
	if values.window not in WINDOW_NAMES:
		values.window = "Borderless"
	for bus: String in BUS_NAMES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for key: String in values:
		_apply(key)
	Net.update_me(values.name, values.look)


func set_value(key: String, value: Variant) -> void:
	values[key] = value
	if key == "preset":
		values.render_scale = Graphics.PRESETS[value].scale
	_apply(key)
	changed.emit(key)
	save()


func save() -> void:
	if testing:
		return
	var config := ConfigFile.new()
	for key: String in values:
		config.set_value("settings", key, values[key])
	config.save(FILE)


func set_identity(display_name: String, look: Dictionary) -> void:
	values.name = display_name.strip_edges().left(20)
	if values.name.is_empty():
		values.name = "Player"
	values.look = look.duplicate(true)
	Net.update_me(values.name, values.look)
	save()


## A first tip that has been followed is not shown again.
func keep_hint(id: String) -> void:
	if id not in values.hints:
		values.hints.append(id)
		save()


## What finding relics has unlocked stays with this player, on any island.
func keep_reward(id: String) -> void:
	if id not in values.rewards:
		values.rewards.append(id)
		save()


## The group's own server, from server.txt beside the game: the export puts it there, the code never holds an address.
func home_address() -> String:
	var file := OS.get_executable_path().get_base_dir().path_join("server.txt")
	return FileAccess.get_file_as_string(file).strip_edges() if FileAccess.file_exists(file) else ""


func remember_address(address: String) -> void:
	var addresses: Array = values.addresses
	addresses.erase(address)
	addresses.push_front(address)
	addresses.resize(mini(addresses.size(), 6))
	save()


func bind_key(action: String, code: Key) -> void:
	values["keys"][action] = code
	_apply_key(action)
	save()
	changed.emit("keys")


func key_name(action: String) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			return OS.get_keycode_string(event.physical_keycode)
	return Controls.key_name(action)


func _apply_key(action: String) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = int(values["keys"].get(action, Controls.KEYS[action])) as Key
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)


func _apply(key: String) -> void:
	match key:
		"preset":
			Graphics.apply(values.preset)
			_apply("render_scale")
		"render_scale": get_viewport().scaling_3d_scale = clampf(values.render_scale, 0.5, 1.0)
		"keep_fps":
			Graphics.target_fps = String(values.keep_fps).to_int()
			if Graphics.target_fps == 0:
				_apply("render_scale")
		"fps":
			var refresh := DisplayServer.screen_get_refresh_rate()
			Engine.max_fps = (roundi(refresh) if refresh > 0 else 60) if values.fps == "Monitor" else String(values.fps).to_int()
		"vsync":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
		"window":
			if not testing and DisplayServer.get_name() != "headless":
				var modes := [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
				DisplayServer.window_set_mode(modes[WINDOW_NAMES.find(values.window)])
		"microphone":
			if values.microphone in AudioServer.get_input_device_list():
				AudioServer.input_device = values.microphone
		"keys":
			for action: String in Controls.KEYS:
				_apply_key(action)
		_:
			if key in BUS_NAMES:
				var bus := AudioServer.get_bus_index(key)
				AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(values[key], 0.0001)))
				AudioServer.set_bus_mute(bus, values[key] <= 0.0)
