class_name IslandMapCanvas
extends Control
## Draws the terrain and live map symbols in island coordinates.

signal marker_placed(at: Vector2)

const REFRESH := 0.1
const SIDE := 512
const FOG_SIDE := 128
const FOG_EDGE := 40.0
const FOG := Color(0.33, 0.35, 0.37, 0.82)
const LAND := Color("bfc3a0")
const FOREST := Color("829e83")
const FIELD := Color("d9ca91")
const WATER := Color("7caca9")
const INK := Color("414c48")
## Where things with friends start; these show on the map from the first day.
const ACTIVITY_PLACES := {"bazaar": "Notice board", "port": "Port arena", "camp": "Camp raid", "school": "Horror night", "mansion": "Horror night", "lighthouse": "Relics"}
const PLACE_NAMES := {
	"bazaar": "Bazaar", "japan": "Japanese village", "shrine": "Shrine", "bangla": "Bangladeshi village",
	"paddy": "Rice fields", "port": "River port", "mansion": "Mansion", "school": "Old school",
	"camp": "Army camp", "home": "Shared house", "lighthouse": "Lighthouse", "onsen": "Hot spring", "pagoda": "Pagoda",
}

static var _picture: ImageTexture
static var _roads: Array = []
static var _cached_circles: Array = []
static var _cached_fog: ImageTexture

var social: IslandSocial
var zoom := 1.0
var pan := Vector2.ZERO
var _dragging := false
var _fog: ImageTexture
var _wait := 0.0


func _ready() -> void:
	clip_contents = true
	prepare()
	if Exploration.current:
		Exploration.current.changed.connect(_make_fog)
		_make_fog()


## Covers what no lookout has shown yet.
func _make_fog() -> void:
	var circles := Exploration.current.known_circles()
	if _cached_fog and circles == _cached_circles:
		_fog = _cached_fog
		return
	var image := Image.create_empty(FOG_SIDE, FOG_SIDE, false, Image.FORMAT_RGBA8)
	for y: int in FOG_SIDE:
		for x: int in FOG_SIDE:
			var at := (Vector2(x + 0.5, y + 0.5) / FOG_SIDE - Vector2.ONE * 0.5) * Terrain.SIZE
			var hidden := 1.0
			for circle: Array in circles:
				hidden = minf(hidden, smoothstep(circle[1] - FOG_EDGE, circle[1] + FOG_EDGE, at.distance_to(circle[0])))
			image.set_pixel(x, y, Color(FOG, hidden * FOG.a))
	_cached_circles = circles
	_cached_fog = ImageTexture.create_from_image(image)
	_fog = _cached_fog
	queue_redraw()


func _known(at: Vector2) -> bool:
	return Exploration.current == null or Exploration.current.known_circles().any(func(c: Array) -> bool: return at.distance_to(c[0]) < c[1])


static func prepare() -> void:
	if _picture:
		return
	_roads = JSON.parse_string(FileAccess.get_file_as_string(Terrain.FOLDER + "roads.json")).roads
	var heights := FileAccess.get_file_as_bytes(Terrain.FOLDER + "height.r32").to_float32_array()
	var mask := (load(Terrain.FOLDER + "mask.png") as Texture2D).get_image()
	var shape := (load(Terrain.FOLDER + "shape.png") as Texture2D).get_image()
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8)
	for y: int in SIDE:
		for x: int in SIDE:
			var sx := x * 2
			var sy := y * 2
			var h := heights[sx + sy * Terrain.COUNT]
			var m := mask.get_pixel(sx, sy)
			var normal := shape.get_pixel(sx, sy)
			var tone := LAND.lerp(FOREST, m.b).lerp(FIELD, m.g)
			var light := 1.0 + (normal.r + normal.g - 1.0) * 0.50
			if h <= Water.LEVEL:
				tone = WATER.lerp(Color("648f98"), clampf(-h / 18.0, 0.0, 1.0))
			else:
				tone = (tone * light).lerp(Color("e2d6b2"), clampf(h / 150.0, 0.0, 0.55))
				if fposmod(h, 12.0) < 0.8 and h > 5.0:
					tone = tone.lerp(INK, 0.13)
			image.set_pixel(x, y, tone)
	_picture = ImageTexture.create_from_image(image)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_wait = 0.0
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = REFRESH
		queue_redraw()


