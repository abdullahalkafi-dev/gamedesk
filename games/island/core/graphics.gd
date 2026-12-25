extends Node
## The four graphics presets. Other scripts read `Graphics.now.<key>` and listen to `changed`.

signal changed

const NAMES: Array[String] = ["Low", "Medium", "High", "Ultra"]
## grass: share of the grass drawn; grass_range, tree_range: metres; crowd: share of small decoration and particles.
## texture_size: the longest side a texture keeps in video memory, 0 for all of it.
const PRESETS := {
	"Low": {
		"scale": 0.67, "upscaler": Viewport.SCALING_3D_MODE_FSR, "aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"shadow_size": 2048, "shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "shadow_distance": 60.0, "shadow_blend": false, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		"ssao": false, "ssil": false, "ssr": false, "volumetric": false, "gi": false, "anisotropy": Viewport.ANISOTROPY_4X, "lod": 3.0,
		"ao_quality": 0, "ssr_steps": 0, "fog_size": 0, "grass": 0.35, "grass_range": 45.0, "tree_range": 110.0, "crowd": 0.4, "local_shadows": false, "texture_size": 1024,
	},
	"Medium": {
		"scale": 1.0, "upscaler": Viewport.SCALING_3D_MODE_BILINEAR, "aa": Viewport.SCREEN_SPACE_AA_SMAA,
		"shadow_size": 4096, "shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "shadow_distance": 90.0, "shadow_blend": false, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		"ssao": true, "ssil": false, "ssr": false, "volumetric": false, "gi": false, "anisotropy": Viewport.ANISOTROPY_8X, "lod": 1.5,
		"ao_quality": 1, "ssr_steps": 0, "fog_size": 0, "grass": 0.6, "grass_range": 65.0, "tree_range": 150.0, "crowd": 0.7, "local_shadows": false, "texture_size": 0,
	},
	"High": {
		"scale": 1.0, "upscaler": Viewport.SCALING_3D_MODE_BILINEAR, "aa": Viewport.SCREEN_SPACE_AA_SMAA,
		"shadow_size": 4096, "shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "shadow_distance": 140.0, "shadow_blend": true, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		"ssao": true, "ssil": false, "ssr": true, "volumetric": true, "gi": false, "anisotropy": Viewport.ANISOTROPY_8X, "lod": 1.0,
		"ao_quality": 2, "ssr_steps": 32, "fog_size": 64, "grass": 1.0, "grass_range": 90.0, "tree_range": 200.0, "crowd": 1.0, "local_shadows": true, "texture_size": 0,
	},
	"Ultra": {
		"scale": 1.0, "upscaler": Viewport.SCALING_3D_MODE_BILINEAR, "aa": Viewport.SCREEN_SPACE_AA_SMAA,
		"shadow_size": 8192, "shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "shadow_distance": 220.0, "shadow_blend": true, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
		"ssao": true, "ssil": true, "ssr": true, "volumetric": true, "gi": true, "anisotropy": Viewport.ANISOTROPY_16X, "lod": 0.6,
		"ao_quality": 3, "ssr_steps": 80, "fog_size": 96, "grass": 1.5, "grass_range": 130.0, "tree_range": 320.0, "crowd": 1.5, "local_shadows": true, "texture_size": 0,
	},
}

## The 3D scale stays between these while it follows the target frame rate.
const AUTO_SCALE := Vector2(0.6, 1.0)
## Milliseconds of a frame that changing textures may take; at least one is changed each frame.
const TEXTURE_TIME := 3.0
const KEEP_FPS: Array[String] = ["Off", "60", "90", "120"]

var preset := "High"
var now: Dictionary = PRESETS.High
## Frame rate the 3D scale is changed to keep; 0 leaves the scale alone.
var target_fps := 0:
	set(value):
		target_fps = value
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), value > 0)
		set_process(value > 0)

var _files: Array[String] = []   # every texture of the game
var _limited := {}   # path -> the side it was cut to
var _wait := 0.0
var _fitting := 0   # grows with every new round of fitting, which ends the one before


func _ready() -> void:
	set_process(false)
	apply(suggested())


## Judged by the graphics card's time, so vertical sync and a frame limit do not mislead it.
func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	var viewport := get_viewport()
	var share := RenderingServer.viewport_get_measured_render_time_gpu(viewport.get_viewport_rid()) * target_fps / 1000.0
	if share > 0.9 or share < 0.65:
		viewport.scaling_3d_scale = clampf(viewport.scaling_3d_scale + (-0.05 if share > 0.9 else 0.05), AUTO_SCALE.x, AUTO_SCALE.y)


