class_name Themes
## Every track: its road shape, hills, season, colors and plants.
## Colors are written as they look on screen. Distances are metres.

const ORDER := ["sakura", "coast", "autumn", "snow"]        # key T goes through these

const ALL := {
	"plain": {                                               # flat test ground for the automatic tests
		"title": "Test ground", "hills": 0.0, "bank": 0.0, "slope": 0.08,
		"points": [Vector2(0, -100), Vector2(0, -10), Vector2(0, 90), Vector2(22, 160), Vector2(82, 190),
			Vector2(142, 165), Vector2(152, 105), Vector2(122, 50), Vector2(126, -5), Vector2(166, -55),
			Vector2(172, -120), Vector2(130, -172), Vector2(62, -185), Vector2(14, -158)],
		"ground": [Color(0.24, 0.35, 0.16), Color(0.40, 0.48, 0.23), Color(0.4, 0.38, 0.35)],
		"sun": [-27.0, 148.0, Color(1.0, 0.87, 0.70), 2.3],
		"sky": [Color(0.16, 0.30, 0.58), Color(0.95, 0.68, 0.48)], "clouds": 0.3,
		"plants": []},
	"sakura": {
		"forest": Color(0.17, 0.26, 0.11), "title": "Cherry Blossom Hills  ·  Spring", "hills": 13.0, "bank": 2.4, "slope": 0.075,
		"points": [Vector2(0, -150), Vector2(0, -60), Vector2(0, 60), Vector2(22, 150), Vector2(88, 200),
			Vector2(162, 184), Vector2(196, 118), Vector2(172, 48), Vector2(190, -20), Vector2(250, -62),
			Vector2(276, -132), Vector2(236, -205), Vector2(155, -228), Vector2(82, -222), Vector2(24, -205)],
		"ground": [Color(0.24, 0.33, 0.13), Color(0.36, 0.44, 0.20), Color(0.44, 0.41, 0.38)],
		"sun": [-34.0, 152.0, Color(1.0, 0.92, 0.82), 1.9],
		"sky": [Color(0.24, 0.47, 0.80), Color(0.86, 0.84, 0.90)], "clouds": 0.42,
		"grass": [Color(0.27, 0.40, 0.14), Color(0.42, 0.51, 0.22), 15],
		"plants": [
			{"kind": "cherry", "row": 9.0, "at": 14.6, "size": [1.0, 1.35], "tint": [Color(0.94, 0.76, 0.82), Color(0.98, 0.90, 0.92)]},
			{"kind": "cherry", "count": 170, "from": 21, "to": 90, "size": [0.9, 1.4], "tint": [Color(0.94, 0.72, 0.80), Color(0.98, 0.88, 0.91)]},
			{"kind": "broad", "count": 330, "from": 26, "to": 400, "size": [0.9, 1.5], "tint": [Color(0.24, 0.42, 0.14), Color(0.45, 0.58, 0.20)]},
			{"kind": "broad", "count": 900, "far": 1000, "size": [1.3, 2.2], "tint": [Color(0.24, 0.40, 0.18), Color(0.40, 0.53, 0.24)]},
			{"kind": "bush", "count": 260, "from": 13, "to": 60, "size": [0.7, 1.3], "tint": [Color(0.28, 0.45, 0.16), Color(0.46, 0.58, 0.22)]},
			{"kind": "rock", "count": 70, "from": 13, "to": 120, "size": [0.4, 1.8]}],
		"props": [["lantern", 34.0, 12.7]], "gates": [0.13, 0.46, 0.80],
		"leaves": {"file": "petal", "count": 26000, "size": 0.095, "road": 0.95, "fall": 0.12, "speed": 1.0,
			"colors": [Color(1.0, 0.80, 0.87), Color(1.0, 0.93, 0.95)]},
		"dust": Color(0.52, 0.45, 0.34)},
	"coast": {
		"forest": Color(0.20, 0.28, 0.12), "title": "Sunny Coast  ·  Summer", "hills": 9.0, "bank": 2.4, "slope": 0.06,
		"points": [Vector2(0, -210), Vector2(-9, -105), Vector2(0, 0), Vector2(10, 110), Vector2(-4, 210),
			Vector2(28, 288), Vector2(100, 312), Vector2(160, 262), Vector2(154, 185), Vector2(116, 120),
			Vector2(128, 48), Vector2(176, -12), Vector2(172, -92), Vector2(124, -146), Vector2(128, -214),
			Vector2(98, -280), Vector2(36, -284)],
		"ground": [Color(0.31, 0.37, 0.16), Color(0.45, 0.47, 0.24), Color(0.55, 0.49, 0.41)],
		"sand": Color(0.74, 0.64, 0.47), "sea": true,
		"sun": [-46.0, 128.0, Color(1.0, 0.94, 0.84), 2.05],
		"sky": [Color(0.10, 0.38, 0.80), Color(0.72, 0.86, 0.95)], "clouds": 0.30,
		"grass": [Color(0.35, 0.43, 0.17), Color(0.56, 0.55, 0.30), 8],
		"plants": [
			{"kind": "palm", "row": 13.0, "at": 14.5, "size": [0.85, 1.2], "tint": [Color(0.30, 0.48, 0.14), Color(0.50, 0.62, 0.22)]},
			{"kind": "palm", "count": 170, "from": 18, "to": 90, "size": [0.8, 1.25], "tint": [Color(0.28, 0.46, 0.14), Color(0.50, 0.60, 0.20)]},
			{"kind": "broad", "count": 260, "from": 30, "to": 400, "size": [0.7, 1.2], "tint": [Color(0.27, 0.42, 0.15), Color(0.45, 0.54, 0.20)]},
			{"kind": "broad", "count": 700, "far": 1000, "size": [1.2, 2.0], "tint": [Color(0.27, 0.41, 0.18), Color(0.42, 0.51, 0.22)]},
			{"kind": "bush", "count": 300, "from": 13, "to": 60, "size": [0.6, 1.3], "tint": [Color(0.36, 0.50, 0.18), Color(0.58, 0.62, 0.28)]},
			{"kind": "rock", "count": 150, "from": 14, "to": 200, "size": [0.4, 2.2]}],
		"props": [], "gates": [], "lighthouse": true, "umbrellas": 46,
		"leaves": {"file": "leaf_one", "count": 1500, "size": 0.10, "road": 0.25, "fall": 0.05, "speed": 1.3,
			"colors": [Color(0.55, 0.60, 0.25), Color(0.75, 0.62, 0.32)]},
		"dust": Color(0.86, 0.76, 0.58)},
	"autumn": {
		"forest": Color(0.58, 0.29, 0.09), "title": "Golden Forest  ·  Autumn", "hills": 16.0, "bank": 2.6, "slope": 0.085,
		"points": [Vector2(0, -115), Vector2(0, -20), Vector2(0, 80), Vector2(38, 142), Vector2(98, 134),
			Vector2(128, 80), Vector2(176, 48), Vector2(240, 66), Vector2(288, 24), Vector2(278, -48),
			Vector2(218, -78), Vector2(158, -72), Vector2(116, -108), Vector2(98, -165), Vector2(50, -194), Vector2(10, -170)],
		"ground": [Color(0.36, 0.31, 0.14), Color(0.52, 0.42, 0.18), Color(0.42, 0.38, 0.34)],
		"litter": Color(0.72, 0.36, 0.10),
		"sun": [-24.0, 146.0, Color(1.0, 0.84, 0.62), 2.4],
		"sky": [Color(0.24, 0.40, 0.66), Color(0.95, 0.80, 0.62)], "clouds": 0.38,
		"grass": [Color(0.46, 0.44, 0.18), Color(0.66, 0.54, 0.24), 8],
		"plants": [
			{"kind": "broad", "row": 11.0, "at": 15.2, "size": [0.95, 1.3], "tint": [Color(0.92, 0.34, 0.08), Color(1.0, 0.72, 0.18)]},
			{"kind": "broad", "count": 720, "from": 21, "to": 230, "size": [0.9, 1.55], "tint": [Color(0.80, 0.20, 0.07), Color(1.0, 0.74, 0.20)]},
			{"kind": "pine", "count": 190, "from": 24, "to": 300, "size": [0.8, 1.4], "tint": [Color(0.16, 0.28, 0.14), Color(0.28, 0.38, 0.18)]},
			{"kind": "broad", "count": 1100, "far": 900, "size": [1.3, 2.1], "tint": [Color(0.74, 0.26, 0.09), Color(0.92, 0.64, 0.20)]},
			{"kind": "bush", "count": 280, "from": 13, "to": 60, "size": [0.6, 1.2], "tint": [Color(0.70, 0.28, 0.10), Color(0.75, 0.60, 0.22)]},
			{"kind": "rock", "count": 110, "from": 13, "to": 140, "size": [0.4, 2.0]}],
		"props": [], "gates": [], "cabins": 4,
		"leaves": {"file": "leaf_one", "count": 26000, "size": 0.16, "road": 1.0, "fall": 0.06, "speed": 1.2,
			"colors": [Color(0.86, 0.26, 0.06), Color(1.0, 0.74, 0.18)]},
		"dust": Color(0.50, 0.38, 0.26)},
	"snow": {
		"forest": Color(0.42, 0.47, 0.50), "title": "Snow Mountain  ·  Winter", "hills": 26.0, "bank": 2.0, "slope": 0.095,
		"points": [Vector2(0, -130), Vector2(0, -40), Vector2(0, 60), Vector2(16, 145), Vector2(74, 184),
			Vector2(124, 146), Vector2(112, 78), Vector2(98, 12), Vector2(138, -34), Vector2(190, 2),
			Vector2(204, 80), Vector2(232, 148), Vector2(290, 148), Vector2(314, 78), Vector2(304, -20),
			Vector2(276, -110), Vector2(210, -160), Vector2(134, -156), Vector2(72, -192), Vector2(20, -188)],
		"ground": [Color(0.74, 0.78, 0.85), Color(0.84, 0.87, 0.91), Color(0.40, 0.40, 0.43)],
		"snow": 1.0,
		"sun": [-22.0, 150.0, Color(1.0, 0.88, 0.74), 1.7],
		"sky": [Color(0.32, 0.48, 0.72), Color(0.88, 0.86, 0.88)], "clouds": 0.5,
		"plants": [
			{"kind": "pine", "row": 12.0, "at": 15.0, "size": [0.75, 1.15], "tint": [Color(0.13, 0.25, 0.17), Color(0.22, 0.34, 0.22)]},
			{"kind": "pine", "count": 850, "from": 20, "to": 260, "size": [0.7, 1.45], "tint": [Color(0.12, 0.24, 0.17), Color(0.22, 0.33, 0.21)]},
			{"kind": "pine", "count": 1500, "far": 900, "size": [1.0, 1.9], "tint": [Color(0.12, 0.23, 0.17), Color(0.20, 0.30, 0.21)]},
			{"kind": "rock", "count": 170, "from": 13, "to": 200, "size": [0.5, 2.6]}],
		"props": [], "gates": [], "cabins": 5,
		"leaves": {"file": "", "count": 9000, "size": 0.05, "road": 1.0, "fall": 1.0, "speed": 1.5,
			"colors": [Color(0.95, 0.97, 1.0), Color(1, 1, 1)]},
		"dust": Color(0.78, 0.84, 0.94)}}


