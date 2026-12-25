# Speed

How the island is kept fast, what it costs now, and what a new place has to know.

## Measured

Whole route on 25 December at 14:00, 1080p, High, GTX 1660 Ti, other jobs running: 10.9 ms on average, 99 % under 23.8 ms, worst frame 57.5 ms, 45 of 6,013 frames above 25 ms. Video memory 2377 MB (textures 1532, buffers 645).

| Place | Frame ms | GPU ms | Draw calls | M triangles |
|---|---|---|---|---|
| Bazaar | 16.2 | 10.6 | 3081 | 4.80 |
| Japanese village | 14.9 | 11.4 | 1895 | 5.06 |
| Bamboo | 14.8 | 14.3 | 1644 | 5.78 |
| Bangladeshi street | 12.9 | 12.2 | 3495 | 5.41 |
| Bangladeshi village, worst | 13.7 | 12.8 | 3260 | 5.55 |
| Camp yard | 11.4 | 10.5 | 2945 | 6.06 |
| Port | 8.3 | 7.9 | 1097 | 1.72 |
| Mansion, outside | 9.9 | 9.4 | 676 | 3.40 |

Later that afternoon, after the sun was no longer searched for: on a drive over every road the average frame took 9.5 to 11.8 ms and the worst 14.7 to 19.1 ms. The evening version's exe ran at 78 to 91 frames a second at 1600x900 in the start view on a busy PC. **Still open:** a clean run of `tests/bench.gd` on the evening version, and Low on a PC without a graphics card.

1080p, High, GTX 1660 Ti. Draw calls, triangles and memory do not depend on what else the PC is doing; times do, and were taken on a busy PC.

| View | Draw calls before | after | M triangles before | after |
|---|---|---|---|---|
| Bazaar | 3392 | 1323 | 3.16 | 3.45 |
| Japanese village | 1739 | 1151 | 2.91 | 3.43 |
| Bangladeshi village, worst | 5387 | 2438 | 3.96 | 4.65 |
| Bangladeshi street | 5333 | 2409 | 3.91 | 4.64 |
| River port | 811 | 734 | 0.98 | 1.01 |
| Mansion | 399 | 375 | 0.89 | 1.19 |
| Shrine path | 625 | 726 | 1.72 | 2.94 |
| Hot spring | 832 | 823 | 2.30 | 3.56 |

"Before" left out many of the nearest trees and bushes by mistake, so it drew too little: that is why some triangle counts, and the shrine path's draw calls, are higher now.

| Driving north, median of 3 runs each, busy PC | before | after |
|---|---|---|
| Frame | 83.6 ms | 14.7 ms |
| Script (process) | 27.4 ms | 1.9 ms |
| Render on the processor | 45.2 ms | 4.6 ms |

| Video memory | |
|---|---|
| High, before | 1795 MB (textures 1412, buffers 220) |
| High, after | 1996 MB (textures 1412, buffers 421) |
| Low, after | 1503 MB (textures 932) |

| Changing the graphics quality, longest frame, busy PC | before | after |
|---|---|---|
| to Low | 2214 ms | 127 ms |
| to High | 1879 ms | 209 ms |
| to Ultra, first time | 13329 ms | 1169 ms (bounced light being prepared, once per start) |

Joining the places takes about 0.7 s while the island loads, 2 s on other threads (the game runs meanwhile) and 0.25 s to swap the meshes in.

## How

- **Plants** (`nature/plant_field.gd`): copies are sorted into levels on a worker thread, and only blocks whose copies changed are sent to the graphics card. Sending all of them was what stalled driving. Far pictures sit in 384 m blocks that are never sent again.
- **Places** (`world/zone_merge.gd`): at load, still meshes become one mesh per material and 32 m cell, with lighter levels for the distance, and one shadow mesh per cell. `Places.loading_progress` reports 0 to 1.
- **Far look** (`world/far_look.gd`): beyond 230 m each 128 m of a place is one mesh with one surface. Its colours are the average colours of the real surfaces, measured once while loading. Near and far pictures look the same; the bazaar went from 3,080 to about 1,900 draw calls.
- **The sun has one known place** (`Daylight.current`). Lamps used to look for it through the whole tree, once a second, which stopped the game for 25 to 35 ms each time. Never call `find_children` or `get_nodes_in_group` over the whole island while playing.
- **Shadows**: things under 0.8 m throw none, and only High and Ultra blend the borders between shadow distances (0.6 to 1.0 ms).
- **High** filters textures 8 times instead of 16, and all presets work out corner shading at half size (5 ms less on Ultra).
- **Vehicles**: a part is no longer drawn once it is a few pixels (`Vehicle._limit_parts`).
- **Changing the quality**: plants keep their blocks and only get new distances, grass is filled again a few blocks at a time while the old blocks stay, textures are changed for 3 ms a frame. Never give a filled MultiMesh another mesh: the engine reads its buffer back from the graphics card. Ultra uses SMAA, because FSR2 stalled 1.5 s at its first use and cost 3 ms a frame.
- **Low**: textures keep at most 1024 pixels in video memory (`Graphics.fit_textures`). Ground maps and the far plant pictures stay whole.
- **Keep frame rate** (settings, Off, 60, 90 or 120): the 3D scale moves between 0.6 and 1.0 by the graphics card's time.

## What a new place has to know

Nothing has to be prepared. A mesh is joined only if it is a plain `MeshInstance3D` without a script or children, is visible at load, is at most 48 m long and has no see-through material. It is left alone if a node above it, below the place's root, has a script (except the model pieces, torii and lamps), is a moving body or area, a skeleton, or has an `AnimationPlayer`. So to move, hide or recolour a mesh later, put it under a node with your script. A shader that writes `VERTEX` or uses the mesh's own transform is never joined.

## Commands

```
G="C:/Users/<you>/AppData/Local/Programs/Godot/Godot_v4.8-stable_win64_console.exe"
.venv/Scripts/python tools/gpu.py --alone -- "$G" --path games/island --windowed --resolution 1920x1080 -s tests/bench.gd -- [preset=Low] [only="drive north"] [off=plants,grass,near,shadow] [out=C:/folder]
.venv/Scripts/python tools/gpu.py -- "$G" --path games/island --windowed --resolution 1600x900 -s tests/preset_test.gd [-- parts]
```
