extends CanvasLayer
## What a raider or a guard sees: the clock, the alarm, the goals, what is carried, jobs in progress,
## marks towards the goals, and rings that show which guard is growing suspicious.

const RING := 92.0                   # pixels from the middle of the screen: small enough to stay clear of the "F" prompt
const CRACKLE_TIME := 6.0
const FADE_TIME := 1.8               # the last seconds of the way out go dark

var raid: CampRaid

var _root: Control
var _draw_layer: Control
var _top: Label
var _banner: Label
var _big: Label
var _goals: Label
var _goal_box: PanelContainer
var _carry: Label
var _job: Label
var _bar: ProgressBar
var _job_box: VBoxContainer
var _crackle_at := Vector3.ZERO
var _crackle_left := 0.0
var _clock := 0.0
var _count := 0
var _mood := &""
var _dark: ColorRect
var _sheet: VBoxContainer           # the result of the round
var _outcome: Label
var _reason: Label
var _numbers: Label


func _ready() -> void:
	layer = 11
	_root = Control.new()
	_root.theme = IslandUI.THEME
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	IslandUI.fill(_root)
	_draw_layer = Control.new()
	_draw_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_layer.draw.connect(_draw_marks)
	_root.add_child(_draw_layer)
	IslandUI.fill(_draw_layer)
	_top = IslandUI.headline(_root, 26, 122)
	_banner = IslandUI.headline(_root, 40, 158)
	_banner.add_theme_constant_override("outline_size", 14)
	_banner.add_theme_color_override("font_outline_color", Color(0.12, 0.0, 0.0, 0.9))
	_big = IslandUI.headline(_root, 44, 290)
	_goal_box = PanelContainer.new()
	_goal_box.position = Vector2(28, 210)
	_goal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_box.theme_type_variation = &"HudPlate"
	_root.add_child(_goal_box)
	_goals = IslandUI.label(IslandUI.padded(_goal_box, 6), "", 24)
	_carry = IslandUI.headline(_root, 28, 0)
	_carry.anchor_top = 1.0
	_carry.anchor_bottom = 1.0
	_carry.offset_top = -150.0
	_job_box = VBoxContainer.new()
	_job_box.set_anchors_preset(Control.PRESET_CENTER)
	_job_box.offset_left = -170.0
	_job_box.offset_right = 170.0
	_job_box.offset_top = 90.0
	_root.add_child(_job_box)
	_job = IslandUI.headline(_job_box, 26, 0)
	_job.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(340, 14)
	_job_box.add_child(_bar)
	_dark = ColorRect.new()
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dark)
	IslandUI.fill(_dark)
	_sheet = VBoxContainer.new()
	_sheet.add_theme_constant_override("separation", 18)
	_sheet.alignment = BoxContainer.ALIGNMENT_CENTER
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_sheet)
	IslandUI.fill(_sheet)
	_outcome = IslandUI.label(_sheet, "", 62)
	_reason = IslandUI.label(_sheet, "", 30)
	_numbers = IslandUI.label(_sheet, "", 26, IslandUI.CREAM)
	for line: Label in [_outcome, _reason, _numbers]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_constant_override("outline_size", 10)
		line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))


## Dark while driving out, and the result of the round on top of it.
func _update_result(side: int) -> void:
	var state := raid.state
	var over := raid.phase == &"results"
	var leaving: float = state.leaving
	_dark.color = Color(0, 0, 0, 0.62 if over else clampf(1.0 - leaving / FADE_TIME, 0.0, 1.0) if raid.running() and leaving >= 0.0 else 0.0)
	_sheet.visible = over
	if not over:
		return
	var won: bool = state.winner == side
	if state.mode == &"mission":
		_outcome.text = "MISSION COMPLETE" if won else "MISSION FAILED"
	else:
		_outcome.text = "ROUND WON" if won else "ROUND LOST"
	_outcome.modulate = Color(0.55, 1.0, 0.6) if won else Color(1.0, 0.45, 0.35)
	_reason.text = state.result
	var seconds := int(state.time)
	var lines := PackedStringArray(["Time %d:%02d      Alarms %d" % [seconds / 60, seconds % 60, state.alarms], ""])
	for id: int in raid.members:
		if id > 0:
			lines.append("%s      %d taken out      %d times down" % [raid.name_of(id), raid.members[id].kills, raid.members[id].deaths])
	_numbers.text = "\n".join(lines)


func crackle(at: Vector3) -> void:
	_crackle_at = at
	_crackle_left = CRACKLE_TIME


