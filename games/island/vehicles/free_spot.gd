class_name FreeSpot
extends RefCounted
## Finds places where a person or a vehicle can be put down without ending up in something.

const PERSON := Vector3(0.8, 1.7, 0.8)
const CAR := Vector3(2.4, 1.6, 4.8)
const NONE := Vector3.INF


static func clear(world: World3D, at: Vector3, size: Vector3, yaw: float, own: Array[RID]) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size
	query.shape = box
	query.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * (size.y / 2.0 + 0.25))
	query.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PLAYER
	query.exclude = own
	return world.direct_space_state.intersect_shape(query, 1).is_empty()


## The floor under `at`, looking from a little above it, or NONE where there is nothing near.
static func floor_under(world: World3D, at: Vector3, own: Array[RID]) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 6.0, Layers.WORLD, own)
	var hit := world.direct_space_state.intersect_ray(ray)
	return hit.position if hit else NONE


## The nearest free point of the road net, facing along the road and as near to `heading` as it goes.
## Returns a Transform3D whose origin is NONE when every road within `far` is taken.
static func road(world: World3D, from: Vector3, size: Vector3, heading: Vector3, own: Array[RID], far := INF) -> Transform3D:
	var near: Array = []
	for line: PackedVector3Array in Roads.current.lines.values():
		for i in line.size():
			var d := Vector2(line[i].x - from.x, line[i].z - from.z).length()
			if d < far:
				near.append([d, line, i])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for spot: Array in near.slice(0, 400):
		var line: PackedVector3Array = spot[1]
		var i: int = spot[2]
		var way := ((line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]) * Vector3(1, 0, 1)).normalized()
		if way.dot(heading) < 0.0:
			way = -way
		var yaw := atan2(way.x, way.z)
		for side: float in [0.0, 1.6, -1.6]:
			var floor_ := floor_under(world, line[i] + way.cross(Vector3.UP) * side, own)
			if floor_ != NONE and floor_.y > Water.LEVEL and clear(world, floor_, size, yaw, own):
				return Transform3D(Basis(Vector3.UP, yaw), floor_ + Vector3.UP * 0.15)
	return Transform3D(Basis.IDENTITY, NONE)


## Flat dry open ground `from_` to `to` metres round a point, for people or vehicles away from the roads.
static func ground(world: World3D, round_: Vector3, size: Vector3, from_: float, to: float, own: Array[RID]) -> Vector3:
	var r := from_
	while r <= to:
		for k in 16:
			var turn := TAU * k / 16.0
			var at := floor_under(world, round_ + Vector3(cos(turn), 0, sin(turn)) * r, own)
			if at == NONE or at.y < Water.LEVEL or not clear(world, at, size, 0.0, own):
				continue
			var level := true
			for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var under := floor_under(world, at + Vector3(corner.x * size.x * 0.45, 0, corner.y * size.z * 0.45), own)
				level = level and under != NONE and absf(under.y - at.y) < 0.55
			# a wall between would leave the person on the far side of it
			var ray := PhysicsRayQueryParameters3D.create(round_ + Vector3.UP * 1.1, at + Vector3.UP * 1.1, Layers.WORLD, own)
			if level and world.direct_space_state.intersect_ray(ray).is_empty():
				return at
		r += 1.0
	return NONE


## Water deep enough for a boat, nearest first.
static func water(world: World3D, from: Vector3, own: Array[RID]) -> Vector3:
	for ring in 60:
		for k in maxi(ring * 4, 1):
			var turn := TAU * k / maxi(ring * 4, 1)
			var at := from + Vector3(cos(turn), 0, sin(turn)) * ring * 2.0
			at.y = Water.LEVEL
			var deep := Terrain.current.height_at(at.x, at.z) < Water.LEVEL - 1.0 and Terrain.current.height_at(at.x + 2.5, at.z) < Water.LEVEL - 0.6
			if deep and clear(world, at, Vector3(2.4, 0.8, 4.0), 0.0, own):
				return at
	return NONE
