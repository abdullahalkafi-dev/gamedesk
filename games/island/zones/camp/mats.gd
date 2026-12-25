extends Object
## The materials of the camp, found by the material names inside its models.

const TEX := "res://textures/"
const FOLDER := "res://zones/camp/"
## name: [texture, tint, repeats per metre, roughness scale, metal]
const BUILDING := {
	"concrete": ["concrete_wall_007", Color(0.86, 0.84, 0.78), 0.5, 1.0, 0.0],
	"concrete_floor": ["concrete_floor_worn_001", Color(0.8, 0.79, 0.75), 0.5, 1.0, 0.0],
	"floor": ["concrete_floor_worn_001", Color(0.72, 0.71, 0.68), 0.4, 0.95, 0.0],
	"roof_flat": ["concrete_floor_worn_001", Color(0.45, 0.45, 0.44), 0.4, 1.0, 0.0],
	"planks": ["weathered_brown_planks", Color(0.82, 0.74, 0.62), 0.6, 0.9, 0.0],
	"wood": ["rough_wood", Color(0.55, 0.43, 0.31), 0.7, 0.9, 0.0],
	"plaster_in": ["painted_plaster_wall", Color(0.80, 0.80, 0.72), 0.45, 1.0, 0.0],
	"plaster_green": ["painted_plaster_wall", Color(0.47, 0.52, 0.38), 0.45, 1.0, 0.0],
	"plaster_cream": ["painted_plaster_wall", Color(0.86, 0.76, 0.55), 0.45, 1.0, 0.0],
	"brick": ["red_brick_03", Color(0.86, 0.80, 0.76), 0.5, 1.0, 0.0],
	"corrugated": ["corrugated_iron_02", Color(0.56, 0.63, 0.54), 0.55, 0.9, 0.35],
	"roof": ["corrugated_iron_02", Color(0.66, 0.66, 0.64), 0.55, 0.9, 0.35],
	"roof_red": ["corrugated_iron_02", Color(0.72, 0.36, 0.27), 0.55, 0.95, 0.2],
	"roof_under": ["corrugated_iron_02", Color(0.36, 0.38, 0.36), 0.55, 1.0, 0.1],
	"metal_dark": ["green_metal_rust", Color(0.36, 0.38, 0.36), 0.8, 0.9, 0.3],
	"metal_green": ["green_metal_rust", Color(0.60, 0.70, 0.48), 0.6, 0.95, 0.2],
	"steel": ["green_metal_rust", Color(0.95, 1.0, 1.05), 0.8, 0.6, 0.5],
	"rust": ["rusty_metal_02", Color(0.82, 0.66, 0.52), 0.8, 1.0, 0.35],
	"sandbag": ["clay_plaster", Color(1.15, 1.25, 1.3), 1.3, 1.0, 0.0],
	"canvas": ["clay_plaster", Color(0.40, 0.44, 0.26), 0.9, 1.0, 0.0],
	"cloth_blanket": ["clay_plaster", Color(0.5, 0.65, 0.85), 1.6, 1.0, 0.0],
	"cloth_white": ["clay_plaster", Color(1.6, 1.85, 2.3), 1.6, 1.0, 0.0],
	"cardboard": ["clay_plaster", Color(0.68, 0.5, 0.3), 1.2, 0.95, 0.0],
	"rope": ["clay_plaster", Color(0.55, 0.45, 0.28), 2.0, 1.0, 0.0],
	"earth": ["brown_mud_dry", Color(0.8, 0.68, 0.55), 0.5, 1.0, 0.0],
	"ballast": ["gravel_road", Color(0.46, 0.42, 0.38), 0.7, 1.0, 0.0],
	"rock": ["rock_face_03", Color(0.85, 1.0, 1.18), 0.45, 0.95, 0.0],
	"turf": ["leafy_grass", Color(0.5, 0.68, 0.42), 0.45, 1.0, 0.0],
}
## These textures come without a normal or roughness map.
const NO_NORMAL := ["leafy_grass"]
const NO_ORM := ["leafy_grass", "gravel_road"]
## name: [colour, roughness, metal]
const PLAIN := {
	"black": [Color(0.028, 0.03, 0.028), 0.6, 0.0],
	"rubber": [Color(0.035, 0.034, 0.032), 0.92, 0.0],
	"beige": [Color(0.55, 0.51, 0.40), 0.55, 0.0],
	"brass": [Color(0.55, 0.40, 0.14), 0.35, 0.8],
	"weed": [Color(0.3, 0.36, 0.12), 0.9, 0.0],
	"glass": [Color(0.05, 0.09, 0.10), 0.06, 0.5],
	"water": [Color(0.04, 0.06, 0.05), 0.04, 0.3],
	"red_dome": [Color(0.5, 0.02, 0.01), 0.15, 0.2],
}
## name: [colour, rust]
const PAINT := {
	"paint_olive": [Color(0.17, 0.21, 0.10), 0.2], "paint_sand": [Color(0.55, 0.48, 0.32), 0.3], "paint_red": [Color(0.48, 0.07, 0.04), 0.25],
	"paint_yellow": [Color(0.78, 0.52, 0.06), 0.28], "paint_white": [Color(0.72, 0.72, 0.68), 0.18], "paint_heli": [Color(0.20, 0.25, 0.17), 0.3],
	"paint_rust": [Color(0.36, 0.17, 0.11), 0.5],
}
## Poly Haven material names whose texture files are named differently.
const PHOTO := {
	"military_crate_m_01": "old_military_crate", "Barrel_01": "Barrel_01_explosive", "exterior_aircon_unit_rusted_01": "exterior_aircon_unit_rusted_01",
}

static var _cache := {}


