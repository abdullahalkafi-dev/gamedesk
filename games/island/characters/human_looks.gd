class_name HumanLooks
extends RefCounted
## What people can look like: faces, hair, skin tones and outfits, and the materials that dress them.

const BODIES := ["m", "f"]
const HEIGHT := {"m": 1.0, "f": 0.935}
const HAIR := {"m": ["short", "side", "messy", "undercut"], "f": ["long", "pony", "bun", "bob", "high_pony"]}
const OUTFITS := ["casual", "bangla", "japan", "port", "swim", "tactical"]
## Faces of each body: 0 is the mesh as built, the others are its id_* shapes.
const FACES := {"m": [0, 1, 2, 3, 4, 5], "f": [0, 1, 2, 3, 4, 5, 6]}
## The woman's face with make-up, worn by the ready-made tactical woman. Random people do not get it.
const MADE_UP_FACE := 6
const PLAIN_FACES := 6
const FACE_HAIR := {"BROW_m": "eyebrow012", "BROW_f": "eyebrow001", "LASH_m": "eyelashes01", "LASH_f": "eyelashes02"}
const SKINS := [Color(0.89, 0.69, 0.56), Color(0.82, 0.60, 0.46), Color(0.74, 0.52, 0.37), Color(0.58, 0.38, 0.26), Color(0.42, 0.27, 0.19)]
const HAIR_COLORS := [Color(0.07, 0.055, 0.05), Color(0.16, 0.09, 0.05), Color(0.30, 0.17, 0.08), Color(0.42, 0.14, 0.08), Color(0.55, 0.40, 0.20)]
const TOP_COLORS := [Color(0.19, 0.36, 0.52), Color(0.65, 0.16, 0.14), Color(0.13, 0.40, 0.30), Color(0.88, 0.85, 0.78), Color(0.90, 0.62, 0.16), Color(0.44, 0.22, 0.45), Color(0.12, 0.13, 0.20), Color(0.85, 0.42, 0.46)]
## Clothes colours that finding relics unlocks.
const REWARD_COLORS := {"colour_indigo": Color(0.10, 0.11, 0.38), "colour_jamdani": Color(0.55, 0.03, 0.09), "colour_sakura": Color(0.95, 0.66, 0.74)}
const HATS := ["hat_straw", "hat_fox_mask"]
## The ready-made tactical woman of the character screen.
const TACTICAL_WOMAN := {"body": "f", "face": MADE_UP_FACE, "hair": 4, "skin": 0, "hair_color": Color(0.070, 0.050, 0.042), "outfit": "tactical", "hat": ""}
const BOTTOM_COLORS := [Color(0.16, 0.18, 0.24), Color(0.30, 0.27, 0.22), Color(0.10, 0.10, 0.11), Color(0.20, 0.30, 0.45), Color(0.80, 0.76, 0.68)]

## Height of the lowest ends of the hanging hair styles at rest.
const HAIR_TIPS := {"hair_long": 1.04, "hair_pony": 1.344, "hair_bun": 1.137, "hair_high_pony": -9.0}

## Per garment: weave, what is drawn on it (see cloth.gdshader), height of its hem at rest, how far along the arm
## its sleeve ends, roughness and sheen.
const CLOTH := {
	"TOP_tshirt": ["knit", 9, 0.935, 0.188, 0.92, 0.12], "TOP_uniform": ["plain", 8, 0.935, 0.188, 0.88, 0.14],
	"TOP_rashguard": ["knit", 6, 0.915, 0.49, 0.80, 0.25], "TOP_panjabi": ["plain", 2, 0.505, 0.50, 0.90, 0.20],
	"TOP_kameez": ["plain", 3, 0.525, 0.42, 0.80, 0.40], "TOP_happi": ["plain", 1, 0.735, 0.33, 0.90, 0.14],
	"TOP_vest": ["twill", 4, 1.035, 9.0, 0.85, 0.10], "BOTTOM_trousers": ["twill", 7, 0.047, 9.0, 0.88, 0.12],
	"BOTTOM_cargo": ["twill", 7, 0.135, 9.0, 0.90, 0.10], "BOTTOM_swim": ["knit", 0, 0.445, 9.0, 0.80, 0.25],
	"BOTTOM_salwar": ["plain", 0, 0.082, 9.0, 0.85, 0.30], "CAP": ["twill", 0, -9.0, 9.0, 0.90, 0.10],
	"ORNA": ["plain", 5, -9.0, 9.0, 0.80, 0.45],
	"TOP_tactical": ["knit", 10, 1.175, 9.0, 0.82, 0.10], "TOP_jacket": ["plain", 11, 1.085, 9.0, 0.62, 0.20],
	"BOTTOM_shorts": ["twill", 12, 0.745, 9.0, 0.85, 0.10], "BOTTOM_socks": ["knit", 13, 0.135, 9.0, 0.80, 0.08],
}

