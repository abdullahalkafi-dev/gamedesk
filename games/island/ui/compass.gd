extends Control
## Shows headings and nearby directions in a narrow strip.

const REFRESH := 0.1
const HALF_VIEW := 62.0
const EDGE := 10.0
const TEXT := 22
const SPACE := 14.0                     # pixels kept between two names
const CARDINALS: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

var social: IslandSocial
var hints: FirstHints
var _wait := 0.0
var _yaw := INF


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_wait = 0.0
		return
	_wait -= delta
	var yaw := Player.mine.yaw if Player.mine else INF
	if _wait <= 0.0 or yaw != _yaw:
		_wait = REFRESH
		_yaw = yaw
		queue_redraw()


func _draw() -> void:
	var player := Player.mine
	if not player:
		return
	var heading := -rad_to_deg(player.yaw)
	var font := get_theme_default_font()
	var centre := size.x / 2.0
	for i: int in range(0, 360, 5):
		var offset := wrapf(i - heading, -180, 180)
		if absf(offset) > HALF_VIEW:
			continue
		var x := centre + offset / HALF_VIEW * centre
		var tick := 12.0 if i % 15 == 0 else 6.0
		draw_line(Vector2(x, 32), Vector2(x, 32 + tick), IslandUI.MUTED, 2.0)
		if i % 45 == 0:
			draw_string(font, Vector2(x - 30, 27), CARDINALS[int(i / 45.0)], HORIZONTAL_ALIGNMENT_CENTER, 60, 26, IslandUI.CREAM)
	var taken: Array[Vector2] = []       # where a name already stands: from x to y
	if hints and not hints.guide.is_empty():
		_guide(player, hints.guide, taken)
	if social:
		for peer: int in social.markers:
			_marker(social.markers[peer], "Pin" if peer == Net.my_id() else str(Net.people.get(peer, {}).get("name", "Friend")) + "'s pin", player, IslandUI.PINK, taken)
	for peer: int in Player.all:
		var friend: Player = Player.all[peer]
		if friend != player and Activity.knows_place(peer):
			_marker(Vector2(friend.global_position.x, friend.global_position.z), Net.people.get(peer, {}).get("name", "Friend"), player, IslandUI.TEAL, taken)
	for id: String in Places.layout.zones:
		var at := Places.position_of(id)
		_marker(Vector2(at.x, at.z), IslandMapCanvas.PLACE_NAMES.get(id, id.capitalize()), player, Color.WHITE, taken)
	draw_colored_polygon(PackedVector2Array([Vector2(centre - 6, 0), Vector2(centre + 6, 0), Vector2(centre, 10)]), IslandUI.PINK)


func _marker(at: Vector2, label: String, player: Player, tint: Color, taken: Array[Vector2]) -> void:
	var relative := at - Vector2(player.global_position.x, player.global_position.z)
	if relative.length() < 2.0:
		return
	var offset := _offset(relative, player)
	if absf(offset) > HALF_VIEW:
		return
	var x := size.x / 2.0 * (1.0 + offset / HALF_VIEW)
	draw_circle(Vector2(x, 52), 4.0, tint)
	_name(x, label.left(20), tint, taken)


## Writes a name under its mark, unless another one stands there.
func _name(x: float, text: String, tint: Color, taken: Array[Vector2]) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT).x
	var left := clampf(x - width / 2.0, EDGE, size.x - width - EDGE)
	for used: Vector2 in taken:
		if left < used.y + SPACE and left + width > used.x - SPACE:
			return
	taken.append(Vector2(left, left + width))
	draw_string(font, Vector2(left, 77), text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT, tint)


## Degrees to the right of where the player looks.
func _offset(relative: Vector2, player: Player) -> float:
	return wrapf(rad_to_deg(atan2(relative.x, -relative.y)) + rad_to_deg(player.yaw), -180, 180)


## Where a tip points: a gold diamond that waits at the edge of the strip while it is behind the player.
func _guide(player: Player, guide: Dictionary, taken: Array[Vector2]) -> void:
	var relative: Vector2 = guide.at - Vector2(player.global_position.x, player.global_position.z)
	var offset := _offset(relative, player)
	var x := clampf(size.x / 2.0 * (1.0 + offset / HALF_VIEW), EDGE, size.x - EDGE)
	draw_colored_polygon(PackedVector2Array([Vector2(x, 43), Vector2(x + 9, 52), Vector2(x, 61), Vector2(x - 9, 52)]), IslandUI.GOLD)
	var text := "%s%s  %d m%s" % ["‹ " if offset < -HALF_VIEW else "", guide.label, roundi(relative.length()), " ›" if offset > HALF_VIEW else ""]
	_name(x, text, IslandUI.GOLD, taken)
