class_name GunFinishes
extends RefCounted
## The gun skins that finding relics unlocks: they fit every gun and are numbered after the gun's own skins.

const IDS: Array[String] = ["skin_bamboo", "skin_kintsugi", "skin_moonlight"]
const SIZE := 256


## Laid on the gun from three sides, so no gun needs its own picture.
static func make(id: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(_paint(id))
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * 4.0
	match id:
		"skin_bamboo":
			material.roughness = 0.45
		"skin_kintsugi":
			material.roughness = 0.2
			material.metallic = 0.35
		"skin_moonlight":
			material.roughness = 0.25
			material.metallic = 0.6
			material.emission_enabled = true
			material.emission = Color(0.10, 0.16, 0.34)
			material.emission_energy_multiplier = 0.35
	return material


static func _paint(id: String) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.02
	var cells := FastNoiseLite.new()
	cells.seed = 11
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cells.frequency = 0.022
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var n := noise.get_noise_2d(x, y)
			var colour: Color
			match id:
				"skin_bamboo":      # canes side by side with their joints
					var cane := x % 64
					var round := sin(PI * (cane + 0.5) / 64.0)
					var joint := absi((y + (x / 64) * 37) % 110 - 55)
					colour = Color(0.42, 0.45, 0.18).lerp(Color(0.74, 0.63, 0.32), clampf(n + 0.5, 0.0, 1.0)) * (0.45 + 0.55 * round)
					if joint < 7:
						colour = colour.darkened(0.6 - joint * 0.07)
				"skin_kintsugi":    # dark lacquer mended with gold
					var crack := 1.0 - smoothstep(0.05, 0.22, absf(cells.get_noise_2d(x, y) + 1.0))
					colour = Color(0.035, 0.04, 0.07).lightened(maxf(n, 0.0) * 0.08).lerp(Color(1.0, 0.74, 0.25), crack)
				_:                  # pale moonlight clouds on night blue
					colour = Color(0.08, 0.11, 0.24).lerp(Color(0.72, 0.80, 0.95), smoothstep(-0.15, 0.55, n + noise.get_noise_2d(x * 3, y * 3) * 0.3))
			colour.a = 1.0
			image.set_pixel(x, y, colour)
	image.generate_mipmaps()
	return image
