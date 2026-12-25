extends Object
## The materials of the Japanese places, found by the material names inside their models.

const TEX := "res://textures/"
## name: [texture, tint, texture repeats per metre, roughness scale, moss colour]
const BUILDING := {
	"timber": ["rough_wood", Color(0.40, 0.31, 0.24), 0.7, 0.9],
	"boards": ["weathered_brown_planks", Color(0.74, 0.66, 0.57), 0.55, 0.85],
	"hinoki": ["hinoki_planks", Color(0.9, 0.82, 0.7), 0.6, 0.75],
	"yakisugi": ["black_painted_planks", Color(1.5, 1.32, 1.18), 0.55, 0.85],
	"bamboo": ["hinoki_planks", Color(0.72, 0.66, 0.34), 1.4, 0.6],
	"plaster": ["white_plaster_02", Color(1.22, 1.18, 1.08), 0.45, 1.0],
	"earth": ["clay_plaster", Color(1.0, 0.96, 0.86), 0.45, 1.0],
	"thatch": ["thatch_roof_angled", Color(1.05, 0.94, 0.76), 0.55, 1.0],
	"stone": ["japanese_stone_wall", Color(0.95, 0.94, 0.9), 0.55, 0.95],
	"rock": ["rock_face_03", Color(0.78, 0.77, 0.72), 0.6, 0.95],
	"stonecap": ["rock_face_03", Color(0.58, 0.63, 0.68), 0.8, 0.9],
	"kawara": ["concrete_wall_007", Color(0.29, 0.33, 0.39), 0.7, 0.62],
	"vermilion": ["white_plaster_02", Color(0.93, 0.17, 0.05), 0.8, 0.55],
	"tatami": ["japan_tatami", Color(1.0, 0.97, 0.9), 1.0, 1.0],
	"path": ["cobblestone_floor_08", Color(0.9, 0.87, 0.8), 0.4, 1.0],
	"gravel": ["gravel_road", Color(0.62, 0.76, 0.86), 0.35, 1.0],
	"soil": ["brown_mud_dry", Color(0.85, 0.75, 0.65), 0.4, 1.0],
}
## These have no usable roughness map: the gravel one is empty, and the mats are painted here.
const NO_ORM: Array[String] = ["gravel", "tatami"]
## name: [colour, roughness, metal]
const PLAIN := {
	"tatami_edge": [Color(0.07, 0.11, 0.09), 0.8, 0.0], "fusuma": [Color(0.80, 0.74, 0.61), 0.85, 0.0],
	"cloth_indigo": [Color(0.075, 0.11, 0.24), 0.95, 0.0], "cloth_red": [Color(0.42, 0.07, 0.05), 0.95, 0.0],
	"cloth_white": [Color(0.82, 0.79, 0.72), 0.95, 0.0], "cloth_green": [Color(0.14, 0.22, 0.13), 0.95, 0.0],
	"iron": [Color(0.075, 0.075, 0.08), 0.5, 0.6], "lacquer": [Color(0.055, 0.03, 0.022), 0.28, 0.0],
	"ceramic": [Color(0.55, 0.62, 0.6), 0.18, 0.0], "brass": [Color(0.72, 0.55, 0.22), 0.35, 0.9],
	"leaf": [Color(0.13, 0.25, 0.07), 0.8, 0.0], "flower": [Color(0.86, 0.34, 0.12), 0.7, 0.0],
	"ash": [Color(0.23, 0.21, 0.2), 1.0, 0.0], "red_paint": [Color(0.6, 0.04, 0.03), 0.3, 0.2],
	"white_paint": [Color(0.85, 0.86, 0.84), 0.3, 0.1], "rope": [Color(0.66, 0.54, 0.30), 0.95, 0.0],
	"gold": [Color(0.95, 0.68, 0.25), 0.3, 1.0], "rubber": [Color(0.03, 0.03, 0.032), 0.8, 0.0],
}
## name: [colour, glow colour, glow by day, glow at night]
const GLOWING := {
	"paper": [Color(0.86, 0.81, 0.67), Color(1.0, 0.56, 0.21), 0.0, 1.5],
	"lantern_white": [Color(0.88, 0.81, 0.63), Color(1.0, 0.6, 0.24), 0.05, 2.4],
	"lantern_red": [Color(0.66, 0.07, 0.04), Color(1.0, 0.2, 0.07), 0.05, 2.2],
	"glow": [Color(0.12, 0.03, 0.01), Color(1.0, 0.28, 0.04), 1.6, 2.6],
	"screen": [Color(0.55, 0.62, 0.68), Color(0.75, 0.88, 1.0), 0.25, 1.6],
}

