extends Object
## The materials that the shared house and the lighthouse add to the Japanese ones.

const TEX := "res://textures/"
## name: [colour and roughness texture, normal texture, tint, texture repeats per metre, roughness scale]
const EXTRA := {
	"tin_red": ["bd_tin_red", "bd_tin", Color(0.95, 0.9, 0.88), 0.55, 0.8],
	"tin_rust": ["bd_tin_rust", "bd_tin", Color(1.0, 0.95, 0.9), 0.55, 0.9],
	"brick": ["red_brick_03", "red_brick_03", Color(0.95, 0.85, 0.8), 0.6, 1.0],
	"paint_blue": ["painted_plaster_wall", "painted_plaster_wall", Color(0.5, 0.82, 0.86), 0.45, 1.0],
	"paint_green": ["painted_plaster_wall", "painted_plaster_wall", Color(0.36, 0.6, 0.42), 0.6, 0.8],
	"lime": ["white_plaster_02", "white_plaster_02", Color(1.3, 1.29, 1.22), 0.4, 1.0],
	"lime_red": ["white_plaster_02", "white_plaster_02", Color(0.68, 0.08, 0.05), 0.4, 0.75],
	"kantha_red": ["white_plaster_02", "white_plaster_02", Color(0.6, 0.11, 0.09), 1.6, 1.0],
	"kantha_yellow": ["white_plaster_02", "white_plaster_02", Color(0.95, 0.62, 0.12), 1.6, 1.0],
	"kantha_green": ["white_plaster_02", "white_plaster_02", Color(0.1, 0.38, 0.22), 1.6, 1.0],
	"mat": ["hinoki_planks", "hinoki_planks", Color(0.88, 0.74, 0.45), 2.4, 0.9],
}

static var _made := {}


static func apply(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var source := mesh.surface_get_material(i)
		if not source or source is ShaderMaterial:
			continue
		var id := source.resource_name.get_slice(".", 0)
		if EXTRA.has(id) or id == "glass":
			mesh.surface_set_material(i, _material(id))


static func _material(id: String) -> ShaderMaterial:
	if _made.has(id):
		return _made[id]
	var material := ShaderMaterial.new()
	material.resource_name = id
	if id == "glass":
		material.shader = load("res://zones/home/glass.gdshader")
	else:
		var spec: Array = EXTRA[id]
		material.shader = load("res://shaders/building.gdshader")
		var values := {
			"albedo_tex": load(TEX + spec[0] + "_diffuse.jpg"), "normal_tex": load(TEX + spec[1] + "_nor_gl.jpg"),
			"orm_tex": load(TEX + spec[0] + "_arm.jpg"), "noise_tex": load(TEX + "fx/noise.png"),
			"tint": spec[2], "uv_scale": spec[3], "roughness_scale": spec[4], "metallic_scale": 0.0, "variation": 0.08,
		}
		for key: String in values:
			material.set_shader_parameter(key, values[key])
	_made[id] = material
	return material
