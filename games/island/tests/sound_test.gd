extends SceneTree
## Sounds: every line and file is there, each face has its own voice, lines do not overlap, and places and vehicles sound right.

const LINES: Array[StringName] = [&"hello", &"salam", &"thanks", &"lets_go", &"over_here", &"look", &"yes", &"no", &"laugh", &"cheer", &"clap", &"reload",
		&"grenade", &"enemy", &"hit", &"help", &"got_one", &"nice_shot", &"found", &"scared", &"run", &"medkit", &"won", &"lost",
		&"she_here", &"quiet", &"found_it", &"use_salt", &"grunt", &"jump", &"gasp", &"dive"]
const GUARD_LINES: Array[StringName] = [&"guard_calm", &"guard_suspicious", &"guard_search", &"guard_alarm", &"guard_shooting",
		&"guard_all_clear", &"guard_man_down", &"guard_radio"]

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://") + "../../assets_src/sounds/list.json"))
	for id: String in list:
		var item: Dictionary = list[id]
		var file: String = "res://audio/" + item.to
		var found := false
		for end: String in [".ogg", ".wav", "_0.ogg", "_0.wav"]:
			found = found or ResourceLoader.exists(file + end)
		_check(found, "file for " + id)

	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(0.5).timeout
	var net := root.get_node("Net")
	net.play_alone()
	await create_timer(2.0).timeout
	var player: CharacterBody3D = get_nodes_in_group("shared_state").filter(func(n: Node) -> bool: return n is CharacterBody3D)[0]
	player.motion.set_physics_process(false)
	var voice: AudioStreamPlayer3D = player.get_node("Speech")

	var folders := {}
	for body: String in ["m", "f"]:
		for face in 6:
			player.human.set_look({"body": body, "face": face})
			folders[voice.voice_of(&"hello")] = true
			for line in LINES:
				_check(not voice.takes(line).is_empty(), "%s%d says %s" % [body, face, line])
	_check(folders.size() == 12, "twelve voices, got %d" % folders.size())
	var number: int = player.peer
	for guard in 3:
		player.peer = guard
		for line in GUARD_LINES:
			_check(not voice.takes(line).is_empty(), "guard %d says %s" % [guard, line])
	player.peer = number

	var script: GDScript = voice.get_script()
	script.say(player, &"hello")
	await process_frame
	_check(voice.playing and voice.line == &"hello", "says hello")
	script.say(player, &"thanks")
	_check(voice.line == &"hello", "never two lines at once")
	script.say(player, &"hit")
	_check(voice.line == &"hit", "danger cuts in on small talk")
	script.say(player, &"run")
	_check(voice.line == &"hit", "danger does not cut in on danger")
	script.say(player, &"yes", true)
	_check(voice.line == &"yes", "a chosen line is said at once")
	voice.stop()
	script.gesture(player, &"salam")
	_check(voice.line == &"salam", "the gesture wheel speaks")
	voice.stop()
	player.ghost = true
	script.say(player, &"cheer", true)
	_check(not voice.playing, "ghosts are silent")
	player.ghost = false
	voice._last.clear()
	player.set_health(60)
	await create_timer(0.2).timeout
	_check(voice.line == &"hit", "a big hit is said, got " + voice.line)
	voice.stop()
	player.set_health(55)
	await create_timer(0.2).timeout
	_check(voice.line == &"grunt", "a small hit is a grunt, got " + voice.line)
	player.set_health(100)
	voice.stop()

	var chat: Node = voice.get_children().filter(func(n: Node) -> bool: return n is CanvasLayer)[0]
	_check(InputMap.has_action("quick_chat"), "quick chat key")
	chat.point(Vector2(0, -100))
	_check(chat.chosen == 0, "quick chat up is the first line")
	chat.point(Vector2(0, 260))
	_check(chat.chosen == 4, "quick chat down is the fifth line")

	var ambience: Node = main.find_children("*", "Node", true, false).filter(func(n: Node) -> bool:
		return n.get_script() and n.get_script().resource_path == "res://audio/ambience.gd")[0]
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.make_current()
	ambience.set_process(false)
	var lowpass := AudioServer.get_bus_index(&"Effects")
	var open := Vector3(-40, 60, 25)
	ambience._listen(open)
	_check(not ambience.indoor and not ambience.underwater and ambience.echo == "", "open air")
	var roof := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(6, 0.2, 6)
	roof.add_child(shape)
	main.add_child(roof)
	roof.global_position = open + Vector3.UP * 2.0
	await physics_frame
	await physics_frame
	ambience._listen(open)
	_check(ambience.indoor and ambience.echo == "room", "under a roof")
	_check(AudioServer.is_bus_effect_enabled(lowpass, 0), "rooms echo")
	ambience._listen(Vector3(900, -1.5, 900))
	_check(ambience.underwater and AudioServer.is_bus_effect_enabled(lowpass, 1), "muffled under water")
	ambience._listen(open + Vector3.UP * 20.0)
	_check(not ambience.underwater and not AudioServer.is_bus_effect_enabled(lowpass, 1), "clear again above water")

	var seen := {}
	for vehicle: Node in get_nodes_in_group("vehicles"):
		var sounds: Dictionary = vehicle._sound
		if vehicle.kind in ["heli", "army_truck"]:       # helicopter_effects.gd makes its own; the army truck sounds like the truck
			continue
		if vehicle.kind in ["cng", "kei", "jeep", "sedan"]:  # these play one of the engines at a pitch of their own
			if not sounds.has("engine"):
				_check(false, "engine for " + vehicle.kind)
		elif vehicle.kind == "nouka":
			_check(not sounds.has("engine"), "a nouka has no engine")
		elif sounds.has("engine"):
			seen[vehicle.kind] = hash(sounds.engine.stream.data)
		else:
			_check(false, "engine for " + vehicle.kind)
	_check(seen.size() == 4 and seen.values().size() == _different(seen.values()), "each kind has its own engine: %s" % seen)

	var music: Node = ambience.get_children().filter(func(n: Node) -> bool: return n.get_script() and n.get_script().resource_path == "res://audio/music.gd")[0]
	var mood: GDScript = music.get_script()
	mood.mood(&"stealth")
	await create_timer(0.2).timeout
	_check(music.playing == &"stealth", "asked for stealth")
	mood.mood(&"win")
	await create_timer(0.2).timeout
	_check(music.playing == &"win", "asked for the win music")
	mood.mood(&"")

	print("SOUND: ALL PASSED" if _failed == 0 else "SOUND: %d FAILED" % _failed)
	quit(_failed)


func _different(values: Array) -> int:
	var once := {}
	for value: Variant in values:
		once[value] = true
	return once.size()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		print("FAIL  ", what)
