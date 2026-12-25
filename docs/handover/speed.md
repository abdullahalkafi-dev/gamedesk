# Speed work: handover

## Targets
1080p High on GTX 1660 Ti: GPU <= 11 ms, CPU <= 8 ms in the worst view, no hitch above 25 ms. Low: GPU <= 3.2 ms at 720p render size.
Load < 12 s, video memory < 3.5 GB High / 1.5 GB Low / 5.5 GB Ultra. Installed game may be 5 to 6 GB (export now 1.05 GB).

## Measured before any change (High, 1080p; PC was also running other jobs, so CPU and frame times are suspect)
- Load 9.6 s, video memory 1845 MB (textures 1449, buffers 233). Route: average 13.8 ms, 99 % 62 ms, worst 120 ms, 371 frames > 25 ms.
- GPU ms: bazaar 11.2, japan 11.0, bamboo 11.2, bangla street 11.9, bangla worst 12.5; all others under 11.
- Draw calls / M triangles: bangla worst 5627 / 4.0, bangla street 5407 / 3.9, japan turn 4561 / 4.1, bazaar 3366 / 3.1.
- Render CPU: bazaar 9-12 ms, bangla 8 ms standing still (target for all CPU work is 8).
- Static meshes: bazaar 410 surfaces, 0.50 M tris; bangla 741, 0.70 M; japan 943, 0.88 M, 60 materials. Merged by material per 32 m cell: 176 / 382 / 584.
- Plants 60067, of them 15404 solid.

## Changed (load, walk, match, vehicle headless tests passed)
- tests/bench.gd: fixed route, per-place table.
- nature/plant_field.gd: level sorting on WorkerThreadPool, one buffer set per MultiMesh, interpolation off (warning gone),
  tree and rock collision built once for the whole island, independent of the camera.
- nature/grass_field.gd: blocks filled on worker threads. Samplers must only read data. File uses CRLF.

## Half done: hitches are NOT fixed
- Second run after the change was no better (average 21 ms, worst 158 ms, load 8.5 s), with other Godot jobs running.
- While moving (drive north): process about 20 ms, render CPU about 30 ms, frame 55 ms; standing views are normal.
  Timers in the two _process functions showed only 4-6 ms per field now and then (first grass fill 60 ms once).
- Was testing: same drive with plant updates off, grass off, both off. No result yet.

## Ideas, by expected gain
1. Find the moving cost: rerun on an idle PC; switch off plant sorting, grass, Zone "Near" toggling, sun shadow in turn.
   Suspects: MultiMesh buffer uploads (spread them, or keep buffers and only change visible_instance_count), worker threads starving render culling.
2. Bake merged static meshes per material and grid cell (with LODs via ImporterMesh), keep doors, pumps, koi and scripted parts apart. Cuts draw calls and render CPU.
3. Far stand-ins for houses; visibility_range and no shadows on small props; shadow distance per preset.
4. Texture size by preset (Low 1K, Medium/High 2K, Ultra full), BC7 for close textures; describe in docs/09-building-guide.md.
5. Occluders: many OccluderInstance3D already exist; measure whether occlusion culling helps.
6. Automatic render resolution in core/graphics.gd ("auto", target 60/90/120, scale 0.6-1.0); check presets differ.

## Commands (from the repo root)
G=C:/Users/kafik/AppData/Local/Programs/Godot/Godot_v4.8-stable_win64_console.exe
python tools/gpu.py --alone -- $G --path games/island --windowed --resolution 1920x1080 -s tests/bench.gd -- [preset=Low] [only="drive north"] [out=C:/folder]
$G --headless --path games/island -s tests/load_test.gd   (also walk_test, match_test, vehicle_test)

## Next steps in order
1. Check no other Godot or Blender job runs, then bench (out=folder gives frames.csv and pictures).
2. Idea 1 until no hitch above 25 ms. 3. Take 8 fixed "before" views with tests/shot.gd on res://world/island.tscn (from main), then idea 2.
4. Ideas 3 to 6. 5. Write docs/11-speed.md (before/after table), update docs/09 for other workers. Test Low at scale 0.67.
Do not edit zones/camp, school, mansion, lighthouse, home, characters/ or activities/.
