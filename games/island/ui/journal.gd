extends Control
## The journal: what was found, the clues that are known, progress, and one relic held in the hand.

signal close_panel

const SHEET := Vector2(1280, 900)

var _body: VBoxContainer
var _page := "Finds"


func _ready() -> void:
	var box := IslandUI.sheet(self, SHEET.x, SHEET.y)
	var header := IslandUI.row(box)
	IslandUI.label(header, "Journal", 40, IslandUI.PINK)
	IslandUI.spacer(header)
	for page: String in ["Finds", "Clues", "Progress"]:
		IslandUI.button(header, page, _show.bind(page)).custom_minimum_size.x = 170
	IslandUI.button(header, "Close", func() -> void: close_panel.emit()).custom_minimum_size.x = 140
	_body = VBoxContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_body)
	if Exploration.current:
		Exploration.current.changed.connect(_refresh)
	_show(_page)
	IslandUI.appear(self)


func _show(page: String) -> void:
	_page = page
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	if Exploration.current == null:
		return
	call("_show_" + page.to_lower())


func _refresh() -> void:
	if _page != "Relic":
		_show(_page)


func _list() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list


## Relic ids by area, in the order of the table.
func _areas() -> Dictionary:
	var areas := {}
	for id: String in ExplorationSpots.SPOTS:
		areas.get_or_add(ExplorationSpots.SPOTS[id].area, []).append(id)
	return areas


func _show_finds() -> void:
	var found := Exploration.current.found
	var list := _list()
	var areas := _areas()
	for area: String in areas:
		IslandUI.label(list, area, 26, IslandUI.TEAL)
		var grid := GridContainer.new()
		grid.columns = 4
		list.add_child(grid)
		for id: String in areas[area]:
			var button := IslandUI.button(grid, Relics.ITEMS[id].name if found.has(id) else "?", show_relic.bind(id))
			button.disabled = not found.has(id)


func _show_clues() -> void:
	var found := Exploration.current.found
	var list := _list()
	var areas := _areas()
	for area: String in areas:
		var open: Array = areas[area].filter(func(id: String) -> bool: return not found.has(id) and ExplorationSpots.clue_known(id, found))
		if open.is_empty():
			continue
		IslandUI.label(list, area, 26, IslandUI.TEAL)
		for id: String in open:
			var line := IslandUI.label(list, "•  " + ExplorationSpots.SPOTS[id].clue, 21)
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if list.get_child_count() == 0:
		IslandUI.label(list, "No open clues. Well done.", 23, IslandUI.MUTED)


func _show_progress() -> void:
	var exploration := Exploration.current
	var list := _list()
	IslandUI.label(list, "%d of %d relics found" % [exploration.found.size(), ExplorationSpots.SPOTS.size()], 30, IslandUI.PINK)
	var areas := _areas()
	for area: String in areas:
		var count: int = areas[area].filter(func(id: String) -> bool: return exploration.found.has(id)).size()
		_bar(list, area, count, areas[area].size())
	_bar(list, "Lookouts", exploration.seen.size(), ExplorationSpots.LOOKOUTS.size())
	IslandUI.label(list, "Rewards", 26, IslandUI.TEAL)
	for count: int in ExplorationSpots.REWARDS:
		var reward: String = ExplorationSpots.REWARDS[count]
		var have := reward in exploration.rewards
		var text := "✓  %s" % ExplorationSpots.REWARD_NAMES[reward] if have else "%d finds: %s" % [count, ExplorationSpots.REWARD_NAMES[reward]]
		IslandUI.label(list, text, 20, Color.WHITE if have else IslandUI.MUTED)


func _bar(list: VBoxContainer, name_: String, value: int, most: int) -> void:
	var line := IslandUI.row(list)
	IslandUI.label(line, name_, 21).custom_minimum_size.x = 330
	var bar := ProgressBar.new()
	bar.max_value = most
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(560, 12)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(bar)
	IslandUI.label(line, "  %d / %d" % [value, most], 21, IslandUI.MUTED)


## A found relic in the hand: drag to turn it.
func show_relic(id: String) -> void:
	_show("Finds")
	_page = "Relic"
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var item: Dictionary = Relics.ITEMS[id]
	var row := IslandUI.row(_body)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var hand := RelicView.new()
	hand.relic = id
	row.add_child(hand)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	for part: Array in [[item.name, 34, IslandUI.PINK], [item.origin, 22, IslandUI.TEAL], [item.story, 25, Color.WHITE],
			["Found by %s" % Exploration.current.found.get(id, "you"), 20, IslandUI.MUTED], ["Drag to turn it.", 20, IslandUI.MUTED]]:
		var line := IslandUI.label(words, part[0], part[1], part[2])
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
