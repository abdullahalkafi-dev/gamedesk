# Horror night: handover

The rules and the ghost. The two houses are described in [horror-houses.md](horror-houses.md); the rules of play are in
[../11-activities.md](../11-activities.md).

## Works
- Board at each gate: the house hunts you, one of you is the ghost, I will be the ghost, difficulty, how to play (two
  pages with the real key names). Countdown 20 s, night 15 min (a friend as ghost: 6 to 20 min by house and number),
  results 15 s, then back to the gate. 1 to 8 players. Leaving: pause menu or disconnect; what was carried stays in the
  house. A late friend is told to wait for dawn.
- Locks, tools, chests and drawers, both ways out, batteries, salt or nails, bell, holy ground, extra chances for one or
  two friends, spirits, incense, hiding with the breath game, "F: come out" whichever way one looks.
- Computer ghost (`ghost_mind.gd`): patrols nearby places, listens (head turns), goes to sounds, opens hiding places
  (rattles first; a quiet hider is not seen), hunts after 1.8 s of silence, loses, searches, goes back. She sees
  somebody go into a cupboard only if she is hunting them and can see them. Onryo: sight and torch light, rough hearing,
  crawls on ceilings. Nishi: sharp ears, poor sight, searches three places, calls names. Floors muffle sound. She opens
  shut doors (heard), never locked ones, and never waits in a doorway. After a catch she is far from the start.
- Two frights a night out of six (`horror_moments.gd`): lamps out, knocking, steps above, a figure far ahead, a door
  falling shut, the music box. None hurts or blocks.
- Capture: her face for a moment, black, waking by the gate facing the house. No blood.
- HUD: what to do next, things home, time, battery, back gate, hands, salt, chances; a red edge that beats when she is near.
- Difficulty (`HorrorRules.LEVELS`): her pace, hearing, quiet start, how long she hunts, extra chances, breath, battery.
- Own view: the arm with the torch (`GunArms.hold_thing`), own body as shadow only. Others hold the torch in their hand.

## Files
`activities/horror_night.gd` (host rules), `horror_rules.gd` (all numbers and the layout of a night), `horror_things.gd`,
`horror_mood.gd` (own screen: dark, lights, sounds, capture), `horror_moments.gd`, `ghost_mind.gd`, `ghost.gd`,
`ghost_weakness.gd`, `ui/horror_hud.gd`.

## Checks
G = the Godot console exe. Each command takes about a minute or less; different parts may run side by side.

    G --headless --path games/island -s tests/horror_test.gd -- part=front|back|hide|ghost|weak|friend [house=school]
    G ... -s tests/horror_test.gd -- part=host   beside part=join      (port 24631)
    G ... -s tests/horror_test.gd -- part=server beside part=guest     (port 24632)
    G ... -s tests/horror_nights.gd -- house=school|mansion part=house|friend|haunt
    G ... -s tests/horror_nights.gd -- part=host, part=first, part=second      (three copies on the LAN address, port 24633)
    G ... -s tests/horror_balance.gd [-- level=calm|nightmare]

The made-up friends have no PC, so "unknown peer ID" errors are expected. `horror_nights.gd` runs four times as fast as
play; its haunt is random, so a fright or a mood may be missed now and then.

## Balance
The model covers a friend as the ghost only. The computer ghost's numbers were not measured with real players.

## Weak or open
- No real friends have played it; the sounds have not been judged by ear.
- The mansion has few hiding places, far apart, so she seldom has one to search there.
- The chests, tools and locks are simple box shapes.
- The torch in the own hand is dark and easy to miss; her face in the capture is mostly hair.
- Not measured: GPU time in the house during a night.
