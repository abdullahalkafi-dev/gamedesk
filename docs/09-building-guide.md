# Building guide

Rules for everybody who adds something to `games/island`.

## Conventions

- Metres. In Godot +Y is up and -Z is north. A model's front faces +Z in Godot (-Y in Blender). Origin on the ground, in the middle.
- Typed GDScript, tabs, short functions, one `##` line on top of each script that says what it is for. Comments explain why, never what. No dead code, no unused files, no TODO notes.
- Settings and numbers sit in constants or resources at the top, not inside the code.
- Simple English in code, docs and on screen.
- No mention of tools, assistants or co-authors in code, docs or commits.

## Where things go

| Folder | Content |
|---|---|
| `core/` | Start scene, network, controls, graphics presets, base classes |
| `world/` | Terrain, water, roads, sky, plants placing |
| `nature/` | Plant and rock models, foliage shader |
| `zones/<name>/` | One folder per place: `<name>.tscn`, its models in `models/`, its scripts |
| `player/`, `characters/` | Movement and camera; human models, outfits and animations |
| `vehicles/`, `weapons/`, `gear/` | Cars and boats; guns; grenades and sights |
| `activities/` | Match, race, horror and relic rules |
| `ui/`, `audio/` | Screens and HUD; sounds |
| `textures/` | Shared CC0 textures: `<poly haven id>_diffuse.jpg`, `_nor_gl.jpg`, `_arm.jpg` (R occlusion, G roughness, B metal) |
| `art/` | Blender and Python scripts that make models. Never exported. |

Only the lead changes `project.godot`, `core/`, `world/layout.json`, `CHANGELOG.md` and `docs/INDEX.md`.

## Zones

- Root node: script `zones/zone.gd`, at the zone's `pos` and `y` from `layout.json`. Inside the zone, y = 0 is the ground. The ground is flat within `radius` and rolls beyond it.
- Build a **kit** of reusable parts first (walls, roofs, posts, doors), then houses from the kit, then the place.
- Small things go under a child node named `Near`. It is hidden when no player is close.
- Static bodies use layer World. Use simple boxes or convex shapes, one per wall; stairs get a ramp. Doors are at least 1.0 m wide and 2.1 m high, corridors 1.4 m, so the 0.35 m wide player and the camera fit.
- Repeat the same mesh with MultiMeshInstance3D when there are more than about 8 copies. Merge the static parts of a house into one mesh per material.
- Lamps: few OmniLights, `distance_fade_enabled`, shadows only where they matter (and only when `Graphics.now.local_shadows`). Windows and lanterns glow through the shader global `night`.
- Things to use: `core/interactable.gd`. Shared states (open door) must go through it, so everybody sees the same.

## Look

- Walls, roofs, wood, floors: `shaders/building.gdshader`. Vertex colour R = baked occlusion, G = grime near the ground and under edges, B = moss.
- Real proportions, bevelled edges (5 to 15 mm on what players touch), slightly irregular placement. No perfect rows, no floating or sinking parts, no flat empty walls.
- Texture density about 512 pixels per metre close to players. 2K textures at most; reuse the shared ones.
- Free assets: only CC0. Poly Haven: add ids to your own `assets_src/lists/<part>.json`, then run `tools/fetch_polyhaven.py` and `tools/prepare_textures.py`. Others: record source and licence in `assets_src/SOURCES.md`.

## Budgets

| Thing | Triangles near | Notes |
|---|---|---|
| Human | 35k | LODs at 12k and 4k |
| Car | 80k | LODs at 25k and 6k |
| House you can enter | 25k outside, 40k inside | inside only under `Near` |
| Other house | 10k | |
| Tree | 8k near, 1.5k middle, flat cards far | |
| Whole village in view | 1 million | |

Imported GLB files get automatic LODs. Set `visibility_range_end` on small props (20 to 80 m).

## Running and checking

```
G="C:/Users/<you>/AppData/Local/Programs/Godot/Godot_v4.8-stable_win64_console.exe"
python tools/gpu.py -- "$G" --path games/island --import
python tools/gpu.py -- "$G" --path games/island --windowed --resolution 1600x900 -s tests/shot.gd -- scene=res://zones/x/x.tscn out=C:/folder "cams=0,2,10>0,1,0"
```

- Always go through `tools/gpu.py`, so parallel jobs share the graphics card. Use `--alone` for benchmarks and light bakes.
- Import without `--headless`: it is much faster.
- Commit the `.import` and `.uid` files. Never commit `.godot/`.
- Nothing is finished before you have **looked at pictures of it** from player height (1.65 m), close up (1 m), from above and at night (`hour=21`), fixed what looks wrong, and run it without script errors.
