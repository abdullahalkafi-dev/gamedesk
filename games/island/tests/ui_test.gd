extends SceneTree
## Opens every screen with input events, checks layout and saves windowed views (-- out=<folder>).
## "-- size=1280x720" does one window size only, so the three can run side by side, about a minute each.

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]

var _failures := 0
var _hud: CanvasLayer
var _windowed := false
var _output := ""
var _resolution: Vector2i
var sizes := SIZES


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings := root.get_node("Settings")
	settings.testing = true
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_hud = main.get_node("Hud")
	_windowed = DisplayServer.get_name() != "headless"
	_output = ProjectSettings.globalize_path("res://../../.work")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("out="):
			_output = argument.trim_prefix("out=")
		elif argument.begins_with("size="):
			var parts := argument.trim_prefix("size=").split("x")
			sizes = [Vector2i(parts[0].to_int(), parts[1].to_int())]
	DirAccess.make_dir_recursive_absolute(_output)
	if _windowed:
		root.mode = Window.MODE_WINDOWED
	for dimensions: Vector2i in sizes:
		_resolution = dimensions
		root.size = dimensions
		await _settle()
		if _windowed:
			_check(root.size == dimensions, "window dimensions match request")
		await _exercise()
	print("UI: ALL PASSED" if _failures == 0 else "UI: %d FAILED" % _failures)
	quit(_failures)


