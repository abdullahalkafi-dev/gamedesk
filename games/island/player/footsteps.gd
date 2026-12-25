class_name Footsteps
extends AudioStreamPlayer3D
## Steps, landings and swimming strokes of one person, on the ground they walk on. Every PC works them out from what it sees.

const STRIDE := {&"ground": [0.62, 0.17], &"crouch": [0.55, 0.12], &"swim": [1.5, 0.0]}   # metres for a step, and more for each m/s
const LOUD := {&"ground": -9.0, &"crouch": -24.0, &"swim": -10.0}
const RUN_LOUDER := 1.6                # dB for each m/s above a walk
const WALK := 2.4
const HEARD := 45.0
const LAND_AFTER := 0.35               # seconds in the air that make a landing heard
const GROUND := {&"concrete": &"stone", &"earth": &"earth", &"metal": &"metal", &"wood": &"wood", &"water": &"water"}
const COUNTS := {&"stone": 4, &"wood": 5, &"grass": 3, &"gravel": 4, &"earth": 4, &"sand": 5, &"metal": 4, &"water": 5, &"land": 2, &"swim": 4}
const BEACH := 2.2                     # metres above the sea that are sand
const WADE := 0.05
const BARE := 0.15                     # less grass than this is bare ground
const PAVED: Array[String] = ["bazaar", "port", "shrine", "pagoda", "onsen"]   # places where bare ground is stone

static var _sounds := {}
static var _grass: Image

var person: CharacterBody3D            # a Player or Bot: has stance and velocity

var _way := 0.0
var _flying := 0.0
var _last := -1


static func attach(to: CharacterBody3D) -> void:
	if OS.has_feature("dedicated_server"):
		return
	var steps := Footsteps.new()
	steps.person = to
	to.add_child(steps)


func _ready() -> void:
	bus = &"Effects"
	max_distance = HEARD
	unit_size = 5.0
	max_polyphony = 3
	if _grass == null:
		_grass = (load("res://world/terrain/grass.png") as Texture2D).get_image()
	attenuation_filter_cutoff_hz = 9000.0


func _physics_process(delta: float) -> void:
	if person is Player and (person.ghost or person.seat):
		return
	var speed := Vector2(person.velocity.x, person.velocity.z).length()
	if person.stance == &"air":
		_flying += delta
		return
	if _flying > LAND_AFTER and person.stance != &"swim":
		_play(&"land", minf(-10.0 + _flying * 6.0, 0.0))
	_flying = 0.0
	if not STRIDE.has(person.stance) or speed < 0.5:
		return
	_way += speed * delta
	var stride: Array = STRIDE[person.stance]
	if _way > stride[0] + stride[1] * speed:
		_way = 0.0
		if _can_hear():
			_play(&"swim" if person.stance == &"swim" else _ground(), LOUD[person.stance] + maxf(speed - WALK, 0.0) * RUN_LOUDER)


## What is under the feet.
func _ground() -> StringName:
	var at := person.global_position
	if at.y < Water.LEVEL - WADE:
		return &"water"
	var ask := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.6, Layers.WORLD | Layers.VEHICLE, [person.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ask)
	if hit.is_empty():
		return &"stone"
	if Terrain.current == null or hit.collider.get_parent() != Terrain.current:
		return GROUND.get(Effects.surface_of(hit.collider), &"stone")
	var mask := Terrain.current.mask_at(at.x, at.z)
	if mask.r > 0.4:
		return &"gravel"
	var place := _place(at)
	if place.is_empty() and at.y < BEACH and maxf(absf(at.x), absf(at.z)) > 500.0:
		return &"sand"
	if _grass.get_pixel(clampi(floori(at.x) + 1024, 0, 2047), clampi(floori(at.z) + 1024, 0, 2047)).r > BARE:
		return &"grass"
	return &"stone" if place in PAVED else &"earth"


func _place(at: Vector3) -> String:
	for id: String in Places.layout.zones:
		var zone: Dictionary = Places.layout.zones[id]
		if Vector2(at.x - zone.pos[0], at.z - zone.pos[1]).length() < zone.radius:
			return id
	return ""


func _can_hear() -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and camera.global_position.distance_squared_to(person.global_position) <= HEARD * HEARD


func _play(id: StringName, loudness: float) -> void:
	if not _can_hear():
		return
	var number := randi() % int(COUNTS[id])
	if number == _last:
		number = (number + 1) % int(COUNTS[id])
	_last = number
	var file := "res://audio/steps/%s_%d.ogg" % [id, number]
	if not _sounds.has(file):
		_sounds[file] = load(file)
	stream = _sounds[file]
	volume_db = loudness
	pitch_scale = randf_range(0.93, 1.07)
	play()