static func apply(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var source := mesh.surface_get_material(i)
		if source and not source.has_meta("camp"):
			mesh.surface_set_material(i, material(source.resource_name))


static func material(id: String) -> Material:
	if not _cache.has(id):
		var made := _create(id)
		made.set_meta("camp", true)
		_cache[id] = made
	return _cache[id]


## Lamps, windows and screens go dark with the generator, and the red lamps come on.
static func set_power(on: bool) -> void:
	for id: String in ["win_lit", "lamp_glow", "red_glow", "screen"]:
		(material(id) as ShaderMaterial).set_shader_parameter("power", 1.0 if on else 0.0)


static func _create(id: String) -> Material:
	if BUILDING.has(id):
		return _building(BUILDING[id])
	if PAINT.has(id):
		return _shader("res://zones/port/paint.gdshader", {
			"paint": PAINT[id][0], "rust": PAINT[id][1], "noise_tex": _tex("fx/noise.png"),
			"paint_tex": _tex("green_metal_rust_diffuse.jpg"), "paint_normal": _tex("green_metal_rust_nor_gl.jpg"),
			"rust_tex": _tex("rusty_metal_02_diffuse.jpg"), "rust_normal": _tex("rusty_metal_02_nor_gl.jpg"),
		})
	if id.begins_with("ph:"):
		var name := id.trim_prefix("ph:")
		# these parts come without a colour texture
		if name.ends_with("_glass"):
			return material("glass")
		if name.begins_with("exterior_aircon_unit") and name.ends_with("_02"):
			return material("black")
		return _photo(name)
	match id:
		"yard":
			return _shader(FOLDER + "yard.gdshader", {
				"mask": load(FOLDER + "tex/ground_mask.png"), "mask_rect": Vector4(-96, -84, 192, 168), "noise_tex": _tex("fx/noise.png"),
				"gravel": _tex("gravel_road_diffuse.jpg"), "gravel_normal": _tex("gravel_road_nor_gl.jpg"),
				"mud": _tex("brown_mud_dry_diffuse.jpg"), "mud_normal": _tex("brown_mud_dry_nor_gl.jpg"),
				"concrete": _tex("concrete_floor_worn_001_diffuse.jpg"), "concrete_normal": _tex("concrete_floor_worn_001_nor_gl.jpg"),
			})
		"mesh":
			return _shader("res://zones/port/fence.gdshader", {})
		"coil":
			return _shader(FOLDER + "coil.gdshader", {})
		"camo":
			return _shader(FOLDER + "camo.gdshader", {"cloth": load(FOLDER + "tex/camo.png")})
		"flag":
			return _shader(FOLDER + "flag.gdshader", {"picture": load(FOLDER + "tex/flag.png")})
		"win_lit":
			return _glow(Color(0.07, 0.1, 0.11), Color(1.0, 0.62, 0.28), 0.0, 1.5, 0.08)
		"lamp_glow":
			return _glow(Color(0.7, 0.68, 0.6), Color(1.0, 0.85, 0.6), 0.5, 7.0, 0.3)
		"red_glow":
			var red := _glow(Color(0.25, 0.02, 0.02), Color(1.0, 0.05, 0.02), 3.0, 5.0, 0.2)
			red.set_shader_parameter("backup", true)
			return red
		"screen":
			var screen := _glow(Color(0.5, 0.5, 0.5), Color(1.0, 1.0, 1.0), 0.9, 1.3, 0.12)
			screen.set_shader_parameter("picture", load(FOLDER + "tex/screen.png"))
			return screen
		"signs":
			var signs := StandardMaterial3D.new()
			signs.albedo_texture = load(FOLDER + "tex/signs.png")
			signs.roughness = 0.75
			signs.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			return signs
	var plain := StandardMaterial3D.new()
	if not PLAIN.has(id):
		push_warning("camp: no material called %s" % id)
		return plain
	plain.albedo_color = PLAIN[id][0]
	plain.roughness = PLAIN[id][1]
	plain.metallic = PLAIN[id][2]
	return plain


static func _building(spec: Array) -> ShaderMaterial:
	var prefix: String = spec[0]
	var values := {
		"albedo_tex": _tex(prefix + "_diffuse.jpg"), "noise_tex": _tex("fx/noise.png"),
		"tint": spec[1], "uv_scale": spec[2], "roughness_scale": spec[3], "metallic_scale": spec[4],
	}
	if prefix not in NO_NORMAL:
		values["normal_tex"] = _tex(prefix + "_nor_gl.jpg")
	if prefix not in NO_ORM:
		values["orm_tex"] = _tex(prefix + "_arm.jpg")
	return _shader("res://shaders/building.gdshader", values)


static func _photo(name: String) -> Material:
	var prefix: String = PHOTO.get(name, name)
	var made := StandardMaterial3D.new()
	made.albedo_texture = _tex(prefix + "_diff_2k.jpg")
	made.normal_enabled = true
	made.normal_texture = _tex(prefix + "_nor_gl_2k.jpg")
	made.ao_enabled = true
	made.ao_texture = _tex(prefix + "_arm_2k.jpg")
	made.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	made.roughness_texture = made.ao_texture
	made.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	made.metallic = 1.0
	made.metallic_texture = made.ao_texture
	made.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	made.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return made


static func _glow(base: Color, glow: Color, day: float, dark: float, rough: float) -> ShaderMaterial:
	return _shader(FOLDER + "glow.gdshader", {"base": base, "glow": glow, "day_strength": day, "night_strength": dark, "surface_roughness": rough})


static func _shader(path: String, values: Dictionary) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load(path)
	for key: String in values:
		made.set_shader_parameter(key, values[key])
	return made


static func _tex(file: String) -> Texture2D:
	return load(TEX + file) as Texture2D
