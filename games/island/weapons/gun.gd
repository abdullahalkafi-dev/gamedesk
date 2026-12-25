class_name Gun
extends Node3D
## First-person guns, as a child of the camera: shooting, reloading, aiming, recoil and how the gun moves.
## The player calls `update` every frame and turns its view by what `kicked` sends.

signal fired(from: Vector3, direction: Vector3, hits: Array)
## Radians to add to the look angles: pitch up, yaw to the left.
signal kicked(pitch: float, yaw: float)
signal reload_started
signal switched(id: StringName)
signal hit_confirmed(part: StringName, killed: bool)

const IDS: Array[StringName] = [&"m416", &"akm", &"aug", &"m24", &"shotgun", &"ump", &"bizon", &"p90", &"mac10", &"deagle"]
const HIT_MASK := Layers.WORLD | Layers.VEHICLE | Layers.HIT | Layers.LOOSE
const RANGE := 600.0
const LOWER_TIME := 0.2
const RAISE_TIME := 0.3
const INSPECT_TIME := 3.6
const BREATH_TIME := 4.0
const SPRINT_SPEED := 3.5
const SPREAD_AIR := 4.0               # degrees added while off the ground
const SPREAD_LAND := 1.6              # degrees added on landing, gone in half a second
const PATTERN_RESET := 0.22           # seconds after the next shot was possible until the recoil pattern starts again
const MAG_IN := 0.62                  # share of a reload at which the new magazine counts
const HOT := 7                        # shots in a row after which the muzzle keeps smoking

@export var guns: Array[GunData] = []
@export var hip_fov := 78.0
## Bodies the shots must pass through, for example the shooter's own.
var exclude: Array[RID] = []
## With a silencer: a soft shot and no flash of light.
var silenced := false
var index := -1
var aim_amount := 0.0
var breath := BREATH_TIME

var _mags: Array[int] = []
var _reserves: Array[int] = []
var _skins: Array[int] = []
var _sights: Array[int] = []
var _rig: GunRig
var _state: StringName = &"holstered"
var _time := 0.0
var _pending := -1
var _cooldown := 0.0
var _since_shot := 10.0
var _shot_count := 0
var _burst := 0
var _trigger_held := false
var _reload_held := false
var _was_empty := false
var _stop_shells := false
var _cycle := 1.0
var _cycle_ejected := true
var _bloom := 0.0
var _kick := 0.0
var _kick_side := 0.0
var _climb := Vector2.ZERO
var _debt := Vector2.ZERO
var _sway := Vector2.ZERO
var _step := 0.0
var _bob := 0.0
var _sprint := 0.0
var _dip := 0.0
var _grounded := true
var _speed := 0.0
var _crouched := false
var _clock := 0.0
var _breathing := Vector2.ZERO
var _slide := 0.0
var _smoke := 0.0
var _puff := 0.0
var _marks := {}

## The player's arms on the gun.
var arms := GunArms.new()

@onready var camera: Camera3D = get_parent()


func _ready() -> void:
	if guns.is_empty():
		for id in IDS:
			guns.append(load("res://weapons/%s.tres" % id))
	for gun in guns:
		_mags.append(gun.magazine)
		_reserves.append(gun.reserve)
		_skins.append(0)
		_sights.append(0)
	add_child(arms)
	select(0)


# --- Getters ---

var data: GunData:
	get:
		return guns[index]
var id: StringName:
	get:
		return data.id
var skin: int:
	get:
		return _skins[index]
var sight: StringName:
	get:
		return StringName(data.sights[_sights[index]])
var mag_ammo: int:
	get:
		return _mags[index]
var reserve_ammo: int:
	get:
		return _reserves[index]
var reloading: bool:
	get:
		return _state == &"reload"
## Whether the reload that runs started with nothing left.
var reload_empty: bool:
	get:
		return _was_empty
## 0 to 1 while a pump or bolt is worked after a shot; 1 when done.
var cycle: float:
	get:
		return _cycle
