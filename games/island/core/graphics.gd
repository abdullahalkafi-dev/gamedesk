extends Node
## The four graphics presets. Other scripts read `Graphics.now.<key>` and listen to `changed`.

signal changed

const NAMES: Array[String] = ["Low", "Medium", "High", "Ultra"]
## grass: share of the grass drawn; grass_range, tree_range: metres; crowd: share of small decoration and particles.
const PRESETS := {
	"Low": {
		"scale": 0.67, "upscaler": Viewport.SCALING_3D_MODE_FSR, "aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"shadow_size": 2048, "shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "shadow_distance": 60.0, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		"ssao": false, "ssil": false, "ssr": false, "volumetric": false, "gi": false, "anisotropy": Viewport.ANISOTROPY_4X, "lod": 3.0,
		"ao_quality": 0, "ssr_steps": 0, "fog_size": 0, "grass": 0.35, "grass_range": 45.0, "tree_range": 110.0, "crowd": 0.4, "local_shadows": false,
	},
	"Medium": {
		"scale": 1.0, "upscaler": Viewport.SCALING_3D_MODE_BILINEAR, "aa": Viewport.SCREEN_SPACE_AA_SMAA,
		"shadow_size": 4096, "shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "shadow_distance": 90.0, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		"ssao": true, "ssil": false, "ssr": false, "volumetric": false, "gi": false, "anisotropy": Viewport.ANISOTROPY_8X, "lod": 1.5,
		"ao_quality": 1, "ssr_steps": 0, "fog_size": 0, "grass": 0.6, "grass_range": 65.0, "tree_range": 150.0, "crowd": 0.7, "local_shadows": false,
	},
	"High": {
		"scale": 1.0, "upscaler": Viewport.SCALING_3D_MODE_BILINEAR, "aa": Viewport.SCREEN_SPACE_AA_SMAA,
		"shadow_size": 4096, "shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "shadow_distance": 140.0, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		"ssao": true, "ssil": false, "ssr": true, "volumetric": true, "gi": false, "anisotropy": Viewport.ANISOTROPY_16X, "lod": 1.0,
		"ao_quality": 2, "ssr_steps": 32, "fog_size": 64, "grass": 1.0, "grass_range": 90.0, "tree_range": 200.0, "crowd": 1.0, "local_shadows": true,
	},
	"Ultra": {
		"scale": 1.0, "upscaler": Viewport.SCALING_3D_MODE_FSR2, "aa": Viewport.SCREEN_SPACE_AA_DISABLED,
		"shadow_size": 8192, "shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "shadow_distance": 220.0, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
		"ssao": true, "ssil": true, "ssr": true, "volumetric": true, "gi": true, "anisotropy": Viewport.ANISOTROPY_16X, "lod": 0.6,
		"ao_quality": 3, "ssr_steps": 80, "fog_size": 96, "grass": 1.5, "grass_range": 130.0, "tree_range": 320.0, "crowd": 1.5, "local_shadows": true,
	},
}

var preset := "High"
var now: Dictionary = PRESETS.High


func _ready() -> void:
	apply(suggested())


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
	RenderingServer.environment_set_ssao_quality(now.ao_quality, now.ao_quality < 3, 0.5, 2, 50, 300)
	if now.volumetric:
		RenderingServer.environment_set_volumetric_fog_volume_size(now.fog_size, now.fog_size)
	changed.emit()


func apply_to(environment: Environment, sun: DirectionalLight3D) -> void:
	sun.directional_shadow_mode = now.shadow_mode
	sun.directional_shadow_max_distance = now.shadow_distance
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
