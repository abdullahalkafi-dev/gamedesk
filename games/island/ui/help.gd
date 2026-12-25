class_name HelpKeys
extends Control
## The F1 page: every key as it is set now, and how to start things with friends.

signal close_panel

const SHEET := Vector2(1560, 0)
const KEY_WIDTH := 118.0
## Each column: title, then [keys, what they do]. A key is an action name, or words for the mouse.
const COLUMNS := [
	["On foot", [[["forward", "left", "back", "right"], "Walk"], [["sprint"], "Run"], [["jump"], "Jump"], [["crouch"], "Crouch"],
		[["prone"], "Lie down"], [["lean_left", "lean_right"], "Lean"], [["use"], "Use, take, sit, board"], [["view"], "Change the view"]]],
	["Guns", [["Left click", "Shoot"], ["Right click", "Aim"], [["reload"], "Reload"], ["1 - 0, wheel", "Choose a gun"],
		[["sight"], "Change the sight"], [["grenade"], "Hold to throw a grenade"], [["grenade_kind"], "Other grenade"], [["holster"], "Put the gun away"],
		[["skin", "inspect"], "Gun paint, look at it"]]],
	["Friends and island", [[["chat"], "Write"], [["talk"], "Hold to talk"], [["quick_chat"], "Hold to call out"], [["emote"], "Hold for gestures"],
		[["map"], "Map"], [["journal"], "Journal"], [["scores"], "Friends, scores"], [["vote_yes", "vote_no"], "Vote yes, no"], [["menu"], "Menu"], [["help"], "This page"]]],
	["Driving and night", [[["forward", "back"], "Drive, fly faster or slower"], [["left", "right"], "Steer"], [["handbrake"], "Handbrake, fly up"],
		[["crouch"], "Fly down"], [["lean_left", "lean_right"], "Turn a helicopter"], [["next_seat"], "Other seat"], [["horn"], "Horn"], [["sprint"], "Boost a car"],
		[["car"], "Hold: call a car. In one: back on the road. Stuck: get free"],
		[["torch"], "Torch, headlights"], [["noise"], "Noise maker (camp)"]]],
]


func _ready() -> void:
	var box := IslandUI.sheet(self, SHEET.x, SHEET.y)
	IslandUI.title(box, "Keys and help", "Change any key under Settings, Controls")
	var row := IslandUI.row(box)
	row.add_theme_constant_override("separation", 30)
	for column: Array in COLUMNS:
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(list)
		IslandUI.label(list, column[0], 27, IslandUI.PINK).theme_type_variation = &"TitleLabel"
		for line: Array in column[1]:
			var entry := IslandUI.row(list)
			var key := IslandUI.label(entry, keys(line[0]), 22, IslandUI.TEAL)
			key.custom_minimum_size.x = KEY_WIDTH
			IslandUI.note(entry, line[1], IslandUI.CREAM).add_theme_font_size_override("font_size", 21)
	IslandUI.note(box, "Things to do with friends are on the notice board in the bazaar. Start a hunt from the menu; join the others at their gate.", IslandUI.GOLD)
	var back := IslandUI.button(box, "Close", func() -> void: close_panel.emit(), true)
	IslandUI.focus_on(self, back)
	IslandUI.appear(self)


static func keys(of: Variant) -> String:
	if of is String:
		return of
	var names: Array = of.map(func(action: String) -> String:
		var name_ := Settings.key_name(action)
		return "Esc" if name_ == "Escape" else name_)
	return " ".join(names)