func _process(delta: float) -> void:
	_clock += delta
	_crackle_left -= delta
	var side := raid.my_side()
	_root.visible = side >= 0 and raid.phase != &"open" and Player.mine != null
	_sounds(side)
	if not _root.visible:
		return
	var state := raid.state
	var seconds := int(ceilf(state.left))
	_update_result(side)
	_top.visible = raid.phase != &"results"
	_banner.visible = _top.visible
	_top.text = "%s   %d:%02d" % [CampRaid.SIDES[side], seconds / 60, seconds % 60]
	if state.mode == &"secrets":
		_top.text += "   Round %d of 2   Team A %d : %d Team B" % [state.round, state.totals[0], state.totals[1]]
	_banner.text = "Leaving in %d" % ceili(state.leaving) if state.leaving >= 0.0 else "ALARM" if state.alarm else "Charge: %d s" % ceili(state.charge) if state.charge > 0.0 else ""
	_banner.modulate = Color(1.0, 0.3, 0.22).lerp(Color(1.0, 0.75, 0.4), 0.5 + 0.5 * sin(_clock * 6.0)) if state.alarm else Color(1.0, 0.8, 0.3)
	_update_big()
	_goal_box.visible = raid.phase != &"results"
	_goals.text = _goal_text(side)
	_carry.text = _carried() if raid.running() else ""
	var progress: float = raid.personal.progress
	_job_box.visible = progress >= 0.0 and raid.running()
	_job.text = raid.personal.job
	_bar.value = progress
	_draw_layer.queue_redraw()


## The music fits what happens, and the last seconds before the start are counted.
func _sounds(side: int) -> void:
	var state := raid.state
	var mood := &""
	if side >= 0 and raid.running():
		mood = &"fight" if state.alarm or state.moods.values().has(Guard.Mood.FIGHTING) else &"stealth"
	if mood != _mood:
		_mood = mood
		Music.mood(mood)
	var count := ceili(state.left) if side >= 0 and raid.phase == &"countdown" and state.left <= 3.0 else 0
	if count != _count and count > 0:
		raid.props.sound_here("count")
	_count = count


func _update_big() -> void:
	var state := raid.state
	match raid.phase:
		&"countdown":
			_big.text = "%s in %d" % ["Round 2, sides changed," if state.round == 2 else "The raid starts", ceili(state.left)]
		&"results":
			_big.text = ""
		_:
			_big.text = ""
			if Player.mine.health <= 0:
				_big.text = "You are down. A friend can help you up." if state.mode == &"mission" else "Back in a moment"


func _goal_text(side: int) -> String:
	var state := raid.state
	var lines := PackedStringArray()
	if state.mode == &"mission":
		var goals := CampRaid.Mission.GOALS
		for i in goals.size():
			lines.append("%s  %s" % ["✔" if i < state.step else "▶" if i == state.step else "•", goals[i]])
		if state.waiting:
			lines.append("Wait until your friends are aboard")
		elif state.step >= 2 and not state.items.is_empty() and state.items[0].carrier == 0:
			lines.append("The files lie on the ground: pick them up")
		lines.append("")
		lines.append("Guards: %d" % raid.bots().filter(func(b: Bot) -> bool: return b.health > 0).size())
	elif side == CampRaid.RAIDERS:
		lines.append("Secrets out: %d of %d" % [state.out, CampRaid.Secrets.NEEDED])
		lines.append("Take them to the boat or the truck")
	else:
		lines.append("Secrets out: %d of %d" % [state.out, CampRaid.Secrets.NEEDED])
		lines.append("Keep moving and stop the raiders")
		for part: Array in [["power", "Generator"], ["radar", "Radar"], ["cameras", "Cameras"]]:
			var good: bool = state[part[0]] and (part[0] != "cameras" or state.power)
			lines.append("%s: %s" % [part[1], "working" if good else "off"])
	if state.mode == &"mission" and not state.power:
		lines.append("The power is off")
	if side == CampRaid.RAIDERS:
		lines.append("%s  Noise maker (%d)" % [Settings.key_name("noise"), raid.personal.noise])
		if Net.my_id() in state.disguised:
			lines.append("In a guard uniform: do not come close")
	return "\n".join(lines)


func _carried() -> String:
	for item: Dictionary in raid.state.items:
		if item.carrier == Net.my_id():
			return "You carry the files" if raid.state.mode == &"mission" else "You carry a secret"
	return ""


