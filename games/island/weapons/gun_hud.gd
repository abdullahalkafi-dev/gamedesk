class_name GunHud
extends CanvasLayer
## Everything on screen for shooting: crosshair, ammo, grenades, hit marks, scope, flash, scores and kills.

const WHITE := Color(1, 1, 1, 0.92)
const SHADE := Color(0, 0, 0, 0.55)
const RED := Color(1.0, 0.22, 0.16)
const ACCENT := Color(1.0, 0.78, 0.3)
const KILL_LINES := 5
const KILL_TIME := 6.0

var gun: Gun
var thrower: GrenadeThrower
var _marker := 0.0
var _marker_color := WHITE
var _marker_big := false
var _hurts: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _flash := 0.0

var _draw: Control
var _white: ColorRect
var _name: Label
var _ammo: Label
var _reserve: Label
var _grenade: Label
var _range: Label
var _results: Label
var _feed: VBoxContainer


func _ready() -> void:
	add_to_group("gun_hud")
	add_to_group("flash_view")
	_draw = _full(Control.new())
	_draw.draw.connect(_paint)
	_name = _label(20, Vector2(-360, -156), Vector2(320, 28), HORIZONTAL_ALIGNMENT_RIGHT)
	_ammo = _label(58, Vector2(-330, -130), Vector2(200, 72), HORIZONTAL_ALIGNMENT_RIGHT)
	_reserve = _label(28, Vector2(-120, -105), Vector2(100, 36), HORIZONTAL_ALIGNMENT_LEFT)
	_grenade = _label(18, Vector2(-360, -56), Vector2(320, 26), HORIZONTAL_ALIGNMENT_RIGHT)
	_range = _label(30, Vector2(-300, 24), Vector2(600, 40), HORIZONTAL_ALIGNMENT_CENTER, Vector2(0.5, 0))
	_results = _label(34, Vector2(-300, -190), Vector2(600, 240), HORIZONTAL_ALIGNMENT_CENTER, Vector2(0.5, 0.5))
	_feed = VBoxContainer.new()
	_feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_feed.position = Vector2(-460, 24)
	_feed.size = Vector2(440, 200)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)
	_white = _full(ColorRect.new()) as ColorRect
	_white.color = Color(1, 1, 1, 0)


func bind(new_gun: Gun, new_thrower: GrenadeThrower = null) -> void:
	gun = new_gun
	thrower = new_thrower
	gun.hit_confirmed.connect(hit_marker)


func hit_marker(part: StringName, killed: bool) -> void:
	_marker = 0.45 if killed else 0.22
	_marker_color = RED if part == &"head" or killed else WHITE
	_marker_big = killed


## `direction` points from the player to where the damage came from, in the world.
func damage_from(direction: Vector3) -> void:
	_hurts.append({"direction": direction.normalized(), "time": 1.4})


## A score that floats up from a place in the world.
func popup(text: String, at: Vector3, strong := false) -> void:
	_popups.append({"text": text, "at": at, "time": 1.1, "color": ACCENT if strong else WHITE})


func kill_feed(killer: String, weapon: String, victim: String, headshot := false) -> void:
	var line := Label.new()
	line.text = "%s  [%s%s]  %s" % [killer, weapon, ", head" if headshot else "", victim]
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style(line, 19)
	if headshot:
		line.add_theme_color_override("font_color", ACCENT)
	_feed.add_child(line)
	if _feed.get_child_count() > KILL_LINES:
		_feed.get_child(0).queue_free()
	line.create_tween().tween_callback(line.queue_free).set_delay(KILL_TIME)


func flash(strength: float) -> void:
	_flash = maxf(_flash, strength * 1.6)


func show_range(seconds_left: float, score: int, combo: int) -> void:
	_range.text = "%02d s     %d points%s" % [ceili(seconds_left), score, "     x%d" % combo if combo > 1 else ""]
	_results.text = ""


func show_results(results: Dictionary) -> void:
	_range.text = ""
	var text := "TIME\n%d points\n%d targets, %d headshots\nbest run: %d" % [results.score, results.knocked, results.headshots, results.best_combo]
	_results.text = text
	get_tree().create_timer(8.0, false).timeout.connect(func() -> void:
		if _results.text == text:
			_results.text = "")


