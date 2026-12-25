extends Control
## Opens the interactive island chart and its legend.

signal close_panel

const SHEET := Vector2(1280, 950)
const MAP_SIZE := Vector2(780, 780)

var social: IslandSocial
var canvas: IslandMapCanvas


func _ready() -> void:
	var box := IslandUI.sheet(self, SHEET.x, SHEET.y)
	var header := IslandUI.row(box)
	IslandUI.icon(header, "map", IslandUI.PINK)
	IslandUI.label(header, "Island map", 40, IslandUI.PINK)
	IslandUI.spacer(header)
	var back := IslandUI.button(header, "Close", func() -> void: close_panel.emit())
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	var row := IslandUI.row(box)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var frame := Control.new()
	frame.custom_minimum_size = MAP_SIZE
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(frame)
	canvas = IslandMapCanvas.new()
	canvas.social = social
	frame.add_child(canvas)
	IslandUI.fill(canvas)
	canvas.marker_placed.connect(func(at: Vector2) -> void:
		if social:
			social.place_marker(at))
	var legend := VBoxContainer.new()
	legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(legend)
	var north := IslandUI.row(legend)
	IslandUI.icon(north, "compass", IslandUI.PINK)
	IslandUI.label(north, "North", 26, IslandUI.PINK)
	IslandUI.label(legend, "Explore the island", 26)
	IslandUI.label(legend, "Drag to move\nScroll to zoom\nRight click to place a pin", 21, IslandUI.MUTED)
	IslandUI.button(legend, "Reset view", func() -> void:
		canvas.zoom = 1.0
		canvas.pan = Vector2.ZERO)
	IslandUI.spacer(legend)
	IslandUI.label(legend, "●  Your position", 22, IslandUI.PINK)
	IslandUI.label(legend, "●  Friends", 22, IslandUI.TEAL)
	var pin := IslandUI.row(legend)
	IslandUI.icon(pin, "pin", IslandUI.PINK)
	IslandUI.label(pin, "Shared pin", 22, IslandUI.MUTED)
	IslandUI.label(legend, "◆  Relics found", 22, Color("f2c14e"))
	IslandUI.label(legend, "○  Things to do with friends", 22, IslandUI.GOLD)
	IslandUI.label(legend, "Climb high places to clear the map.", 19, IslandUI.MUTED)
	IslandUI.label(legend, "2 km × 2 km", 20, IslandUI.MUTED)
	IslandUI.appear(self)
