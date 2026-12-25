class_name GunView
extends Node3D
## The gun in another player's hand. This node's origin is where the hand holds it, barrel along -Z.

const FAR_SOUND := 60.0
const CRACK_REACH := 2.5              # a bullet passing this close cracks
const CRACK_LEAST := 6.0              # not for shots fired right beside the listener
const KICK := 0.05                    # metres the gun jumps in another's hands

var data: GunData
var silenced := false
var _rig: GunRig
var _kick := 0.0


func show_gun(id: StringName, skin: int, sight: StringName) -> void:
	if _rig:
		_rig.queue_free()
		_rig = null
	if id == &"":
		return
	data = load("res://weapons/%s.tres" % id)
	_rig = GunRig.build(data, skin, sight, false)
	_rig.position = -data.right_hand
	add_child(_rig)


## `points` are where the pellets ended, in world space.
func play_shot(points: PackedVector3Array) -> void:
	if not _rig:
		return
	var effects := Effects.of(self)
	var from := _rig.muzzle_position()
	_rig.fire_flash()
	if not silenced:
		effects.flash_light(from, 2.0, 0.05)
	var camera := get_viewport().get_camera_3d()
	var far := camera != null and camera.global_position.distance_to(from) > FAR_SOUND
	var shot := "shot_silenced" if silenced else "shot_%s%s" % [data.sound_set, "_far" if far else ""]
	effects.sound_from_afar(shot, from, -6.0 if silenced else 3.0, data.sound_pitch)
	effects.wisp(from, from.direction_to(points[0]) if not points.is_empty() else Vector3.UP)
	_kick = 1.0
	if camera and camera.global_position.distance_to(from) > CRACK_LEAST:
		_crack(effects, camera.global_position, from, points)
	effects.casing(_rig.global_transform, data.ejection, data.sound_set == &"shotgun")
	var space := get_world_3d().direct_space_state
	for point in points:
		effects.tracer(from, point)
		var direction := from.direction_to(point)
		var query := PhysicsRayQueryParameters3D.create(point - direction * 0.2, point + direction * 0.2, Gun.HIT_MASK)
		var hit := space.intersect_ray(query)
		if hit:
			effects.impact(hit.position, hit.normal, Effects.surface_of(hit.collider), hit.collider)
		elif Effects.water_point(from, point + direction * 0.2) != Vector3.INF:
			effects.impact(point, Vector3.UP, &"water")


func _crack(effects: Effects, ear: Vector3, from: Vector3, points: PackedVector3Array) -> void:
	for point in points:
		var near := Geometry3D.get_closest_point_to_segment(ear, from, point)
		if near.distance_to(ear) < CRACK_REACH and near.distance_to(point) > 0.5:
			effects.sound("crack", near, 2.0)
			return


func _process(delta: float) -> void:
	if _rig:
		_kick = lerpf(_kick, 0.0, 1.0 - exp(-14.0 * delta))
		_rig.position = -data.right_hand + Vector3(0, 0, KICK * _kick)