func _map_rect() -> Rect2:
	var length := minf(size.x, size.y) * zoom
	return Rect2((size - Vector2.ONE * length) / 2 + pan, Vector2.ONE * length)


func _point(at: Vector2) -> Vector2:
	var rect := _map_rect()
	return rect.position + (at / Terrain.SIZE + Vector2.ONE * 0.5) * rect.size


func _world(at: Vector2) -> Vector2:
	var rect := _map_rect()
	return ((at - rect.position) / rect.size - Vector2.ONE * 0.5) * Terrain.SIZE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			var at := _world(event.position)
			if _map_rect().has_point(event.position):
				marker_placed.emit(at)
				queue_redraw()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var before := _world(event.position)
			zoom = clampf(zoom * (1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2), 1.0, 4.0)
			pan += event.position - _point(before)
			_limit_pan()
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		pan += event.relative
		_limit_pan()
		accept_event()


func _limit_pan() -> void:
	var range_ := size * (zoom - 1.0) * 0.5
	pan = pan.clamp(-range_, range_)
	queue_redraw()


func _draw() -> void:
	if not _picture:
		return
	draw_rect(Rect2(Vector2.ZERO, size), WATER)
	draw_texture_rect(_picture, _map_rect(), false)
	for road: Dictionary in _roads:
		var points := PackedVector2Array()
		for p: Array in road.points:
			points.append(_point(Vector2(p[0], p[2])))
		var width := 3.0 if road.kind == "asphalt" else 1.5
		draw_polyline(points, Color("746b57"), width + 2.0, true)
		draw_polyline(points, Color("e7dbb6"), width, true)
	if _fog:
		draw_texture_rect(_fog, _map_rect(), false)
	_draw_finds()
	for id: String in Places.layout.zones:
		var place := Places.position_of(id)
		if not _known(Vector2(place.x, place.z)) and not ACTIVITY_PLACES.has(id):
			continue
		var at := _point(Vector2(place.x, place.z))
		draw_circle(at, 4.0, INK)
		var title: String = PLACE_NAMES.get(id, id.capitalize())
		if ACTIVITY_PLACES.has(id):
			draw_arc(at, 9.0, 0, TAU, 24, IslandUI.GOLD, 3.0, true)
			_tag(at + Vector2(0, -16), title, IslandUI.CREAM)
			_tag(at + Vector2(0, 46 if id == "bazaar" else 30), ACTIVITY_PLACES[id], IslandUI.GOLD)
		else:
			_caption(at + Vector2(0, -11), title, INK, 17)
	_draw_hunt()
	_draw_helicopters()
	_draw_cars()
	for peer: int in Player.all:
		var player: Player = Player.all[peer]
		if not Activity.knows_place(peer):
			continue
		var at := _point(Vector2(player.global_position.x, player.global_position.z))
		var angle := -player.yaw
		var arrow := PackedVector2Array([Vector2(0, -14), Vector2(9, 8), Vector2(0, 4), Vector2(-9, 8)])
		for i: int in arrow.size():
			arrow[i] = at + arrow[i].rotated(angle)
		var tint := IslandUI.PINK if player == Player.mine else IslandUI.TEAL
		draw_colored_polygon(arrow, tint)
		_caption(at + Vector2(0, 28), Net.people.get(peer, {}).get("name", ""), INK, 18)
	if social:
		for peer: int in social.markers:
			var at := _point(social.markers[peer])
			draw_circle(at, 9.0, INK)
			draw_circle(at, 6.0, IslandUI.PINK if peer == Net.my_id() else IslandUI.TEAL)


