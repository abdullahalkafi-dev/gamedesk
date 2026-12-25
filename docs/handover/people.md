# Handover: people

## Works
- Man and woman from the MakeHuman base mesh (CC0, `assets_src/human/makehuman/`, see `SOURCES.md`), own skeleton and clips.
- Six faces a body, four hair styles (short, side, messy, undercut; long, pony, bun, bob), 5 skin tones, 5 outfits.
- `Human` node and the character menu lists work as before. Checked: match_test, walk_test, hunt_test, load_test all pass.
- Eight people cost about 2.5-3 ms GPU at 1920x1080, High. A dressed person is about 33k triangles near.

## Weak or unfinished
- Budget asked was 25-30k triangles; the head mesh (12.4k) is the largest part. No own LODs (only the engine's).
- Some slicked-back female faces look young; very light skin washes out in full sun; hairline edges are a bit hard.
- T-shirt shoulders look padded. Two tiny open edges on the sandal mesh (build log).
- Gun grips of the third-person body were not looked at again after the new hands.

## Rebuild
```
cd assets_src/human
blender -b --factory-startup --python build.py -- sex=m
blender -b --factory-startup --python build.py -- sex=f
godot --path games/island --import
godot --path games/island --windowed --resolution 600x600 -s characters/test/pictures.gd -- mode=faces out=C:/folder
```
Other picture modes: line, outfits, clips, seated, weapons, play.

## Next task, not started: first-person arms that hold the guns
- Now the gun (`weapons/gun_rig.gd`, `gun.gd`, child of the camera) floats; the own body is hidden while a gun is drawn.
- Two arms (hand, forearm, sleeve to above the elbow) per body from the new mesh: `characters/models/arms_m.glb`, `arms_f.glb`,
  about 5k triangles an arm. Right hand round the pistol grip, index at the trigger; left hand posed for handguard from below,
  foregrip or magazine well, and pump.
- `characters/arms.gd`, `class_name GunArms extends Node3D`: `setup(look)` (skin, sleeve colour, outfit), `hold(rig)`.
- `GunData` gets two grip places (position and turn relative to the gun model) and the left pose name; fill all 10 guns by
  looking at pictures of each.
- Hands follow recoil, sway, sprint and aim; on reload the left hand goes to the magazine, out, back and to the bolt or
  charging handle, timed as in `gun_rig.gd`; pump and bolt actions move a hand; a grenade throw moves the left arm.
- Same render layer and near handling as the gun, no own shadows, no cut ends visible when aiming, crouching, sprinting or
  looking far up or down, view angles 65 to 100. Check all 10 guns at hip, aimed and mid reload (`weapons/range_test.tscn`);
  run match_test, hunt_test, load_test. `weapons/gun*.gd`, the `.tres` files and `player/arms.gd` may be edited.
