# Horror night: handover

## Built and checked
- `games/island/art/school.py`, `school_furniture.py` -> `zones/school/` (house 258k, hall 33k, yard 82k triangles). Models build.
- `zones/school/school.gd`, `zones/haunted_house.gd` (markers, creaking boards, sounds, gate), `zones/mansion/mansion.gd`.
- `art/mansion.py`: house raised 3.15 m on a plinth (cellar now at ground level), front steps, dust sheets, webs, frames, photographs, toys, prayer room, noisy boards. Models rebuilt.
- Mansion navigation baked: 59/59 markers reachable.
- `tools/make_horror_sounds.py` -> `audio/horror/*.wav` (17 sounds, not yet listened to).

## Half done
- School navigation: last full check 77/79 (Item_10, Hide_10 in the second upper room with desks, world (-30, 3.82, 14..16)). Fix applied (rooms under 6 m get 2 desk columns) and the house rebuilt, but the import and re-bake were stopped, so `navigation.tres` is older than the model.
- Rules and look are written and import without the errors seen, but were never played or tested: `activities/horror_night.gd`, `ghost_mind.gd`, `ghost.gd`, `ghost_cloth.gdshader`, `horror_mood.gd`, `ui/horror_hud.gd`, `ui/horror_grain.gdshader`.
- Hook in `player/player_motion.gd`: `var pace` (slows the friend who is the ghost).

## Missing
- `tests/horror_test.gd`; all pictures (school and ghosts, night with torch and day; mansion after the change) and two rounds of improvement.
- Triangle, draw call and GPU time measurements (budget 0.6 M in view, 700 draw calls).
- Spirit "whisper" and lamp flicker are untried. A list of the 8 sounds that would gain most from a better source.

## Rules as designed
- Board at each gate: "The house hunts you", "One of you is the ghost", "I will be the ghost". 1-8 players; all who join within 20 s play. 15 min, 15 s results, then back to the gate.
- Seekers: torch (L), 3 batteries, crouch to be quiet, no guns. Bring 5 lost things to the altar, then leave by an exit. Hiding places have a breath timing game (jump key in the green zone).
- Caught: spirit; flickers lamps, quiet voice. A friend frees each spirit once with incense at the altar.
- Onryo (school): hunts by sight and torch light, stands still while watched up to 3 s, sometimes crawls on the ceiling. Nishi (mansion): hunts by sound, calls a name twice (harmless); walking to the voice is the trap.
- Friend as ghost: 0.8 speed while seen, unseen 6 s (G), slam a door (1), call (2), catch (click), sees sounds as rings.

## How it fits together
`HauntedHouse.open_for_play()` adds `HorrorNight` (host runs rules; board state by RPC). It owns `GhostMind` (host), `HorrorMood` (local light, torches, ghost, sounds; uses `Ghost`) and `HorrorHud`.

## Commands (G = Godot 4.8 console exe, B = Blender 5.3 exe)
    python tools/make_horror_sounds.py            (project venv python)
    B -b --factory-startup -P games/island/art/school.py        ("-- scene" rewrites only the .tscn)
    B -b --factory-startup -P games/island/art/mansion.py
    python tools/gpu.py -- G --path games/island --import
    G --headless --path games/island -s zones/mansion/check_navigation.gd -- house=school   (or mansion)

## Next steps, in order
1. Import, re-bake the school, then `school.py -- scene`; all markers must pass.
2. Write `tests/horror_test.gd` like `match_test.gd` (join, five items, exit, hide, caught, freed, results, both modes, routes); fix what it finds.
3. Take pictures with `tests/shot.gd` and in play, improve twice, measure counts and GPU time.
4. Lead: run `tools/build_cover.py` and `tools/place_plants.py` (the school road passes just east of the school fence).
