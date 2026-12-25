class_name HuntHud
extends CanvasLayer
## The vote, the clock and the hints of an Island Hunt, and its results.

var hunt: IslandHunt
var _vote: PanelContainer
var _vote_text: Label
var _clock: Label
var _big: Label
var _hint: Label
var _table: PanelContainer
var _rows: Label
var _tint: ColorRect


func _ready() -> void:
	layer = 11
	var root := Control.new()
	root.theme = IslandUI.THEME
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	IslandUI.fill(root)
	_tint = ColorRect.new()
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_tint)
	IslandUI.fill(_tint)
	_clock = IslandUI.headline(root, 34, 124)
	_big = IslandUI.headline(root, 50, 250)
	_hint = IslandUI.headline(root, 28, 320)
	_vote = _panel(root, Control.PRESET_CENTER_TOP, Vector2(640, 0))
	_vote.position.y = 128
	_vote_text = IslandUI.label(IslandUI.padded(_vote, 22), "", 25)
	_vote_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_table = _panel(root, Control.PRESET_CENTER, Vector2(820, 380))
	_table.offset_top = -130.0
	var box := IslandUI.padded(_table, 30)
	IslandUI.label(box, "Island Hunt", 34, IslandUI.PINK)
	_rows = IslandUI.label(box, "", 24)
	hunt.members_changed.connect(_update_table)
	hunt.phase_changed.connect(func(_phase: StringName) -> void: _update_table())


func _panel(root: Control, preset: Control.LayoutPreset, least: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(preset)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if preset == Control.PRESET_CENTER:
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = least
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	return panel


func _process(_delta: float) -> void:
	var mine := Player.mine
	visible = mine != null and not Hud.covered()
	if mine == null:
		return
	_vote.visible = not hunt.vote.is_empty() and Activity.of(mine.peer) == null
	if _vote.visible:
		var v := hunt.vote
		_vote_text.text = "%s wants an Island Hunt\n%s  Yes      %s  No\n%d of %d needed      %d s" % [v.by, Settings.key_name("vote_yes"), Settings.key_name("vote_no"), v.yes.size(), v.need, ceili(v.left)]
	var inside := hunt.members.has(mine.peer) and hunt.phase != &"open"
	_clock.visible = inside
	_big.visible = inside
	_hint.visible = inside
	_table.visible = inside and (hunt.phase == &"results" or Controls.active() and Input.is_action_pressed("scores"))
	_tint.visible = inside
	if not inside:
		return
	var me: Dictionary = hunt.members[mine.peer]
	var outside := mine.global_position.distance_to(Vector3(hunt.centre.x, mine.global_position.y, hunt.centre.y)) > hunt.radius()
	_tint.color = Color(0.45, 0.65, 0.75, 0.10) if mine.ghost else Color(0.6, 0.1, 0.15, 0.16) if outside and hunt.phase == &"running" else Color(0, 0, 0, 0)
	var clock := "%d:%02d      %d alive" % [int(hunt.left) / 60, int(hunt.left) % 60, hunt.alive().size()]
	var big := ""
	var hint := ""
	var top := 250.0
	match hunt.phase:
		&"countdown":
			big = "Hide!  %d" % ceili(hunt.left)
			hint = "Then all guns work. Better guns lie in gold rings on the roads."
		&"running":
			if me.state == &"down":
				big = "You are leaving your body"
			elif me.state == &"ghost":
				hint = _ghost_hint(me, mine)
			elif outside:
				big = "Get out of the mist"
				hint = "The safe circle is on the map (%s)" % Settings.key_name("map")
		&"results":
			clock = ""
			top = 170.0
			var last: Array = hunt.alive()
			big = "%s wins!" % hunt.members[last[0]].name if last.size() == 1 else "The hunt is over"
	_clock.text = clock
	_big.text = big
	_hint.text = hint
	_big.offset_top = top


func _ghost_hint(me: Dictionary, mine: Player) -> String:
	var text := "Look at a hider and click to show everybody"
	if not hunt.can_return(mine.peer):
		return text + "\nNo more ways back: stay a ghost until the end"
	if me.wait > 0.0:
		return text + "\nYou can come back to life in %d s" % ceili(me.wait)
	if hunt.near_light(mine.global_position):
		return "%s   Come back to life" % Settings.key_name("use")
	return text + "\nFly to a column of light (yellow on the map) to come back to life"


func _update_table() -> void:
	var ids := hunt.members.keys()
	var last: Array = hunt.alive()
	ids.sort_custom(func(a: int, b: int) -> bool:
		if hunt.phase == &"results" and last.size() == 1 and (a in last) != (b in last):
			return a in last
		return hunt.points(a) > hunt.points(b))
	var lines := PackedStringArray()
	for i in ids.size():
		var m: Dictionary = hunt.members[ids[i]]
		lines.append("%d.   %s      %d points      %d caught, %d found%s" % [i + 1, m.name, hunt.points(ids[i]), m.kills, m.spots, "      last one alive" if last == [ids[i]] and hunt.phase == &"results" else ""])
	_rows.text = "\n".join(lines)
