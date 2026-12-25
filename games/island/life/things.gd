extends Node3D
## Puts the things that react around the island. Each stands on the floor found under its spot.

const Drum := preload("res://life/things/drum.gd")
const TempleBell := preload("res://life/things/temple_bell.gd")
const Swing := preload("res://life/things/swing.gd")
const Fireworks := preload("res://life/things/fireworks.gd")
const Food := preload("res://life/things/food.gd")
const WaterEdge := preload("res://life/things/water_edge.gd")
const Radio := preload("res://life/things/radio.gd")
const Gate := preload("res://life/things/gate.gd")
const Lamp := preload("res://zones/home/switch_lamp.gd")
const Thing := preload("res://life/thing.gd")

## [name, place, x, z, way it faces in degrees]
const DRUMS := [["DrumBazaar", "bazaar", 6.5, -18.6, 0], ["DrumJapan", "japan", 8.0, 12.0, 45]]
const SWINGS := [["SwingVillage", "bangla", -14.0, -22.0, 90], ["SwingBazaar", "bazaar", 24.0, -20.0, 0]]
const LAMPS := [["LampTea", "bazaar", -55.5, 4.6], ["LampRamen", "bazaar", -55.0, -4.6], ["LampStage", "bazaar", -6.5, -18.8],
	["LampStall", "bangla", 6.6, 11.2], ["LampTeahouse", "japan", 17.0, 34.0]]
## [dish, place, x, z, colour]
const FOOD := [["fuchka", "bazaar", 3.4, 19.6, Color(0.75, 0.55, 0.22)], ["jilapi", "bazaar", 9.4, 19.0, Color(0.95, 0.5, 0.05)],
	["sweets", "bazaar", -26.0, 4.7, Color(0.9, 0.85, 0.7)], ["dango", "bazaar", -39.0, -4.7, Color(0.85, 0.6, 0.55)],
	["taiyaki", "bazaar", 41.0, -4.7, Color(0.62, 0.36, 0.12)], ["noodles", "japan", -11.2, 8.0, Color(0.85, 0.72, 0.4)],
	["rice balls", "japan", 8.9, -9.3, Color(0.92, 0.92, 0.86)]]
## [what, x, z, x and z of where it lands, water height] in the island's space
const WATER := [[&"stone", 81.6, 42.6, 88.0, 39.0, 0.0], [&"lantern", 81.6, 46.0, 87.5, 49.0, 0.0],
	[&"petals", -392.4, 432.7, -387.5, 431.4, 0.0], [&"lantern", -392.9, 434.6, -388.0, 433.8, 0.0],
	[&"stone", -276.3, 556.3, -270.5, 553.0, 0.0], [&"petals", -278.0, -341.3, -278.0, -337.6, 34.12]]
const RADIO := Vector2(-308.9, 497.6)
const BELL := Vector2(277.0, -292.0)
const FIREWORKS := Vector2(-29.0, 7.5)
const GATE := Vector2(-62.0, -1.0)
const SEEN_FROM := 120.0                 # times its length
const SHADOW_FROM := 0.8                 # metres


func _ready() -> void:
	# the floors under the things must be there first
	await get_tree().physics_frame
	await get_tree().physics_frame
	for d: Array in DRUMS:
		_stand(Drum.new(), d[0], _at(d[1], d[2], d[3]), d[4])
	for s: Array in SWINGS:
		_stand(Swing.new(), s[0], _at(s[1], s[2], s[3]), s[4])
	for l: Array in LAMPS:
		var post := Node3D.new()
		post.name = l[0] + "Post"
		add_child(post)
		post.global_position = _floor(_at(l[1], l[2], l[3]))
		Thing.rod(post, 0.035, 1.15, Vector3(0, 0.575, 0), Thing.DARK)
		Thing.rod(post, 0.16, 0.04, Vector3(0, 0.02, 0), Thing.DARK)
		var lamp := Lamp.new()
		lamp.name = l[0]
		lamp.size = Vector3(0.45, 0.6, 0.45)
		lamp.position = post.position + Vector3.UP * 1.32
		add_child(lamp)
	for f: Array in FOOD:
		var food := Food.new()
		food.dish = f[0]
		food.colour = f[4]
		_stand(food, "Food_" + f[0].replace(" ", "_"), _at(f[1], f[2], f[3]), 0)
	for i in WATER.size():
		var w: Array = WATER[i]
		var edge := WaterEdge.new()
		edge.what = w[0]
		edge.target = Vector3(w[3], w[5], w[4])
		_stand(edge, "Water%d" % i, Vector2(w[1], w[2]), 0)
	_stand(Radio.new(), "Radio", RADIO, 38)
	_stand(TempleBell.new(), "PagodaBell", BELL, -40)
	_stand(Fireworks.new(), "Fireworks", FIREWORKS, 0)
	_stand(Gate.new(), "Garden", GATE, 90)
	await get_tree().process_frame
	for part: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		_limit(part)


## They are built of many small parts: each is drawn only as far as it can be seen, and the smallest cast no shadow.
func _limit(part: GeometryInstance3D) -> void:
	var size := (part.global_transform * part.get_aabb()).get_longest_axis_size()
	var seen := clampf(size * SEEN_FROM, 25.0, 250.0)
	part.visibility_range_end = minf(part.visibility_range_end, seen) if part.visibility_range_end > 0.0 else seen
	if size < SHADOW_FROM:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _at(place: String, x: float, z: float) -> Vector2:
	var pos: Array = Places.layout.zones[place].pos
	return Vector2(pos[0] + x, pos[1] + z)


## The floor under a point, looked for from a little above the ground there.
func _floor(at: Vector2) -> Vector3:
	var ground := Terrain.current.height_at(at.x, at.y)
	for id: String in Places.layout.zones:
		var zone: Dictionary = Places.layout.zones[id]
		if at.distance_to(Vector2(zone.pos[0], zone.pos[1])) < zone.radius:
			ground = zone.y
	var from := Vector3(at.x, maxf(ground, 0.0) + 2.3, at.y)
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 8.0, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position if hit else Vector3(at.x, ground, at.y)


func _stand(thing: Node3D, id: String, at: Vector2, yaw: float) -> void:
	thing.name = id
	thing.position = _floor(at)
	thing.rotation.y = deg_to_rad(yaw)
	add_child(thing)
