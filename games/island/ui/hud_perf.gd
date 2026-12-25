class_name HudPerf
extends HudCard
## Frames a second on a solid plate, coloured by how smooth it is, and the ping when friends are on the island.

const EVERY := 0.25
const GOOD := 55                       # frames a second from which it feels smooth
const OK := 35
const GOOD_PING := 90                  # ms
const OK_PING := 180
const GREEN := Color("8fe3a2")
const LOW := Color("ff7a72")

var social: IslandSocial
var _frames: Label
var _ping: Label
var _ping_unit: Label
var _wait := 0.0


func _init() -> void:
	super(Vector2.ZERO, Vector2(24, 24))


func _ready() -> void:
	line.add_theme_constant_override("separation", 6)
	var bold := FontVariation.new()
	bold.base_font = IslandUI.THEME.default_font
	bold.variation_embolden = 0.8
	_frames = IslandUI.label(line, "", 34)
	_frames.add_theme_font_override("font", bold)
	_frames.custom_minimum_size.x = 56       # so that the plate does not move as the number changes
	_frames.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	IslandUI.label(line, "FPS", 20, IslandUI.MUTED).size_flags_vertical = Control.SIZE_SHRINK_END
	_ping = IslandUI.label(line, "", 26)
	_ping.add_theme_font_override("font", bold)
	_ping_unit = IslandUI.label(line, "ms", 20, IslandUI.MUTED)
	_ping_unit.size_flags_vertical = Control.SIZE_SHRINK_END


func _process(delta: float) -> void:
	set_shown(Settings.values.show_fps)
	_wait -= delta
	if not is_visible_in_tree() or _wait > 0.0:
		return
	_wait = EVERY
	var rate := int(Engine.get_frames_per_second())
	_write(_frames, str(rate), GREEN if rate >= GOOD else IslandUI.GOLD if rate >= OK else LOW)
	var ping := _worst_ping()
	_ping.visible = ping >= 0
	_ping_unit.visible = ping >= 0
	if ping >= 0:
		_write(_ping, "   %d" % ping, GREEN if ping <= GOOD_PING else IslandUI.GOLD if ping <= OK_PING else LOW)


## To the host for a friend, to the slowest friend for the host, -1 while alone.
func _worst_ping() -> int:
	if multiplayer.get_peers().is_empty():
		return -1
	if not multiplayer.is_server():
		return social.pings.get(1, -1)
	var worst := -1
	for ms: int in social.pings.values():
		worst = maxi(worst, ms)
	return worst


func _write(label: Label, text: String, tint: Color) -> void:
	if label.text != text:
		label.text = text
		label.add_theme_color_override("font_color", tint)
