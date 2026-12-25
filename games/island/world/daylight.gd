class_name Daylight
extends Node3D
## Sun, moon, sky, fog and weather. Set `hour` (0-24) and `rain` (0-1); everything else follows.
## Also sets the shader globals `night` and `wetness`, which windows, lamps and wet ground use.

## Colours by the sun's height in degrees: [height, sky top, horizon, sun colour, sun energy, ambient energy]
const LOOKS: Array[Array] = [
	[-12.0, Color(0.045, 0.075, 0.165), Color(0.115, 0.16, 0.28), Color(0.60, 0.72, 1.0), 0.55, 1.4],
	[-4.0, Color(0.09, 0.13, 0.28), Color(0.40, 0.27, 0.31), Color(0.7, 0.6, 0.7), 0.45, 1.4],
	[2.0, Color(0.13, 0.20, 0.42), Color(0.88, 0.54, 0.38), Color(1.0, 0.52, 0.27), 1.1, 1.0],
	[12.0, Color(0.16, 0.31, 0.62), Color(0.88, 0.68, 0.52), Color(1.0, 0.72, 0.46), 2.5, 0.85],
	[30.0, Color(0.13, 0.33, 0.72), Color(0.62, 0.74, 0.86), Color(1.0, 0.91, 0.78), 3.2, 0.9],
	[70.0, Color(0.10, 0.29, 0.70), Color(0.55, 0.71, 0.88), Color(1.0, 0.96, 0.90), 3.5, 0.95],
]
const SUN_HEIGHT := 66.0   # degrees at noon
const SUN_HEADING := 25.0  # degrees the sun's path is turned
const NIGHT_FILL := Color(0.30, 0.38, 0.62)  # mixed into the sky's light so that paths stay readable after dark

@export_range(0, 24) var hour := 15.5: set = set_hour
@export_range(0, 1) var rain := 0.0: set = set_rain

var night := 0.0
var _drift := 0.0
var _wet := 0.0

@onready var sun: DirectionalLight3D = $Sun
@onready var environment: Environment = $WorldEnvironment.environment
@onready var sky: ShaderMaterial = environment.sky.sky_material


func _ready() -> void:
	Graphics.changed.connect(_apply_graphics)
	_wet = rain
	_apply_graphics()


func _process(delta: float) -> void:
	_drift += delta * 0.0006
	sky.set_shader_parameter("drift", _drift)
	if not is_equal_approx(_wet, rain):
		_wet = move_toward(_wet, rain, delta / (12.0 if rain > _wet else 60.0))  # the ground dries slowly
		RenderingServer.global_shader_parameter_set("wetness", _wet)


func set_hour(value: float) -> void:
	hour = value
	if is_node_ready():
		_update()


func set_rain(value: float) -> void:
	rain = value
	if is_node_ready():
		_update()


func _apply_graphics() -> void:
	Graphics.apply_to(environment, sun)
	_update()
	RenderingServer.global_shader_parameter_set("wetness", _wet)


func _update() -> void:
	var turn := (hour - 6.0) / 12.0 * PI
	var to_sun := Vector3(cos(turn), sin(turn) * sin(deg_to_rad(SUN_HEIGHT)), sin(turn) * cos(deg_to_rad(SUN_HEIGHT))).normalized()
	to_sun = to_sun.rotated(Vector3.UP, deg_to_rad(SUN_HEADING))
	var height := rad_to_deg(asin(to_sun.y))
	night = 1.0 - smoothstep(-8.0, 3.0, height)
	var to_moon := (Vector3(-to_sun.x, 0, -to_sun.z).normalized() + Vector3.UP * 0.9).normalized()

	var i := 0
	while i < LOOKS.size() - 2 and height > LOOKS[i + 1][0]:
		i += 1
	var a: Array = LOOKS[i]
	var b: Array = LOOKS[i + 1]
	var t := clampf(inverse_lerp(a[0], b[0], height), 0.0, 1.0)
	var grey := rain * 0.94
	var top: Color = a[1].lerp(b[1], t)
	var horizon: Color = a[2].lerp(b[2], t)
	var dull := Color(0.60, 0.64, 0.68) * maxf(horizon.get_luminance(), 0.03)
	top = top.lerp(dull * 0.8, grey)
	horizon = horizon.lerp(dull * 1.15, grey)

	var direction := to_moon if height < -4.0 else to_sun
	sun.look_at_from_position(Vector3.ZERO, -direction, Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT)
	sun.light_color = a[3].lerp(b[3], t)
	sun.light_energy = lerpf(a[4], b[4], t) * (1.0 - rain * 0.82)
	sun.visible = sun.light_energy > 0.01

	var light: Color = horizon.lerp(Color.WHITE, 0.45 * (1.0 - night) * (1.0 - rain * 0.7)) * lerpf(1.05, 0.95, rain)
	sky.set_shader_parameter("top", top)
	sky.set_shader_parameter("horizon", horizon)
	sky.set_shader_parameter("below", horizon * 0.55)
	sky.set_shader_parameter("cloud_light", light)
	sky.set_shader_parameter("cloud_shade", top.lerp(horizon, 0.8) * 0.92)
	sky.set_shader_parameter("moon_direction", to_moon)
	sky.set_shader_parameter("stars", night * (1.0 - rain))
	sky.set_shader_parameter("clouds", lerpf(0.55, 1.6, rain))
	environment.ambient_light_energy = lerpf(a[5], b[5], t) * (1.0 + rain * 0.35)
	environment.ambient_light_color = NIGHT_FILL
	environment.ambient_light_sky_contribution = 1.0 - 0.35 * (1.0 - smoothstep(-6.0, 10.0, height))
	environment.fog_light_color = horizon * lerpf(1.0, 0.6, night)   # or the far trees glow at night
	environment.fog_density = lerpf(0.0003, 0.003, rain)
	environment.fog_sun_scatter = 0.12 * (1.0 - night) * (1.0 - rain)
	environment.volumetric_fog_density = lerpf(0.0035, 0.012, maxf(rain, night * 0.2))
	RenderingServer.global_shader_parameter_set("night", night)
	RenderingServer.global_shader_parameter_set("haze", horizon * (1.0 - rain * 0.27) * lerpf(1.0, 0.65, night))
