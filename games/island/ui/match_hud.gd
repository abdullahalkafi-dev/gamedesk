class_name MatchHud
extends CanvasLayer
## Scores, clock and the table of a port match. Players in the match see it, and friends on the watch tower too.

const WATCH_DISTANCE := 170.0

var match_: PortMatch
var _bar: Label
var _clock: Label
var _big: Label
var _table: PanelContainer
var _best: Label
var _rows: Array[Label] = [null, null]


func _ready() -> void:
	layer = 11
	var root := Control.new()
	root.theme = IslandUI.THEME
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	IslandUI.fill(root)
	_bar = IslandUI.headline(root, 34, 122)
	_clock = IslandUI.headline(root, 28, 174)
	_big = IslandUI.headline(root, 54, 300)
	_table = PanelContainer.new()
	_table.set_anchors_preset(Control.PRESET_CENTER)
	_table.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_table.grow_vertical = Control.GROW_DIRECTION_BOTH
	_table.custom_minimum_size = Vector2(980, 380)
	_table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_table)
	var sheet := IslandUI.padded(_table, 30)
	_best = IslandUI.label(sheet, "", 28, IslandUI.GOLD)
	_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 48)
	sheet.add_child(columns)
	for team in 2:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(box)
		IslandUI.label(box, PortMatch.TEAMS[team] + " team", 30, PortMatch.COLORS[team].lightened(0.35))
		_rows[team] = IslandUI.label(box, "", 26)
	match_.members_changed.connect(_update_table)
	match_.phase_changed.connect(func(_phase: StringName) -> void: _update_table())


func _process(_delta: float) -> void:
	var mine := Player.mine
	var inside := mine != null and match_.members.has(mine.peer)
	var watching := mine != null and Activity.of(mine.peer) == null and mine.global_position.distance_to(match_.global_position) < WATCH_DISTANCE
	visible = match_.phase != &"open" and (inside or watching) and not Hud.covered()
	if not visible:
		return
	_bar.text = "%s  %d   –   %d  %s" % [PortMatch.TEAMS[0], match_.scores[0], match_.scores[1], PortMatch.TEAMS[1]]
	_clock.text = "%d:%02d     first to %d" % [int(match_.left) / 60, int(match_.left) % 60, PortMatch.GOAL]
	_table.visible = match_.phase == &"results" or (inside and Controls.active() and Input.is_action_pressed("scores"))
	_best.visible = match_.phase == &"results"
	match match_.phase:
		&"countdown":
			_big.text = "Match starts in %d" % ceili(match_.left)
		&"results":
			var lead := match_.scores[0] - match_.scores[1]
			_big.text = "" if _table.visible and lead == 0 else "Draw" if lead == 0 else "%s team wins" % PortMatch.TEAMS[0 if lead > 0 else 1]
			_big.offset_top = 210.0
		_:
			_big.offset_top = 300.0
			_big.text = "Back in a moment" if inside and mine.health <= 0 else ""


func _update_table() -> void:
	for team in 2:
		var ids := match_.members.keys().filter(func(id: int) -> bool: return match_.team_of(id) == team)
		ids.sort_custom(func(a: int, b: int) -> bool: return match_.members[a].kills > match_.members[b].kills)
		var lines := PackedStringArray()
		for id: int in ids:
			var m: Dictionary = match_.members[id]
			lines.append("%2d  /  %-2d     %s%s" % [m.kills, m.deaths, m.name, "" if id > 0 else "  (bot)"])
		_rows[team].text = "\n".join(lines)
	var best := {}
	for m: Dictionary in match_.members.values():
		if best.is_empty() or m.kills > best.kills or m.kills == best.kills and m.deaths < best.deaths:
			best = m
	_best.text = "" if best.get("kills", 0) == 0 else "Best player: %s, %d %s" % [best.name, best.kills, "kill" if best.kills == 1 else "kills"]