func apply(preset_name: String) -> void:
	preset = preset_name
	now = PRESETS[preset]
	var viewport := get_viewport()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if is_light_renderer() else now.upscaler
	viewport.scaling_3d_scale = now.scale
	viewport.screen_space_aa = now.aa
	viewport.anisotropic_filtering_level = now.anisotropy
	viewport.mesh_lod_threshold = now.lod
	viewport.use_debanding = true
	viewport.use_occlusion_culling = true
	RenderingServer.directional_shadow_atlas_set_size(now.shadow_size, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(now.shadow_filter)
	RenderingServer.environment_set_ssao_quality(now.ao_quality, true, 0.5, 2, 50, 300)
	if now.volumetric:
		RenderingServer.environment_set_volumetric_fog_volume_size(now.fog_size, now.fog_size)
	changed.emit()
	fit_textures.call_deferred()


## Cuts the textures that are loaded to the preset's size, or gives them their full size back.
## The smaller mip levels are kept as they are, so nothing is compressed again. Spread over many frames.
func fit_textures() -> void:
	var side: int = now.texture_size
	_fitting += 1
	var mine := _fitting
	if side == 0 and _limited.is_empty():
		return
	if _files.is_empty():
		var found: Array[String] = []
		var listing := WorkerThreadPool.add_task(_list_textures.bind("res://", found))
		while not WorkerThreadPool.is_task_completed(listing):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(listing)
		_files = found
	var start := Time.get_ticks_usec()
	for path in _files:
		if Time.get_ticks_usec() - start > TEXTURE_TIME * 1000.0:
			await get_tree().process_frame
			start = Time.get_ticks_usec()
		if mine != _fitting:
			return
		if not ResourceLoader.has_cached(path) or _limited.get(path, 0) == side:
			continue
		var texture := load(path) as CompressedTexture2D
		if texture == null or (not _limited.has(path) and maxi(texture.get_width(), texture.get_height()) <= side):
			continue
		var full := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as CompressedTexture2D
		var image := full.get_image()
		if image == null or not image.has_mipmaps():
			continue
		var skip := 0
		while side > 0 and maxi(image.get_width(), image.get_height()) >> skip > side:
			skip += 1
		if skip > 0:
			image = Image.create_from_data(image.get_width() >> skip, image.get_height() >> skip, true, image.get_format(),
				image.get_data().slice(image.get_mipmap_offset(skip)))
		RenderingServer.texture_replace(texture.get_rid(), RenderingServer.texture_2d_create(image))
		if side > 0:
			_limited[path] = side
		else:
			_limited.erase(path)


static func _list_textures(folder: String, found: Array[String]) -> void:
	for file in ResourceLoader.list_directory(folder):
		# The maps of the ground are data, and the far pictures of the plants are read by their size in pixels.
		if folder + file == "res://world/" or file.begins_with("nature_far"):
			continue
		if file.ends_with("/"):
			_list_textures(folder + file, found)
		elif file.get_extension() in ["png", "jpg", "jpeg", "webp"]:
			found.append(folder + file)


func apply_to(environment: Environment, sun: DirectionalLight3D) -> void:
	sun.directional_shadow_mode = now.shadow_mode
	sun.directional_shadow_max_distance = now.shadow_distance
	sun.directional_shadow_blend_splits = now.shadow_blend
	environment.ssao_enabled = now.ssao
	environment.ssil_enabled = now.ssil
	environment.ssr_enabled = now.ssr
	environment.sdfgi_enabled = now.gi
	environment.volumetric_fog_enabled = now.volumetric
	if now.ssr:
		environment.ssr_max_steps = now.ssr_steps


func suggested() -> String:
	return "High" if has_graphics_card() else "Low"


func has_graphics_card() -> bool:
	return RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU


## The light renderer needs about half the GPU time, but has no SSAO, SSR or volumetric light.
func is_light_renderer() -> bool:
	return RenderingServer.get_current_rendering_method() == "mobile"


## The renderer is fixed at startup, so changing it restarts the game.
func restart_with(method: String) -> void:
	OS.set_restart_on_exit(true, ["--rendering-method", method])
	get_tree().quit()
