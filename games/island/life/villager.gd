class_name Villager
extends CharacterBody3D
## One person who lives on the island. The host says where they go; every PC walks them there by itself.
## It has the names a voice needs from a person: peer, health, stance and human.

const WALK := 1.15
const RUN := 2.8
const TURN := 7.0
const SEEN := 60.0                     # farther than this from the camera they are not drawn
const CLOSE := 14.0                    # farther than this limbs move less often and cast no shadow
const FAR_STEP := 0.09                 # seconds between two moves of the limbs then
const NOTICE := 4.5                    # metres at which they turn their head to somebody
const BUSY := Vector2(4.0, 10.0)       # seconds between two movements of the hands
const BENCH := 0.6                     # a seat for players this close is the one they sit on

var peer := 0
var health := 100
var stance := &"ground"
var human: Human
var data: Dictionary
var talk := Interactable.new()

var route := PackedVector2Array()
var kind := &"stand"                   # what they do where the way ends: stand, work, sit, ground, crouch
var facing := 0.0
var indoors := false                   # at home, gone from view
var speed := WALK
var ducking := 0.0

var _seat: SitSpot
var _sitting := false
var _busy := randf_range(BUSY.x, BUSY.y)
var _wait := 0.0
var _seen := true
var _floor := 0.0
var _close := true
var _since := 0.0                      # time the far limbs still have to catch up
var _tree: AnimationTree
var _meshes: Array[Node] = []
var _goal_yaw := 0.0
var _goes_home := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	human = load("res://characters/human.tscn").instantiate()
	human.top_level = true
	human.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(human)
	human.set_look(Human.random_look(data.name.hash()).merged(data.look, true))
	CharacterVoice.attach(self)
	_tree = human.find_children("*", "AnimationTree", true, false)[0]
	_meshes = human.find_children("*", "MeshInstance3D", true, false)
	talk.name = "Talk"
	talk.prompt = "Talk to the %s" % data.title
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.45
	shape.position.y = 1.0
	talk.add_child(shape)
	add_child(talk)


## Puts them somewhere at once, then on their way.
func put(at: Vector3, way: PackedVector2Array, what: StringName, yaw: float, home: bool, pace: float) -> void:
	_stand_up()
	global_position = at
	_floor = at.y
	go(way, what, yaw, home, pace)
	if route.is_empty():
		facing = yaw
		_arrive()


func go(way: PackedVector2Array, what: StringName, yaw: float, home: bool, pace: float) -> void:
	_stand_up()
	route = way
	kind = what
	_goal_yaw = yaw
	_goes_home = home
	speed = pace
	indoors = false
	ducking = 0.0


func duck(seconds: float) -> void:
	if not indoors:
		_stand_up()
		ducking = seconds


## Where the way ends, or where they are.
func goal() -> Vector2:
	return route[-1] if not route.is_empty() else Vector2(global_position.x, global_position.z)


func _process(delta: float) -> void:
	var walking := 0.0
	ducking = maxf(ducking - delta, 0.0)
	if ducking == 0.0 and not route.is_empty() and not _someone_ahead():
		walking = speed
		var here := Vector2(global_position.x, global_position.z)
		var left := speed * delta
		while left > 0.0 and not route.is_empty():
			var step := here.distance_to(route[0])
			if step <= left:
				here = route[0]
				route.remove_at(0)
			else:
				var way := (route[0] - here) / step
				here += way * left
				facing = lerp_angle(facing, atan2(way.x, way.y), 1.0 - exp(-TURN * delta))
			left -= step
		global_position = Vector3(here.x, _floor, here.y)
		if route.is_empty():
			_arrive()
	elif route.is_empty():
		facing = lerp_angle(facing, _goal_yaw, 1.0 - exp(-TURN * 0.6 * delta))
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.25
		_look_at_world()
	_show(walking, delta)
	if _seen and not _close:
		_since += delta
		if _since >= FAR_STEP:
			_tree.advance(_since)
			_since = 0.0


func _arrive() -> void:
	indoors = _goes_home
	if indoors:
		return
	if kind == &"sit":
		_seat = _bench()
		if _seat:
			_seat.enabled = false


## Whether to be drawn, and the floor under the feet.
func _look_at_world() -> void:
	var camera := get_viewport().get_camera_3d()
	var away := camera.global_position.distance_to(global_position) if camera else INF
	_seen = not indoors and away < SEEN
	if _close != (away < CLOSE):
		_set_close(away < CLOSE)
	human.visible = _seen
	human.process_mode = Node.PROCESS_MODE_INHERIT if _seen else Node.PROCESS_MODE_DISABLED
	talk.enabled = _seen
	if _seen and not route.is_empty():
		var from := global_position + Vector3.UP * 0.9
		var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.5, Layers.WORLD)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit:
			_floor = hit.position.y


func _set_close(on: bool) -> void:
	_close = on
	_since = 0.0
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE if on else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for mesh: MeshInstance3D in _meshes:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## They wait rather than walk into somebody.
func _someone_ahead() -> bool:
	var ahead := Vector3(sin(facing), 0, cos(facing))
	for player: Player in Player.all.values():
		var to := player.global_position - global_position
		if not player.ghost and to.length() < 0.9 and to.normalized().dot(ahead) > 0.5:
			return true
	return false


func _show(walking: float, delta: float) -> void:
	if not _seen:
		return
	var idle := route.is_empty() and ducking == 0.0
	if idle and kind == &"sit":
		if not _sitting:
			_sitting = true
			stance = &"sit"
			rotation.y = _goal_yaw
			facing = _goal_yaw
			SeatRig.place(human, self, Vector3(0, SitSpot.HIPS, 0), false)
		human.set_motion(stance, Vector2.ZERO)
	else:
		if ducking > 0.0:
			stance = &"crouch"
		elif not idle:
			stance = &"ground"
		else:
			stance = {&"ground": &"sit_ground", &"crouch": &"crouch"}.get(kind, &"ground")
		human.global_transform = Transform3D(Basis(Vector3.UP, facing), global_position)
		human.set_motion(stance, Vector2(0, walking))
	var player := Player.mine
	if player and player.global_position.distance_to(global_position) < NOTICE and ducking == 0.0:
		human.look_at_point(player.global_position + Vector3.UP * player.eye_height())
	else:
		human.look_ahead()
	_busy -= delta
	if _busy <= 0.0:
		_busy = randf_range(BUSY.x, BUSY.y)
		if idle and kind in [&"work", &"sit", &"stand", &"ground"]:
			human.play_gesture(&"talk" if kind != &"work" else [&"talk", &"reload"].pick_random())


func _stand_up() -> void:
	if _seat:
		_seat.enabled = _seat.state == 0
		_seat = null
	if _sitting:
		_sitting = false
		SeatRig.release(human)
		stance = &"ground"


func _bench() -> SitSpot:
	for node: Node in get_tree().get_nodes_in_group("shared_state"):
		if node is SitSpot and Vector2(node.global_position.x - global_position.x, node.global_position.z - global_position.z).length() < BENCH:
			return node
	return null
