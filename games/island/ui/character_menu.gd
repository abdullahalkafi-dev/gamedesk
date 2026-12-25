extends Control
## Shows a live turntable and edits the options offered by the human model.

signal close_panel

const HUMAN_SCENE := preload("res://characters/human.tscn")
const FIELDS: Array[String] = ["body", "face", "hair", "skin", "hair_color", "outfit", "outfit_color"]
const SHEET := Vector2(1100, 820)
const PREVIEW := Vector2i(490, 565)
const TURN_RATE := 0.4

var _human: Node3D
var _look: Dictionary
var _options: Dictionary


func _ready() -> void:
	_look = Settings.values.look.duplicate(true)
	var script: Script = load("res://characters/human.gd")
	_options = script.get_script_constant_map().get("OPTIONS", {})
	var box := IslandUI.sheet(self, SHEET.x, SHEET.y)
	IslandUI.title(box, "Character", "Your island companion")
	var line := IslandUI.row(box)
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview(line)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	if _options.is_empty():
		IslandUI.label(list, "Preview options coming soon", 20, IslandUI.MUTED)
		for field: String in FIELDS:
			_option(list, field, [])
	else:
		for field: String in _options:
			_option(list, field, _options[field])
	IslandUI.button(box, "Save & close", _save, true)
	IslandUI.appear(self)


func _preview(parent: Control) -> void:
	var panel := SubViewportContainer.new()
	panel.custom_minimum_size = Vector2(PREVIEW)
	panel.stretch = true
	parent.add_child(panel)
	var view := SubViewport.new()
	view.size = PREVIEW
	view.own_world_3d = true
	panel.add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("30353c")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("f7e5d6")
	env.environment.ambient_light_energy = 0.8
	view.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -35, 0)
	view.add_child(light)
	var platform := MeshInstance3D.new()
	var base := CylinderMesh.new()
	base.top_radius = 0.7
	base.bottom_radius = 0.75
	base.height = 0.12
	platform.mesh = base
	platform.position.y = -0.06
	view.add_child(platform)
	_human = HUMAN_SCENE.instantiate()
	view.add_child(_human)
	_human.call("set_look", _look)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.position = Vector3(0, 1.15, 3.65)
	camera.look_at(Vector3(0, 0.94, 0))
	camera.fov = 38
	camera.current = true


func _process(delta: float) -> void:
	if _human:
		_human.rotate_y(delta * TURN_RATE)


func _option(parent: VBoxContainer, field: String, choices: Array) -> void:
	IslandUI.label(parent, field.replace("_", " ").capitalize(), 21, IslandUI.MUTED)
	var item := OptionButton.new()
	item.fit_to_longest_item = false
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item.custom_minimum_size.y = IslandUI.ROW
	parent.add_child(item)
	if choices.is_empty():
		item.add_item("Default")
		item.disabled = true
		return
	for choice: Variant in choices:
		if choice is Color:
			var swatch := Image.create_empty(26, 26, false, Image.FORMAT_RGBA8)
			swatch.fill(choice)
			item.add_icon_item(ImageTexture.create_from_image(swatch), "Colour %d" % (item.item_count + 1))
		else:
			item.add_item(str(choice).replace("_", " ").capitalize())
	item.select(maxi(0, choices.find(_look.get(field))))
	_look[field] = choices[item.selected]
	item.item_selected.connect(func(index: int) -> void:
		_look[field] = choices[index]
		_human.call("set_look", _look))
	_human.call("set_look", _look)


func _save() -> void:
	Settings.set_identity(Settings.values.name, _look)
	close_panel.emit()
