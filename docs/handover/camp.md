# Handover: military camp (zone id `camp`)

Read `docs/10-working-on-a-part.md`, `08-island.md`, `09-building-guide.md` first. Zone centre (672, 38, -452), flat radius 92 m.

## Built
- Models build in Blender without errors (`zones/camp/models/`, `camp.json`): HQ (2 floors + roof), 2 barracks, armoury, signals hut, radar + dish tower, power house, mess, hangar + helicopter, fuel store, guard house, bunker, drain tunnel, rock climb, rail siding + 2 wagons, dock, 2 trucks, 4 towers, fences, gates, doors, sandbags, props, yard ground, trail. About 0.55 M triangles summed by hand (not measured).
- Textures (`art/camp_tex.py`, run) and `alarm.wav` (`art/camp_sound.py`, run).
- Written but **never run**: `zones/camp/camp.gd`, `mats.gd`, `camp_camera.gd`, `camp_cut.gd`, `camp.tscn`, `bake_navigation.gd`, 5 shaders.

## Half done
- First Godot import was stopped part way. No script or shader has been loaded once. No picture taken.

## Missing
- `navigation.tres`; walk test; reachability check; pictures (day, 18.2, 21) and two improvement rounds; GPU time and draw calls; `.import`/`.uid` files; cover and plants (lead only).

## Interface in camp.gd (`class_name Camp extends Zone`)
- `secrets()` Secret_1..8: HQ safe upstairs, armoury table, signals desk, radar desk, hangar bench, rail platform table, bunker vault safe, mess desk.
- `raider_starts()` 8 (4 west forest, 4 beach), `guard_starts()` 8 (barracks), `exits()` [Exit_dock, Exit_truck]
- `patrols()` 9 routes (Array of Array[Marker3D]), `posts()`, `covers()`, `boat_places()`, `truck_places()`
- `jobs()` [Job_generator, Job_radar, Job_cameras] Interactables; the rules decide what using them does.
- `cameras()` 8 nodes (`watching`, `head`, `look_direction()`), `set_power(on)`, `set_radar(on)`, `alarm(on)`, `area`
- Nodes `Cut_1..3` (group `fence_cut`, child `Use`, `is_cut()`, signal `opened`, NavigationLink3D). Signals `power_changed`, `alarm_changed`.

## Layout (zone coords: x east, z south)
- Inner fence: (-58,-52) (-30,-66) (30,-66) (62,-50), rock rampart (70,-20) (72,30), fence (48,52) (-56,52) (-70,26) (-70,-28). Outer fence 3.5 m outside.
- Main gate x -27.2..-20.8, cove gate x 23.85..28.15, both at z 52 / 55.5. Cuts: north x -12, west z 16, south x 6.
- HQ (0,-36); barracks (-46,-30), (-46,4) yaw 90; mess (-43,32) yaw 90; armoury (-22,-12); signals (-25,-53); radar (30,-52); dish tower (44,-52); power (52,-25) yaw -90; hangar (42,3) yaw -90; fuel (56,32); guard house (-32,45)
- Bunker (4,6), mound 30 x 18 and 3.6 high (terrain cannot be dug: huts on top, stairs down to ground level). Drain (-71.75,-6), bank 2.8 high. Climb (71,12). Rail (2,26). Dock land end (70,165), deck at world y 1.2. Towers (-52,-47), (56,-42), (-58,38) yaw 180, (40,44).

## Rebuild (from `games/island`)
- `python art/camp_tex.py` (project venv), `python art/camp_sound.py`
- `blender -b --factory-startup -P art/camp_build.py [-- model names]` (about 1 min; needs `assets_src/polyhaven` of the main checkout)
- `python ../../tools/gpu.py -- <godot> --path . --import` (long: run in the background; copy `.godot` from the main checkout first)

## Next steps, in order
1. Finish the import; load `camp.tscn` headless and fix script and shader errors (likely in camp.gd, mats.gd).
2. `<godot> --headless --path games/island -s zones/camp/bake_navigation.gd`, add the `navigation.tres` ext_resource to `camp.tscn`'s NavigationRegion3D, fix every FAIL.
3. Write `zones/camp/check_walk.gd` (see `tests/walk_test.gd`): doors, stairs, towers, tunnel, bunker, rock climb, cuts.
4. Pictures with `tests/shot.gd` on `world/island.tscn` (world = zone + (672,38,-452)); fix twice; measure draw calls and triangles at High.
