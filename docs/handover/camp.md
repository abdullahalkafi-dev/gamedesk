# Handover: military camp (zone id `camp`)

Read `docs/10-working-on-a-part.md`, `08-island.md`, `09-building-guide.md` first. Zone centre (672, 38, -452), flat radius 92 m.

## Works
- The camp loads on the island: HQ, barracks, armoury, signals hut, radar, power house, mess, hangar, fuel store, guard house, bunker, drain, rock climb, rail siding, dock, trucks, towers, two fences, gates, lamps by night.
- `navigation.tres` is baked; all 148 rule markers are reachable.
- `check_walk.gd` walks 25 house doors, gates, HQ stairs, 4 towers, drain, bunker, rock climb, 3 fence cuts, then power, alarm and cameras.

## Interface in camp.gd (`class_name Camp extends Zone`)
- `secrets()` 8, `raider_starts()` 8 (4 west plateau, 4 beach), `guard_starts()` 8, `exits()` [Exit_dock, Exit_truck]
- `patrols()` 9 routes, `posts()`, `covers()`, `boat_places()`, `truck_places()`
- `jobs()` [Job_generator, Job_radar, Job_cameras]; `cameras()` 8 (`watching`, `head`, `look_direction()`)
- `set_power(on)`, `set_radar(on)`, `alarm(on)`, `area`, signals `power_changed`, `alarm_changed`
- `Cut_1..3` (group `fence_cut`, child `Use`, `is_cut()`, signal `opened`, NavigationLink3D)
- Navigation was baked without door leaves and the barrier: bots must open doors and gates on their way.

## Weak
- Seen from the east, looking west over camp and island: 4.75 M triangles and about 4,900 draws. The camp adds about 2.1 M and 1,200 draws; the rest is the world behind it.
- The drain walk failed once in five runs on a busy PC (stopped half way), then passed.
- Earth banks are smooth with thin grass; rock ledges of the climb look blocky close up; hangar and houses are dim by day.
- Red emergency lamps (power off) were not looked at in a picture. The alarm sound was not listened to. No release build was made.
- West hills are 45 to 54 degrees steep: raiders from the plateau walk round the north or south end.

## Commands (from `games/island`)
- `python art/camp_tex.py` (project venv), `python art/camp_sound.py`; `art/camp_raid_things.py`, `art/camp_truck.py` in Blender
- `blender -b --factory-startup -P art/camp_build.py [-- model names]` (about 1 min), then import
- `<godot> --headless --path . -s zones/camp/bake_navigation.gd` after any model change
- `python ../../tools/gpu.py -- <godot> --path . --windowed --resolution 640x360 -s zones/camp/check_walk.gd` (about 2 min)

## For the lead
- Run `tools/build_cover.py` and `tools/place_plants.py`: until then grass grows through the yard and inside the hangar.
