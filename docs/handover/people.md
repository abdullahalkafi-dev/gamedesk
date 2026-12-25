# Handover: people

## Works
- Man and woman from the MakeHuman base mesh (CC0, `assets_src/human/makehuman/`, see `SOURCES.md`), own skeleton and clips.
- Six faces a body, four hair styles (short, side, messy, undercut; long, pony, bun, bob), 5 skin tones, 5 outfits.
- Eight people cost about 2.5-3 ms GPU at 1920x1080, High. A dressed person is about 33k triangles near.
- First person: `characters/arms.gd` (`GunArms`, with `hand.gd`, `hand_pose.gd`), `models/arms_m/f.glb` (5.2k triangles an
  arm, sleeves 1.9-5.1k). All ten guns: hip, every sight, reload, bolt, pump, sprint, inspect, grenade; view angles 65 and
  100, crouched, 60 degrees up and down. Places: "Hands" in each `.tres`.
- Other players and bots: the gun sits by its pistol grip in the right hand (`Human.HOLD`), long guns are moved to the
  shoulder and both hands are bent onto every gun (`GunData.support_wrist`, `human_pose.gd`). They let go during gestures.
- Exploration rewards: straw hat and fox mask (`hats.gd`, look key `hat`), three clothes colours, three gun skins
  (`weapons/finishes.gd`); offered once unlocked (`Settings.values.rewards`).

## Weak or unfinished
- Budget asked was 25-30k triangles; the head mesh (12.4k) is the largest part. No own LODs (only the engine's).
- Some slicked-back female faces look young. Two tiny open edges on the sandal mesh (build log).
- MAC10 hands are mostly below the screen at the hip; pistol hands seen from behind are smooth, with few creases.
- Not checked: GPU time of the arms, exported build, the character screen with rewards clicked by hand.
- The range scene looks for missing ground textures (sparse_grass, brown_mud_02, coast_sand) and draws white ground.

## Rebuild
```
cd assets_src/human
blender -b --factory-startup --python build.py -- sex=m          # and sex=f; add only=arms for the arms alone
godot --path games/island --import
godot --path games/island --windowed --resolution 600x600 -s characters/test/pictures.gd -- mode=faces out=C:/folder
python tools/gpu.py -- godot --path games/island --windowed -s weapons/tests/pictures.gd -- only=hands out=C:/folder
```
Other picture modes: line, light, hats, outfits, clips, seated, weapons, play.
