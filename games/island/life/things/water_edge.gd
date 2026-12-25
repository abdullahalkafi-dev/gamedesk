extends "res://life/thing.gd"
## A place at the water: throw a stone or petals in and watch the rings, or let a paper lantern go.

const LANTERNS_AT_MOST := 12
const LANTERN_TIME := 120.0
const DRIFT := 0.22                    # m/s

var what := &"stone"                   # stone, petals or lantern
var target := Vector3.ZERO             # where it meets the water, in the island's space

var _lanterns: Array[Node3D] = []


func _ready() -> void:
	prompt = {&"stone": "Throw a stone", &"petals": "Throw petals", &"lantern": "Let a paper lantern go"}[what]
	super()
	var basket := Color(0.45, 0.34, 0.18)
	rod(self, 0.17, 0.16, Vector3(0, 0.08, 0), basket, Vector3.ZERO, 0.23)
	for i in 6:
		var at := Vector3(cos(i * 1.1) * 0.1, 0.17 + 0.015 * (i % 2), sin(i * 1.7) * 0.1)
		if what == &"lantern":
			box(self, Vector3(0.09, 0.02, 0.13), at, PAPER, Vector3(0, i, 0))
		else:
			var ball := SphereMesh.new()
			ball.radius = 0.05
			ball.height = 0.05 if what == &"stone" else 0.02
			part(self, ball, at, Color(0.4, 0.39, 0.36) if what == &"stone" else Color(0.95, 0.62, 0.72))
	reach(Vector3(0, 0.3, 0), 0.5)
	used.connect(_throw)


func _throw(peer: int) -> void:
	var player: Player = Player.all.get(peer)
	var from := player.global_position + Vector3.UP * 1.3 if player else global_position + Vector3.UP
	if player:
		player.human.play_gesture(&"throw")
	if what == &"lantern":
		_float_lantern()
		return
	for i in 1 if what == &"stone" else 9:
		var spread := Vector3.ZERO if i == 0 else Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))
		_fly(from, target + spread, i)


func _fly(from: Vector3, to: Vector3, number: int) -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.05 if what == &"stone" else 0.035
	ball.height = ball.radius * (2.0 if what == &"stone" else 0.5)
	var thing := part(self, ball, Vector3.ZERO, Color(0.4, 0.39, 0.36) if what == &"stone" else Color(0.95, 0.62, 0.72))
	thing.top_level = true
	thing.global_position = from
	var time := 0.8 if what == &"stone" else 1.6 + number * 0.08
	var lift := 1.2 if what == &"stone" else 0.7
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		thing.global_position = from.lerp(to, t) + Vector3.UP * sin(PI * t) * lift, 0.0, 1.0, time)
	tween.tween_callback(func() -> void:
		_ring(to, 1.6 if what == &"stone" else 0.45)
		if number == 0:
			Synth.play(thing, "plop", -4.0 if what == &"stone" else -18.0, Vector3.ZERO, 40.0))
	tween.tween_interval(0.5 if what == &"stone" else 12.0)
	tween.tween_callback(thing.queue_free)


func _ring(at: Vector3, size: float) -> void:
	for i in 3 if size > 1.0 else 1:
		var torus := TorusMesh.new()
		torus.inner_radius = 0.9
		torus.outer_radius = 1.0
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.85, 0.93, 0.95, 0.55)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.material_override = material
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.top_level = true
		ring.scale = Vector3(0.08, 0.02, 0.08)
		ring.visible = false
		add_child(ring)
		ring.global_position = at + Vector3.UP * 0.02
		var tween := create_tween()
		tween.tween_interval(i * 0.3)
		tween.tween_callback(ring.show)
		tween.tween_property(ring, "scale", Vector3(size, 0.02, size), 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tween.parallel().tween_property(material, "albedo_color:a", 0.0, 1.6)
		tween.tween_callback(ring.queue_free)


func _float_lantern() -> void:
	var lantern := Node3D.new()
	lantern.top_level = true
	add_child(lantern)
	lantern.global_position = target + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
	box(lantern, Vector3(0.34, 0.04, 0.34), Vector3(0, 0.02, 0), WOOD)
	box(lantern, Vector3(0.22, 0.26, 0.22), Vector3(0, 0.17, 0), PAPER).material_override = paint(Color(1.0, 0.62, 0.3), 2.2)
	if _lanterns.size() < 3:
		var light := OmniLight3D.new()
		light.position.y = 0.45
		light.light_color = Color(1.0, 0.65, 0.3)
		light.omni_range = 4.0
		light.distance_fade_enabled = true
		lantern.add_child(light)
	_lanterns.append(lantern)
	if _lanterns.size() > LANTERNS_AT_MOST:
		_lanterns.pop_front().queue_free()
	_ring(lantern.global_position, 0.8)
	var away := Vector3(target.x - global_position.x, 0, target.z - global_position.z).normalized()
	var tween := lantern.create_tween()
	tween.tween_property(lantern, "position", lantern.position + away.rotated(Vector3.UP, randf_range(-0.7, 0.7)) * DRIFT * LANTERN_TIME * 0.2, LANTERN_TIME)
	tween.tween_callback(func() -> void:
		_lanterns.erase(lantern)
		lantern.queue_free())
