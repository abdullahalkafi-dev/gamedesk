extends Node3D
## A flag waving on a pole.

const HEIGHT := 6.5
const CLOTH := Vector2(2.1, 1.25)
const WAVE := """
shader_type spatial;
render_mode cull_disabled;

void vertex() {
	float free = UV.x;
	float swing = sin(TIME * 4.0 - UV.x * 7.0 + NODE_POSITION_WORLD.z) * 0.14 * free;
	VERTEX.z += swing;
	VERTEX.y -= free * free * 0.12;
	NORMAL = normalize(vec3(cos(TIME * 4.0 - UV.x * 7.0 + NODE_POSITION_WORLD.z) * 0.6 * free, 0.0, 1.0));
}

void fragment() {
	float disc = step(length((UV - vec2(0.45, 0.5)) * vec2(1.66, 1.0)), 0.28);
	ALBEDO = mix(vec3(0.02, 0.26, 0.24), vec3(0.85, 0.7, 0.45), disc);
	ROUGHNESS = 0.85;
}
"""

static var _cloth: ShaderMaterial


func _ready() -> void:
	var pole := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.035
	rod.bottom_radius = 0.05
	rod.height = HEIGHT
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.45, 0.47, 0.48)
	metal.metallic = 0.7
	metal.roughness = 0.35
	rod.material = metal
	pole.mesh = rod
	pole.position.y = HEIGHT / 2.0
	add_child(pole)
	if not _cloth:
		_cloth = ShaderMaterial.new()
		_cloth.shader = Shader.new()
		_cloth.shader.code = WAVE
	var sheet := PlaneMesh.new()
	sheet.orientation = PlaneMesh.FACE_Z
	sheet.size = CLOTH
	sheet.subdivide_width = 14
	sheet.material = _cloth
	var flag := MeshInstance3D.new()
	flag.mesh = sheet
	flag.position = Vector3(CLOTH.x / 2.0 + 0.04, HEIGHT - CLOTH.y / 2.0 - 0.05, 0)
	add_child(flag)
