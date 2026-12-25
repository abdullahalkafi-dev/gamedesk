class_name HiddenRelic
extends Node3D
## One relic in its hiding place: the model, the thing to pick up, a glint and a soft chime when a player is near.

const HEAR := 12.0
const CHIME_EVERY := 6.0
const SEEN_WITHIN := 45.0

var id := ""
var interactable: Interactable

var _wait := randf() * CHIME_EVERY
var _chime := AudioStreamPlayer3D.new()

static var _glint: Texture2D


func setup(relic: String) -> void:
	id = relic
	name = "Relic_" + relic
	position = ExplorationSpots.SPOTS[relic].at


static func bounds(model: Node3D) -> AABB:
	var box := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	return box


func _ready() -> void:
	var model := Relics.make(id)
	add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = SEEN_WITHIN
	var box := bounds(model)

	var glint := Sprite3D.new()
	glint.texture = _glint_texture()
	glint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glint.pixel_size = 0.0022
	glint.modulate = Color(1.0, 0.85, 0.5, 0.8)
	glint.position.y = box.end.y + 0.12
	glint.visibility_range_end = SEEN_WITHIN
	add_child(glint)

	interactable = Interactable.new()
	interactable.name = "Use"
	interactable.prompt = "Take"
	interactable.position.y = maxf(box.get_center().y, 0.2)
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.45
	shape.shape = ball
	interactable.add_child(shape)
	add_child(interactable)

	_chime.stream = ExplorationSounds.stream("relic_near")
	_chime.volume_db = -8.0
	_chime.unit_size = 4.0
	_chime.max_distance = HEAR * 2.0
	_chime.position.y = 0.4
	add_child(_chime)


func set_shown(shown: bool) -> void:
	visible = shown
	interactable.enabled = shown
	set_process(shown)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHIME_EVERY
	if Player.mine and Player.mine.global_position.distance_to(global_position) < HEAR:
		_chime.play()


static func _glint_texture() -> Texture2D:
	if _glint == null:
		var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var p := Vector2(x - 31.5, y - 31.5) / 31.5
				var star := maxf(0.0, 1.0 - p.length() * 3.0) + maxf(0.0, 1.0 - absf(p.x) * 14.0 - absf(p.y)) + maxf(0.0, 1.0 - absf(p.y) * 14.0 - absf(p.x))
				image.set_pixel(x, y, Color(1, 1, 1, clampf(star, 0.0, 1.0)))
		_glint = ImageTexture.create_from_image(image)
	return _glint