static var _materials := {}


static func random_look(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var body: String = BODIES[rng.randi() % 2]
	return {
		"body": body,
		"face": rng.randi() % PLAIN_FACES,
		"hair": rng.randi() % 4,
		"skin": rng.randi() % SKINS.size(),
		"hair_color": HAIR_COLORS[rng.randi() % 3],
		"outfit": OUTFITS[rng.randi() % 5],
		"top_color": TOP_COLORS[rng.randi() % TOP_COLORS.size()],
		"bottom_color": BOTTOM_COLORS[rng.randi() % BOTTOM_COLORS.size()],
		"team_color": Color(0.75, 0.14, 0.12) if rng.randi() % 2 else Color(0.13, 0.30, 0.72),
	}


## "guard" is the camp guards' uniform; it is not offered on the character screen.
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
					"BOTTOM_cargo": [cloth, cloth], "BELT": [], "SHOES_boot": [], "CAP": [look.team_color, cloth]})
		"guard":
			parts.merge({"BODY_arms": [], "TOP_tshirt": [top, top.darkened(0.45)], "BOTTOM_cargo": [bottom, bottom], "BELT": [],
					"SHOES_boot": [], "CAP": [look.team_color, bottom]})
		"swim":
			parts.merge({"BODY_hands": [], "TOP_rashguard": [top, top.lightened(0.55)], "BOTTOM_swim": [bottom, top], "BODY_legs": []})
		"tactical" when not female:     # the halter and shorts are the woman's; the man gets the same colours
			var dark := Color(0.03, 0.03, 0.035)
			parts.merge({"BODY_arms": [], "TOP_tshirt": [dark, Color(0.45, 0.02, 0.03)], "BOTTOM_cargo": [dark, dark], "BELT": [], "SHOES_boot": []})
		"tactical":
			var black := Color(0.022, 0.022, 0.026)
			var red := Color(0.55, 0.015, 0.03)
			parts.merge({"BODY_bare_arms": [], "BODY_torso": [], "TOP_tactical": [black, red], "TOP_jacket": [black.lightened(0.012), red],
					"BOTTOM_shorts": [black, red], "BOTTOM_socks": [black, red], "BELT_tactical": [], "BUCKLE": [], "GEAR": [], "GLOVES": [], "SHOES_combat": []})
		_:
			parts.merge({"BODY_arms": [], "TOP_tshirt": [top, cream], "BOTTOM_trousers": [bottom, cream], "SHOES_sneaker": []})
	var style: String = HAIR[look.body][int(look.hair) % HAIR[look.body].size()]
	# a straw hat has no room for a tail that starts high up
	if style == "high_pony" and str(look.get("hat", "")) == "hat_straw":
		style = "pony"
	if parts.has("CAP"):
		style = "pony" if female else "short"
	parts["HAIR_" + style] = []
	if style == "high_pony":
		parts["TIE_high_pony"] = []
	return parts


## The height of the body at rest above which an outfit's long top hides the trousers.
static func covered_from(outfit: String) -> float:
	return {"bangla": 0.68, "japan": 0.88}.get(outfit, 10.0)


## The shared material that replaces the imported one called name on the mesh called part of the body "m" or "f".
static func material(name: String, part: String, body: String) -> Material:
	if name in ["SKIN", "BROW", "LASH"]:
		name += "_" + body
	var cloth := name in ["TOP", "VEST", "CAP", "ORNA", "BOTTOM"]
	var key := part if cloth else name
	if not _materials.has(key):
		_materials[key] = _cloth(part) if cloth else _make(name)
	return _materials[key]


