class_name HumanLooks
extends RefCounted
## What people can look like: faces, hair, skin tones and outfits, and the materials that dress them.

const BODIES := ["m", "f"]
const HEIGHT := {"m": 1.0, "f": 0.935}
const HAIR := {"m": ["short", "crop", "medium"], "f": ["long", "pony", "bun"]}
const OUTFITS := ["casual", "bangla", "japan", "port", "swim"]
## Weights of the head's id_* shapes, three faces a body.
const FACES := {
	"m": [
		{},
		{"jaw": 0.9, "chin": 0.5, "brow": 0.8, "nose_width": 0.5, "lips": -0.4, "cheek": -0.5, "cheekbone": 0.6, "nose_bridge": 0.4},
		{"jaw": -0.6, "cheek": 0.8, "nose_width": -0.3, "nose_length": -0.6, "lips": 0.6, "mouth": 0.6, "brow": -0.4, "eye_tilt": 0.8, "chin": -0.4},
	],
	"f": [
		{},
		{"jaw": -0.7, "chin": 0.6, "cheekbone": 0.8, "nose_bridge": 0.6, "nose_width": -0.5, "lips": 0.7, "eye_tilt": 1.0, "cheek": -0.4},
		{"jaw": 0.5, "cheek": 1.0, "chin": -0.8, "nose_length": -0.7, "nose_width": 0.4, "lips": 0.3, "mouth": 0.5, "eye_tilt": -0.3},
	],
}
const SKINS := [Color(0.93, 0.74, 0.62), Color(0.86, 0.64, 0.50), Color(0.74, 0.52, 0.37), Color(0.58, 0.38, 0.26), Color(0.42, 0.27, 0.19)]
const HAIR_COLORS := [Color(0.07, 0.055, 0.05), Color(0.16, 0.09, 0.05), Color(0.30, 0.17, 0.08), Color(0.42, 0.14, 0.08), Color(0.55, 0.40, 0.20)]
const TOP_COLORS := [Color(0.19, 0.36, 0.52), Color(0.65, 0.16, 0.14), Color(0.13, 0.40, 0.30), Color(0.88, 0.85, 0.78), Color(0.90, 0.62, 0.16), Color(0.44, 0.22, 0.45), Color(0.12, 0.13, 0.20), Color(0.85, 0.42, 0.46)]
const BOTTOM_COLORS := [Color(0.16, 0.18, 0.24), Color(0.30, 0.27, 0.22), Color(0.10, 0.10, 0.11), Color(0.20, 0.30, 0.45), Color(0.80, 0.76, 0.68)]

static var _materials := {}