func _process(delta: float) -> void:
	_marker -= delta
	_flash = maxf(_flash - delta * 0.45, 0.0)
	_white.color.a = clampf(_flash, 0.0, 1.0)
	for list: Array[Dictionary] in [_hurts, _popups]:
		for item in list:
			item.time -= delta
	_hurts = _hurts.filter(func(h: Dictionary) -> bool: return h.time > 0.0)
	_popups = _popups.filter(func(p: Dictionary) -> bool: return p.time > 0.0)
	_update_labels()
	_draw.queue_redraw()


func _update_labels() -> void:
	var shown := gun != null and not gun.holstered
	for label: Label in [_name, _ammo, _reserve]:
		label.visible = shown
	if shown:
		_name.text = "%s   %s" % [gun.data.display_name, GunData.SIGHT_NAMES[String(gun.sight)]]
		_ammo.text = str(gun.mag_ammo)
		_ammo.add_theme_color_override("font_color", RED if gun.mag_ammo <= gun.data.magazine / 5 else WHITE)
		_reserve.text = "/ %d" % gun.reserve_ammo
	_grenade.visible = thrower != null
	if thrower:
		_grenade.text = "%s grenade  x%d" % [String(thrower.kind).capitalize(), thrower.counts[thrower.kind]]
		if thrower.fuse_left() >= 0.0:
			_grenade.text = "FUSE %.1f" % thrower.fuse_left()
		elif thrower.holding and thrower.kind in Grenade.COOKABLE:
			_grenade.text += "   fire: pull the pin"


# --- Drawing ---

func _paint() -> void:
	var centre := _draw.size / 2.0
	if gun and gun.scoped():
		_paint_scope(centre)
	elif gun and not gun.holstered and not gun.reloading:
		_paint_crosshair(centre)
	if gun and gun.reloading:
		_draw.draw_arc(centre, 22.0, 0.0, TAU, 40, SHADE, 4.0, true)
		var share := gun.reload_progress()
		_draw.draw_arc(centre, 22.0, -PI / 2, -PI / 2 + TAU * share, 40, WHITE, 3.0, true)
	if _marker > 0.0:
		_paint_marker(centre)
	_paint_hurts(centre)
	_paint_popups()


func _line(from: Vector2, to: Vector2, color := WHITE, width := 2.0) -> void:
	_draw.draw_line(from, to, Color(0, 0, 0, color.a * 0.6), width + 2.0, true)
	_draw.draw_line(from, to, color, width, true)


func _paint_crosshair(centre: Vector2) -> void:
	# Fades out while aiming; the sights take over.
	var alpha := 1.0 - smoothstep(0.1, 0.6, gun.aim_amount)
	if alpha <= 0.0:
		return
	var gap := 3.0 + tan(deg_to_rad(gun.spread())) / tan(deg_to_rad(gun.camera.fov) / 2.0) * centre.y
	var color := Color(1, 1, 1, 0.9 * alpha)
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		if gun.data.pellets == 1 or way.x != 0.0 or way.y > 0.0:
			_line(centre + way * gap, centre + way * (gap + 8.0), color)
	if gun.data.pellets > 1:
		_draw.draw_arc(centre, gap, 0.0, TAU, 48, Color(1, 1, 1, 0.45 * alpha), 1.5, true)
	_draw.draw_circle(centre, 1.5, color)


func _paint_marker(centre: Vector2) -> void:
	var color := Color(_marker_color, minf(_marker * 8.0, 1.0))
	var inner := 7.0 + _marker * 8.0
	var outer := inner + (13.0 if _marker_big else 8.0)
	for i in 4:
		var way := Vector2.from_angle(PI / 4 + i * PI / 2)
		_line(centre + way * inner, centre + way * outer, color, 3.0 if _marker_big else 2.0)


func _paint_hurts(centre: Vector2) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for hurt in _hurts:
		var local: Vector3 = camera.global_basis.inverse() * hurt.direction
		var angle := Vector2(local.x, local.z).angle()
		_draw.draw_arc(centre, 130.0, angle - 0.38, angle + 0.38, 24, Color(RED, minf(hurt.time, 1.0) * 0.85), 10.0, true)


func _paint_popups() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var font := ThemeDB.fallback_font
	var scale_to_draw := _draw.size / get_viewport().get_visible_rect().size
	for item in _popups:
		if camera.is_position_behind(item.at):
			continue
		var at: Vector2 = camera.unproject_position(item.at) * scale_to_draw + Vector2(-20, -(1.1 - item.time) * 45.0)
		var color := Color(item.color, minf(item.time * 2.0, 1.0))
		_draw.draw_string_outline(font, at, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(0, 0, 0, color.a * 0.7))
		_draw.draw_string(font, at, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, color)


