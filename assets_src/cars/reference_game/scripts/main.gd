extends Node3D
## Builds the chosen track and connects the controls.

const KEYS := {
	"gas": [KEY_W, KEY_UP], "brake": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"handbrake": [KEY_SPACE], "camera": [KEY_C], "paint": [KEY_P], "kit": [KEY_K], "wing": [KEY_G], "outfit": [KEY_H],
	"door_l": [KEY_Q], "door_r": [KEY_E], "lights": [KEY_L], "night": [KEY_N], "reset": [KEY_R],
	"track": [KEY_T], "vehicle": [KEY_V], "help": [KEY_F1], "quit": [KEY_ESCAPE]}
const PADS := {"handbrake": JOY_BUTTON_A, "camera": JOY_BUTTON_Y, "reset": JOY_BUTTON_BACK, "lights": JOY_BUTTON_X}
const AXES := {"gas": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "brake": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0]}

static var choice := "sakura"          # the track to load
static var ride := "coupe"             # the vehicle to drive
static var look := {}                  # the car's look, kept while changing track
static var testing := false
var track: Track
var scenery: Scenery
var car: Car
var camera: ChaseCamera
var hud: Hud
var night := false
var _sun: DirectionalLight3D
var _env: Environment
var _sky: ShaderMaterial
var _last_index := 0
var _halfway := false


func _ready() -> void:
	_setup_input()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--track=") and look.is_empty():
			choice = arg.trim_prefix("--track=")
		if arg.begins_with("--car=") and look.is_empty():
			ride = arg.trim_prefix("--car=")
	var started := Time.get_ticks_msec()
	track = Track.new()
	track.theme_name = choice
	add_child(track)
	_setup_light()
	car = Car.new()
	car.kind = ride
	add_child(car)
	car.place(track.start_transform())
	camera = ChaseCamera.new()
	camera.car = car
	camera.track = track
	camera.far = 4500
	add_child(camera)
	camera.make_current()
	camera.snap()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.car = car
	hud.camera_name = camera.NAMES[0]
	layer.add_child(hud)
	scenery = Scenery.new()
	scenery.track = track
	scenery.car = car
	add_child(scenery)
	hud.track_name = track.theme.title
	hud.car_name = car.spec.title
	hud.note(car.spec.title if look.get("changed") == "vehicle" else track.theme.title)
	if not look.is_empty():
		if look.changed == "track":
			car.set_paint(look.paint)
			car.set_kit(look.kit)
			car.set_wing(look.wing)
		else:
			car.place(track.start_transform(look.at))
		car.driver.set_outfit(look.outfit)
		hud.show_help = look.help
		camera.mode = look.camera
		hud.camera_name = camera.NAMES[camera.mode]
		camera.snap()
		if look.night:
			set_night(true)
			car.set_lights(true)
	print("TRACK ", choice, " loaded in ", Time.get_ticks_msec() - started, " ms, ", roundi(track.length), " m long, steepest ", snappedf(track.steepest * 100, 0.1), " %")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test=") and not testing:
			testing = true
			var test: Node = load("res://scripts/autotest.gd").new()
			test.set("kind", arg.trim_prefix("--test="))
			test.set("game", self)
			add_child(test)


func _setup_input() -> void:
	if InputMap.has_action("gas"):
		return
	for action: String in KEYS:
		InputMap.add_action(action, 0.15)
		for key: Key in KEYS[action]:
			var e := InputEventKey.new()
			e.physical_keycode = key
			InputMap.action_add_event(action, e)
	for action: String in PADS:
		var e := InputEventJoypadButton.new()
		e.button_index = PADS[action]
		InputMap.action_add_event(action, e)
	for action: String in AXES:
		var e := InputEventJoypadMotion.new()
		e.axis = AXES[action][0]
		e.axis_value = AXES[action][1]
		InputMap.action_add_event(action, e)


func _setup_light() -> void:
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 150
	_sun.light_angular_distance = 0.6
	add_child(_sun)
	_sky = track.load_shader("sky")
	var sky := Sky.new()
	sky.sky_material = _sky
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.ssao_enabled = true
	_env.glow_enabled = true
	_env.glow_intensity = 0.35
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.0
	_env.fog_aerial_perspective = 0.35
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	set_night(false)