func _draw_finds() -> void:
	if Exploration.current == null:
		return
	for id: String in Exploration.current.found:
		var spot: Vector3 = ExplorationSpots.SPOTS[id].at
		var at := _point(Vector2(spot.x, spot.z))
		var diamond := PackedVector2Array([at + Vector2(0, -7), at + Vector2(6, 0), at + Vector2(0, 7), at + Vector2(-6, 0)])
		draw_colored_polygon(diamond, Color("f2c14e"))
		draw_polyline(diamond + PackedVector2Array([diamond[0]]), INK, 1.5, true)


## Every car that stands free, as a small car seen from above.
func _draw_cars() -> void:
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		var car := node as Car
		if not car or not car.empty() or not _known(Vector2(car.global_position.x, car.global_position.z)):
			continue
		var at := _point(Vector2(car.global_position.x, car.global_position.z))
		draw_rect(Rect2(at - Vector2(4, 6), Vector2(8, 12)), INK)
		draw_rect(Rect2(at - Vector2(2.5, 4.5), Vector2(5, 9)), Car.PAINTS[car.paint_index].linear_to_srgb().lightened(0.15))


## Landing pads as a ringed H, and where each helicopter is.
func _draw_helicopters() -> void:
	for pad: Node3D in get_tree().get_nodes_in_group("helipads"):
		var at := _point(Vector2(pad.global_position.x, pad.global_position.z))
		if _known(Vector2(pad.global_position.x, pad.global_position.z)):
			draw_arc(at, 8.0, 0, TAU, 24, INK, 2.0, true)
	for craft: Node3D in get_tree().get_nodes_in_group("helicopters"):
		var at := _point(Vector2(craft.global_position.x, craft.global_position.z))
		if not _known(Vector2(craft.global_position.x, craft.global_position.z)):
			continue
		var nose := Vector2(craft.global_basis.z.x, craft.global_basis.z.z).normalized()
		draw_line(at - nose * 11.0, at + nose * 5.0, INK, 3.0, true)
		draw_line(at - Vector2(7, 7), at + Vector2(7, 7), INK, 1.5, true)
		draw_line(at - Vector2(7, -7), at + Vector2(7, -7), INK, 1.5, true)


## The safe circle, the rough places the drum gave away, spotted hiders, and the lights that bring ghosts back.
func _draw_hunt() -> void:
	var hunt := IslandHunt.current
	if hunt == null or hunt.phase not in [&"countdown", &"running"]:
		return
	var metre := _map_rect().size.x / Terrain.SIZE
	draw_arc(_point(hunt.centre), hunt.radius() * metre, 0, TAU, 96, Color("d3475a"), 3.0, true)
	draw_arc(_point(hunt.centre), IslandHunt.LAST_RADIUS * metre, 0, TAU, 48, Color("f4f0df"), 2.0, true)
	for clue: Dictionary in hunt.clues:
		draw_circle(_point(clue.at), clue.size * metre, Color(0.83, 0.28, 0.35, 0.35))
	if Player.mine and Player.mine.ghost:
		for light in hunt.lights():
			draw_circle(_point(light), 7.0, Color("fff3b0"))


## A dark plate with light words, readable also over the fog.
func _tag(at: Vector2, text: String, tint: Color) -> void:
	var font := get_theme_default_font()
	var span := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	draw_rect(Rect2(at - Vector2(span / 2 + 7, 18), Vector2(span + 14, 25)), Color(INK, 0.88))
	draw_string(font, at - Vector2(span / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, tint)


func _caption(at: Vector2, text: String, color: Color, points: int) -> void:
	var font := get_theme_default_font()
	var span := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var start := at - Vector2(span / 2, 0)
	draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 4, Color("dfddc1"))
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)
