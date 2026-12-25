extends Interactable
## A door leaf that slides along its wall or swings on its edge, the same for every player.

const SLIDE := 1.12
const SWING := 1.75
const SECONDS := 0.55

var mesh: Mesh
var swing := false
var direction := 1.0

var _leaf: AnimatableBody3D
var _tween: Tween


func _ready() -> void:
	states = 2
	prompt = "Open"
	super()
	var reach := CollisionShape3D.new()
	reach.shape = BoxShape3D.new()
	reach.shape.size = Vector3(1.25, 2.15, 0.34)
	reach.position.y = 1.08
	add_child(reach)
	_leaf = AnimatableBody3D.new()
	_leaf.sync_to_physics = false
	_leaf.collision_mask = 0
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.visibility_range_end = 90.0
	var solid := CollisionShape3D.new()
	solid.shape = BoxShape3D.new()
	solid.shape.size = Vector3(1.22, 2.15, 0.07)
	solid.position.y = 1.08
	var hinge := 0.6 * direction if swing else 0.0
	_leaf.position.x = hinge
	view.position.x = -hinge
	solid.position.x = -hinge
	_leaf.add_child(view)
	_leaf.add_child(solid)
	add_child(_leaf)
	keep_clear([solid])
	state_changed.connect(_move)


func _move(value: int, instant: bool) -> void:
	prompt = "Close" if value else "Open"
	var property := "rotation:y" if swing else "position:x"
	var target := value * (SWING if swing else SLIDE) * direction
	if _tween:
		_tween.kill()
	if instant:
		_leaf.set_indexed(property, target)
		return
	var sound := "shoji" if not swing else "door_open" if value else "door_close"
	ThingSound.play(self, sound, -6.0, Vector3.UP)
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_leaf, property, target, SECONDS)