func set_night(on: bool) -> void:
	night = on
	var t := track.theme
	_sun.rotation = Vector3(deg_to_rad(t.sun[0] if not on else -38.0), deg_to_rad(t.sun[1]), 0)
	_sun.light_color = t.sun[2] if not on else Color(0.55, 0.68, 1.0)
	_sun.light_energy = t.sun[3] if not on else 0.40
	_sky.set_shader_parameter("top", t.sky[0] if not on else Color(0.012, 0.020, 0.060))
	_sky.set_shader_parameter("horizon", t.sky[1] if not on else Color(0.10, 0.09, 0.19))
	_sky.set_shader_parameter("below", t.sky[1].darkened(0.45) if not on else Color(0.02, 0.02, 0.04))
	_sky.set_shader_parameter("clouds", t.clouds)
	_sky.set_shader_parameter("light", 1.0 if not on else 0.035)
	_sky.set_shader_parameter("stars", 1.0 if on else 0.0)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if not on else Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.30, 0.36, 0.62)
	_env.ambient_light_energy = 0.72 if not on else 1.1
	_env.fog_light_color = t.sky[1] if not on else Color(0.03, 0.035, 0.07)
	_env.fog_density = 0.00042 if not on else 0.0009


func change_track() -> void:
	## Loads the next track and keeps the car's look.
	choice = Themes.ORDER[(Themes.ORDER.find(choice) + 1) % Themes.ORDER.size()]
	_reload("track")


func change_vehicle() -> void:
	## Puts the next vehicle at the same place on the track.
	ride = Vehicles.ORDER[(Vehicles.ORDER.find(ride) + 1) % Vehicles.ORDER.size()]
	_reload("vehicle")


func _reload(changed: String) -> void:
	look = {"changed": changed, "at": track.nearest(car.global_position), "paint": car.paint_index, "kit": car.has_kit(), "wing": car.has_wing(), "outfit": car.driver.outfit, "night": night, "help": hud.show_help, "camera": camera.mode}
	get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action("camera"):
		camera.next()
		hud.camera_name = camera.NAMES[camera.mode]
	elif event.is_action("paint"):
		car.set_paint(car.paint_index + 1)
	elif event.is_action("kit"):
		car.set_kit(not car.has_kit())
		hud.note(car.spec.kit[2] if car.has_kit() else car.spec.kit[3])
	elif event.is_action("wing"):
		car.set_wing(not car.has_wing())
		hud.note("No wing on this vehicle" if car.spec.wing.is_empty() else ("Wing on" if car.has_wing() else "Wing off"))
	elif event.is_action("outfit"):
		car.driver.set_outfit(car.driver.outfit + 1)
		hud.note(car.driver.OUTFITS[car.driver.outfit][0])
	elif event.is_action("door_l") or event.is_action("door_r"):
		if absf(car.speed) > 1.0:
			hud.note("Stop the car to open a door")
		car.toggle_door("L" if event.is_action("door_l") else "R")
	elif event.is_action("lights"):
		car.set_lights(not car.lights_on)
	elif event.is_action("night"):
		set_night(not night)
		car.set_lights(night)
	elif event.is_action("reset"):
		car.place(track.start_transform(track.nearest(car.global_position)))
		camera.snap()
	elif event.is_action("vehicle"):
		change_vehicle()
	elif event.is_action("track"):
		change_track()
	elif event.is_action("help"):
		hud.show_help = not hud.show_help
	elif event.is_action("quit"):
		get_tree().quit()


func _physics_process(delta: float) -> void:
	if car.global_position.y < track.height_at(car.global_position.x, car.global_position.z) - 4.0 or (track.theme.has("sea") and car.global_position.y < -0.6):
		car.place(track.start_transform(track.nearest(car.global_position)))     # fell off the land or into the sea
		camera.snap()
	var n := track.line.size()
	var i := track.nearest(car.global_position)
	var line := 12                                   # start line, under the gantry
	if hud.lap > 0 or (_last_index < line and i >= line and i < line + 20):
		hud.lap += delta
	if absi(i - n / 2) < 25:
		_halfway = true
	if _last_index < line and i >= line and i < line + 20 and _halfway:
		_halfway = false
		hud.laps += 1
		if hud.best == 0 or hud.lap < hud.best:
			hud.best = hud.lap
			hud.note("Best lap!")
		hud.lap = delta
	_last_index = i