static var _made := {}


static func get_material(id: String) -> Material:
	if not _made.has(id):
		var material := _create(id)
		material.resource_name = id
		_made[id] = material
	return _made[id]


static func apply(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var source := mesh.surface_get_material(i)
		if source and not source is ShaderMaterial:
			mesh.surface_set_material(i, get_material(source.resource_name.get_slice(".", 0)))


static func _create(id: String) -> Material:
	if id.begins_with("art_noren"):
		return _shader("res://zones/japan/cloth.gdshader", {"picture": load(TEX + "art/%s.jpg" % id.trim_prefix("art_"))})
	if id.begins_with("art_"):
		return _shader("res://zones/japan/glow.gdshader", {"picture": load(TEX + "art/%s.jpg" % id.trim_prefix("art_")),
			"colour": Color.WHITE, "day": 0.0, "night_glow": 0.0})
	var base := id.trim_suffix("_edge")   # paths that fade into the ground at their rims
	if BUILDING.has(base):
		var spec: Array = BUILDING[base]
		return _shader("res://shaders/%s.gdshader" % ("building" if base == id else "ground_edge"), {
			"albedo_tex": load(TEX + spec[0] + "_diffuse.jpg"), "normal_tex": load(TEX + spec[0] + "_nor_gl.jpg"),
			"orm_tex": null if base in NO_ORM else load(TEX + spec[0] + "_arm.jpg"),
			"noise_tex": load(TEX + "fx/noise.png"), "tint": spec[1], "uv_scale": spec[2], "roughness_scale": spec[3],
			"metallic_scale": 0.0, "variation": 0.07 if id in ["plaster", "vermilion"] else 0.16,
		})
	if GLOWING.has(id):
		var spec: Array = GLOWING[id]
		return _shader("res://zones/japan/glow.gdshader", {"colour": spec[0], "glow_colour": spec[1], "day": spec[2], "night_glow": spec[3]})
	match id:
		"sign":
			return _shader("res://zones/japan/glow.gdshader", {"picture": load(TEX + "japan_sign.png"), "colour": Color.WHITE,
				"glow_colour": Color(1.0, 0.7, 0.45), "day": 0.0, "night_glow": 0.12})
		"noren":
			return _shader("res://zones/japan/cloth.gdshader", {"picture": load(TEX + "japan_sign.png")})
		"water", "onsen_water":
			return _shader("res://zones/japan/water.gdshader", {"noise_tex": load(TEX + "fx/noise.png"),
				"colour": Color(0.2, 0.34, 0.32) if id == "onsen_water" else Color(0.035, 0.09, 0.075),
				"clear": 0.62 if id == "onsen_water" else 0.8})
	var plain := StandardMaterial3D.new()
	var spec: Array = PLAIN.get(id, [Color.MAGENTA, 0.5, 0.0])
	plain.albedo_color = spec[0]
	plain.roughness = spec[1]
	plain.metallic = spec[2]
	plain.vertex_color_use_as_albedo = false
	return plain


static func _shader(path: String, params: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(path)
	for key: String in params:
		if params[key] != null:
			material.set_shader_parameter(key, params[key])
	return material
