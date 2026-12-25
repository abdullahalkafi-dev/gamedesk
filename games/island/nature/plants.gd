class_name Plants
## The table of all plants and rocks and their meshes. Level 0 is near, 1 middle, 2 far.
## Every mesh stands on its origin with +Y up, carries its materials and can go into a MultiMesh as it is.

## kind: tree, small, grass, flat (lies on ground or water) or rock. solid: "trunk" (a cylinder of
## radius and height), "mesh" (the middle mesh's triangles) or "". scale: natural smallest and largest.
const TABLE := {
	"sakura_old": {"kind": "tree", "near": "res://nature/meshes/sakura_old_0.res", "middle": "res://nature/meshes/sakura_old_1.res", "far": "res://nature/meshes/sakura_old_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.6, "height": 2.4, "scale": Vector2(0.90, 1.15)},
	"sakura_mid": {"kind": "tree", "near": "res://nature/meshes/sakura_mid_0.res", "middle": "res://nature/meshes/sakura_mid_1.res", "far": "res://nature/meshes/sakura_mid_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.3, "height": 2.2, "scale": Vector2(0.85, 1.15)},
	"sakura_young": {"kind": "tree", "near": "res://nature/meshes/sakura_young_0.res", "middle": "res://nature/meshes/sakura_young_1.res", "far": "res://nature/meshes/sakura_young_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.14, "height": 1.8, "scale": Vector2(0.80, 1.20)},
	"sakura_weep": {"kind": "tree", "near": "res://nature/meshes/sakura_weep_0.res", "middle": "res://nature/meshes/sakura_weep_1.res", "far": "res://nature/meshes/sakura_weep_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.34, "height": 3.0, "scale": Vector2(0.90, 1.10)},
	"coconut_a": {"kind": "tree", "near": "res://nature/meshes/coconut_a_0.res", "middle": "res://nature/meshes/coconut_a_1.res", "far": "res://nature/meshes/coconut_a_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.18, "height": 8.0, "scale": Vector2(0.85, 1.15)},
	"coconut_b": {"kind": "tree", "near": "res://nature/meshes/coconut_b_0.res", "middle": "res://nature/meshes/coconut_b_1.res", "far": "res://nature/meshes/coconut_b_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.18, "height": 6.0, "scale": Vector2(0.85, 1.15)},
	"banana_a": {"kind": "tree", "near": "res://nature/meshes/banana_a_0.res", "middle": "res://nature/meshes/banana_a_1.res", "far": "res://nature/meshes/banana_a_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.2, "height": 2.0, "scale": Vector2(0.85, 1.15)},
	"banana_b": {"kind": "tree", "near": "res://nature/meshes/banana_b_0.res", "middle": "res://nature/meshes/banana_b_1.res", "far": "res://nature/meshes/banana_b_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.16, "height": 1.6, "scale": Vector2(0.85, 1.15)},
	"mango_a": {"kind": "tree", "near": "res://nature/meshes/mango_a_0.res", "middle": "res://nature/meshes/mango_a_1.res", "far": "res://nature/meshes/mango_a_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.36, "height": 2.4, "scale": Vector2(0.85, 1.15)},
	"mango_b": {"kind": "tree", "near": "res://nature/meshes/mango_b_0.res", "middle": "res://nature/meshes/mango_b_1.res", "far": "res://nature/meshes/mango_b_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.27, "height": 2.0, "scale": Vector2(0.85, 1.15)},
	"banyan": {"kind": "tree", "near": "res://nature/meshes/banyan_0.res", "middle": "res://nature/meshes/banyan_1.res", "far": "res://nature/meshes/banyan_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 1.3, "height": 4.0, "scale": Vector2(0.90, 1.10)},
	"betel": {"kind": "tree", "near": "res://nature/meshes/betel_0.res", "middle": "res://nature/meshes/betel_1.res", "far": "res://nature/meshes/betel_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.1, "height": 8.0, "scale": Vector2(0.85, 1.15)},
	"bamboo_clump_a": {"kind": "tree", "near": "res://nature/meshes/bamboo_clump_a_0.res", "middle": "res://nature/meshes/bamboo_clump_a_1.res", "far": "res://nature/meshes/bamboo_clump_a_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.85, "height": 4.0, "scale": Vector2(0.85, 1.15)},
	"bamboo_clump_b": {"kind": "tree", "near": "res://nature/meshes/bamboo_clump_b_0.res", "middle": "res://nature/meshes/bamboo_clump_b_1.res", "far": "res://nature/meshes/bamboo_clump_b_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.6, "height": 3.5, "scale": Vector2(0.85, 1.15)},
	"bamboo_stem": {"kind": "tree", "near": "res://nature/meshes/bamboo_stem_0.res", "middle": "res://nature/meshes/bamboo_stem_1.res", "far": "res://nature/meshes/bamboo_stem_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.06, "height": 4.0, "scale": Vector2(0.80, 1.20)},
	"pine_cloud": {"kind": "tree", "near": "res://nature/meshes/pine_cloud_0.res", "middle": "res://nature/meshes/pine_cloud_1.res", "far": "res://nature/meshes/pine_cloud_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.27, "height": 2.6, "scale": Vector2(0.80, 1.20)},
	"pine_forest": {"kind": "tree", "near": "res://nature/meshes/pine_forest_0.res", "middle": "res://nature/meshes/pine_forest_1.res", "far": "res://nature/meshes/pine_forest_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.24, "height": 4.0, "scale": Vector2(0.80, 1.25)},
	"cedar": {"kind": "tree", "near": "res://nature/meshes/cedar_0.res", "middle": "res://nature/meshes/cedar_1.res", "far": "res://nature/meshes/cedar_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.4, "height": 4.0, "scale": Vector2(0.80, 1.25)},
	"maple_green": {"kind": "tree", "near": "res://nature/meshes/maple_green_0.res", "middle": "res://nature/meshes/maple_green_1.res", "far": "res://nature/meshes/maple_green_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.19, "height": 1.6, "scale": Vector2(0.85, 1.15)},
	"maple_red": {"kind": "tree", "near": "res://nature/meshes/maple_red_0.res", "middle": "res://nature/meshes/maple_red_1.res", "far": "res://nature/meshes/maple_red_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.17, "height": 1.4, "scale": Vector2(0.85, 1.15)},
	"dead_a": {"kind": "tree", "near": "res://nature/meshes/dead_a_0.res", "middle": "res://nature/meshes/dead_a_1.res", "far": "res://nature/meshes/dead_a_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.34, "height": 3.0, "scale": Vector2(0.85, 1.20)},
	"dead_b": {"kind": "tree", "near": "res://nature/meshes/dead_b_0.res", "middle": "res://nature/meshes/dead_b_1.res", "far": "res://nature/meshes/dead_b_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.28, "height": 4.0, "scale": Vector2(0.85, 1.20)},
	"dead_c": {"kind": "tree", "near": "res://nature/meshes/dead_c_0.res", "middle": "res://nature/meshes/dead_c_1.res", "far": "res://nature/meshes/dead_c_2.res",
		"materials": ["bark", "foliage"], "solid": "trunk", "radius": 0.4, "height": 2.0, "scale": Vector2(0.85, 1.20)},
	"thorn": {"kind": "small", "near": "res://nature/meshes/thorn_0.res", "middle": "res://nature/meshes/thorn_1.res", "far": "",
		"materials": ["foliage"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.80, 1.30)},
	"bush_a": {"kind": "small", "near": "res://nature/meshes/bush_a_0.res", "middle": "res://nature/meshes/bush_a_1.res", "far": "",
		"materials": ["foliage"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.75, 1.25)},
	"bush_b": {"kind": "small", "near": "res://nature/meshes/bush_b_0.res", "middle": "res://nature/meshes/bush_b_1.res", "far": "",
		"materials": ["foliage"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.75, 1.25)},
	"bush_c": {"kind": "small", "near": "res://nature/meshes/bush_c_0.res", "middle": "res://nature/meshes/bush_c_1.res", "far": "",
		"materials": ["foliage"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.75, 1.20)},
	"hydrangea": {"kind": "small", "near": "res://nature/meshes/hydrangea_0.res", "middle": "res://nature/meshes/hydrangea_1.res", "far": "",
		"materials": ["foliage"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.80, 1.20)},
	"fern": {"kind": "small", "near": "res://nature/meshes/fern_0.res", "middle": "res://nature/meshes/fern_1.res", "far": "",
		"materials": ["foliage"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.70, 1.30)},
	"reed": {"kind": "small", "near": "res://nature/meshes/reed_0.res", "middle": "res://nature/meshes/reed_1.res", "far": "",
		"materials": ["grass"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.75, 1.20)},
	"water_hyacinth": {"kind": "small", "near": "res://nature/meshes/water_hyacinth_0.res", "middle": "res://nature/meshes/water_hyacinth_1.res", "far": "",
		"materials": ["floating"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.70, 1.30)},
	"lotus": {"kind": "small", "near": "res://nature/meshes/lotus_0.res", "middle": "res://nature/meshes/lotus_1.res", "far": "",
		"materials": ["floating"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.80, 1.20)},
	"rice_young": {"kind": "grass", "near": "res://nature/meshes/rice_young_0.res", "middle": "res://nature/meshes/rice_young_1.res", "far": "",
		"materials": ["grass"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.90, 1.15)},
	"rice_gold": {"kind": "grass", "near": "res://nature/meshes/rice_gold_0.res", "middle": "res://nature/meshes/rice_gold_1.res", "far": "",
		"materials": ["grass"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.90, 1.10)},
	"grass_tall": {"kind": "grass", "near": "res://nature/meshes/grass_tall_0.res", "middle": "res://nature/meshes/grass_tall_1.res", "far": "",
		"materials": ["grass"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.75, 1.25)},
	"grass_short": {"kind": "grass", "near": "res://nature/meshes/grass_short_0.res", "middle": "res://nature/meshes/grass_short_1.res", "far": "",
		"materials": ["grass"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.75, 1.30)},
	"flower_a": {"kind": "small", "near": "res://nature/meshes/flower_a_0.res", "middle": "res://nature/meshes/flower_a_1.res", "far": "",
		"materials": ["foliage"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.75, 1.20)},
	"flower_b": {"kind": "small", "near": "res://nature/meshes/flower_b_0.res", "middle": "res://nature/meshes/flower_b_1.res", "far": "",
		"materials": ["foliage"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.75, 1.20)},
	"flower_c": {"kind": "small", "near": "res://nature/meshes/flower_c_0.res", "middle": "res://nature/meshes/flower_c_1.res", "far": "",
		"materials": ["foliage"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.75, 1.20)},
	"petals_ground": {"kind": "flat", "near": "res://nature/meshes/petals_ground_0.res", "middle": "", "far": "",
		"materials": ["foliage"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.70, 1.50)},
	"petals_water": {"kind": "flat", "near": "res://nature/meshes/petals_water_0.res", "middle": "", "far": "",
		"materials": ["floating"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.70, 1.50)},
	"boulder_a": {"kind": "rock", "near": "res://nature/meshes/boulder_a_0.res", "middle": "res://nature/meshes/boulder_a_1.res", "far": "",
		"materials": ["rock"], "solid": "mesh", "radius": 0.0, "height": 0.0, "scale": Vector2(0.60, 1.60)},
	"boulder_b": {"kind": "rock", "near": "res://nature/meshes/boulder_b_0.res", "middle": "res://nature/meshes/boulder_b_1.res", "far": "",
		"materials": ["rock"], "solid": "mesh", "radius": 0.0, "height": 0.0, "scale": Vector2(0.60, 1.60)},
	"boulder_c": {"kind": "rock", "near": "res://nature/meshes/boulder_c_0.res", "middle": "res://nature/meshes/boulder_c_1.res", "far": "",
		"materials": ["rock"], "solid": "mesh", "radius": 0.0, "height": 0.0, "scale": Vector2(0.60, 1.40)},
	"boulder_d": {"kind": "rock", "near": "res://nature/meshes/boulder_d_0.res", "middle": "res://nature/meshes/boulder_d_1.res", "far": "",
		"materials": ["rock"], "solid": "mesh", "radius": 0.0, "height": 0.0, "scale": Vector2(0.60, 1.80)},
	"cliff_a": {"kind": "rock", "near": "res://nature/meshes/cliff_a_0.res", "middle": "res://nature/meshes/cliff_a_1.res", "far": "",
		"materials": ["rock"], "solid": "mesh", "radius": 0.0, "height": 0.0, "scale": Vector2(0.80, 1.50)},
	"cliff_b": {"kind": "rock", "near": "res://nature/meshes/cliff_b_0.res", "middle": "res://nature/meshes/cliff_b_1.res", "far": "",
		"materials": ["rock"], "solid": "mesh", "radius": 0.0, "height": 0.0, "scale": Vector2(0.80, 1.50)},
	"river_stones": {"kind": "rock", "near": "res://nature/meshes/river_stones_0.res", "middle": "res://nature/meshes/river_stones_1.res", "far": "",
		"materials": ["rock"], "solid": "", "radius": 0.0, "height": 0.0, "scale": Vector2(0.70, 1.40)},
}
const LEVELS: Array[String] = ["near", "middle", "far"]

static var _banded := {}


static func ids() -> Array:
	return TABLE.keys()


static func mesh(id: String, level: int) -> Mesh:
	var path: String = TABLE[id][LEVELS[level]]
	return null if path.is_empty() else load(path)


## A copy whose instances dissolve in and out between the given camera distances.
static func banded_mesh(id: String, level: int, fade_in: Vector2, fade_out: Vector2) -> Mesh:
	var key := "%s %d %s %s" % [id, level, fade_in, fade_out]
	if not _banded.has(key):
		_banded[key] = own_mesh(id, level)
		set_fade(_banded[key], fade_in, fade_out)
	return _banded[key]


## A copy with its own materials, for set_fade().
static func own_mesh(id: String, level: int) -> Mesh:
	var copy: Mesh = mesh(id, level).duplicate()
	for i in copy.get_surface_count():
		copy.surface_set_material(i, copy.surface_get_material(i).duplicate())
	return copy


static func set_fade(mesh_: Mesh, fade_in: Vector2, fade_out: Vector2) -> void:
	for i in mesh_.get_surface_count():
		var material: ShaderMaterial = mesh_.surface_get_material(i)
		material.set_shader_parameter("fade_in", fade_in)
		material.set_shader_parameter("fade_out", fade_out)
