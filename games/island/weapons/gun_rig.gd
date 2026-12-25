class_name GunRig
extends Node3D
## One gun as it looks: model, finish, sight, moving parts and muzzle flash. Used in first and third person.

## The gun is always drawn with this view angle, so it keeps its shape at any zoom.
const VIEW_FOV := 60.0
const CLIP_SCALE := 0.3  # keeps the barrel out of walls
const OPTICS := {"red_dot": "res://gear/red_dot.glb", "scope4": "res://gear/scope.glb", "scope8": "res://gear/scope.glb"}

static var _materials := {}

var data: GunData
var first_person := false
var sight: StringName = &"iron"
var parts := {}
var flash: Node3D

var _optic: Node3D
var _meshes: Array[MeshInstance3D] = []
var _flash_time := 0.0


static func build(gun: GunData, skin: int, sight_name: StringName, is_first_person: bool) -> GunRig:
	var rig := GunRig.new()
	rig.data = gun
	rig.first_person = is_first_person
	var model: Node3D = gun.model.instantiate()
	rig.add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		rig._meshes.append(mesh)
		rig.parts[StringName(mesh.name)] = mesh
		rig._prepare(mesh)
	if is_first_person and gun.kind == &"pistol" and not rig.parts.has(&"mag"):
		rig._add_magazine()
	if gun.action == &"bolt" and rig.parts.has(&"bolt"):
		rig._add_bolt_body()
	rig.set_skin(skin)
	rig.set_sight(sight_name)
	rig.flash = rig._make_flash()
	rig.flash.position = gun.muzzle
	rig.add_child(rig.flash)
	return rig


## Something else that is held in first person, drawn like the gun.
static func prop(path: String) -> Node3D:
	var thing: Node3D = load(path).instantiate()
	var rig := GunRig.new()
	rig.first_person = true
	for mesh: MeshInstance3D in thing.find_children("*", "MeshInstance3D"):
		rig._prepare(mesh)
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, rig._adapted(mesh.mesh.surface_get_material(i)))
	rig.free()
	return thing


func set_skin(skin: int) -> void:
	var material := _finish(posmod(skin, data.skins.size() + GunFinishes.IDS.size()))
	for mesh in _meshes:
		mesh.material_override = material


func set_sight(sight_name: StringName) -> void:
	sight = sight_name
	if _optic:
		_optic.queue_free()
		_optic = null
	if parts.has(&"irons"):
		parts[&"irons"].visible = not OPTICS.has(String(sight_name))  # they fold down under an optic
	if not OPTICS.has(String(sight_name)):
		return
	_optic = load(OPTICS[String(sight_name)]).instantiate()
	_optic.position = data.rail
	for mesh: MeshInstance3D in _optic.find_children("*", "MeshInstance3D"):
		_prepare(mesh)
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, _adapted(mesh.mesh.surface_get_material(i)))
	if sight_name == &"red_dot":
		_optic.add_child(_red_dot_glass())
	add_child(_optic)


func muzzle_position() -> Vector3:
	return to_global(data.muzzle)


## Shows the flash for a moment; the caller adds the light.
func fire_flash() -> void:
	flash.visible = true
	flash.rotation.z = randf() * TAU
	flash.scale = Vector3.ONE * randf_range(0.8, 1.25) * (1.5 if data.sound_set in [&"shotgun", &"sniper"] else 1.0)
	_flash_time = 0.045


func _process(delta: float) -> void:
	if flash.visible:
		_flash_time -= delta
		flash.visible = _flash_time > 0.0


## A plain magazine inside the grip of a pistol whose model has none, so the hand has one to change.
func _add_magazine() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.018, 0.105, 0.032)
	var shape := SurfaceTool.new()
	shape.append_from(box, 0, Transform3D(Basis(Vector3.RIGHT, -0.18), data.right_hand + Vector3(0, -0.012, 0.002)))
	shape.set_material(_steel(0.09))
	var magazine := MeshInstance3D.new()
	magazine.mesh = shape.commit()
	_prepare(magazine)
	add_child(magazine)
	parts[&"mag"] = magazine


