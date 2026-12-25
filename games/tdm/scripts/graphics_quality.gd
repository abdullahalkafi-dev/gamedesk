class_name GraphicsQuality
extends RefCounted
## The four graphics presets, and the code that applies one to a running scene.

const NAMES: Array[String] = ["Low", "Medium", "High", "Ultra"]

const PRESETS := {
	"Low": {
		"scale": 0.67, "upscaler": Viewport.SCALING_3D_MODE_FSR, "aa": Viewport.SCREEN_SPACE_AA_FXAA, "msaa": Viewport.MSAA_DISABLED,
		"shadow_size": 2048, "shadow_mode": DirectionalLight3D.SHADOW_ORTHOGONAL, "shadow_distance": 32.0, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		"ssao": false, "ssil": false, "ssr": false, "volumetric": false, "glow": true, "anisotropy": Viewport.ANISOTROPY_4X, "lod": 3.0, "ao_quality": 0, "ssr_steps": 0, "fog_size": 0,
	},
	"Medium": {
		"scale": 1.0, "upscaler": Viewport.SCALING_3D_MODE_BILINEAR, "aa": Viewport.SCREEN_SPACE_AA_SMAA, "msaa": Viewport.MSAA_DISABLED,
		"shadow_size": 4096, "shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "shadow_distance": 50.0, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		"ssao": true, "ssil": false, "ssr": false, "volumetric": false, "glow": true, "anisotropy": Viewport.ANISOTROPY_8X, "lod": 1.5, "ao_quality": 1, "ssr_steps": 0, "fog_size": 0,
	},
	"High": {
		"scale": 1.0, "upscaler": Viewport.SCALING_3D_MODE_BILINEAR, "aa": Viewport.SCREEN_SPACE_AA_SMAA, "msaa": Viewport.MSAA_2X,
		"shadow_size": 4096, "shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "shadow_distance": 70.0, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		"ssao": true, "ssil": false, "ssr": true, "volumetric": true, "glow": true, "anisotropy": Viewport.ANISOTROPY_16X, "lod": 1.0, "ao_quality": 2, "ssr_steps": 48, "fog_size": 64,
	},
	"Ultra": {
		"scale": 1.0, "upscaler": Viewport.SCALING_3D_MODE_FSR2, "aa": Viewport.SCREEN_SPACE_AA_DISABLED, "msaa": Viewport.MSAA_DISABLED,
		"shadow_size": 8192, "shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "shadow_distance": 90.0, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
		"ssao": true, "ssil": true, "ssr": true, "volumetric": true, "glow": true, "anisotropy": Viewport.ANISOTROPY_16X, "lod": 0.5, "ao_quality": 3, "ssr_steps": 96, "fog_size": 96,
	},
}


static func apply(preset_name: String, viewport: Viewport, environment: Environment, sun: DirectionalLight3D) -> void:
	var p: Dictionary = PRESETS[preset_name]
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if is_light_renderer() else p.upscaler
	viewport.scaling_3d_scale = p.scale
	viewport.screen_space_aa = p.aa
	viewport.msaa_3d = p.msaa
	viewport.anisotropic_filtering_level = p.anisotropy
	viewport.mesh_lod_threshold = p.lod
	viewport.use_debanding = true

	sun.directional_shadow_mode = p.shadow_mode
	sun.directional_shadow_max_distance = p.shadow_distance
	RenderingServer.directional_shadow_atlas_set_size(p.shadow_size, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(p.shadow_filter)

	environment.ssao_enabled = p.ssao
	environment.ssil_enabled = p.ssil
	environment.ssr_enabled = p.ssr
	environment.glow_enabled = p.glow
	environment.volumetric_fog_enabled = p.volumetric
	environment.fog_enabled = not p.volumetric
	if p.ssr:
		environment.ssr_max_steps = p.ssr_steps
	if p.volumetric:
		RenderingServer.environment_set_volumetric_fog_volume_size(p.fog_size, p.fog_size)
	RenderingServer.environment_set_ssao_quality(p.ao_quality, p.ao_quality < 3, 0.5, 2, 50, 300)


static func suggested() -> String:
	return "High" if has_graphics_card() else "Low"


static func has_graphics_card() -> bool:
	return RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU


## The light renderer needs about half the GPU time, but has no SSAO, SSR or volumetric light.
static func is_light_renderer() -> bool:
	return RenderingServer.get_current_rendering_method() == "mobile"


## The renderer is fixed at startup, so changing it restarts the game.
static func restart_with(method: String, tree: SceneTree) -> void:
	OS.set_restart_on_exit(true, ["--rendering-method", method])
	tree.quit()
