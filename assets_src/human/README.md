# human_01: reusable 3D person

An original adult character, 1.80 m tall with hair and shoes. It can walk, run, talk, blink, wave, sit, drive and stand up. Everything is made by our own scripts, with no downloaded models.

## Which file to use

| File | What is inside | Triangles |
|---|---|---|
| `human_01.blend` | everything, with controls | all parts |
| `game/human_01.glb` | T-shirt, trousers, shoes | 92,704 |
| `game/human_01_driver.glb` | racing suit, gloves, helmet, shoes | 76,380 |
| `game/human_01_all_parts.glb` | every part, to switch on and off yourself | 142,272 |

Units are metres. The feet stand on zero. The character looks along -Y in Blender and +Z in the GLB files, the same as our cars.

## Use it in Blender

1. File > Append > `human_01.blend` > Collection > `CHAR_human_01`.
2. Click the skeleton `RIG_human_01`. Open Object Properties > Custom Properties:
   - `outfit` 0 = shirt and trousers, 1 = racing suit
   - `gloves`, `helmet` 0 or 1
   - `base_body` 1 = show the plain body, for fitting new clothes
   - `skin_color`, `hair_color`, `shirt_color`, `trouser_color`, `shoe_color`, `suit_color`, `suit_accent`
3. To play a clip, pick its action on the skeleton **and** on the shape keys of `BODY_head`. Both use the same action name.
4. To pose hands and feet by hand, first remove the action, then set `ik_hands` or `ik_feet` to 1 and move the `CTRL_` bones.

## Use it in Godot

1. Copy a GLB into the project. It has been tested with Godot 4.7.1.
2. Clips do not loop by default. In the Advanced Import window, set Loop Mode to Linear for `idle`, `walk`, `run`, `talk`, `sit_drive` and `turn_wheel`.
3. The bones already have Godot's humanoid names, so other humanoid animations can be retargeted.
4. Face: `$BODY_head.set("blend_shapes/eyeBlinkLeft", 1.0)`.

## Use it in Unity or Unreal

These two have not been tested.

- **Unity**: install the glTFast package, then drop in the GLB. For a Humanoid avatar, Unity normally wants FBX: export one from the .blend with File > Export > FBX.
- **Unreal**: import the GLB with Interchange as a skeletal mesh, with morph targets switched on.

## Clips (30 frames per second)

| Clip | Length | Loops | Note |
|---|---|---|---|
| `idle` | 8.0 s | yes | breathing and blinking |
| `walk` | 1.07 s | yes | move the character at 1.10 m/s |
| `run` | 0.67 s | yes | move the character at 3.0 m/s |
| `talk` | 5.0 s | yes | mouth shapes and hand gestures, not a real sentence |
| `wave` | 3.0 s | no | right hand |
| `sit_drive` | 8.0 s | yes | hands on the wheel, small corrections |
| `turn_wheel` | 4.0 s | yes | wheel 60° left at 1 s, straight at 2 s, 60° right at 3 s |
| `stand_up` | 2.2 s | no | from a seat 0.50 m high |

All clips stay in place. Your game moves the character. With another speed, change the playback speed too, or the feet will slide.

In `turn_wheel` the lower hand stops above the lap and the rim slides through it.

## Face shapes (29)

- Eyes: `eyeBlinkLeft/Right`, `eyeSquintLeft/Right`, `eyeWideLeft/Right`
- Brows: `browInnerUp`, `browOuterUpLeft/Right`, `browDownLeft/Right`
- Mouth: `jawOpen`, `mouthSmileLeft/Right`, `mouthFrownLeft/Right`, `mouthPucker`, `mouthFunnel`, `cheekPuff`, `noseSneer`
- Talking: `viseme_rest`, `viseme_A`, `viseme_E`, `viseme_I`, `viseme_O`, `viseme_U`, `viseme_MBP`, `viseme_FV`, `viseme_L`

For real speech, change the talking shapes in time with the sound. Turn the eyes with the bones `LeftEye` and `RightEye`.

## Driver seat of the retro coupe

The coupe's cabin is low, so the driver is used at **80 % size**. In the car's own coordinates:

| | Blender (x, y, z) | glTF / Godot (x, y, z) |
|---|---|---|
| Position of the character | 0.315, 0.151, -0.215 | 0.315, -0.215, -0.151 |
| Scale | 0.80 | 0.80 |

Then play `sit_drive` or `turn_wheel`. The hands are placed for a wheel of 155 mm radius at (0.315, -0.120, 0.745) in Blender. Another car needs its own numbers at the top of `clips.py`.

## Change it and build again

```
blender -b --factory-startup --python build.py
blender -b human_01.blend --python validate.py
blender -b human_01.blend --python render_review.py
```

The build takes about a minute and **overwrites** `human_01.blend` and the GLB files, so save hand edits under another name.

- `head.py`, `face_parts.py`: face, hair, face shapes
- `body.py`: body, hands, clothes, helmet
- `rig.py`: skeleton and weights
- `clips.py`: animation
- `finish.py`: controls and export

## Known limits

- The look is stylised, not photo-real. The hair is a short crop made of single strands, which look a little stiff up close.
- Cloth does not move by itself. It only follows the bones.
- The bare arms begin just below the shoulder, under the sleeve. A sleeveless outfit needs `base_body` switched on, or a longer arm in `body.py`.
- There is one body and one face shape. Other people need new values in the scripts.
