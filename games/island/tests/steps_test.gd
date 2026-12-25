extends SceneTree
## Footsteps: the right sound for each ground, none while standing, none for ghosts.

const GROUNDS := {"stone": Vector2(-40, 25), "gravel": Vector2(-560, 40), "water": Vector2(-60, -604), "earth": Vector2(-357, 523), "grass": Vector2(-320, 480), "sand": Vector2(80, 600)}
const KINDS: Array[String] = ["stone", "wood", "grass", "gravel", "earth", "sand", "metal", "water", "land", "swim"]

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://core/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(0.5).timeout
	root.get_node("Net").play_alone()
	await create_timer(2.0).timeout
	var player: Node3D = get_nodes_in_group("shared_state").filter(func(n: Node) -> bool: return n is CharacterBody3D)[0]
	var steps: AudioStreamPlayer3D = player.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer3D)[0]
	for kind: String in KINDS:
		_check(ResourceLoader.exists("res://audio/steps/%s_0.ogg" % kind), "sound for " + kind)
	player.motion.set_physics_process(false)
	for kind: String in GROUNDS:
		var at: Vector2 = GROUNDS[kind]
		var space := player.get_world_3d().direct_space_state
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 150, at.y), Vector3(at.x, -60, at.y), 1))
		player.global_position = hit.position
		await physics_frame
		_check(String(steps._ground()) == kind, "%s under the feet at %s, got %s" % [kind, at, steps._ground()])
	steps.stream = null
	player.stance = &"ground"
	player.velocity = Vector3.ZERO
	await create_timer(0.6).timeout
	_check(steps.stream == null, "silent while standing")
	player.velocity = Vector3(4, 0, 0)
	await create_timer(0.8).timeout
	_check(steps.stream != null, "steps while walking")
	player.ghost = true
	steps.stream = null
	await create_timer(0.6).timeout
	_check(steps.stream == null, "ghosts make no steps")
	print("STEPS: ALL PASSED" if _failed == 0 else "STEPS: %d FAILED" % _failed)
	quit(_failed)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		print("FAIL  ", what)