static func _cloth(part: String) -> ShaderMaterial:
	var kind: Array = CLOTH[part]
	var cloth := _shader("cloth", {"weave": _texture(kind[0] + "_normal"), "shades": _texture("skin_mottle"), "pattern": kind[1],
			"hem": kind[2], "cuff": kind[3], "roughness": kind[4], "sheen": kind[5]})
	if kind[1] in [2, 3, 5] or part == "CAP":     # these show their inside too
		cloth.shader = cloth.shader.duplicate()
		cloth.shader.code = cloth.shader.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;")
	return cloth


static func _make(name: String) -> Material:
	if name.begins_with("HAIR_"):
		var strands := name.to_lower()
		return _shader("hair", {"strands": _texture(strands), "tip": HAIR_TIPS.get(strands, -9.0), "warm": float(strands == "hair_high_pony")})
	if name.begins_with("SKIN_"):
		return _shader("skin", {"face": _texture(name.to_lower()), "mottle": _texture("skin_mottle"), "pores": _texture("skin_normal"),
				"lip_colour": 1.0 if name == "SKIN_f" else 0.45})
	var m := StandardMaterial3D.new()
	match name:
		"EYE":
			m.albedo_texture = _texture("eye")
			m.roughness = 0.04
			m.metallic_specular = 0.3
			m.clearcoat_enabled = true    # the wet film that catches the light
			m.clearcoat = 0.45
			m.clearcoat_roughness = 0.03
		"BROW_m", "BROW_f", "LASH_m", "LASH_f":
			m.albedo_texture = _texture(FACE_HAIR[name])
			m.albedo_color = Color(0.32, 0.27, 0.24)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.7
			m.metallic_specular = 0.2
		"TEETH":
			m.albedo_texture = _texture("teeth")
			m.albedo_color = Color(0.90, 0.84, 0.74)
			m.roughness = 0.35
			m.metallic_specular = 0.25
		"TONGUE":
			m.albedo_color = Color(0.55, 0.22, 0.22)
			m.roughness = 0.35
		"SHOE":
			_surface(m, Color(0.74, 0.72, 0.68), 0.88, "twill_normal", 9.0)
		"BOOT":
			_surface(m, Color(0.09, 0.07, 0.05), 0.62, "skin_normal", 6.0)
		"SOLE":
			_surface(m, Color(0.20, 0.17, 0.15), 0.85, "knit_normal", 3.0)
		"LACE":
			_surface(m, Color(0.82, 0.81, 0.78), 0.9, "plain_normal", 2.0)
		"CORD":
			_surface(m, Color(0.02, 0.018, 0.015), 0.85, "plain_normal", 2.0)
		"BOOT_BLACK":
			_surface(m, Color(0.02, 0.02, 0.023), 0.45, "skin_normal", 6.0)
		"SOLE_RED":
			_surface(m, Color(0.42, 0.012, 0.022), 0.6, "knit_normal", 3.0)
		"GEAR":
			_surface(m, Color(0.012, 0.012, 0.015), 0.8, "twill_normal", 5.0)
			m.metallic_specular = 0.2
		"GLOVE":
			_surface(m, Color(0.016, 0.016, 0.018), 0.75, "skin_normal", 5.0)
			m.metallic_specular = 0.25
		"METAL":
			m.albedo_color = Color(0.45, 0.46, 0.48)
			m.metallic = 0.9
			m.roughness = 0.35
		"TIE":
			m.albedo_color = Color(0.60, 0.015, 0.03)
			m.roughness = 0.5
		"BELT":
			_surface(m, Color(0.045, 0.04, 0.035), 0.55, "twill_normal", 4.0)
		"STRAP":
			_surface(m, Color(0.22, 0.11, 0.06), 0.55, "skin_normal", 4.0)
	return m


static func _surface(m: StandardMaterial3D, colour: Color, roughness: float, grain: String, scale: float) -> void:
	m.albedo_color = colour
	m.roughness = roughness
	m.normal_enabled = true
	m.normal_texture = _texture(grain)
	m.uv1_scale = Vector3(scale, scale, 1.0)


static func _texture(name: String) -> Texture2D:
	return load("res://characters/textures/%s.png" % name)


static func _shader(name: String, parameters: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://characters/%s.gdshader" % name)
	for key: String in parameters:
		m.set_shader_parameter(key, parameters[key])
	return m
