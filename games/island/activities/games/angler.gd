class_name Angler
extends Node3D
## What everybody sees of one person fishing: the rod in both hands, the line, the float and the catch.
## The node stands at the person's feet and looks along +Z, where the rod points.

const BUTT := Vector3(0.0, 0.98, 0.24)
const LENGTH := 2.7
const SEGMENTS := 10

var person: Player
var yaw := 0.0

var _rod: Node3D
var _tip := Node3D.new()
var _line := ImmediateMesh.new()
var _float := Node3D.new()
var _catch: Node3D
var _caught := ""
var _flight := 0.0
var _last := ""
var _rig: SeatRig

const ON_ROD := Vector3(0.08, 0.98, 0.22)    # the left hand
const WITH_FISH := Vector3(0.42, 1.55, 0.22)
const ON_GRIP := Vector3(-0.07, 1.04, 0.32)    # the right hand
const CAST_TIME := 0.7
const STRIKE_TIME := 0.45

var charge := -1.0                     # own cast being drawn back, 0 to 1
var _since := 10.0                     # seconds since the stage changed


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rod = Node3D.new()
	_rod.position = BUTT
	add_child(_rod)
	var bamboo := GameKit.wood(Color(0.85, 0.66, 0.36))
	GameKit.rod(_rod, 0.018, 0.006, LENGTH, bamboo, Vector3(0, LENGTH / 2.0, 0))
	GameKit.rod(_rod, 0.024, 0.024, 0.34, GameKit.paint(Color(0.12, 0.09, 0.07)), Vector3(0, 0.12, 0))
	GameKit.ball(_rod, 0.045, GameKit.paint(Color(0.3, 0.3, 0.33), 0.3), Vector3(0, 0.3, 0.04))
	_tip.position.y = LENGTH
	_rod.add_child(_tip)
	var thread := MeshInstance3D.new()
	thread.mesh = _line
	thread.top_level = true
	var silk: StandardMaterial3D = GameKit.paint(Color(0.92, 0.94, 0.95), 0.4, 0.3).duplicate()
	silk.cull_mode = BaseMaterial3D.CULL_DISABLED
	thread.material_override = silk
	add_child(thread)
	_float.top_level = true
	add_child(_float)
	GameKit.ball(_float, 0.055, GameKit.paint(Color(0.9, 0.1, 0.05), 0.4, 0.25), Vector3(0, 0.035, 0))
	GameKit.ball(_float, 0.045, GameKit.paint(Color.WHITE, 0.4), Vector3(0, -0.015, 0))
	GameKit.rod(_float, 0.006, 0.006, 0.12, GameKit.paint(Color(0.9, 0.1, 0.05)), Vector3(0, 0.13, 0))
	_hold()


func _exit_tree() -> void:
	if is_instance_valid(_rig):
		_rig.queue_free()


## Both hands on the rod.
func _hold() -> void:
	var skeletons := person.human.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	_rig = SeatRig.new()
	_rig.seat = self
	_rig.targets = {"RightHand": Transform3D(Basis.IDENTITY, ON_GRIP), "LeftHand": Transform3D(Basis.IDENTITY, ON_ROD)}
	skeletons[0].add_child(_rig)


## `state` is the person's entry in the fishing game.
func update(state: Dictionary, delta: float) -> void:
	var stage: String = state.stage
	if stage != _last:
		_changed(stage, state)
	var at: Vector3 = state.at
	if stage != "ready":
		yaw = atan2(at.x - person.global_position.x, at.z - person.global_position.z)
	else:
		yaw = person.facing + PI
	if person.is_mine():
		person.facing = yaw - PI
	global_transform = Transform3D(Basis(Vector3.UP, yaw), person.get_global_transform_interpolated().origin if person.is_mine() else person.global_position)
	var now := Time.get_ticks_msec() * 0.001
	var bend: float = {"ready": 0.55, "wait": 0.85, "bite": 1.05 + sin(now * 20.0) * 0.08, "reel": 1.15 + sin(now * 9.0) * 0.12, "show": 0.2}[stage]
	_since += delta
	bend = _pose(stage, bend, now)
	_rod.rotation.x = lerp_angle(_rod.rotation.x, bend, 1.0 - exp(-14.0 * delta))
	var tip := _tip.global_position
	var end := tip + Vector3.DOWN * 0.9
	_float.visible = stage != "show"
	if stage in ["wait", "bite", "reel"]:
		_flight = minf(_flight + delta * 1.4, 1.0) if _since > CAST_TIME * 0.6 else 0.0
		var water := Vector3(at.x, Water.height_at(at.x, at.z), at.z)
		var bob := sin(now * 2.2) * 0.008
		if stage == "bite":
			bob = -0.1 - absf(sin(now * 14.0)) * 0.05
		elif stage == "reel":
			water = water.lerp(Vector3(tip.x, water.y, tip.z), 0.25 + 0.15 * sin(now * 1.3))
			water += global_basis.x * sin(now * 3.1) * 0.7
			bob = -0.04
		end = end.lerp(water + Vector3.UP * bob, _flight) + Vector3.UP * sin(PI * _flight) * 1.6
	_float.global_position = end
	_draw_line(tip, end, 0.02 if stage in ["reel", "bite"] else 0.35 * _flight + 0.02)
	if _catch:
		_catch.rotation.z = sin(now * 7.0) * 0.1