var holstered: bool:
	get:
		return _state == &"holstered"
var state: StringName:
	get:
		return _state
var aiming: bool:
	get:
		return aim_amount > 0.5


## True when the full-screen scope picture should be drawn.
func scoped() -> bool:
	return aim_amount > 0.92 and GunData.SCOPE_POWER.has(String(sight))


func magnification() -> float:
	return GunData.SCOPE_POWER.get(String(sight), 1.0)


## Multiply the mouse movement by this, so aiming through a zoom stays controllable.
func sensitivity() -> float:
	return tan(deg_to_rad(camera.fov) / 2.0) / tan(deg_to_rad(hip_fov) / 2.0)


## 0 to 1 while reloading (one shell at a time for the shotgun).
func reload_progress() -> float:
	return clampf(_time / data.reload_time, 0.0, 1.0) if _state == &"reload" else 0.0


## Cone of fire in degrees, for the crosshair.
func spread() -> float:
	var move := clampf(_speed / 5.0, 0.0, 1.5) * data.spread_move + (0.0 if _grounded else SPREAD_AIR)
	var hip := (data.spread_hip + move) * (0.75 if _crouched else 1.0) + _bloom
	var aimed := data.spread_aim + (move * 0.25 if data.pellets == 1 else 0.0) + _bloom * 0.25
	if data.pellets > 1:
		aimed = data.spread_aim
		hip = data.spread_hip + _bloom + move * 0.5
	return lerpf(hip, aimed, aim_amount)


# --- Commands ---

func select(to: int) -> void:
	to = posmod(to, guns.size())
	if _rig == null:
		_equip(to)
		return
	if to == (_pending if _pending >= 0 else index) and _state != &"holstered":
		return
	_pending = to
	if _state == &"holstered":
		_equip(to)
	elif _state != &"lower":
		_enter(&"lower")


func next(step: int) -> void:
	select((_pending if _pending >= 0 else index) + step)


func next_sight() -> void:
	if data.sights.size() < 2 or _state == &"reload":
		return
	_sights[index] = (_sights[index] + 1) % data.sights.size()
	_rig.set_sight(sight)
	_play("switch", -4.0)
	switched.emit(id)


func next_skin() -> void:
	var own := data.skins.size()
	for step in own + GunFinishes.IDS.size():
		_skins[index] = (_skins[index] + 1) % (own + GunFinishes.IDS.size())
		if skin < own or GunFinishes.IDS[skin - own] in Settings.values.rewards:
			break
	_rig.set_skin(skin)
	switched.emit(id)


func inspect() -> void:
	if _state == &"ready":
		_enter(&"inspect")


func holster(on: bool) -> void:
	if on and _state != &"holstered":
		_pending = -1
		_enter(&"lower")
	elif not on and (_state == &"holstered" or (_state == &"lower" and _pending < 0)):
		_equip(index)


## Full magazines and reserves again, for a new round.
func refill() -> void:
	for i in guns.size():
		_mags[i] = guns[i].magazine
		_reserves[i] = guns[i].reserve


# --- Frame ---

## Keys of `input`: trigger, aim, reload, sprint, speed, grounded, crouched,
## and optionally look (mouse movement of this frame) and hold_breath.
func update(delta: float, input: Dictionary) -> void:
	_read(delta, input)
	_advance(delta)
	_handle_actions(input)
	_apply_recoil(delta)
	_breathe(delta, input.get("hold_breath", input.get("sprint", false)))
	_pose(delta)
	_animate_parts(delta)
	_smoulder(delta)
	arms.pose(delta, self)


