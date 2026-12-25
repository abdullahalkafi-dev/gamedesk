extends Control
## Lists what friends can do on the island: where, how many are in it and what is happening, with a map pin.

signal close_panel

const SHEET := Vector2(1100, 0)
const WIDTHS := [260.0, 250.0, 130.0, 200.0]
const NOTICES := [
	{"name": "Port arena", "zone": "port", "where": "River port", "how": "Go to the port gate, look at a team board and press %s.", "key": "use"},
	{"name": "Island Hunt", "zone": "", "where": "The whole island", "how": "Open the menu (%s) and vote. Two friends or more.", "key": "menu"},
	{"name": "Camp raid", "zone": "camp", "where": "Army camp", "how": "Look at the board at the camp gate and press %s.", "key": "use"},
	{"name": "Horror night", "zone": "school", "where": "Old school and mansion", "how": "Look at a paper at the gate of the school or the mansion and press %s.", "key": "use"},
	{"name": "Exploration", "zone": "lighthouse", "where": "Lighthouse and beyond", "how": "Climb lookouts, find relics. %s opens your journal.", "key": "journal"},
]
const STATES := {&"open": "Open to join", &"countdown": "Starting", &"running": "Running", &"results": "Just finished"}


func _ready() -> void:
	var box := IslandUI.sheet(self, SHEET.x, SHEET.y)
	IslandUI.title(box, "Notice board", "Things to do on the island")
	for notice: Dictionary in entries():
		var block := VBoxContainer.new()
		block.add_theme_constant_override("separation", 0)
		box.add_child(block)
		var row := IslandUI.row(block)
		row.add_theme_constant_override("separation", 16)
		var cells := [notice.name, notice.where, notice.players, notice.state]
		for i in cells.size():
			var label := IslandUI.label(row, cells[i], 23, Color.WHITE if i == 0 else IslandUI.MUTED)
			label.custom_minimum_size = Vector2(WIDTHS[i], IslandUI.ROW)
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var key := Settings.key_name(notice.key).replace("Escape", "Esc")
		IslandUI.note(block, notice.how % key, IslandUI.TEAL)
		box.add_child(IslandMotif.new(IslandMotif.Kind.DIVIDER))
		if notice.zone == "":
			IslandUI.spacer(row)
		else:
			IslandUI.button(row, "Pin on map", _pin.bind(notice.zone, notice.name))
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


func _pin(zone: String, place: String) -> void:
	var at := Places.position_of(zone)
	Hud.current.social.place_marker(Vector2(at.x, at.z))
	Hud.say("%s is pinned on your map" % place)
