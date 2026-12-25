extends Control
## Lists what friends can do on the island: where, how many are in it and what is happening, with a map pin.

signal close_panel

const SHEET := Vector2(1100, 900)
const WIDTHS := [260.0, 250.0, 130.0, 200.0]
const NOTICES := [
	{"name": "Port arena", "zone": "port", "where": "River port"},
	{"name": "Island Hunt", "zone": "", "where": "The whole island"},
	{"name": "Camp raid", "zone": "camp", "where": "Army camp"},
	{"name": "Horror night", "zone": "school", "where": "Old school and mansion"},
	{"name": "Exploration", "zone": "lighthouse", "where": "Lighthouse and beyond"},
	{"name": "Fishing", "zone": "bazaar", "where": "Jetty and village ponds"},
	{"name": "Car race", "zone": "bazaar", "where": "River port road"},
	{"name": "Boat race", "zone": "bazaar", "where": "Main river"},
	{"name": "Football", "zone": "bangla", "where": "Village field"},
	{"name": "Ludo", "zone": "bazaar", "where": "Bazaar table"},
]
const STATES := {&"open": "Open to join", &"countdown": "Starting", &"running": "Running", &"results": "Just finished"}


func _ready() -> void:
	var box := IslandUI.sheet(self, SHEET.x, SHEET.y)
	IslandUI.title(box, "Notice board", "Things to do on the island")
	var list := VBoxContainer.new()
	box.add_child(list)
	var best := IslandUI.label(box, _best(), 21, IslandUI.MUTED)
	best.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	best.hide()
	for notice: Dictionary in entries():
		var row := IslandUI.row(list)
		row.add_theme_constant_override("separation", 16)
		var cells := [notice.name, notice.where, notice.players, notice.state]
		for i in cells.size():
			var label := IslandUI.label(row, cells[i], 23, Color.WHITE if i == 0 else IslandUI.MUTED)
			label.custom_minimum_size = Vector2(WIDTHS[i], IslandUI.ROW)
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if notice.zone == "":
			IslandUI.spacer(row)
		else:
			IslandUI.button(row, "Pin on map", _pin.bind(notice.zone, notice.name))
	IslandUI.spacer(box)
	IslandUI.button(box, "Records", func() -> void:
		list.visible = not list.visible
		best.visible = not list.visible)
	IslandUI.button(box, "Close", func() -> void: close_panel.emit(), true)
	IslandUI.appear(self)


## One line per activity; those that are not running on this island yet say so.
static func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for notice: Dictionary in NOTICES:
		var entry := notice.duplicate()
		entry.players = "-"
		entry.state = "Coming soon"
		for activity: Activity in Activity.all:
			# Two houses share the horror night: the one with players counts.
			if activity.title.nocasecmp_to(notice.name) == 0 and (entry.players == "-" or not activity.members.is_empty()):
				entry.players = "%d of %d" % [activity.members.size(), activity.most_members]
				entry.state = STATES.get(activity.phase, "Open to join")
		var search := Exploration.current
		if notice.name == "Exploration" and is_instance_valid(search):
			entry.players = "%d of %d" % [search.found.size(), Relics.ITEMS.size()]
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
