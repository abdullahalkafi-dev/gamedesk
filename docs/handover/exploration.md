# Handover: exploration part (unfinished)

## Built
- Part 1, relic models: all 42 rebuilt by script. `art/relics_atlas.py` (tile layout), `relics_tex.py` (69 tiles, 2K colour, normal, ORM), `relics_lib.py`, `relics_parts.py`, `relics_japan.py`, `relics_bangla.py`, `relics_island.py`, `relics.py` (driver).
- `activities/relics/`: `models/*.glb`, `textures/atlas_*`, `relic.gdshader`, `relic_glass.gdshader`. `relics.gd` now has `Relics.make(id)` (shared materials) and no "scale" field.
- Triangles: last full build had all 42 inside 1.5k to 8k; ghungroo 7.8k; conch 6.7k.

## Checked
- Contact sheets of all 42 looked at once: most read well and look good.
- Second round of fixes applied and rebuilt, but NOT looked at: conch (rebuilt as a coiled shell), plate (was inside out), compass dial, chest lid, boat hood, photo and plate easel legs, omamori lettering, koinobori base, tea bowl stand, torch flame colour.
- Not run: `gallery.tscn`, the game tests, night view of the models, GPU times, texture import settings of the normal map.

## Still weak or unsure
- Conch and the items in the list above need pictures. Torch flame may still look like a solid cone. Lantern looks pale.

## Missing
- `activities/exploration/` (Exploration class, host decides, `user://island_save.json`, late joiners, 30 hiding spots, 10 puzzles, clues, chime, inspect view, lookouts, rewards `unlocked(id)`).
- Map reveal and finds, journal panel (J is free: add "journal" to KEYS in `core/controls.gd`, open it from `ui/hud.gd`).
- `zones/lighthouse/`, `zones/home/`, `tests/exploration_test.gd`, pictures by day and night.

## Design notes and findings
- The clock is stopped and not synced (`Daylight.minutes_per_day` = 0, hour 15.5): night puzzles need a host-decided "wait until night/day" (home beds and bonfire, each telescope).
- Add one Exploration node to `world/island.tscn` (always on).
- Lighthouse and home: reuse `art/japan_lib.py` (Model), `japan_kit.py`, `japan_furniture.py`, `zones/japan/piece.gd` and `mats.gd`.
- Home place proposal (terrain heights checked, not built): `"home": {"pos": [66, -170], "y": 3.0, "radius": 26, "blend": 40},` West bank of the main river, water at about x = 97, so the jetty goes east. Optional dirt road from about (30,-50) to (55,-143).
- Camp ridge mast: the "camp" zone (672,-452, radius 92) belongs to other work; put the mast outside its radius.
- Water relics: diving works (crouch or look down), breath 45 s.

## Rebuild (from games/island)
- `C:/Users/kafik/Desktop/games/gamedesk/.venv/Scripts/python.exe art/relics_tex.py`
- `"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P art/relics.py [-- name ...]`
- `python ../../tools/gpu.py -- <godot> --path . --import`
- Sheet script (scratch, may be gone): `C:/Users/kafik/AppData/Local/Temp/claude/s/642171244253/scratchpad/expl/sheet.gd`, args `out=<folder> ids=a,b`; pictures `sheet_0..4.png` and `fix_0.png` beside it.

## Next steps, in order
1. Look at `fix_0.png`, fix the conch and anything still wrong, check `gallery.tscn`.
2. Exploration class, spots and save/sync with its headless test.
3. Puzzles, finding view, journal, map, lookouts, rewards.
4. Lighthouse, then the shared house; screenshots by day and night.