## Where the current goal is, for a raider: [[place, label]].
func _targets() -> Array:
	var state := raid.state
	if not raid.running() or raid.my_side() != CampRaid.RAIDERS:
		return []
	var found := []
	var carrying := _carried() != ""
	var exits := raid.camp.exits()
	var way_out := [[exits[0].global_position, "Boat"], [exits[1].global_position, "Truck"]]
	if state.mode == &"mission":
		way_out = raid.ways_out().map(func(v: Node3D) -> Array: return [v.global_position + Vector3.UP * 2.5, "Truck" if v.name == &"CampTruck" else "Boat"])
	var jobs := raid.camp.jobs()
	if state.mode == &"mission":
		match state.step:
			0:
				found.append([jobs[2].global_position, "Alarm"])
			1:
				found.append([state.items[0].at, "Files"] if not state.items.is_empty() else [])
			2:
				found.append([jobs[1].global_position, "Radar"])
			3:
				found = way_out
		if state.step >= 2 and not state.items.is_empty() and state.items[0].carrier == 0:
			found.append([state.items[0].at, "Files"])
	else:
		if carrying:
			return way_out
		for item: Dictionary in state.items:
			if not item.out and item.carrier == 0:
				found.append([item.at, "Secret"])
	return found.filter(func(target: Array) -> bool: return not target.is_empty())


func _draw_marks() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var view := _draw_layer.size
	var font := _root.get_theme_default_font()
	for target: Array in _targets():
		_mark(camera, view, font, target[0], target[1], Color(1.0, 0.86, 0.36))
	if _crackle_left > 0.0:
		_mark(camera, view, font, _crackle_at, "Crackle", Color(1.0, 0.75, 0.25, 0.6 + 0.4 * sin(_clock * 9.0)))
	for at: Vector3 in raid.personal.marked:
		_mark(camera, view, font, at + Vector3.UP * 2.0, "Seen", Color(1.0, 0.3, 0.25))
	if raid.running():
		for seen: Array in raid.personal.sense:
			_ring(camera, view, seen[0], seen[1])


func _mark(camera: Camera3D, view: Vector2, font: Font, at: Vector3, text: String, color: Color) -> void:
	var local := camera.global_transform.affine_inverse() * at
	var on_screen := camera.unproject_position(at) * view / Vector2(get_viewport().get_visible_rect().size)
	if local.z > 0.0 or not Rect2(Vector2(40, 40), view - Vector2(80, 80)).has_point(on_screen):
		var way := Vector2(local.x, -local.y).normalized() if Vector2(local.x, local.y).length() > 0.01 else Vector2.DOWN
		on_screen = view / 2.0 + way * (view.y * 0.42)
	var diamond := PackedVector2Array([Vector2(0, -12), Vector2(10, 0), Vector2(0, 12), Vector2(-10, 0)])
	for i in diamond.size():
		diamond[i] += on_screen
	_draw_layer.draw_colored_polygon(diamond, color)
	_draw_layer.draw_polyline(diamond + PackedVector2Array([diamond[0]]), Color(0, 0, 0, 0.7), 2.0, true)
	var label := "%s  %d m" % [text, camera.global_position.distance_to(at)]
	_draw_layer.draw_string_outline(font, on_screen + Vector2(-90, 34), label, HORIZONTAL_ALIGNMENT_CENTER, 180, 24, 10, Color(0, 0, 0, 0.85))
	_draw_layer.draw_string(font, on_screen + Vector2(-90, 34), label, HORIZONTAL_ALIGNMENT_CENTER, 180, 24, color)


## A piece of a circle towards the guard: it grows and turns from yellow to red as the guard grows sure.
func _ring(camera: Camera3D, view: Vector2, from: Vector3, sure: float) -> void:
	var local := camera.global_transform.affine_inverse() * from
	var angle := atan2(local.z, local.x)
	var half := lerpf(0.08, 0.42, sure)
	var color := Color(1.0, 0.9, 0.25).lerp(Color(1.0, 0.16, 0.1), smoothstep(0.3, 1.0, sure))
	_draw_layer.draw_arc(view / 2.0, RING, angle - 0.46, angle + 0.46, 24, Color(0, 0, 0, 0.35), 9.0, true)
	_draw_layer.draw_arc(view / 2.0, RING, angle - half, angle + half, 24, color, 6.0 if sure < 1.0 else 11.0, true)
	var font := _root.get_theme_default_font()
	var at := view / 2.0 + Vector2.from_angle(angle) * (RING + 20.0)
	var text := "!" if sure >= 1.0 else "?" if sure >= 0.3 else ""
	_draw_layer.draw_string_outline(font, at + Vector2(-20, 9), text, HORIZONTAL_ALIGNMENT_CENTER, 40, 26, 8, Color(0, 0, 0, 0.7))
	_draw_layer.draw_string(font, at + Vector2(-20, 9), text, HORIZONTAL_ALIGNMENT_CENTER, 40, 26, color)
