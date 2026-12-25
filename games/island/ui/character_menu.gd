extends Control
## Shows a live turntable and edits the options offered by the human model.

signal close_panel

const HUMAN_SCENE := preload("res://characters/human.tscn")
const SHEET := Vector2(1100, 820)
const PREVIEW := Vector2i(490, 565)
const TURN_RATE := 0.4

var _human: Node3D
var _look: Dictionary
var _list: VBoxContainer


func _ready() -> void:
	_look = Human.random_look(Net.my_id())
	_look.merge(Settings.values.look, true)
	var box := IslandUI.sheet(self, SHEET.x, SHEET.y)
	IslandUI.title(box, "Character", "Your island companion")
	var line := IslandUI.row(box)
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview(line)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_fill()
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
	camera.position = Vector3(0, 1.25, 3.1)
	camera.look_at(Vector3(0, 0.9, 0))
	camera.fov = 38
	camera.current = true


func _process(delta: float) -> void:
	if _human:
		_human.rotate_y(delta * TURN_RATE)


## The choices, made new when the body changes, because faces and hair belong to a body.
func _fill() -> void:
	for old in _list.get_children():
		old.queue_free()
	_option("body", ["Man", "Woman"], HumanLooks.BODIES)
	_option("face", _numbered("Face", HumanLooks.FACES[_look.body].size()))
	_option("hair", HumanLooks.HAIR[_look.body])
	_option("skin", HumanLooks.SKINS)
	_option("hair_color", HumanLooks.HAIR_COLORS, HumanLooks.HAIR_COLORS)
	_option("outfit", ["Casual", "Bangladeshi", "Japanese", "Port team", "Swimming"], HumanLooks.OUTFITS)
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


func _numbered(word: String, count: int) -> Array:
	return range(count).map(func(i: int) -> String: return "%s %d" % [word, i + 1])


## `shown` are names or colours. The look stores the entry of `values`, or its number if there are none.
func _option(field: String, shown: Array, values: Array = range(shown.size())) -> void:
	IslandUI.label(_list, field.capitalize(), 21, IslandUI.MUTED)
	var item := OptionButton.new()
	item.fit_to_longest_item = false
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item.custom_minimum_size.y = IslandUI.ROW
	_list.add_child(item)
	for choice: Variant in shown:
		if choice is Color:
			var swatch := Image.create_empty(26, 26, false, Image.FORMAT_RGBA8)
			swatch.fill(choice)
			item.add_icon_item(ImageTexture.create_from_image(swatch), "Colour %d" % (item.item_count + 1))
		else:
			item.add_item(str(choice).capitalize())
	item.select(maxi(0, values.find(_look.get(field))))
	_look[field] = values[item.selected]
	item.item_selected.connect(func(index: int) -> void:
		_look[field] = values[index]
		if field == "body":
			_fill.call_deferred()
		else:
			_human.call("set_look", _look))


func _save() -> void:
	Settings.set_identity(Settings.values.name, _look)
	close_panel.emit()
