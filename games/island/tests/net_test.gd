extends SceneTree
## One of several copies of the game on this PC. Every copy walks and checks that it sees all the others move.
## godot --path games/island --windowed -s tests/net_test.gd -- host 4      (then the others: join 4)

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var count := int(args[1])
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var net := root.get_node("Net")
	if args[0] == "host":
		net.host()
	else:
		net.join("127.0.0.1")
	var players: Node = main.get_node("Players")
	var waited := 0
	while players.get_child_count() < count and waited < 1500:
		await physics_frame
		waited += 1
	var me: Node3D = players.get_node(str(net.my_id()))
	root.get_node("Controls").without_mouse = true
	var spot := absi(net.my_id()) % 7
	me.teleport(Vector3(spot * 3.0, main.get_node("Island/Terrain").height_at(spot * 3.0, 160) + 0.1, 160), 0.0)
	await create_timer(2.0).timeout
	var before := {}
	for p: Node3D in players.get_children():
		before[p.name] = p.global_position
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	var tone := PackedFloat32Array()
	for i in 640:
		tone.append(sin(i * 0.2) * 0.4)
	for i in 50:                                   # two seconds of sound
		me.get_node("Voice").send(tone)
		await create_timer(0.04).timeout
	var talking := 0
	for p: Node3D in players.get_children():
		talking += int(p.get_node("Voice").level > 0.2)
	await create_timer(2.0).timeout
	var moved := 0
	for p: Node3D in players.get_children():
		if p.global_position.distance_to(before.get(p.name, p.global_position)) > 3.0:
			moved += 1
	var ok := players.get_child_count() == count and moved == count and talking == count
	print("%s  %s sees %d of %d players, %d moving, %d talking" % ["pass" if ok else "FAIL", args[0], players.get_child_count(), count, moved, talking])
	await create_timer(3.0).timeout
	quit()
