# Handover: people

## Works
- Man and woman from the MakeHuman base mesh (CC0, `assets_src/human/makehuman/`, see `SOURCES.md`), own skeleton and clips.
- Six faces a body and a seventh, made-up one for the woman; four hair styles (short, side, messy, undercut; long, pony, bun, bob)
  and "high_pony" for the woman; 5 skin tones, 6 outfits. Random people draw from the first six faces and five outfits.
- Eight people cost about 2.5-3 ms GPU at 1920x1080, High. A dressed person is about 33-35k triangles near.
- First person: `characters/arms.gd` (`GunArms`, with `hand.gd`, `hand_pose.gd`), `models/arms_m/f.glb` (5.2k triangles an
  arm, sleeves 1.9-5.1k). All ten guns: hip, every sight, reload, bolt, pump, sprint, inspect, grenade; view angles 65 and
  100, crouched, 60 degrees up and down. Places: "Hands" in each `.tres`.
- Other players and bots: the gun sits by its pistol grip in the right hand (`Human.HOLD`), long guns are moved to the
  shoulder and both hands are bent onto every gun (`GunData.support_wrist`, `human_pose.gd`). They let go during gestures.
- Tactical woman: outfit "tactical" (halter top, shorts, belt and buckle, holster and pouches, thigh straps, high socks,
  boots with red soles, fingerless gloves, a bomber jacket slid to the elbows) and hair "high_pony" (index 4). The character
  screen sets all of it with "Tactical woman" (`HumanLooks.TACTICAL_WOMAN`). The man with this outfit wears a dark T-shirt
  and cargo trousers. A straw hat swaps the high tail for the low one. Made in `assets_src/human/tactical.py`; the top is a
  layer on the skin whose outline `cloth.gdshader` cuts (pattern 10); `BODY_torso` and `BODY_bare_arms` are the bare skin.
- Her face is number 6 (`HumanLooks.MADE_UP_FACE`): shape in `mh.py` and `people.py`, brows, lid line, blush, lips and nose
  shade painted by `skin.gdshader` at fixed places in metres, so they must move when the shape changes. It speaks with voice `f3`.
  The curtain fringe is made in `tactical.py`.
- Exploration rewards: straw hat and fox mask (`hats.gd`, look key `hat`), three clothes colours, three gun skins
  (`weapons/finishes.gd`); offered once unlocked (`Settings.values.rewards`).
- Hair under caps and hats is cut per pixel by `hair.gdshader` (`cover`; the hair's UV2 holds its rest place). Long tops
  hide the trousers above `HumanLooks.covered_from`, so nothing comes through panjabi, kameez and happi.
- Faces (`human_face.gd`): people look at whoever speaks or stands near (on their own; `look_at_point` overrides until
  `look_ahead`), blink, frown when hit, widen their eyes in the air, narrow them when aiming; lips follow `set_talking`.
- Feet (`human_feet.gd`, within 25 m): on slopes and steps, planted while standing and turning with small steps, and a
  slow shift of weight. A fallen body is laid along the slope.
- Death: four clips (back, front, left, right), away from the movement; standing still, the place picks one.
- Uniforms: look `{"outfit": "guard", "top_color": shirt, "bottom_color": trousers, "team_color": cap}` gives shirt,
  cargo trousers, boots, cap and a duty belt with radio; "port" has the belt too. "guard" is not on the character screen.
- Things to hold: `Human.hold(&"torch" | &"cup" | &"rod" | &"")` for the arm, fingers and thing. First person:
  `var arms := GunArms.new(); camera.add_child(arms); arms.setup(look); arms.hold_thing(&"torch")`.
- Eight people measured 1.2 ms GPU at 1920x1080, High (GTX 1660 Ti).
- Cloth (`cloth.gdshader`, table `HumanLooks.CLOTH`): knit, plain or twill weave, folds, hems, seams, pockets and buttons
  drawn from the rest place and raised for the light, uneven dye and wear. A new garment needs one line in the table.
- LODs are the engine's, taken sooner (`Human.LOD_BIAS`); no visible step in the distance pictures.
- `SeatRig` closes the hands round the bar or oar between its two hand places (`Held.shape`, `Held.close`).

- Face colour (`skin.gdshader`): lips, cheeks and cheekbone shade are soft ovals at fixed places of the skin picture;
  men get less lip colour (`lip_colour`). Catchlights are painted into `eye.png` (`assets_src/human/eyes.py`).
- Hair (`hair.gdshader`): locks, shine ring and uneven ends are made in the shader. The ends need the lowest height of the
  style (`HumanLooks.HAIR_TIPS`); measure it again if a hanging style is rebuilt.
- The T-shirt design is pattern 9 of `cloth.gdshader` (raglan, piping, collar, sleeve ends in the trim colour).

## Weak or unfinished
- Tactical woman, face: looks angry, only roughly like the reference sheet. Thin zigzag lines in the skin of the shoulders.
  The colour choices for top and bottom do nothing for this outfit.
- Tactical woman: about 43k triangles near (the limit asked was 40k); GPU time with eight of them not measured. The
  ponytail does not swing and reads flat and straight from some sides. The glove edges and the jacket are coarse close up.
- Face shapes and hair meshes are unchanged: long hair still hangs as one sheet, and faces look alike.
- The cap throws a dotted shadow on the forehead.
- Budget asked was 25-30k triangles; the head mesh (12.4k) is the largest part. No own LODs (only the engine's).
- Some slicked-back female faces look young. Two tiny open edges on the sandal mesh (build log).
- Falls are clips, not a ragdoll: they do not react to walls, and a hand can dip a little into rough ground.
- The carried torch is only the thing; its light and the calls to `hold` belong to the activities. The cup of `zones/tea_cup.gd`
  still uses its own arm without curled fingers. Held things are simple shapes.
- Feet do not adjust while walking fast on stairs beyond the height under each foot; no toe bend on edges.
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
Other picture modes: line, light, hats, covered, outfits, uniforms, clips, poses, cloth, caps, motion (add --fixed-fps 30), lods, fingers, falls, feet, held, talk, cost,
seated, weapons, play, tactical.