static func random_look(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var body: String = BODIES[rng.randi() % 2]
	return {
		"body": body,
		"face": rng.randi() % 3,
		"hair": rng.randi() % 3,
		"skin": rng.randi() % SKINS.size(),
		"hair_color": HAIR_COLORS[rng.randi() % 3],
		"outfit": OUTFITS[rng.randi() % OUTFITS.size()],
		"top_color": TOP_COLORS[rng.randi() % TOP_COLORS.size()],
		"bottom_color": BOTTOM_COLORS[rng.randi() % BOTTOM_COLORS.size()],
		"team_color": Color(0.75, 0.14, 0.12) if rng.randi() % 2 else Color(0.13, 0.30, 0.72),
	}


## Which meshes of the body file an outfit shows, with [tint, trim] for the dyed ones.
static func wardrobe(look: Dictionary) -> Dictionary:
	var female: bool = look.body == "f"
	var top: Color = look.top_color
	var bottom: Color = look.bottom_color
	var cream := Color(0.92, 0.86, 0.68)
	var parts := {"BODY_head": []}
	match str(look.outfit):
		"bangla":
			if female:
				parts.merge({"BODY_arms": [], "TOP_kameez": [top, cream], "BOTTOM_salwar": [bottom, cream], "ORNA": [bottom.lerp(top, 0.15), cream]})
			else:
				parts.merge({"BODY_hands": [], "TOP_panjabi": [top, cream], "BOTTOM_trousers": [Color(0.88, 0.85, 0.78), cream]})
			parts.merge({"BODY_feet": [], "SHOES_sandal": []})
		"japan":
			parts.merge({"BODY_arms": [], "TOP_happi": [top, Color(0.09, 0.09, 0.14)], "BOTTOM_trousers": [bottom, cream], "BODY_feet": [], "SHOES_sandal": []})
		"port":
			var cloth := Color(0.23, 0.24, 0.18)
			parts.merge({"BODY_arms": [], "TOP_tshirt": [Color(0.20, 0.20, 0.19), cloth], "TOP_vest": [look.team_color, Color(0.86, 0.84, 0.76)],
					"BOTTOM_cargo": [cloth, cloth], "SHOES_boot": [], "CAP": [look.team_color, cloth]})
		"swim":
			parts.merge({"BODY_hands": [], "TOP_rashguard": [top, top.lightened(0.55)], "BOTTOM_swim": [bottom, top], "BODY_legs": []})
		_:
			parts.merge({"BODY_arms": [], "TOP_tshirt": [top, cream], "BOTTOM_trousers": [bottom, cream], "SHOES_sneaker": []})
	var style: String = HAIR[look.body][int(look.hair) % 3]
	if parts.has("CAP"):
		style = "pony" if female else "crop"
	parts["HAIR_" + style] = []
	return parts


## The shared material that replaces the imported one called name on the mesh called part.
static func material(name: String, part: String) -> Material:
	var pattern := 0
	if name == "TOP":
		pattern = {"TOP_happi": 1, "TOP_panjabi": 2, "TOP_kameez": 3, "TOP_rashguard": 6}.get(part, 0)
	elif name == "VEST":
		pattern = 4
	elif name == "ORNA":
		pattern = 5
	var key := "%s%d" % [name, pattern]
	if not _materials.has(key):
		_materials[key] = _make(name, pattern)
	return _materials[key]


static func _make(name: String, pattern: int) -> Material:
	match name:
		"SKIN":
			return _shader("skin", {"mottle": _texture("skin_mottle"), "pores": _texture("skin_normal")})
		"HAIR", "HAIRCAP", "BROW":
			return _shader("hair", {"strands": _texture("hair"), "solid": name != "HAIR"})
		"TOP", "VEST", "CAP", "ORNA", "BOTTOM":
			var twill := name in ["VEST", "BOTTOM", "CAP"]
			var cloth := _shader("cloth", {"weave": _texture("twill_normal" if twill else "knit_normal"), "pattern": pattern, "roughness": 0.85 if twill else 0.92})
			if name == "ORNA":
				cloth.shader = cloth.shader.duplicate()
				cloth.shader.code = cloth.shader.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;")
			return cloth
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = name == "MOUTH"
	match name:
		"EYE":
			m.albedo_texture = _texture("eye")
			m.roughness = 0.06
			m.metallic_specular = 0.6
		"MOUTH":
			m.roughness = 0.3
		"LASH":
			m.albedo_color = Color(0.035, 0.028, 0.025)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.6
		"NAIL":
			m.albedo_color = Color(0.72, 0.47, 0.40)
			m.roughness = 0.3
		"SHOE":
			m.albedo_color = Color(0.74, 0.72, 0.68)
			m.roughness = 0.6
		"BOOT":
			m.albedo_color = Color(0.09, 0.07, 0.05)
			m.roughness = 0.65
		"SOLE":
			m.albedo_color = Color(0.20, 0.17, 0.15)
			m.roughness = 0.75
		"LACE":
			m.albedo_color = Color(0.82, 0.81, 0.78)
			m.roughness = 0.85
		"STRAP":
			m.albedo_color = Color(0.22, 0.11, 0.06)
			m.roughness = 0.55
	return m


static func _texture(name: String) -> Texture2D:
	return load("res://characters/textures/%s.png" % name)


static func _shader(name: String, parameters: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://characters/%s.gdshader" % name)
	for key: String in parameters:
		m.set_shader_parameter(key, parameters[key])
	return m
