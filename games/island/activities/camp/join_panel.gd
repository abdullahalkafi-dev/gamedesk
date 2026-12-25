extends "res://activities/camp/camp_screen.gd"
## The board at the camp gate: choose the mode, the side and the difficulty, then join, start or leave.

const MODES := {&"mission": "Friends against guards", &"secrets": "Raiders against guards"}
const ABOUT := {
	&"mission": "Switch off the alarm, steal the files, blow up the radar and get away. The guards are computer players.",
	&"secrets": "2 against 2 up to 4 against 4. Raiders bring 3 of 5 secrets out. Two rounds: you change sides for the second.",
}

var mode := &"mission"
var side := 0
var level := "Normal"


func build() -> void:
	var box := IslandUI.sheet(_root, 860, 640)
	IslandUI.title(box, "Camp raid", "A hidden army camp. No health comes back by itself: find medkits.")
	var inside := raid.members.has(Net.my_id())
	if raid.phase != &"open":
		mode = raid.state.mode
		level = raid.state.level
	if inside:
		IslandUI.label(box, "You are in: %s, %s, %s" % [MODES[mode], CampRaid.SIDES[raid.my_side()], level], 24)
		IslandUI.spacer(box)
		if raid.phase == &"countdown":
			IslandUI.button(box, "Start now", func() -> void:
				raid.ask_start()
				close(), true)
		IslandUI.button(box, "Leave the raid", func() -> void:
			raid.ask_quit()
			close())
		IslandUI.button(box, "Close", close)
		return
	var free := raid.phase == &"open"
	_choice(box, "Mode", MODES.keys(), MODES.values(), mode, free, func(value: StringName) -> void: mode = value)
	var about := IslandUI.label(box, ABOUT[mode], 19, IslandUI.MUTED)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.y = 56
	_choice(box, "Side", [0, 1], CampRaid.SIDES, side, true, func(value: int) -> void: side = value)
	_choice(box, "Difficulty", Bot.LEVELS.keys(), Bot.LEVELS.keys(), level, free, func(value: String) -> void: level = value)
	IslandUI.spacer(box)
	IslandUI.button(box, "Join", func() -> void:
		raid.ask_raid(mode, level, side)
		close(), true)
	IslandUI.button(box, "Close", close)


## A row of buttons of which one is down.
func _choice(box: VBoxContainer, label: String, values: Array, texts: Array, current: Variant, free: bool, pick: Callable) -> void:
	var row := IslandUI.row(box)
	var name_ := IslandUI.label(row, label, 23, IslandUI.TEAL)
	name_.custom_minimum_size.x = 150
	var group := ButtonGroup.new()
	for i in values.size():
		var value: Variant = values[i]
		var button := IslandUI.button(row, texts[i], func() -> void:
			pick.call(value)
			_redraw())
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = value == current
		button.disabled = not free
		if button.button_pressed:
			button.theme_type_variation = &"PrimaryButton"


func _redraw() -> void:
	# guards are computer players in the mission
	if mode == &"mission":
		side = 0
	for child: Node in _root.get_children():
		child.queue_free()
	build.call_deferred()
