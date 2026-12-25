@tool
extends EditorScenePostImport
## Assigns worn surfaces and batches repeated port meshes.

const TEX := "res://textures/"
const FOLDER := "res://zones/port/"
const PAINT := {
	"red": Color(0.64, 0.19, 0.12), "blue": Color(0.17, 0.35, 0.55),
	"green": Color(0.24, 0.43, 0.31), "cream": Color(0.83, 0.79, 0.65),
	"yellow": Color(0.93, 0.69, 0.16), "teal": Color(0.12, 0.43, 0.45),
	"white": Color(0.90, 0.89, 0.82), "orange": Color(0.90, 0.39, 0.11),
}
## Cloth and rope are small enough for a flat colour.
const PLAIN := {
	"sack": Color(0.55, 0.47, 0.33), "rope": Color(0.42, 0.34, 0.21), "cement": Color(0.47, 0.47, 0.44), "weed": Color(0.2, 0.31, 0.08),
	"tarp_blue": Color(0.07, 0.2, 0.42), "tarp_green": Color(0.1, 0.27, 0.18), "tarp_orange": Color(0.62, 0.25, 0.06),
}
var _materials: Dictionary = {}


func _post_import(scene: Node) -> Object:
	var repeated: Dictionary = {}
	var processed: Dictionary = {}
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if not processed.has(node.mesh):
			processed[node.mesh] = true
			for i: int in node.mesh.get_surface_count():
				var original: Material = node.mesh.surface_get_material(i)
				node.mesh.surface_set_material(i, _material(original.resource_name))
		if node.name.begins_with("Repeat_"):
			var key := "%s_%d_%d" % [node.name.get_slice("_", 2), floori(node.position.x / 40.0), floori(node.position.z / 40.0)]
			if not repeated.has(key):
				repeated[key] = []
			repeated[key].append(node)
	for key: String in repeated:
		var group: Array = repeated[key]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = group[0].mesh
		batch.instance_count = group.size()
		for i: int in group.size():
			batch.set_instance_transform(i, group[i].transform)
			group[i].free()
		var instance := MultiMeshInstance3D.new()
		instance.name = "Containers_" + key
		instance.multimesh = batch
		scene.add_child(instance)
		instance.owner = scene
	return scene


func _material(id: String) -> Material:
	if not _materials.has(id):
		_materials[id] = _create(id)
	return _materials[id]


func _create(id: String) -> Material:
	if PAINT.has(id):
		return _shader("paint", {
			"paint": PAINT[id], "rust": 0.36 if id in ["red", "teal"] else 0.21,
			"paint_tex": _tex("green_metal_rust_diffuse.jpg"),
			"paint_normal": _tex("green_metal_rust_nor_gl.jpg"),
			"rust_tex": _tex("rusty_metal_02_diffuse.jpg"),
			"rust_normal": _tex("rusty_metal_02_nor_gl.jpg"),
			"noise_tex": _tex("fx/noise.png"),
		})
	match id:
		"apron":
			return _shader("apron", _pbr("concrete_floor_worn_001"))
		"concrete":
			return _building("concrete_wall_007", Color(0.88, 0.86, 0.80))
		"deck":
			return _building("concrete_floor_worn_001", Color(0.59, 0.62, 0.61))
		"poster":
			var poster := StandardMaterial3D.new()
			poster.albedo_texture = _tex("art/poster_3.jpg")
			poster.roughness = 0.86
			return poster
		"patch":
			return _building("concrete_floor_worn_001", Color(0.8, 0.79, 0.75))
		"signs":
			var signs := StandardMaterial3D.new()
			signs.albedo_texture = _tex("port_signs.png")
			signs.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			signs.roughness = 0.82
			return signs
		"window":
			return _shader("lamp", {"strength": 0.9})
		"road":
			return _building("asphalt_02", Color(0.65, 0.65, 0.62))
		"roof":
			return _building("corrugated_iron_02", Color(0.76, 0.80, 0.79))
		"steel":
			return _building("green_metal_rust", Color(0.49, 0.53, 0.55))
		"rust":
			return _building("rusty_metal_02", Color(0.86, 0.63, 0.45))
		"wood":
			return _building("wooden_military_crate", Color(1.0, 0.91, 0.76), true)
		"brick":
			var params := _pbr("concrete_wall_007")
			params.erase("orm_tex")
			return _shader("brick", params)
		"glow":
			return _shader("lamp", {})
		"mesh":
			return _shader("fence", {})
		"puddle":
			return _shader("puddle", {"noise_tex": _tex("fx/noise.png")})
		"stain":
			return _shader("puddle", {"noise_tex": _tex("fx/noise.png"), "standing": 0.0})
	var simple := StandardMaterial3D.new()
	if PLAIN.has(id):
		simple.albedo_color = PLAIN[id]
		simple.roughness = 0.93
		return simple
	simple.albedo_color = Color(0.07, 0.14, 0.19) if id == "glass" else Color(0.055, 0.058, 0.055)
	simple.roughness = 0.13 if id == "glass" else 0.88
	simple.metallic = 0.25 if id == "glass" else 0.0
	return simple


func _building(prefix: String, tint: Color, prop := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/building.gdshader")
	var params := _pbr(prefix, prop)
	params["tint"] = tint
	params["metallic_scale"] = 0.28
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	return m


func _pbr(prefix: String, prop := false) -> Dictionary:
	var suffix := "_2k" if prop else ""
	return {
		"albedo_tex": _tex(prefix + ("_diff" if prop else "_diffuse") + suffix + ".jpg"),
		"normal_tex": _tex(prefix + "_nor_gl" + suffix + ".jpg"),
		"orm_tex": _tex(prefix + "_arm" + suffix + ".jpg"),
		"noise_tex": _tex("fx/noise.png"),
	}


func _shader(id: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(FOLDER + id + ".gdshader")
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	return m


func _tex(file: String) -> Texture2D:
	return load(TEX + file) as Texture2D
