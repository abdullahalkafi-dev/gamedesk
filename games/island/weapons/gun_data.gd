class_name GunData
extends Resource
## Everything that differs between guns. No gun values live in code.
## Points are in model space: metres, barrel along -Z, origin in the middle of the gun.

const SCOPE_POWER := {"scope4": 4.0, "scope8": 8.0, "own": 3.0}
const SIGHT_NAMES := {"iron": "Iron sights", "red_dot": "Red dot", "scope4": "4x scope", "scope8": "8x scope", "own": "3x scope"}

@export var id: StringName
@export var display_name := ""
## How the character holds it: "rifle" or "pistol".
@export var kind: StringName = &"rifle"

@export_group("Look")
@export var model: PackedScene
@export var skins: Array[Texture2D] = []
@export var skin_names := PackedStringArray()
@export var normal: Texture2D
@export var orm: Texture2D

@export_group("Shooting")
## "auto", "semi", "pump" or "bolt".
@export var action: StringName = &"auto"
@export var shots_per_minute := 600.0
@export var pellets := 1
@export var magazine := 30
@export var reserve := 120
## Seconds; for guns that load single shells, seconds for each shell.
@export var reload_time := 2.3
@export var single_shells := false

@export_group("Damage")
@export var damage := 25
@export var head_multiplier := 2.2
@export var limb_multiplier := 0.75
@export var falloff_start := 30.0
@export var falloff_end := 90.0
## Share of the damage left beyond falloff_end.
@export var falloff_min := 0.65

@export_group("Accuracy and recoil")
## Degrees.
@export var spread_hip := 2.0
@export var spread_aim := 0.12
@export var spread_move := 1.5
@export var bloom := 0.25
## Degrees of view climb per shot, multiplied by the pattern.
@export var recoil_pitch := 0.5
@export var recoil_yaw := 0.25
@export var recoil_pattern := PackedVector2Array([Vector2(0, 1)])
## Share of the climb that comes back after the trigger is let go.
@export var recoil_recovery := 0.7
## Metres and degrees the gun itself jumps.
@export var kick_back := 0.035
@export var kick_up := 2.5

@export_group("Holding")
@export var hip_position := Vector3(0.15, -0.21, -0.5)
@export var aim_time := 0.22
@export var aim_fov := 55.0
## Distance from the eye to the rear sight while aiming.
@export var eye_distance := 0.2
@export var sight_rear := Vector3(0, 0.1, 0.1)
@export var sight_front := Vector3(0, 0.1, -0.3)
@export var muzzle := Vector3(0, 0.07, -0.44)
@export var ejection := Vector3(0.03, 0.07, 0.0)
@export var rail := Vector3(0, 0.1, 0.0)
@export var sights := PackedStringArray(["iron"])
## Way the magazine leaves the gun; unused when the model has none.
@export var magazine_exit := Vector3(0, -0.25, 0.03)

@export_group("Hands")
## Middle of the pistol grip where the right hand holds it.
@export var right_hand := Vector3(0, -0.02, 0.14)
## Degrees: how far the grip leans, how far the wrist stands out, roll of the hand.
@export var right_turn := Vector3(20, 0, 0)
## Where the right thumb ends; zero lays it along the other side of the grip.
@export var thumb := Vector3.ZERO
## Where the trigger finger rests.
@export var trigger := Vector3(0, 0, 0.09)
## "under" the handguard, round a "fore" grip, or "cup" over the right hand.
@export var left_pose: StringName = &"under"
@export var left_hand := Vector3(0, 0.04, -0.16)
## As right_turn for a foregrip; otherwise degrees the hand under the gun is turned.
@export var left_turn := Vector3.ZERO
## Raises the left hand seen from outside, where the handguard is deeper or higher than usual.
@export var support_lift := 0.0
## Charging handle or bolt knob; for single shells the loading port.
@export var charge := Vector3(0, 0.1, 0.08)

## Extra way the gun moves while reloading, so the hand at the magazine stays in view.
@export var reload_shift := Vector3.ZERO

@export_group("Sound")
## Name of the shot sound set: rifle, smg, pistol, shotgun or sniper.
@export var sound_set: StringName = &"rifle"
@export var sound_pitch := 1.0


## Where the gun sits and how far it tilts so that both sights lie on the middle of the screen.
func aim_transform(sight: StringName) -> Transform3D:
	var rear := sight_rear
	var front := sight_front
	var distance := eye_distance
	if sight == &"red_dot" or SCOPE_POWER.has(sight):
		var height := 0.0
		if sight == &"red_dot":
			height = 0.033
		elif sight != &"own":
			height = 0.042
		rear = rail + Vector3(0, height, 0)
		front = rear + Vector3(0, 0, -0.3)
		distance = 0.24 if sight == &"red_dot" else 0.16
	var tilt := Basis(Vector3.RIGHT, -atan2(front.y - rear.y, rear.z - front.z))
	return Transform3D(tilt, Vector3(0, 0, -distance) - tilt * rear)


func damage_at(distance: float, part: StringName) -> float:
	var fall := lerpf(1.0, falloff_min, clampf(inverse_lerp(falloff_start, falloff_end, distance), 0.0, 1.0))
	var area := head_multiplier if part == &"head" else limb_multiplier if part == &"limb" else 1.0
	return damage * fall * area


## Where another person's left wrist goes to carry this gun, from the pistol grip, in the gun's space.
func support_wrist() -> Vector3:
	if left_pose == &"cup":     # wrapped round the other hand
		return Vector3(-0.052, -0.03, 0.045)
	var at := left_hand - right_hand + (Vector3(-0.055, -0.02, 0.04) if left_pose == &"fore" else Vector3(-0.055, -0.03, 0.04))
	at.y += support_lift
	at.z = maxf(at.z, muzzle.z - right_hand.z + 0.17)    # on a short gun the fingers stay behind the muzzle
	return at
