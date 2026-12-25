# Camp raid: the rules

Design: "Camp raid" in `docs/11-activities.md`. The place itself: `camp.md`. Code: `games/island/activities/camp/`; the
shared part of matches with bots is `activities/bot_match.gd` (the port match uses it too).

## Works
- Board at the camp gate: mode, side, difficulty. Guards: 6, 8 or 10, two more for each extra friend, at most 16.
- Guards: uniform, rounds and posts, idle talk; sight by distance, light, stance and uniform; steps, shots and noise
  makers; calm, suspicious, searching, fighting; fallen friends are found; a run to the alarm point (radio after 30 s
  if it cannot be reached); repairs.
- Friends against guards: alarm, files, radar, then everybody into the army truck or the motor boat (6 s), success or
  failure screen with time, alarms and each friend's record. Fallen friends can be helped up; nobody standing is a loss.
- Raiders against guards, 2v2 to 4v4 with bots: 5 secrets in 8 places, 3 out win through the exit markers, crackle,
  two rounds with a change of sides. At most four a side.
- A friend who joins late starts outside (no new guards mid-mission); one who leaves drops what they carry.
- Medkits, map computer, power and fence cutting, noise makers (K), uniforms, silenced raider guns, searchlight beams,
  camera and alarm lamps, a radar that falls and burns. The host decides everything, also a host without a player.

## Weak or not done
- Guards neither see nor shoot through the chain-link fences. Idle clips: talk, point, laugh, look round (no stretch).
- Bushes have no collision; some rooms are dim; the army truck's cab is simple. The noise-maker beep is synthesized.
- The bazaar notice board does not offer the camp yet.
- Tried with three copies on one PC, not with a second PC or the real server. Frame times were not measured.

## Art
`art/camp_raid_things.py` makes the props (`zones/camp/models/thing_*.glb`), `art/camp_truck.py` the army truck
(`army_truck.glb`, kind `army_truck` in `vehicles/`). Both run with `blender -b --factory-startup -P`, then import.

## Check
`godot --headless --path games/island -s tests/camp_test.gd -- part=guards` (also `friends`, `raiders`): about a
minute each, side by side, ports 24547 to 24549; without `part=` all run one after another. Also `match_test` (shared
bot code) and `vehicle_test`.

## Sounds that would help
A noise-maker beep, the barrier or gate moving, cloth for putting on a uniform.
