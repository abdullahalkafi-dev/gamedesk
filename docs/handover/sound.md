# Sound

## What works (`tests/sound_test.gd`)
- Twelve faces have twelve voices (`audio/people/m0..m5, f0..f5`); guards share three (`guard_0..2`). `audio/character_voice.gd` speaks by itself: hurt, big hit, reload, grenade, enemy in view, kill, a friend's praise, won or lost, jump, hard landing, gasp. Gestures speak. Hold U for eight quick lines.
- Places: bazaar, harbor, village, camp, under a roof (quieter outside, room or tunnel echo), under water (all muffled), thunder with a flash, animals and chimes.
- Vehicles: own engine for each kind, starter, door, crash, rickshaw bell, oar. Volume sliders "Voice chat" and "Characters".
- Music (`audio/music.gd`): quiet island theme now and then, fight, hunt tension, win, lose; silent in the haunted woods.

## Calls for other parts (host or the person's own PC; others do nothing)
- `CharacterVoice.say(person, what)`; `now := true` cuts in. Bots need nothing else: they have a voice.
- Guards: `guard_calm guard_suspicious guard_search guard_alarm guard_shooting guard_all_clear guard_man_down guard_radio`
- Horror: `scared she_here run quiet found_it use_salt help`; finds: `found`; also `medkit`.
- `Music.mood(&"stealth" / &"fight" / &"hunt" / &"win" / &"lose" / &"silent")`, `&""` to decide by itself again. Reset it when the activity ends.
- Ready but not connected: `audio/things/*` (doors, shoji, tea, bells, sit, relics), `audio/camp/*`, `audio/ui/*`, `audio/horror/*`, `ambience/bonfire`, `weapons/shot_silenced`.
- Horror, new: `salt_throw ghost_stunned planks_break drawer_open lock_open fuse_in tool_drop ghost_weak`.
- Helicopter, in `audio/vehicles`: `engine_helicopter.wav` and `wind_fall.wav` (set the loop as `vehicle.gd` does), `helicopter_start.ogg`, `helicopter_stop.ogg`, `parachute_open.ogg`.

## Weak or open
- Nobody has listened: checked by length, loudness, spectrum only. Listen for wrong words, mostly the Bangla and Japanese ones.
- Never made (connection dropped, not asked again): m3 run, medkit, won, lost; m4 hello, salam, thanks. Another line of the same voice is said.
- Bots do not say "won" or "lost". Echo and muffling need a listen in the mansion, the camp tunnel and under water.

## Sounds and credits
- `.venv/Scripts/python tools/fetch_sounds.py [most credits]`: one try each, hard limit 9,500. About 9,390 are used.
- Computed sounds left: `make_weapon_sounds.py`, `make_ambience.py` (wind, night), `make_vehicle_sounds.py` (tyre).
