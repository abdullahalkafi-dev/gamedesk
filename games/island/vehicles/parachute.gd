class_name Parachute
extends Node3D
## A steerable canopy over somebody who jumped from high up. Its owner's PC flies it; everybody sees it.

const OPEN_AFTER := 0.9                # seconds of free fall before the canopy
const SINK := 5.0
const FALL := 38.0
const GLIDE := 8.0
const TURN := 1.4
const COLOURS: Array[Color] = [Color(0.93, 0.88, 0.76), Color(0.91, 0.45, 0.58), Color(0.93, 0.88, 0.76), Color(0.08, 0.42, 0.44)]

var player: Player
var opened := false
var _velocity := Vector3.ZERO
var _heading := 0.0
var _age := 0.0
var _canopy: Node3D
var _wind: AudioStreamPlayer3D


static func open(on: Player, velocity: Vector3) -> Parachute:
	if on.has_node("Parachute"):
		return on.get_node("Parachute")
	var chute := Parachute.new()
	chute.name = "Parachute"
	chute.player = on
	chute._velocity = velocity
	chute._heading = on.yaw
	chute.set_multiplayer_authority(on.peer)
	on.add_child(chute)
	return chute


func _ready() -> void:
	_canopy = _make_canopy()
	_canopy.visible = false
	add_child(_canopy)
	_wind = HelicopterEffects.sound("wind_fall", true)
	if _wind:
		add_child(_wind)
		_wind.play()
	if player.is_mine():
		player.motion.set_physics_process(false)
		_add_hint()


func _exit_tree() -> void:
	if is_instance_valid(player) and player.is_mine():
		player.motion.set_physics_process(true)


func _process(delta: float) -> void:
	_age += delta
	if not opened and _age > OPEN_AFTER:
		opened = true
		_canopy.visible = true
		_canopy.scale = Vector3(0.1, 0.4, 0.1)
		create_tween().tween_property(_canopy, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var snap := HelicopterEffects.sound("parachute_open", false)
		if snap:
			add_child(snap)
			snap.play()
	var moving := player.velocity
	if opened and Vector2(moving.x, moving.z).length() > 1.0:
		_canopy.global_rotation = Vector3(0.12, atan2(moving.x, moving.z), sin(_age * 1.7) * 0.05)
	if _wind:
		_wind.volume_db = -14.0 if opened else -4.0


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	if player.stance == &"dead" or player.seat or player.ghost:
		_close.rpc()
		return
	var turn := Input.get_axis("right", "left") if Controls.active() else 0.0
	var speed := GLIDE + (Input.get_axis("back", "forward") if Controls.active() else 0.0) * 3.5
	_heading = wrapf(_heading + turn * TURN * delta + angle_difference(_heading, player.yaw) * 0.5 * delta, -PI, PI)
	var target := Vector3.FORWARD.rotated(Vector3.UP, _heading) * speed + Vector3.DOWN * SINK
	if opened:
		_velocity = _velocity.lerp(target, 1.0 - exp(-1.6 * delta))
	else:
		_velocity.y = maxf(_velocity.y - 9.8 * delta, -FALL)
		_velocity *= Vector3(1.0 - 0.3 * delta, 1.0, 1.0 - 0.3 * delta)
	player.velocity = _velocity
	player.stance = &"air"
	player.move_and_slide()
	_velocity = player.velocity
	var water := Water.depth_at(player.global_position.x, player.global_position.z) > 1.0 and player.global_position.y < Water.LEVEL - 0.9
	if player.is_on_floor() or water:
		player.velocity = Vector3.ZERO
		player.stance = &"swim" if water else &"ground"
		_close.rpc()


@rpc("authority", "call_local", "reliable")
func _close() -> void:
	name = "Closed"
	queue_free()


func _add_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	var box := PanelContainer.new()
	box.theme = IslandUI.THEME
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)
	IslandUI.label(IslandUI.padded(box, 12), "Parachute: %s/%s turn   %s faster   %s slower" % [Settings.key_name("left"),
		Settings.key_name("right"), Settings.key_name("forward"), Settings.key_name("back")], 22)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH


## A domed cloth of coloured gores with lines down to the shoulders.
func _make_canopy() -> Node3D:
	var root := Node3D.new()
	root.position.y = 1.4
	var cloth := SurfaceTool.new()
	var lines := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	lines.begin(Mesh.PRIMITIVE_LINES)
	var gores := 16
	var rings := 5
	for i in gores:
		cloth.set_color(COLOURS[i % COLOURS.size()])
		for j in rings:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				cloth.add_vertex(_dome(i + corner.x, gores, float(j + corner.y) / rings))
		lines.add_vertex(_dome(i, gores, 1.0))
		lines.add_vertex(Vector3(0.22 * signf(sin(TAU * i / gores + 0.1)), 0.1, 0.0))
	cloth.generate_normals()
	for tool: SurfaceTool in [cloth, lines]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = tool.commit()
		var material := StandardMaterial3D.new()
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = 0.8
		if tool == cloth:
			material.vertex_color_use_as_albedo = true
			material.vertex_color_is_srgb = true
			material.backlight_enabled = true
			material.backlight = Color(0.25, 0.22, 0.2)
		else:
			material.albedo_color = Color(0.12, 0.12, 0.13)
		mesh.material_override = material
		root.add_child(mesh)
	return root


func _dome(gore: int, gores: int, down: float) -> Vector3:
	var angle := TAU * gore / gores
	var out := sin(down * PI * 0.46)
	return Vector3(cos(angle) * out * 2.7, 2.6 + cos(down * PI * 0.46) * 1.3, sin(angle) * out * 1.7)
