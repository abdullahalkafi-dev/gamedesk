# People

The man and the woman of the island, built by these scripts on the MakeHuman base mesh. Its files in `makehuman/` are CC0 (see
`makehuman/SOURCES.md`); no MakeHuman program code is used. Clothes, shoes, skeleton and clips are made here.

## Build

```
blender -b --factory-startup --python build.py -- sex=m
blender -b --factory-startup --python build.py -- sex=f
godot --path games/island --import
```

One run takes about a minute and writes `games/island/characters/models/human_<sex>.glb` and the textures in
`games/island/characters/textures/`. Add `blend=C:/folder/file.blend` to keep the Blender file for a look.

| Script | What it makes |
|---|---|
| `spec.py` | the values that differ between the man and the woman |
| `people.py` | the faces of each body (the woman's seventh wears make-up), the face shapes and which MakeHuman parts they wear |
| `mh.py` | reads the MakeHuman files and fits them to the skeleton |
| `eyes.py` | eyeballs |
| `body.py`, `clothes.py` | the forms clothes are shaped around, garments, shoes, cap, scarf |
| `rig.py` | skeleton (Godot's humanoid bone names) and skin weights |
| `clips.py`, `moves.py` | animation, 30 frames a second, all in place |
| `fp_arms.py` | the first-person arms with their sleeves (`only=arms` builds just these) |
| `build.py` | puts it together and exports |

Walking, running and swimming speeds are in `games/island/characters/speeds.json`; the clips are made for them,
so build again after changing one.

## In the game

`characters/human.tscn` (class `Human`) is one person. It faces +Z of its node.

```gdscript
var person := Human.new()
person.set_look(Human.random_look(7))
person.set_motion(&"ground", Vector2(0, 1.6))   # x to the person's left, y forward
person.set_weapon(&"rifle")
person.set_aim(0.2)
person.play_gesture(&"wave")
person.set_talking(0.8)
```

- States: `ground`, `crouch`, `prone`, `air`, `swim`, `sit` (chair), `sit_ground`, `slide`, `drive`, `dead`.
- `dead` falls away from the velocity given with it (four ways); with none, the place picks one.
- Gestures: `wave`, `clap`, `laugh`, `salam`, `point`, `cheer`, `bow`, `dance_1`, `dance_2`, `reload`, `throw`,
  `hit`, `talk`, `dive`, `climb_up`, `stand_up`.
- Swimming: the water surface is 1.40 m above the person's origin.
- Chair: the seat is 0.50 m high, its middle 0.40 m behind the origin.
- `climb_up`: the game lifts the person by 1.20 m between 0.30 s and 1.00 s (smoothstep), then moves it forward.
- `hand_socket()` is in the right hand; a gun added to it points its -Z where the hand aims.

## Pictures

`characters/test/lineup.tscn` shows eight people. `characters/test/pictures.gd` takes the review pictures; its
header says how to run it.
