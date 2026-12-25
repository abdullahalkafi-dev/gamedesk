extends Control
## Shows the own person large in good light, or the face close up, and edits the options of the human model.

signal close_panel

const HUMAN_SCENE := preload("res://characters/human.tscn")
const SHEET := Vector2(1700, 1030)
const OPTIONS_WIDTH := 790.0
const LABEL_WIDTH := 130.0
const TURN_RATE := 0.4
const DRAG_RATE := 0.01
const FIELD_OF_VIEW := 30.0
const BODY_EYE := Vector3(0, 1.05, 3.45)
const BODY_AIM := Vector3(0, 0.86, 0)
const FACE_AWAY := 0.95                # metres between camera and face
const FACE_FIELDS: Array[String] = ["face", "hair", "skin", "hair_color"]

var _human: Node3D
var _skeleton: Skeleton3D
var _look: Dictionary
var _list: VBoxContainer
var _camera: Camera3D
var _close_up := false
var _aim := BODY_AIM
var _turned := 0.0
var _dragging := false
var _views: Array[Button] = []


func _ready() -> void:
	_look = Human.random_look(Net.my_id())
	_look.merge(Settings.values.look, true)
	var box := IslandUI.sheet(self, SHEET.x, SHEET.y)
	var line := IslandUI.row(box)
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	line.add_theme_constant_override("separation", 28)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(left)
	_preview(left)
	var views := IslandUI.row(left)
	var group := ButtonGroup.new()
	for view: Array in [["Whole body", false], ["Face", true]]:
		var button := _choice(views, group, view[0], view[1] == _close_up)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_show_face.bind(view[1]))
		_views.append(button)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = OPTIONS_WIDTH
	line.add_child(right)
	IslandUI.title(right, "Character", "Your island companion. Drag the figure to turn it.")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	var inset := IslandUI.padded(scroll, 4)           # room for the focus frame
	inset.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list = inset
	_fill()
	var save := IslandUI.button(right, "Save & close", _save, true)
	IslandUI.focus_on(self, save)
	IslandUI.appear(self)


func _preview(parent: Control) -> void:
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(frame)
	var backdrop := TextureRect.new()
	backdrop.texture = _backdrop()
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.add_child(backdrop)
	var panel := SubViewportContainer.new()
	panel.stretch = true
	panel.gui_input.connect(_drag)
	frame.add_child(panel)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	panel.add_child(view)
	_light(view)
	var platform := MeshInstance3D.new()
	var base := CylinderMesh.new()
	base.top_radius = 0.62
	base.bottom_radius = 0.66
	base.height = 0.08
	base.radial_segments = 96
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("33222a")
	wood.roughness = 0.45
	base.material = wood
	platform.mesh = base
	platform.position.y = -0.04
	view.add_child(platform)
	_human = HUMAN_SCENE.instantiate()
	view.add_child(_human)
	_human.call("set_look", _look)
	_camera = Camera3D.new()
	_camera.fov = FIELD_OF_VIEW
	view.add_child(_camera)
	_camera.look_at_from_position(BODY_EYE, BODY_AIM)
	_camera.current = true


## An evening sky behind the person.
func _backdrop() -> GradientTexture2D:
	var colours := Gradient.new()
	colours.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	colours.colors = PackedColorArray([Color("26365a"), Color("8a6f8e"), Color("3a2c3c")])
	var texture := GradientTexture2D.new()
	texture.gradient = colours
	texture.fill_to = Vector2(0, 1)
	return texture


