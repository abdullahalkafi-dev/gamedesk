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

## Rebuild
```
cd assets_src/human
blender -b --factory-startup --python build.py -- sex=m
blender -b --factory-startup --python build.py -- sex=f
godot --path games/island --import
godot --path games/island --windowed --resolution 600x600 -s characters/test/pictures.gd -- mode=faces out=C:/folder
```
Other picture modes: line, outfits, clips, seated, weapons, play.

## Arms and guns
- First person: `characters/arms.gd` (`GunArms`, with `hand.gd`, `hand_pose.gd`), `models/arms_m/f.glb` (5.2k triangles an
  arm, sleeves 1.9-5.1k). All ten guns: hip, aim, reload, bolt, pump, sprint, inspect, grenade. Places: "Hands" in each `.tres`.
- Other players and bots: the gun sits by its pistol grip in the right hand (`Human.HOLD`); the left arm is bent to the
  fore end (`GunData.support_wrist`, `human_pose.gd`). It lets go during gestures. Looked at standing: level and up.
- Weak: P90 reload forearm crosses the gun; Deagle reload hand is empty (no magazine mesh); MAC10 hands mostly below the
  screen at the hip; aimed, the shotgun hands fill the view up to the sight line; stocks pass through the cheek seen from outside; run and lowered holds were not pictured.
- Not checked: GPU time of the arms, view angles 65 and 100, exported build.
- The range scene looks for missing ground textures (sparse_grass, brown_mud_02, coast_sand) and draws white ground.
```
cd assets_src/human && blender -b --factory-startup --python build.py -- sex=m only=arms   # same for f
python tools/gpu.py -- godot --path games/island --windowed -s weapons/tests/pictures.gd -- only=hands out=C:/folder
```
