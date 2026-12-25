extends StaticBody3D
## What players walk on in the tower: the winding stair as one smooth slope, the landing and the gallery floor.

const TURNS := 6
const BOTTOM := 0.3
const TOP := 18.0
const START := PI + 0.55            ## angle of the first step, just past the door
const COLUMN := 0.3
const INNER_BOTTOM := 3.0
const INNER_TOP := 2.2
const LANDING := 0.28 * TAU
const LAMP_ROOM := 2.3
const GALLERY := 3.65
const SLICES := 24


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta("surface", &"metal")
	var faces := PackedVector3Array()
	var rise := (TOP - BOTTOM) / TURNS
	for i in TURNS * SLICES:
		var a := START + TAU * i / SLICES
		var b := START + TAU * (i + 1) / SLICES
		var low := BOTTOM + rise * i / SLICES
		var high := BOTTOM + rise * (i + 1) / SLICES
		var out := lerpf(INNER_BOTTOM, INNER_TOP, (low - BOTTOM) / (TOP - BOTTOM))
		_quad(faces, a, b, COLUMN, out, low, high)
	var end := START + TAU * TURNS
	for i in 8:
		_quad(faces, end + LANDING * i / 8.0, end + LANDING * (i + 1) / 8.0, COLUMN, LAMP_ROOM, TOP, TOP)
	for i in 32:
		_quad(faces, TAU * i / 32.0, TAU * (i + 1) / 32.0, LAMP_ROOM - 0.02, GALLERY, TOP, TOP)
	var solid := ConcavePolygonShape3D.new()
	solid.backface_collision = true
	solid.set_faces(faces)
	var shape := CollisionShape3D.new()
	shape.shape = solid
	add_child(shape)


func _quad(faces: PackedVector3Array, a: float, b: float, inner: float, outer: float, low: float, high: float) -> void:
	var p := [Vector3(cos(a) * inner, low, sin(a) * inner), Vector3(cos(a) * outer, low, sin(a) * outer),
		Vector3(cos(b) * outer, high, sin(b) * outer), Vector3(cos(b) * inner, high, sin(b) * inner)]
	faces.append_array([p[0], p[1], p[2], p[0], p[2], p[3]])
