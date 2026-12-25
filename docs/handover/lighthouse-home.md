# Handover: lighthouse and shared house

## What works
- `zones/lighthouse/`: 24 m red and white tower, winding stair, lamp room, gallery with rail, telescope, turning beam at night, keeper's hut, rocks, fence, path.
- `zones/home/`: two-storey house with kitchen wing, verandas, living room, 8 beds upstairs, wardrobe, room for 42 finds, garden with bonfire, gate, well, jetty.
- Names for other parts: `Telescope`, `Lookout`, `Bed_1`..`Bed_8`, `Wardrobe`, `Radio`, `Bonfire`, `Lamp_1`.., `Shelves/Shelf_1`..`Shelf_42`, `Mooring` (boat).
- Shelf markers are on the shelf top, turned to the room. 1 to 36 have 50 cm of height (the top row more), 37 to 42 include the open plinths.
- Radio, lamps and bonfire are shared states. Sleeping, telescope and wardrobe only send `used`.
- Footsteps: wood in the house, hut and on the jetty, metal on the tower stair and gallery.

## Commands (from `games/island`)
- Models: `blender -b --factory-startup -P art/home_build.py` (also `lighthouse_build.py`), then import.
- Scenes: `python art/home_scene.py`, `python art/lighthouse_scene.py`. Never edit the `.tscn` by hand.
- Test: `godot --headless --path . -s tests/home_test.gd`.
- `zones/lighthouse/stair.gd` is what players walk on; keep it in step with `art/lighthouse_plan.py`.

## Weak or missing
- The radio has no sound yet. The telescope and the wardrobe do nothing by themselves.
- The house has about 87k triangles (54k outside), over the guide's figure for one house.
- Indoor light comes from a few lamps without shadows, so rooms look warm and flat by day.
- Trees and grass keep clear only after `build_cover` and `place_plants` run on `main`.
