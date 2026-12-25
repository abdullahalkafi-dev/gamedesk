extends SceneTree
## Loads every script, shader, material and scene and reports the ones that fail. Takes a few seconds.
## godot --headless --path games/island -s tests/load_test.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var failed := 0
	var files: Array[String] = []
	_collect("res://", files)
	for file in files:
		var thing := load(file)
		if thing == null or (thing is GDScript and not thing.can_instantiate()):
			print("FAIL  ", file)
			failed += 1
	print("%d files loaded, %s" % [files.size(), "ALL PASSED" if failed == 0 else "%d FAILED" % failed])
	quit(failed)


func _collect(folder: String, files: Array[String]) -> void:
	for name in DirAccess.get_files_at(folder):
		if name.get_extension() in ["gd", "gdshader", "tres", "tscn"]:
			files.append(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		if name not in ["art", "tests", "build", ".godot"]:
			_collect(folder.path_join(name), files)
