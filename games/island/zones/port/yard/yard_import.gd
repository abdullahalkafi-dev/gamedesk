@tool
extends EditorScenePostImport
## Gives every yard mesh its game material (by material name) and a collider.

const TEX := "res://textures/"
const PAINT := {
	"red": Color(0.50, 0.085, 0.05), "blue": Color(0.045, 0.17, 0.32), "ochre": Color(0.62, 0.32, 0.055),
	"green": Color(0.10, 0.22, 0.13), "grey": Color(0.42, 0.43, 0.42), "steel_dark": Color(0.07, 0.074, 0.078),
	"steel_yellow": Color(0.72, 0.38, 0.03),
}
const RUST := {"steel_dark": 0.2, "steel_yellow": 0.3, "red": 0.52}
## Material name -> texture file prefix, where they differ.
const PREFIX := {
	"Barrel_01": "Barrel_01_explosive", "military_crate_m_01": "old_military_crate",
	"metal_trash_can_rust.001": "metal_trash_can_rust",
}
const GLOW := {
	"window_glow": Color(1.0, 0.55, 0.22) * 1.5, "lamp_glow": Color(0.72, 0.86, 1.0) * 9.0,
	"industrial_wall_lamp_glass": Color(1.0, 0.62, 0.3) * 9.0, "flood_lights_glass": Color(1.0, 0.86, 0.64) * 9.0,
}

var _materials := {}


func _post_import(scene: Node) -> Object:
	for mesh_node: MeshInstance3D in scene.find_children("*", "MeshInstance3D"):
		var group := mesh_node.name.get_slice("_", 0)
		var mesh := mesh_node.mesh
		for i in mesh.get_surface_count():
			var source := mesh.surface_get_material(i)
			mesh.surface_set_material(i, _material(source.resource_name, group))
		_add_collider(scene, mesh_node, group)
	return scene


func _add_collider(scene: Node, mesh_node: MeshInstance3D, group: String) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = mesh_node.mesh.create_convex_shape(true, true) if group == "props" else mesh_node.mesh.create_trimesh_shape()
	var body := StaticBody3D.new()
	mesh_node.add_child(body)
	body.add_child(shape)
	body.owner = scene
	shape.owner = scene


func _material(id: String, group: String) -> ShaderMaterial:
	var key := id + group
	if not _materials.has(key):
		var m := _create(id)
		m.set_shader_parameter("lightmap", load("res://zones/port/yard/lightmap_%s.exr" % group))
		_materials[key] = m
	return _materials[key]


func _create(id: String) -> ShaderMaterial:
	var paint := id.trim_prefix("paint_")
	if PAINT.has(paint):
		return _make("painted_metal", {
			"paint": PAINT[paint], "rust": RUST.get(paint, 0.45), "noise_tex": _tex("fx/noise.png"),
			"paint_tex": _tex("green_metal_rust_diffuse.jpg"), "paint_normal": _tex("green_metal_rust_nor_gl.jpg"),
			"rust_tex": _tex("rusty_metal_02_diffuse.jpg"), "rust_normal": _tex("rusty_metal_02_nor_gl.jpg"),
		})
	match id:
		"asphalt":
			var ground := _pbr("wet_ground", "asphalt_02", "")
			ground.set_shader_parameter("noise_tex", _tex("fx/noise.png"))
			return ground
		"shutter":
			var shutter := _pbr("static_prop", "painted_metal_shutter", "")
			shutter.set_shader_parameter("metallic_scale", 0.0)
			return shutter
		"concrete":
			return _pbr("static_prop", "concrete_wall_007", "")
		"cladding":
			var cladding := _pbr("static_prop", "corrugated_iron_02", "")
			cladding.set_shader_parameter("tint", Color(0.95, 1.0, 1.0))
			return cladding
		"exterior_aircon_unit_02", "exterior_aircon_unit_rusted_02":
			return _make("static_prop", {"tint": Color(0.05, 0.05, 0.05), "roughness_scale": 0.6, "metallic_scale": 0.0})
	if GLOW.has(id):
		return _make("static_prop", {"tint": Color.BLACK, "metallic_scale": 0.0, "roughness_scale": 0.3, "glow": Vector3(GLOW[id].r, GLOW[id].g, GLOW[id].b)})
	if id.ends_with("_glass"):
		return _make("static_prop", {"tint": Color(0.04, 0.05, 0.05), "roughness_scale": 0.1, "metallic_scale": 0.0})
	if id == "rollershutter_door_graffiti":
		var door := _pbr("static_prop", "rollershutter_door", "_2k")
		door.set_shader_parameter("albedo_tex", _tex("rollershutter_door_graffiti_diff_2k.jpg"))
		return door
	var prop := _pbr("static_prop", PREFIX.get(id, id), "_2k")
	if id.begins_with("metal_trash_can"):
		prop.set_shader_parameter("occlusion", 0.0)  # the source texture has an empty occlusion channel
	return prop


func _pbr(shader: String, prefix: String, suffix: String) -> ShaderMaterial:
	var color := "_diff" if suffix else "_diffuse"
	return _make(shader, {
		"albedo_tex": _tex(prefix + color + suffix + ".jpg"), "normal_tex": _tex(prefix + "_nor_gl" + suffix + ".jpg"),
		"orm_tex": _tex(prefix + "_arm" + suffix + ".jpg"), "metallic_scale": 0.7,  # full metal turns black in shade
	})


func _make(shader: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://zones/port/yard/%s.gdshader" % shader)
	for p: String in params:
		m.set_shader_parameter(p, params[p])
	return m


func _tex(file: String) -> Texture2D:
	assert(ResourceLoader.exists(TEX + file), "missing texture " + file)
	return load(TEX + file)