## Moves the hands for the cast, the strike and the reel, and returns how far the rod leans.
func _pose(stage: String, bend: float, now: float) -> float:
	var right := ON_GRIP
	var left := WITH_FISH if stage == "show" else ON_ROD
	if stage == "ready" and charge >= 0.0:
		right = ON_GRIP.lerp(Vector3(-0.14, 1.55, -0.02), charge)
		left = ON_ROD.lerp(Vector3(0.0, 1.45, 0.02), charge)
		bend = lerpf(bend, -0.7, charge)
	elif stage == "wait" and _since < CAST_TIME:
		var back := _since < CAST_TIME * 0.4
		right = Vector3(-0.14, 1.62, -0.05) if back else Vector3(-0.07, 1.28, 0.5)
		left = Vector3(0.0, 1.5, 0.0) if back else Vector3(0.08, 1.15, 0.42)
		bend = -0.8 if back else 1.35
	elif stage == "reel":
		if _since < STRIKE_TIME:
			right = Vector3(-0.1, 1.38, 0.16)
			left = Vector3(0.06, 1.25, 0.1)
			bend = 0.15
		else:
			left = ON_ROD + Vector3(0.05, sin(now * 13.0) * 0.07, 0.07 + cos(now * 13.0) * 0.07)
	if is_instance_valid(_rig):
		var step := 1.0 - exp(-16.0 * get_process_delta_time())
		for hand: Array in [["RightHand", right], ["LeftHand", left]]:
			var at: Vector3 = (_rig.targets[hand[0]] as Transform3D).origin
			_rig.targets[hand[0]] = Transform3D(Basis.IDENTITY, at.lerp(hand[1], step))
	return bend


func _draw_line(from: Vector3, to: Vector3, sag: float) -> void:
	_line.clear_surfaces()
	if _catch:
		return
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	_line.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in SEGMENTS + 1:
		var t := i / float(SEGMENTS)
		var point := from.lerp(to, t) + Vector3.DOWN * sag * sin(PI * t)
		var side := (to - from).cross(camera.global_position - point).normalized() * (0.002 + camera.global_position.distance_to(point) * 0.0004)
		_line.surface_add_vertex(point - side)
		_line.surface_add_vertex(point + side)
	_line.surface_end()


func _changed(stage: String, state: Dictionary) -> void:
	var at: Vector3 = state.at
	if stage == "wait" and _last == "ready":
		_flight = 0.0
		GameKit.sound(self, "steps/swim_1", at, -4.0, 1.4)
	elif stage == "bite":
		GameKit.sound(self, "steps/swim_0", at, -2.0, 1.2)
	elif stage == "show":
		GameKit.sound(self, "steps/swim_2", at, 0.0)
	_since = 10.0 if _last == "" else 0.0
	_last = stage
	if _catch:
		_catch.queue_free()
		_catch = null
	if stage == "show":
		var cm: int = state.cm
		_catch = Node3D.new()
		add_child(_catch)
		var length := clampf(cm / 100.0, 0.25, 1.1)
		_catch.position = WITH_FISH                 # it hangs head up from the left hand
		var fish := Fish.model(state.fish, length)
		fish.rotation.z = PI / 2.0
		fish.position.y = -length * 0.5
		_catch.add_child(fish)
		var name_ := GameKit.text(_catch, "%s  %d cm" % [Fish.ALL[state.fish].name, cm], 0.08, Vector3(0, 0.25, 0))
		name_.billboard = BaseMaterial3D.BILLBOARD_ENABLED
