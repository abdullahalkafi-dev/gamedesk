extends RefCounted
## Questions about a hiding place: what it stands on, whether it is inside something, and whether a player can get there.

const CELL := 0.5
const ESCAPE := 16.0          # metres from the spot: open country
const CLIMB := 1.7
const WORLD := 1
const SWIM_FLOOR := -1.4

var space: PhysicsDirectSpaceState3D
var terrain: Node3D


func _init(space_: PhysicsDirectSpaceState3D, terrain_: Node3D) -> void:
	space = space_
	terrain = terrain_


## Height of the first solid thing below `from`, or -INF.
func floor_below(from: Vector3, length := 8.0) -> float:
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * length, WORLD)
	var hit := space.intersect_ray(ray)
	return hit.position.y if hit else -INF


func blocked(shape: Shape3D, at: Vector3) -> bool:
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape
	ask.transform.origin = at
	ask.collision_mask = WORLD
	return not space.intersect_shape(ask, 1).is_empty()


## Nothing solid where the relic itself is.
func room_for(at: Vector3) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(0.24, 0.2, 0.24)
	return not blocked(box, at + Vector3.UP * 0.16)


func _fits(at: Vector3) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = 0.28
	body.height = 1.1
	return not blocked(body, at + Vector3.UP * 1.05)


## A place to stand within reach that sees the spot and leads out into open country.
func reachable(at: Vector3) -> bool:
	if at.y < SWIM_FLOOR:      # on a river or pond bed: dive to it through open water
		return floor_below(Vector3(at.x, 0.5, at.z), 20.0) < at.y + 0.1 and _leads_out(Vector3(at.x, SWIM_FLOOR, at.z))
	for ring: float in [1.0, 1.6, 0.6, 2.2]:
		for i in 12:
			var side := at + Vector3(cos(TAU * i / 12.0), 0, sin(TAU * i / 12.0)) * ring
			var floor_y := floor_below(Vector3(side.x, at.y + 1.0, side.z), 3.0)
			if floor_y == -INF or floor_y < at.y - 2.0 or not _fits(Vector3(side.x, floor_y, side.z)):
				continue
			var sight := PhysicsRayQueryParameters3D.create(Vector3(side.x, floor_y + 1.55, side.z), at + Vector3.UP * 0.22, WORLD)
			if space.intersect_ray(sight).is_empty() and _leads_out(Vector3(side.x, floor_y, side.z)):
				return true
	return false


func _leads_out(start: Vector3) -> bool:
	var seen := {Vector2i.ZERO: true}
	var queue: Array = [[Vector2i.ZERO, start.y]]
	var head := 0
	while head < queue.size() and head < 4000:
		var cell: Vector2i = queue[head][0]
		var high: float = queue[head][1]
		head += 1
		var here := Vector2(start.x, start.z) + Vector2(cell) * CELL
		if Vector2(cell).length() * CELL > ESCAPE and (high - terrain.height_at(here.x, here.y) < 0.4 or high <= SWIM_FLOOR + 0.1):
			return true
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + step
			if seen.has(next):
				continue
			var p := Vector2(start.x, start.z) + Vector2(next) * CELL
			var floor_y := floor_below(Vector3(p.x, high + CLIMB, p.y), CLIMB * 2.0 + 0.2)
			if terrain.height_at(p.x, p.y) < SWIM_FLOOR and floor_y < SWIM_FLOOR:
				floor_y = SWIM_FLOOR
			if floor_y == -INF or absf(floor_y - high) > CLIMB or not _fits(Vector3(p.x, floor_y, p.y)):
				continue
			seen[next] = true
			queue.append([next, floor_y])
	return false
