extends Control
## Lists what friends can do on the island: where, how many are in it and what is happening, with a map pin.

signal close_panel

const SHEET := Vector2(1140, 920)
const WIDTHS := [260.0, 250.0, 130.0, 200.0]
const NOTICES := [
	{"name": "Port arena", "zone": "port", "where": "River port", "how": "Go to the port gate, look at a team board and press %s.", "key": "use"},
	{"name": "Island Hunt", "zone": "", "where": "The whole island", "how": "Open the menu (%s) and vote. Two friends or more.", "key": "menu"},
	{"name": "Camp raid", "zone": "camp", "where": "Army camp", "how": "Look at the board at the camp gate and press %s.", "key": "use"},
	{"name": "Horror night", "zone": "school", "where": "Old school and mansion", "how": "Look at a paper at the gate of the school or the mansion and press %s.", "key": "use"},
	{"name": "Exploration", "zone": "lighthouse", "where": "Lighthouse and beyond", "how": "Climb lookouts, find relics. %s opens your journal.", "key": "journal"},
	{"name": "Fishing", "zone": "bazaar", "where": "Jetty and village ponds", "how": "Take a rod from a stand with %s.", "key": "use"},
	{"name": "Car race", "zone": "bazaar", "where": "River port road", "how": "Press %s at the start board by the bridge.", "key": "use"},
	{"name": "Boat race", "zone": "bazaar", "where": "Main river", "how": "Press %s at the start board on the beach.", "key": "use"},
	{"name": "Football", "zone": "bangla", "where": "Village field", "how": "Press %s at the board beside the field.", "key": "use"},
	{"name": "Ludo", "zone": "bazaar", "where": "Bazaar table", "how": "Sit at the ludo table with %s.", "key": "use"},
	{"name": "Hide and seek", "zone": "bangla", "where": "Both villages", "how": "Press %s at a board in either village.", "key": "use"},
]
const STATES := {&"open": "Open to join", &"countdown": "Starting", &"running": "Running", &"results": "Just finished"}


func _ready() -> void:
	var box := IslandUI.sheet(self, SHEET.x, SHEET.y)
	IslandUI.title(box, "Notice board", "Things to do on the island")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	var best := IslandUI.label(box, _best(), 21, IslandUI.MUTED)
	best.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	best.size_flags_vertical = SIZE_EXPAND_FILL
	best.hide()
	for notice: Dictionary in entries():
		var block := VBoxContainer.new()
		block.add_theme_constant_override("separation", 0)
		list.add_child(block)
		var row := IslandUI.row(block)
		row.add_theme_constant_override("separation", 16)
		var cells := [notice.name, notice.where, notice.players, notice.state]
		for i in cells.size():
			var label := IslandUI.label(row, cells[i], 23, Color.WHITE if i == 0 else IslandUI.MUTED)
			label.custom_minimum_size = Vector2(WIDTHS[i], IslandUI.ROW)
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var key := Settings.key_name(notice.key).replace("Escape", "Esc")
		IslandUI.note(block, notice.how % key, IslandUI.TEAL)
		list.add_child(IslandMotif.new(IslandMotif.Kind.DIVIDER))
		if notice.zone == "":
			IslandUI.spacer(row)
		else:
			IslandUI.button(row, "Pin on map", _pin.bind(notice.zone, notice.name))
	IslandUI.button(box, "Records", func() -> void:
		scroll.visible = not scroll.visible
		best.visible = not scroll.visible)
	IslandUI.button(box, "Close", func() -> void: close_panel.emit(), true)
	IslandUI.appear(self)


## One line per activity; those that are not running on this island yet say so.
static func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for notice: Dictionary in NOTICES:
		var entry := notice.duplicate()
		entry.players = "-"
		entry.state = "Coming soon"
		var inside := -1
		for activity: Activity in Activity.all:
			if activity.title.nocasecmp_to(notice.name) == 0 and activity.members.size() > inside:
				inside = activity.members.size()
				entry.players = "%d of %d" % [inside, activity.most_members]
				entry.state = STATES.get(activity.phase, "Open to join")
		var search := Exploration.current
		if notice.name == "Exploration" and is_instance_valid(search):
			entry.players = "%d of %d found" % [search.found.size(), Relics.ITEMS.size()]
			entry.state = "Always open"
		out.append(entry)
	return out


## The best results of the small games.
static func _best() -> String:
	var lines := PackedStringArray()
	for activity: Activity in Activity.all:
		var game := activity as MiniGame
		if game and not game.record_lines().is_empty():
			lines.append("%s:  %s" % [game.title, "   ·   ".join(game.record_lines().slice(0, 4))])
	return "\n".join(lines) if not lines.is_empty() else "No records yet. Go and set one."


func _pin(zone: String, place: String) -> void:
	var at := Places.position_of(zone)
	Hud.current.social.place_marker(Vector2(at.x, at.z))
	Hud.say("%s is pinned on your map" % place)