func _read(delta: float, input: Dictionary) -> void:
	var grounded: bool = input.get("grounded", true)
	if grounded and not _grounded:
		_dip = 1.0
		_bloom = minf(_bloom + SPREAD_LAND, 3.0)
	_grounded = grounded
	_speed = input.get("speed", 0.0)
	_crouched = input.get("crouched", false)
	_clock += delta
	var wants_aim: bool = input.get("aim", false) and _state in [&"ready", &"inspect"]
	if wants_aim and _state == &"inspect":
		_enter(&"ready")
	aim_amount = move_toward(aim_amount, float(wants_aim), delta / data.aim_time)
	var sprinting: bool = input.get("sprint", false) and _speed > SPRINT_SPEED and not wants_aim and _grounded and _since_shot > 0.3
	_sprint = move_toward(_sprint, float(sprinting and _state != &"reload"), delta / 0.2)
	var look: Vector2 = input.get("look", Vector2.ZERO)
	_sway = (_sway - look * 0.0003).limit_length(0.035)
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-9.0 * delta))


func _handle_actions(input: Dictionary) -> void:
	var trigger: bool = input.get("trigger", false)
	var pressed := trigger and not _trigger_held
	if pressed and _state == &"inspect":
		_enter(&"ready")
	if pressed and _state == &"reload" and data.single_shells and mag_ammo > 0:
		_stop_shells = true
	if trigger and _state == &"ready" and _cooldown <= 0.0 and _sprint < 0.3 and (data.action == &"auto" or pressed):
		if mag_ammo > 0:
			_fire()
		elif pressed:
			_play("dry", -2.0)
			_start_reload()
	_trigger_held = trigger
	var reload: bool = input.get("reload", false)
	if reload and not _reload_held:
		_start_reload()
	_reload_held = reload


func _advance(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, -delta)
	_since_shot += delta
	if _since_shot > 60.0 / data.shots_per_minute + PATTERN_RESET:
		_burst = 0
	_bloom = maxf(_bloom - delta * (2.0 + _bloom * 4.0), 0.0)
	_time += delta
	match _state:
		&"lower":
			if _time >= LOWER_TIME:
				if _pending >= 0:
					_equip(_pending)
				else:
					_enter(&"holstered")
					_rig.visible = false
		&"raise":
			if _time >= RAISE_TIME:
				_enter(&"ready")
		&"inspect":
			if _time >= INSPECT_TIME:
				_enter(&"ready")
		&"reload":
			_advance_reload()
		&"ready":
			if mag_ammo == 0 and reserve_ammo > 0 and _since_shot > 0.45:
				_start_reload()


func _enter(to: StringName) -> void:
	_state = to
	_time = 0.0


func _equip(to: int) -> void:
	_pending = -1
	if _rig:
		_rig.queue_free()
	index = to
	_rig = GunRig.build(data, skin, sight, true)
	add_child(_rig)
	arms.hold(_rig)
	_cycle = 1.0
	_cycle_ejected = true
	_cooldown = 0.0
	_bloom = 0.0
	_slide = 0.0
	_smoke = 0.0
	aim_amount = 0.0
	_enter(&"raise")
	_play("switch", -6.0)
	switched.emit(id)


# --- Shooting ---

func _fire() -> void:
	_cooldown += 60.0 / data.shots_per_minute
	_mags[index] -= 1
	_since_shot = 0.0
	_shot_count += 1
	if mag_ammo == 0:
		_play("bolt_lock", -4.0)
	_smoke = 1.6 if _burst >= HOT - 1 else _smoke
	var direction := -camera.global_basis.z
	var from := camera.global_position
	var hits := _cast(from, direction)
	_damage(hits, direction)
	_show_shot(hits)
	_recoil()
	_bloom = minf(_bloom + data.bloom, 3.0)
	if data.action in [&"pump", &"bolt"]:
		_cycle = 0.0
		_cycle_ejected = false
	else:
		_eject(false)
		if data.action == &"semi":
			_slide = 1.0
	fired.emit(from, direction, hits)


