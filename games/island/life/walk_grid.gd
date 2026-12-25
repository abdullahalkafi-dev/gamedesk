class_name WalkGrid
extends RefCounted
## Where a person can walk in one place: a grid of free cells found by looking at the island's solid things,
## so that ways never lead through walls or water. It is filled a few cells at a time.

const CELL := 0.8
const RADIUS := 0.32
const TALL := 1.7
const LOOK_FROM := 2.3                 # metres above the place's ground the floor is looked for, under the eaves
const STEP_UP := 0.7                   # floors farther than this above or below the place's ground are not walked
const WADE := 0.15                     # floors deeper under the sea than this are water

var ready := false
var origin := Vector3.ZERO             # of the place; `area` is measured from it
var area := Rect2()

var _grid := AStarGrid2D.new()
var _size := Vector2i.ZERO
var _done := 0
var _query := PhysicsShapeQueryParameters3D.new()


func _init(at: Vector3, within: Rect2) -> void:
	origin = at
	area = within
	_size = Vector2i((within.size / CELL).ceil())
	_grid.region = Rect2i(Vector2i.ZERO, _size)
	_grid.cell_size = Vector2.ONE * CELL
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = TALL - 0.35
	_query.shape = capsule
	_query.collision_mask = Layers.WORLD


## Looks at the next `cells` cells. True when all are known.
func fill(space: PhysicsDirectSpaceState3D, cells: int) -> bool:
	var total := _size.x * _size.y
	for i in mini(cells, total - _done):
		var id := Vector2i(_done % _size.x, _done / _size.x)
		_grid.set_point_solid(id, not _free(space, _middle(id)))
		_done += 1
	ready = _done >= total
	return ready


## The floor under a point of the place, or INF where nobody walks.
func floor_at(space: PhysicsDirectSpaceState3D, at: Vector2) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, origin.y + LOOK_FROM, at.y), Vector3(at.x, origin.y - 4.0, at.y), Layers.WORLD)
	var hit := space.intersect_ray(ray)
	return float(hit.position.y) if hit else INF


func is_free(at: Vector2) -> bool:
	var id := _cell(at)
	return _grid.region.has_point(id) and not _grid.is_point_solid(id)


## Corners of the way from one point to another, both on the ground plane, or empty when there is none.
func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := _open_near(_cell(from))
	var b := _open_near(_cell(to))
	var out := PackedVector2Array()
	if a.x < 0 or b.x < 0:
		return out
	var cells := _grid.get_id_path(a, b)
	if cells.is_empty():
		return out
	var at := 0
	while at < cells.size() - 1:
		var next := cells.size() - 1
		while next > at + 1 and not _straight(cells[at], cells[next]):
			next -= 1
		out.append(_middle(cells[next]))
		at = next
	out.append(to)
	return out


func _free(space: PhysicsDirectSpaceState3D, at: Vector2) -> bool:
	var floor_ := floor_at(space, at)
	if floor_ == INF or absf(floor_ - origin.y) > STEP_UP or floor_ < Water.LEVEL - WADE:
		return false
	_query.transform.origin = Vector3(at.x, floor_ + 0.35 + (TALL - 0.35) / 2.0, at.y)
	return space.intersect_shape(_query, 1).is_empty()


func _cell(at: Vector2) -> Vector2i:
	return Vector2i(((at - Vector2(origin.x, origin.z) - area.position) / CELL).floor())


func _middle(id: Vector2i) -> Vector2:
	return Vector2(origin.x, origin.z) + area.position + (Vector2(id) + Vector2.ONE * 0.5) * CELL


func _open_near(id: Vector2i) -> Vector2i:
	for ring in 5:
		for y in range(-ring, ring + 1):
			for x in range(-ring, ring + 1):
				var near := id + Vector2i(x, y)
				if _grid.region.has_point(near) and not _grid.is_point_solid(near):
					return near
	return Vector2i(-1, -1)


func _straight(a: Vector2i, b: Vector2i) -> bool:
	var steps := int((Vector2(b - a).length() * 3.0)) + 1
	for i in steps + 1:
		var p := Vector2(a).lerp(Vector2(b), float(i) / steps)
		for off: Vector2 in [Vector2(-0.25, -0.25), Vector2(0.25, 0.25), Vector2(-0.25, 0.25), Vector2(0.25, -0.25)]:
			if _grid.is_point_solid(Vector2i((p + off + Vector2(0.5, 0.5)).floor())):
				return false
	return true
