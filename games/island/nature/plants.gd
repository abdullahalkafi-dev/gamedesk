class_name Plants
## The table of all plants and rocks, and their meshes. Level 0 is near, 1 middle, 2 far.

const FOLDER := "res://nature/meshes/"

static var _cache := {}


static func mesh(id: String, level: int) -> Mesh:
	var path := "%s%s_%d.res" % [FOLDER, id, level]
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]