static var _wide: FastNoiseLite
static func _peaks(x: float, y: float) -> float:
	if _wide == null:
		_wide = FastNoiseLite.new()
		_wide.seed = 12
		_wide.frequency = 0.0017
		_wide.fractal_octaves = 3
		_wide.fractal_gain = 0.30
	return _wide.get_noise_2d(x, y)


static func base_height(name_: String, p: Vector2, noise: FastNoiseLite, hills: float) -> float:
	## Height of the land before the road is cut into it.
	if hills == 0.0:
		return 0.0
	var n := noise.get_noise_2d(p.x, p.y)
	var h := hills * (n * 1.6 + 0.4)
	var r := p.distance_to(Vector2(130, 0))
	match name_:
		"sakura":
			h += smoothstep(280, 1100, r) * 90.0 * (0.55 + noise.get_noise_2d(p.x * 0.45 + 900, p.y * 0.45))
			var top := p.distance_to(Vector2(-330, 1650))                # one lone snow peak ahead of the start
			h = maxf(h, 560.0 * pow(maxf(0.0, 1.0 - top / 1000.0), 1.75) + noise.get_noise_2d(p.x * 2, p.y * 2) * 12.0)
		"coast":
			var inland := p.x - shore(p.y)
			if inland < 0:
				return maxf(inland * 0.07, -14.0)
			h = minf(inland * 0.055, 2.3) + maxf(0.0, h + 3.0) * smoothstep(26, 150, inland)
			h += smoothstep(320, 1100, r) * 120.0 * maxf(0.0, 0.5 + noise.get_noise_2d(p.x * 0.5, p.y * 0.5)) * smoothstep(80, 600, inland)
		"autumn":
			h += smoothstep(260, 1000, r) * 150.0 * (0.55 + noise.get_noise_2d(p.x * 0.5 + 400, p.y * 0.5))
		"snow":
			var ridge := 1.0 - absf(_peaks(p.x + 300, p.y)) * 2.2
			ridge += _peaks(p.x * 2.3, p.y * 2.3 + 700) * 0.22
			h += smoothstep(270, 1300, r) * 430.0 * maxf(0.05, ridge)
	return h


static func shore(z: float) -> float:
	return -38.0 + 7.0 * sin(z * 0.013) + 3.0 * sin(z * 0.041 + 1.0)
