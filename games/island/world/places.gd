class_name Places
extends Node3D
## Puts every place from layout.json that has a scene (zones/<id>/<id>.tscn) on the island and joins its still meshes.

## How much of the joining is done, 0 to 1, for a loading bar. The game is playable all along.
signal loading_progress(share: float)

static var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/layout.json"))
const LOOK_EVERY := 0.2
## Off only to compare with the plain places.
static var merging := true
static var current: Places

var loading := false

var _merge: ZoneMerge
var _task := -1
var _progress := -1.0
var _wait := 0.0


func _ready() -> void:
	current = self
	Effects.prepare()
	for id: String in layout.zones:
		var path := "res://zones/%s/%s.tscn" % [id, id]
		if ResourceLoader.exists(path):
			var place: Node3D = (load(path) as PackedScene).instantiate()
			place.position = position_of(id)
			add_child(place)
	set_process(false)
	# After the rest of the island has loaded its textures.
	Graphics.fit_textures.call_deferred()
	if merging:
		_merge = ZoneMerge.new(get_children())
		if _merge.count() > 0:
			loading = true
			await _merge.prepare(self)
			_task = WorkerThreadPool.add_group_task(_merge.build, _merge.count())
			set_process(true)


func _process(delta: float) -> void:
	if not loading:
		_wait -= delta
		var camera := get_viewport().get_camera_3d()
		if _wait <= 0.0 and camera:
			_wait = LOOK_EVERY
			_merge.look(camera)
		return
	if _task >= 0:
		var progress := float(WorkerThreadPool.get_group_processed_element_count(_task)) / _merge.count()
		if progress != _progress:
			_progress = progress
			loading_progress.emit(progress * 0.9)
		if not WorkerThreadPool.is_group_task_completed(_task):
			return
		_finish()
	if _merge.show():
		loading = false
		set_process(DisplayServer.get_name() != "headless")
		loading_progress.emit(1.0)


func _exit_tree() -> void:
	_finish()


func _finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1


static func position_of(id: String) -> Vector3:
	var zone: Dictionary = layout.zones[id]
	return Vector3(zone.pos[0], zone.y, zone.pos[1])
