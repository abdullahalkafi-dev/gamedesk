# Camp raid: the rules

Design: "Camp raid" in `docs/11-activities.md`. The place itself: `camp.md`. Code: `games/island/activities/camp/`; the
shared part of matches with bots is `activities/bot_match.gd` (the port match uses it too).

## Works
- Board at the camp gate: mode, side, difficulty. Guards: 6, 8 or 10, two more for each extra friend, at most 16.
- Guards: rounds and posts; sight by distance, light, stance and uniform; steps, shots and noise makers; calm,
  suspicious, searching, fighting; a run to the alarm point (radio after 30 s if it cannot be reached); repairs.
- Friends against guards: alarm, files, radar, escape by boat or truck place; help a fallen friend up.
- Raiders against guards, 2v2 to 4v4 with bots: 5 secrets in 8 places, 3 out win, crackle, two rounds, sides change.
- Medkits only, map computer, power and fence cutting, noise makers (K), uniforms, silenced raider guns.
- Guard voices, camp sounds, stealth and fight music. The host decides everything, also a host without a player.

## Weak or not done
- Boats and trucks are not spawned at the exit markers: the exits are only places with a marker on screen.
- The bazaar notice board does not offer the camp yet.
- Uniforms, medkits, computer and noise maker are simple box models. The noise-maker beep is synthesized.
- The awareness ring can cross the "F" prompt in the middle of the screen.
- Not tried with a second PC or on the real server. Frame times during a raid were not measured.

## Check
`godot --headless --path games/island -s tests/camp_test.gd` (hosts on port 24547). Also `match_test`, because
of the shared bot code.

## Sounds that would help
A noise-maker beep, the barrier or gate moving, cloth for putting on a uniform.