func _cast(from: Vector3, forward: Vector3) -> Array:
	var space := get_world_3d().direct_space_state
	var cone := deg_to_rad(spread())
	var hits := []
	for i in data.pellets:
		var offset := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * cone
		var direction := (forward + camera.global_basis.x * offset.x + camera.global_basis.y * offset.y).normalized()
		var query := PhysicsRayQueryParameters3D.create(from, from + direction * RANGE, HIT_MASK, exclude)
		query.collide_with_areas = true
		var hit := space.intersect_ray(query)
		var end: Vector3 = hit.position if hit else from + direction * RANGE
		var splash := Effects.water_point(from, end)
		if splash != Vector3.INF:
			hits.append({"position": splash, "normal": Vector3.UP, "collider": null, "surface": &"water", "part": &"", "damage": 0.0})
		elif hit:
			var part := _part_of(hit.collider, hit.shape)
			hits.append({"position": hit.position, "normal": hit.normal, "collider": hit.collider,
				"surface": Effects.surface_of(hit.collider), "part": part,
				"damage": data.damage_at(from.distance_to(hit.position), part)})
		else:
			hits.append({"position": from + direction * RANGE, "normal": -direction, "collider": null,
				"surface": &"", "part": &"", "damage": 0.0})
	return hits


## A hit box says which part it is with the meta "part", on itself or on the shape.
func _part_of(collider: Object, shape: int) -> StringName:
	if collider is CollisionObject3D:
		var owner_node: Object = collider.shape_owner_get_owner(collider.shape_find_owner(shape))
		if owner_node and owner_node.has_meta("part"):
			return owner_node.get_meta("part")
	return collider.get_meta("part", &"body")


## Pellets on the same part of the same body count as one hit.
func _damage(hits: Array, direction: Vector3) -> void:
	var totals := {}
	for hit: Dictionary in hits:
		if hit.collider and hit.collider.has_method("take_hit"):
			var key := [hit.collider, hit.part]
			totals[key] = totals.get(key, 0.0) + hit.damage
	for key: Array in totals:
		if not is_instance_valid(key[0]):
			continue
		var killed: Variant = key[0].take_hit(maxi(roundi(totals[key]), 1), key[1], direction)
		hit_confirmed.emit(key[1], killed == true)
		_play("headshot" if key[1] == &"head" else "hit", -5.0)


func _show_shot(hits: Array) -> void:
	var effects := Effects.of(self)
	var muzzle := muzzle_position()
	_rig.fire_flash()
	if not silenced:
		effects.flash_light(muzzle, 2.2, 0.05)
	_play("shot_silenced" if silenced else "shot_%s" % data.sound_set, 0.0, data.sound_pitch)
	effects.wisp(muzzle, -camera.global_basis.z)
	var tracer := data.action != &"auto" or _shot_count % 2 == 0
	for hit: Dictionary in hits:
		if tracer and (data.pellets == 1 or randf() < 0.4):
			effects.tracer(muzzle, hit.position)
		if hit.surface != &"":
			effects.impact(hit.position, hit.normal, hit.surface, hit.collider)


func muzzle_position() -> Vector3:
	return _as_seen(_rig.muzzle_position())


## A point of the gun as it appears on screen, moved from the gun's view angle to the camera's.
func _as_seen(point: Vector3) -> Vector3:
	var local := camera.global_transform.affine_inverse() * point
	var scale_xy := tan(deg_to_rad(camera.fov) / 2.0) / tan(deg_to_rad(GunRig.VIEW_FOV) / 2.0)
	return camera.global_transform * Vector3(local.x * scale_xy, local.y * scale_xy, local.z)


func _eject(shotgun: bool) -> void:
	var at := Transform3D(global_basis, _as_seen(to_global(data.ejection)))
	Effects.of(self).casing(at, Vector3.ZERO, shotgun)


# --- Recoil and breathing ---

