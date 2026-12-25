class_name IslandMotif
extends Control
## The island's small ornaments: a running stitch as on a nakshi kantha, and sakura blossoms.

enum Kind { BORDER, DIVIDER }

const INSET := 9.0
const STITCH := 9.0
const BLOSSOM := Color("f2a0b8")
const HEART := Color("e8b04b")
const THREAD := Color(0.91, 0.69, 0.29, 0.5)

var kind := Kind.BORDER


func _init(which := Kind.BORDER) -> void:
	kind = which
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if which == Kind.DIVIDER:
		custom_minimum_size.y = 18.0


func _draw() -> void:
	if kind == Kind.DIVIDER:
		var middle := size.y / 2.0
		_blossom(Vector2(9, middle), 8.0, 0.0)
		draw_dashed_line(Vector2(24, middle), Vector2(size.x, middle), THREAD, 2.0, STITCH)
		return
	var inner := Rect2(Vector2(INSET, INSET), size - Vector2(INSET, INSET) * 2.0)
	var corners := [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	for i in 4:
		var from: Vector2 = corners[i]
		var to: Vector2 = corners[(i + 1) % 4]
		var way := from.direction_to(to) * 14.0
		draw_dashed_line(from + way, to - way, THREAD, 1.5, STITCH)
	for i in [0, 2, 3]:                                     # a small cross stitch in three corners
		var at: Vector2 = corners[i]
		draw_line(at - Vector2(4, 4), at + Vector2(4, 4), THREAD, 1.5, true)
		draw_line(at - Vector2(4, -4), at + Vector2(4, -4), THREAD, 1.5, true)
	_blossom(Vector2(size.x - 24, 22), 14.0, 0.3)            # and a spray of blossom in the fourth
	_blossom(Vector2(size.x - 49, 13), 8.0, 1.1)
	_blossom(Vector2(size.x - 13, 45), 7.0, 0.7)


## Five petals with a notch at the tip.
func _blossom(at: Vector2, radius: float, turn: float) -> void:
	for petal in 5:
		var angle := turn + TAU * petal / 5.0
		var points := PackedVector2Array([at])
		for step: Array in [[-0.55, 0.65], [-0.34, 1.0], [0.0, 0.8], [0.34, 1.0], [0.55, 0.65]]:
			points.append(at + Vector2.from_angle(angle + step[0]) * radius * step[1])
		draw_colored_polygon(points, BLOSSOM)
	draw_circle(at, radius * 0.22, HEART, true, -1.0, true)