## The rod of the bolt, hidden in the receiver until the handle is drawn back. Without it the handle floats.
func _add_bolt_body() -> void:
	var handle: MeshInstance3D = parts[&"bolt"]
	var rod := CylinderMesh.new()
	rod.top_radius = 0.0095
	rod.bottom_radius = 0.0095
	rod.height = 0.11
	rod.material = _steel(0.35)
	var body := MeshInstance3D.new()
	body.mesh = rod
	body.rotation.x = PI / 2.0
	body.position = Vector3(0, data.muzzle.y, handle.get_aabb().position.z - 0.035)
	_prepare(body)
	handle.add_child(body)


func _steel(shade: float) -> BaseMaterial3D:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(shade, shade * 1.05, shade * 1.1)
	steel.metallic = 0.8
	steel.roughness = 0.4
	return _view_model(steel)


func _prepare(mesh: MeshInstance3D) -> void:
	if first_person:
		mesh.layers = Layers.RENDER_GUN
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.extra_cull_margin = 2.0
	else:
		mesh.visibility_range_end = 250.0


func _finish(skin: int) -> BaseMaterial3D:
	var reward := skin - data.skins.size()
	var key := "%s/%d/%s" % [data.id, skin, first_person] if reward < 0 else "%s/%s" % [GunFinishes.IDS[reward], first_person]
	if not _materials.has(key) and reward >= 0:
		_materials[key] = _view_model(GunFinishes.make(GunFinishes.IDS[reward]))
	elif not _materials.has(key):
		var material := ORMMaterial3D.new()
		material.albedo_texture = data.skins[skin]
		material.orm_texture = data.orm
		material.normal_enabled = true
		material.normal_texture = data.normal
		material.ao_light_affect = 0.4
		_materials[key] = _view_model(material)
	return _materials[key]


func _adapted(source: Material) -> Material:
	if not first_person:
		return source
	var key := "%s" % source.get_rid().get_id()
	if not _materials.has(key):
		_materials[key] = _view_model(source.duplicate())
	return _materials[key]


func _view_model(material: BaseMaterial3D) -> BaseMaterial3D:
	if first_person:
		material.use_z_clip_scale = true
		material.z_clip_scale = CLIP_SCALE
		material.use_fov_override = true
		material.fov_override = VIEW_FOV
	return material


func _red_dot_glass() -> MeshInstance3D:
	var glass := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.033, 0.03)
	glass.mesh = quad
	glass.position = Vector3(0, 0.031, -0.014)
	var material := ShaderMaterial.new()
	material.shader = load("res://weapons/red_dot.gdshader")
	material.set_shader_parameter("view_fov", VIEW_FOV if first_person else 0.0)
	material.set_shader_parameter("clip_scale", CLIP_SCALE)
	glass.material_override = material
	_prepare(glass)
	return glass


## Two crossed cards and a star facing the shooter.
func _make_flash() -> Node3D:
	var root := Node3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = load("res://textures/fx/muzzle_flash.png")
	material.albedo_color = Color(2.6, 2.2, 1.8)
	_view_model(material)
	for card: Array in [[Vector3.ZERO, Vector2(0.17, 0.17), Vector3.ZERO],
			[Vector3(0, 0, -0.08), Vector2(0.24, 0.09), Vector3(0, PI / 2, 0)],
			[Vector3(0, 0, -0.08), Vector2(0.09, 0.24), Vector3(PI / 2, 0, 0)]]:
		var mesh := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = card[1]
		mesh.mesh = quad
		mesh.position = card[0]
		mesh.rotation = card[2]
		mesh.material_override = material
		_prepare(mesh)
		root.add_child(mesh)
	root.visible = false
	return root