func _recoil() -> void:
	var pattern := data.recoil_pattern
	var tail := mini(pattern.size(), 5)                 # a long burst repeats the end
	var i := _burst if _burst < pattern.size() else pattern.size() - tail + (_burst - pattern.size()) % tail
	_burst += 1
	var steady := (0.75 if _crouched else 1.0) * lerpf(1.0, 0.8, aim_amount)
	var kick := Vector2(pattern[i].x * data.recoil_yaw + randf_range(-0.04, 0.04), pattern[i].y * data.recoil_pitch)
	kick *= deg_to_rad(steady)
	_climb += kick
	_debt += kick * data.recoil_recovery
	_kick = minf(_kick + 1.0, 1.6)
	_kick_side = randf_range(-1.0, 1.0)


func _apply_recoil(delta: float) -> void:
	var turn := _climb * (1.0 - exp(-28.0 * delta))
	_climb -= turn
	if _since_shot > 60.0 / data.shots_per_minute + 0.08 or mag_ammo == 0:
		var back := _debt * (1.0 - exp(-7.0 * delta))
		_debt -= back
		turn -= back
	if turn.length_squared() > 1e-12:
		kicked.emit(turn.y, turn.x)


## Scopes drift with breathing; holding the breath stills them for a few seconds.
func _breathe(delta: float, hold: bool) -> void:
	var held := hold and scoped() and breath > 0.0
	breath = clampf(breath + (-delta if held else delta * 0.6), 0.0, BREATH_TIME)
	var size := 0.0
	if scoped() and not held:
		size = deg_to_rad(0.5) / magnification() * (1.0 if not _crouched else 0.6) * (1.8 if breath < 0.3 else 1.0)
	var target := Vector2(sin(_clock * 1.1) * size, sin(_clock * 2.2) * size * 0.6)
	var next_offset := _breathing.lerp(target, 1.0 - exp(-4.0 * delta))
	var turn := next_offset - _breathing
	_breathing = next_offset
	if turn.length_squared() > 1e-12:
		kicked.emit(turn.y, turn.x)


# --- Reloading ---

func _start_reload() -> void:
	if _state not in [&"ready", &"inspect"] or mag_ammo >= data.magazine or reserve_ammo <= 0:
		return
	_was_empty = mag_ammo == 0
	_stop_shells = false
	_marks.clear()
	_cycle = 1.0
	_enter(&"reload")
	reload_started.emit()


func _advance_reload() -> void:
	if data.single_shells:
		_advance_shells()
		return
	var t := _time / data.reload_time
	if data.action == &"bolt":
		_cue(t, 0.1, "bolt_open")
		_cue(t, 0.4, "shell_load")
		_cue(t, 0.58, "shell_load_2")
		_cue(t, 0.8, "bolt_close")
	else:
		_cue(t, 0.2, "mag_out")
		_cue(t, MAG_IN, "mag_in")
		if _was_empty:
			_cue(t, 0.76, "bolt")
	if t >= MAG_IN and data.action != &"bolt":
		_load()
	if t >= 1.0:
		_load()
		_enter(&"ready")


func _load() -> void:
	var take := mini(data.magazine - mag_ammo, reserve_ammo)
	_mags[index] += take
	_reserves[index] -= take


func _cue(t: float, at: float, sound_name: String) -> void:
	if t >= at and not _marks.has(sound_name):
		_marks[sound_name] = true
		_play(sound_name.trim_suffix("_2").trim_suffix("_open").trim_suffix("_close"), -3.0)


## One shell after another; an empty gun is pumped at the end.
func _advance_shells() -> void:
	if _time < data.reload_time:
		return
	_mags[index] += 1
	_reserves[index] -= 1
	_play("shell_load", -3.0)
	if mag_ammo < data.magazine and reserve_ammo > 0 and not _stop_shells:
		_time = 0.0
		return
	_enter(&"ready")
	if _was_empty:
		_cycle = 0.0
		_cycle_ejected = true
		_cooldown = 0.5


# --- Pose ---