func _paint_scope(centre: Vector2) -> void:
	var radius := _draw.size.y * 0.46
	_paint_surround(centre, radius)
	for i in 10:  # soft shadow inside the rim
		_draw.draw_arc(centre, radius - i * radius * 0.012, 0.0, TAU, 96, Color(0, 0, 0, 0.5 * pow(1.0 - i / 10.0, 2.0)), radius * 0.013, true)
	_draw.draw_arc(centre, radius, 0.0, TAU, 128, Color(0.02, 0.02, 0.02), 4.0, true)
	match String(gun.sight):
		"scope8":
			_reticle_dots(centre, radius)
		"scope4":
			_reticle_chevron(centre, radius)
		_:
			_reticle_ring(centre)
	var text := "%dx" % roundi(gun.magnification())
	if gun.breath < Gun.BREATH_TIME * 0.99:
		text += "   breath %d%%" % roundi(gun.breath / Gun.BREATH_TIME * 100.0)
	else:
		text += "   Shift: hold breath"
	_draw.draw_string(ThemeDB.fallback_font, centre + Vector2(-90, radius * 0.82), text, HORIZONTAL_ALIGNMENT_CENTER, 180, 16, Color(0.9, 0.9, 0.9, 0.7))


## Black everywhere outside the lens.
func _paint_surround(centre: Vector2, radius: float) -> void:
	var far := _draw.size.length()
	var steps := 72
	for i in steps:
		var a := Vector2.from_angle(TAU * i / steps)
		var b := Vector2.from_angle(TAU * (i + 1) / steps)
		_draw.draw_colored_polygon(PackedVector2Array([centre + a * radius, centre + a * far, centre + b * far, centre + b * radius]), Color.BLACK)


func _thin(from: Vector2, to: Vector2, width := 1.5) -> void:
	_draw.draw_line(from, to, Color(0.02, 0.02, 0.02, 0.95), width, true)


func _reticle_dots(centre: Vector2, radius: float) -> void:
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_thin(centre, centre + way * radius * 0.45)
		_thin(centre + way * radius * 0.45, centre + way * radius, 6.0)
		for i in range(1, 5):
			_draw.draw_circle(centre + way * radius * 0.09 * i, 2.6, Color(0.02, 0.02, 0.02))
	_draw.draw_circle(centre, 1.8, RED)


func _reticle_chevron(centre: Vector2, radius: float) -> void:
	_draw.draw_polyline(PackedVector2Array([centre + Vector2(-13, 15), centre, centre + Vector2(13, 15)]), RED, 2.5, true)
	_thin(centre + Vector2(0, 22), centre + Vector2(0, radius * 0.7))
	for i in range(1, 6):
		var half := 26.0 - i * 3.5
		var y := i * radius * 0.095
		_thin(centre + Vector2(-half, y), centre + Vector2(half, y))
	for side: float in [-1.0, 1.0]:
		_thin(centre + Vector2(side * radius * 0.35, 0), centre + Vector2(side * radius, 0), 5.0)


func _reticle_ring(centre: Vector2) -> void:
	_draw.draw_arc(centre, 17.0, 0.0, TAU, 48, RED, 1.8, true)
	_draw.draw_circle(centre, 2.2, RED)
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
		_thin(centre + way * 24.0, centre + way * 90.0, 2.5)


# --- Building ---

func _full(control: Control) -> Control:
	control.set_anchors_preset(Control.PRESET_FULL_RECT)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(control)
	return control


func _label(font_size: int, offset: Vector2, size: Vector2, align: HorizontalAlignment, anchor := Vector2.ONE) -> Label:
	var label := Label.new()
	label.anchor_left = anchor.x
	label.anchor_right = anchor.x
	label.anchor_top = anchor.y
	label.anchor_bottom = anchor.y
	label.offset_left = offset.x
	label.offset_top = offset.y
	label.offset_right = offset.x + size.x
	label.offset_bottom = offset.y + size.y
	label.horizontal_alignment = align
	_style(label, font_size)
	add_child(label)
	return label


func _style(label: Label, font_size: int) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", WHITE)
	label.add_theme_color_override("font_outline_color", SHADE)
	label.add_theme_constant_override("outline_size", maxi(font_size / 7, 4))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