func _exercise() -> void:
	var start: Control = _hud.get("_start")
	var name_field: LineEdit = start.get("_name")
	name_field.text = "মেঘ さくら"
	await _screen(start, "start")
	await _click_text(start, "Host for friends")
	await _screen(start, "host")
	await _click_text(start, "Host for friends")
	await _click_text(start, "Character")
	await _screen(_top(), "character")
	await _click_text(_top(), "Face")
	await create_timer(1.0).timeout
	await _screen(_top(), "character_face")
	await _click_text(_top(), "Save & close")
	await _click_text(start, "Settings")
	await _screen(_top(), "settings_display")
	var tabs := _find_tabs(_top())
	if tabs:
		await _click_tab(tabs, 1)
		await _screen(_top(), "settings_sound")
		await _click_tab(tabs, 2)
		await _screen(_top(), "settings_controls")
		await _click_text(_top(), "W")
		await _key(KEY_K)
		var bound := InputMap.action_get_events("forward")[0] as InputEventKey
		_check(bound.physical_keycode == KEY_K, "forward key rebound")
		await _click_text(_top(), "K")
		await _key(KEY_W)
	await _key(KEY_ESCAPE)
	_check(_top() == null, "Esc closed settings")
	# a new player's mistakes: no address, a wrong one, and giving up
	var address: LineEdit = start.get("_address")
	address.text = ""
	await _click_text(start, "Join")
	_check(start.get("_notice").text.begins_with("Type your friend"), "an empty address says what to do")
	address.text = "127.0.0.1:25149"
	await _click_text(start, "Join")
	_check(start.get("_cancel").visible, "joining can be cancelled")
	await _screen(start, "joining")
	await _click_text(start, "Cancel connection")
	_check(start.get("_actions").visible and not root.get_node("Net").online(), "back at the start after cancelling")
	await _click_text(start, "Play alone")
	_check(root.get_node("Net").online(), "play alone from start")
	_check(root.get_node("Net").me.name == "মেঘ さくら", "name preserved in both scripts")
	root.get_node("Controls").without_mouse = true
	var game: Control = _hud.get("_game")
	root.get_node("Settings").values.hints = []
	await _settle()
	var tips: Control = _hud.get("_tips")
	_check(tips.visible and tips.get("_text").text.begins_with("W A S D walk"), "the first tip tells how to walk")
	await _screen(game, "hud")
	await _key(KEY_F1)
	await _screen(_top(), "help")
	await _key(KEY_F1)
	_check(_top() == null and "help" in root.get_node("Settings").values.hints, "F1 opens and closes the keys, and its tip is done")
	load("res://ui/hud.gd").open("notices")
	await _screen(_top(), "notices")
	await _key(KEY_ESCAPE)
	await _key(KEY_M)
	await _screen(_top(), "map")
	var map := _top()
	if map:
		var canvas: Control = map.get("canvas")
		await _click(canvas.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
		_check(not _hud.get("social").markers.is_empty(), "right click placed a marker")
		await _click(canvas.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_UP)
		_check(canvas.get("zoom") > 1.0, "scroll zoomed map")
	await _key(KEY_M)
	_check(_top() == null, "M closed map")
	_check("map" in root.get_node("Settings").values.hints, "the map tip is done")
	await _key_down(KEY_TAB)
	_check(_hud.get("_friends").visible, "Tab showed friends")
	await _screen(game, "friends")
	await _key_up(KEY_TAB)
	await _key_down(KEY_B)
	_check(is_instance_valid(_hud.get("_ring")), "B showed gestures")
	await _screen(_hud.get("_ring"), "gestures")
	await _key_up(KEY_B)
	await _key(KEY_ENTER)
	var chat: LineEdit = _hud.get("_chat")
	_check(chat.visible, "Enter opened chat")
	await _key(KEY_A, 97)
	await _key(KEY_ENTER)
	_check(not chat.visible, "Enter submitted chat")
	_check(_hud.get("_toasts").get_child_count() > 0, "chat appeared as a message")
	await _key(KEY_ESCAPE)
	await _screen(_top(), "pause")
	await _click_text(_top(), "Character")
	await _key(KEY_ESCAPE)
	_check(_top() != null and _top().name == "PauseMenu", "Esc returned to pause")
	await _click_text(_top(), "Resume")
	_check(_top() == null, "Resume returned to play")
	root.get_node("Controls").without_mouse = false
	await _key(KEY_ESCAPE)
	await _click_text(_top(), "Leave island")
	_check(start.visible and not root.get_node("Net").online(), "Leave returned to start")


func _top() -> Control:
	var stack: Array = _hud.get("_stack")
	return null if stack.is_empty() else stack.back()


func _screen(screen: Control, title: String) -> void:
	await _settle()
	if not is_instance_valid(screen):
		_check(false, title + " opened")
		return
	var before := _failures
	_check(screen.is_visible_in_tree(), title + " visible")
	_check_layout(screen, root.get_visible_rect())
	if _windowed:
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		if not picture.is_empty():
			var path := _output.path_join("ui_%dx%d_%s.png" % [_resolution.x, _resolution.y, title])
			_check(picture.save_png(path) == OK, "saved " + title)
	print("%dx%d %s %s" % [_resolution.x, _resolution.y, title, "PASS" if before == _failures else "FAIL"])


func _check_layout(node: Control, bounds: Rect2) -> void:
	if not node.is_visible_in_tree():
		return
	var rect := node.get_global_rect()
	if not bounds.grow(2.0).encloses(rect) and not node is ScrollContainer:
		_check(false, "%s outside layout: %s" % [node.get_path(), rect])
	var siblings: Array[Rect2] = []
	for child: Node in node.get_children():
		if not child is Control or not child.is_visible_in_tree():
			continue
		if node is BoxContainer:
			var child_rect: Rect2 = child.get_global_rect().grow(-1.0)
			if child_rect.size.x > 0 and child_rect.size.y > 0:
				for other: Rect2 in siblings:
					if child_rect.intersects(other):
						_check(false, "%s overlaps a sibling" % child.get_path())
				siblings.append(child_rect)
		# A scrollable list has intentionally clipped children outside its viewport.
		if node is ScrollContainer:
			_check_layout(child, Rect2(bounds.position, Vector2(bounds.size.x, maxf(bounds.size.y, child.get_global_rect().end.y + 2.0))))
		else:
			_check_layout(child, bounds)


func _find_button(parent: Node, words: String) -> Button:
	if not is_instance_valid(parent):
		return null
	if parent is Button and parent.is_visible_in_tree() and parent.text == words:
		return parent
	for child: Node in parent.get_children():
		var found := _find_button(child, words)
		if found:
			return found
	return null


func _find_tabs(parent: Node) -> TabContainer:
	if not is_instance_valid(parent):
		return null
	if parent is TabContainer:
		return parent
	for child: Node in parent.get_children():
		var found := _find_tabs(child)
		if found:
			return found
	return null


func _click_text(parent: Control, words: String) -> void:
	var item := _find_button(parent, words)
	if not item:
		_check(false, "button missing: " + words)
		return
	await _click(item.get_global_rect().get_center())


func _click_tab(tabs: TabContainer, index: int) -> void:
	var bar := tabs.get_tab_bar()
	await _click(bar.get_global_position() + bar.get_tab_rect(index).get_center())
	_check(tabs.current_tab == index, "selected settings tab %d" % index)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion, true)
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = button
	event.pressed = true
	root.push_input(event, true)
	# Released in the same frame: the real cursor sends its own motion between two frames
	# (after the game frees the captured mouse, or a resize), which would cancel the press.
	event = event.duplicate() as InputEventMouseButton
	event.pressed = false
	root.push_input(event, true)
	await _settle()


func _key(code: Key, unicode := 0) -> void:
	await _key_down(code, unicode)
	await _key_up(code)


func _key_down(code: Key, unicode := 0) -> void:
	_key_event(code, true, unicode)
	await process_frame


func _key_up(code: Key) -> void:
	_key_event(code, false)
	await _settle()


func _key_event(code: Key, down: bool, unicode := 0) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.unicode = unicode
	event.pressed = down
	root.push_input(event, true)


func _settle() -> void:
	await process_frame
	await process_frame
	await create_timer(0.17).timeout


func _check(ok: bool, message: String) -> void:
	if not ok:
		print("FAIL  ", message)
		_failures += 1