func _pose(delta: float) -> void:
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-12.0 * delta))
	_dip = lerpf(_dip, 0.0, 1.0 - exp(-7.0 * delta))
	_bob = lerpf(_bob, clampf(_speed / 4.0, 0.0, 1.6) * float(_grounded), 1.0 - exp(-8.0 * delta))
	_step += delta * (5.0 + _speed * 1.1) * minf(_speed, 1.0)
	var aim := smoothstep(0.0, 1.0, aim_amount)
	var steady := lerpf(1.0, 0.1, aim)
	var hip := Transform3D(Basis.IDENTITY, data.hip_position + (Vector3(-0.015, 0.01, 0.02) if _crouched else Vector3.ZERO))
	var pose := hip.interpolate_with(data.aim_transform(sight), aim)

	var offset := Vector3(cos(_step) * 0.007, -absf(sin(_step)) * 0.009, 0) * _bob * steady
	offset += Vector3(_sway.x * steady, -_sway.y * steady - _dip * 0.03 * steady, 0)
	offset.y += sin(_clock * 1.7) * 0.0015 * steady
	offset += Vector3(0, _kick * 0.008 * steady, _kick * data.kick_back * lerpf(1.0, 0.6, aim))
	var angles := Vector3(-_sway.y * steady, _sway.x * 1.4 * steady, _sway.x * 0.8 * steady + cos(_step) * 0.01 * _bob * steady)
	angles += Vector3(deg_to_rad(data.kick_up) * _kick * lerpf(1.0, 0.12, aim), 0, _kick_side * _kick * 0.02 * steady)

	var sprint := smoothstep(0.0, 1.0, _sprint)
	offset = offset.lerp(Vector3(-0.07, -0.05, 0.08) + offset * 2.0, sprint)
	angles = angles.lerp(Vector3(-0.28, 0.75, 0.15) if data.kind == &"rifle" else Vector3(0.55, 0.2, 0.1), sprint)

	var extra := _state_pose()
	position = pose.origin + offset + extra[0]
	basis = Basis.from_euler(angles + extra[1]) * pose.basis
	var zoomed := hip_fov
	var target_fov := data.aim_fov
	if GunData.SCOPE_POWER.has(String(sight)):
		target_fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(hip_fov) / 2.0) / magnification()))
	zoomed = lerpf(hip_fov, target_fov, aim)
	camera.fov = zoomed * (1.0 + _kick * 0.012 * Settings.values.shake)
	if _rig:
		_rig.visible = not scoped() and _state != &"holstered"


## Extra position and angles for switching, reloading and inspecting.
func _state_pose() -> Array[Vector3]:
	var low := 0.0
	match _state:
		&"lower":
			low = smoothstep(0.0, LOWER_TIME, _time)
		&"raise":
			low = 1.0 - smoothstep(0.0, RAISE_TIME, _time)
		&"holstered":
			low = 1.0
	var move := Vector3(0, -0.22, 0.05) * low
	var turn := Vector3(-0.8, 0.3, 0) * low
	if _state == &"reload":
		var total := data.reload_time
		var into := smoothstep(0.0, 0.25, _time)
		var out := 1.0 if data.single_shells else 1.0 - smoothstep(total * 0.82, total, _time)
		var weight := into * out
		var rifle := data.kind == &"rifle"
		# Lift it towards the middle and roll it, so the magazine well shows.
		move += (Vector3(-0.09, 0.12 if rifle else 0.08, -0.03) + data.reload_shift) * weight
		turn += Vector3(0.2, 0.3, -0.65 if rifle else 0.45) * weight
		if data.single_shells:
			var push := sin(PI * clampf(_time / total, 0.0, 1.0))
			move += Vector3(0, 0.012, -0.01) * push
		else:
			var t := _time / total
			var slap := _bump(t, 0.62, 0.7) + (_bump(t, 0.76, 0.86) if _was_empty else 0.0)
			move += Vector3(0, 0.02, 0.015) * slap
			turn.x += 0.08 * slap
	elif _state == &"inspect":
		var weight := smoothstep(0.0, 0.5, _time) * (1.0 - smoothstep(INSPECT_TIME - 0.5, INSPECT_TIME, _time))
		var flip := smoothstep(1.5, 2.2, _time)
		move += Vector3(-0.1, 0.05, 0.02) * weight
		turn += Vector3(0.1 + 0.15 * flip, lerpf(0.85, -0.45, flip), lerpf(0.35, -0.8, flip)) * weight
	return [move, turn]


