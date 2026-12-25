class_name GunData
extends Resource
## Everything that differs between guns. No gun values live in code.

@export var display_name: String
@export var model: PackedScene
@export var albedo: Texture2D
@export var normal: Texture2D
@export var orm: Texture2D
@export var shots_per_minute := 600.0
@export var automatic := true
@export var pellets := 1
@export var spread_degrees := 0.6
@export var kick := 1.0
@export var aim_fov := 52.0
@export var hip_position := Vector3(0.17, -0.22, -0.46)
@export var aim_position := Vector3(0, -0.12, -0.36)
@export var muzzle := Vector3(0, 0.03, -0.47)