## A warm light from the front, a cool one to fill the shade and a bright rim from behind.
func _light(view: SubViewport) -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("c9cfe8")
	world.environment.ambient_light_energy = 0.45
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	view.add_child(world)
	for lamp: Array in [[Vector3(-28, -32, 0), Color("ffe6cc"), 1.15, true], [Vector3(-8, 55, 0), Color("b8c8ff"), 0.4, false], [Vector3(-25, 155, 0), Color("ffc2a8"), 1.1, false]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = lamp[0]
		light.light_color = lamp[1]
		light.light_energy = lamp[2]
		light.shadow_enabled = lamp[3]
		light.directional_shadow_max_distance = 8.0
		view.add_child(light)


func _show_face(on: bool) -> void:
	_close_up = on
	_views[int(on)].set_pressed_no_signal(true)
	_turned = 0.0


func _drag(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_turned += event.relative.x * DRAG_RATE


func _process(delta: float) -> void:
	var eye := BODY_EYE
	var aim := BODY_AIM
	if _close_up and not is_instance_valid(_skeleton):
		var bones := _human.find_children("*", "Skeleton3D", true, false)
		if not bones.is_empty():
			_skeleton = bones[0]
	if _close_up and is_instance_valid(_skeleton):
		var head := _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("Head")).origin
		aim = Vector3(0, head.y + 0.05, 0)
		eye = aim + Vector3(0, 0.02, FACE_AWAY)
	var share := 1.0 - exp(-7.0 * delta)
	_aim = _aim.lerp(aim, share)
	_camera.look_at_from_position(_camera.position.lerp(eye, share), _aim)
	# The whole body turns slowly; the face looks here and only sways.
	if _close_up:
		var sway := sin(Time.get_ticks_msec() * 0.0006) * 0.3
		_human.rotation.y = lerp_angle(_human.rotation.y, _turned + sway, share)
	elif not _dragging:
		_human.rotate_y(delta * TURN_RATE)
	else:
		_human.rotation.y = _turned


## The choices, made new when the body changes, because faces and hair belong to a body.
func _fill() -> void:
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	var preset := IslandUI.row(_list)
	var title := IslandUI.label(preset, "Ready-made", IslandUI.SMALL, IslandUI.MUTED)
	title.custom_minimum_size = Vector2(LABEL_WIDTH, 46)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	IslandUI.button(preset, "Tactical woman", _wear.bind(HumanLooks.TACTICAL_WOMAN))
	_option("body", ["Man", "Woman"], HumanLooks.BODIES)
	_option("face", range(HumanLooks.FACES[_look.body].size()).map(func(i: int) -> String: return str(i + 1)))
	_option("hair", HumanLooks.HAIR[_look.body])
	_option("skin", HumanLooks.SKINS)
	_option("hair_color", HumanLooks.HAIR_COLORS, HumanLooks.HAIR_COLORS)
	_option("outfit", ["Casual", "Bangladeshi", "Japanese", "Port team", "Swimming", "Tactical"], HumanLooks.OUTFITS)
	var won: Array = Settings.values.rewards
	var extra: Array = HumanLooks.REWARD_COLORS.keys().filter(func(id: String) -> bool: return id in won).map(
			func(id: String) -> Color: return HumanLooks.REWARD_COLORS[id])
	_option("top_color", HumanLooks.TOP_COLORS + extra, HumanLooks.TOP_COLORS + extra)
	_option("bottom_color", HumanLooks.BOTTOM_COLORS + extra, HumanLooks.BOTTOM_COLORS + extra)
	var hats := HumanLooks.HATS.filter(func(id: String) -> bool: return id in won)
	if not hats.is_empty():
		var names: Array = hats.map(func(id: String) -> String: return ExplorationSpots.REWARD_NAMES[id])
		_option("hat", ["None"] + names, [""] + hats)
	_human.call("set_look", _look)


## `shown` are names or colours. The look stores the entry of `values`, or its number if there are none.
func _option(field: String, shown: Array, values: Array = range(shown.size())) -> void:
	var row := IslandUI.row(_list)
	var name_ := IslandUI.label(row, field.capitalize().replace("Color", "colour"), IslandUI.SMALL, IslandUI.MUTED)
	name_.custom_minimum_size = Vector2(LABEL_WIDTH, 46)
	name_.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var line := HFlowContainer.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(line)
	var group := ButtonGroup.new()
	var chosen := maxi(0, values.find(_look.get(field)))
	_look[field] = values[chosen]
	for i in shown.size():
		var colour: bool = shown[i] is Color
		var button := _choice(line, group, "" if colour else str(shown[i]).capitalize(), i == chosen)
		if colour:
			var swatch := Image.create_empty(30, 30, false, Image.FORMAT_RGBA8)
			swatch.fill(Color(IslandUI.CREAM, 0.6))              # dark colours need a rim
			swatch.fill_rect(Rect2i(2, 2, 26, 26), shown[i])
			button.icon = ImageTexture.create_from_image(swatch)
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.pressed.connect(_pick.bind(field, values[i]))


func _choice(parent: Node, group: ButtonGroup, text: String, on: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = &"ChoiceButton"
	button.toggle_mode = true
	button.button_group = group
	button.button_pressed = on
	button.custom_minimum_size = Vector2(56, 46)
	IslandUI.clicks(button)
	parent.add_child(button)
	return button


func _pick(field: String, value: Variant) -> void:
	_look[field] = value
	_show_face(field in FACE_FIELDS)
	if field == "body":
		_fill.call_deferred()
	else:
		_human.call("set_look", _look)


## Sets the whole character at once.
func _wear(ready_made: Dictionary) -> void:
	_look.merge(ready_made, true)
	_show_face(false)
	_fill.call_deferred()


func _save() -> void:
	Settings.set_identity(Settings.values.name, _look)
	close_panel.emit()