func _bump(t: float, from: float, to: float) -> float:
	return sin(PI * clampf(inverse_lerp(from, to, t), 0.0, 1.0))


# --- Moving parts ---

func _animate_parts(delta: float) -> void:
	var t := _time / data.reload_time if _state == &"reload" else 1.0
	_animate_magazine(t)
	_advance_cycle(delta)
	if data.action == &"bolt":
		var open := smoothstep(0.08, 0.2, t) * (1.0 - smoothstep(0.78, 0.9, t)) if _state == &"reload" else 0.0
		_set_bolt(maxf(open, smoothstep(0.1, 0.45, _cycle) * (1.0 - smoothstep(0.55, 0.9, _cycle))))
	elif _rig.parts.has(&"bolt"):
		var pull := float(mag_ammo == 0)
		if _state == &"reload" and _was_empty:        # held back, pulled once more and let go
			pull = 1.0 + _bump(t, 0.68, 0.76) * 0.25 if t < 0.76 else 1.0 - smoothstep(0.76, 0.8, t)
		_rig.parts[&"bolt"].position.z = pull * 0.07
	if _rig.parts.has(&"pump"):
		_rig.parts[&"pump"].position.z = _bump(_cycle, 0.1, 0.9) * 0.09
	if _rig.parts.has(&"slide"):
		_slide = move_toward(_slide, 0.0, delta * 9.0)
		var locked := mag_ammo == 0 and not (_state == &"reload" and t > 0.76)
		_rig.parts[&"slide"].position.z = 0.032 * (1.0 if locked else _slide)


func _advance_cycle(delta: float) -> void:
	if _cycle >= 1.0:
		return
	var before := _cycle
	_cycle += delta / clampf(60.0 / data.shots_per_minute - 0.15, 0.4, 1.0) if _since_shot > 0.12 else 0.0
	if before == 0.0 and _cycle > 0.0:
		_play("pump" if data.action == &"pump" else "bolt_cycle", -3.0)
	if _cycle >= 0.45 and not _cycle_ejected:
		_cycle_ejected = true
		_eject(data.action == &"pump")


## The bolt handle lifts around the barrel's line, then slides back.
func _set_bolt(open: float) -> void:
	if not _rig.parts.has(&"bolt"):
		return
	var pivot := Vector3(0, data.muzzle.y, 0)
	var turn := Basis(Vector3.BACK, smoothstep(0.0, 0.4, open) * 1.1)
	var slide := Vector3(0, 0, smoothstep(0.4, 1.0, open) * 0.08)
	_rig.parts[&"bolt"].transform = Transform3D(turn, pivot - turn * pivot + slide)


func _animate_magazine(t: float) -> void:
	if not _rig.parts.has(&"mag"):
		return
	var mag: Node3D = _rig.parts[&"mag"]
	var away := smoothstep(0.18, 0.36, t) * (1.0 - smoothstep(0.44, 0.63, t))
	mag.position = data.magazine_exit * away
	mag.visible = not (t > 0.36 and t < 0.44)


## After a long burst the barrel smokes for a moment.
func _smoulder(delta: float) -> void:
	if _smoke <= 0.0 or _since_shot < 0.25:
		return
	_smoke -= delta
	_puff -= delta
	if _puff <= 0.0:
		_puff = 0.12
		Effects.of(self).wisp(muzzle_position(), Vector3.UP)


func _play(sound_name: String, volume := 0.0, pitch := 1.0) -> void:
	Effects.of(self).sound(sound_name, null, volume, pitch)
