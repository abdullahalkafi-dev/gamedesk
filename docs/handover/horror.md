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
  A way that goes to and fro on a stair is given up. With nobody near for a minute she walks to that part of the house
  (not to the exact place, and she still has to see or hear).
- Two frights a night out of six (`horror_moments.gd`): lamps out, knocking, steps above, a figure far ahead, a door
  falling shut, the music box. None hurts or blocks.
- Look: each ghost has her own body on the player skeleton (`art/ghost.py` to `activities/horror_models/`): sunken
  black eyes, veins and cracked skin, long fingers, thousands of hair strands, torn cloth. Onryo in a long white robe,
  Nishi in an old white sari with a red border over her head. Her head hangs and jerks, and slowly she walks in stops
  and starts. In a capture the mouth opens far too wide and the hair flies off the face.
- Chests, cabinets, crowbar, bolt cutter, ring of keys, fuse, planks, chains, padlock and fuse box are models
  (`art/horror_things.py`).
- Capture: her face for a moment, black, waking by the gate facing the house. No blood.
- HUD: a small calm panel (things home, time, what to do, battery, tool, salt, lives; the back gate once a tool is
  found), one hint at the foot of the screen (torch, salt, "she is hunting"), a red edge that beats when she is near.
  Messages stand low and go after 7 s at most; no compass, key bar or health bar in a night (`Hud.bare`).
- A catch shows a card: why (heard, seen, torch, gasp, found, the calling voice, a friend's hand) and what now. The
  results say why the night ended. F prompts say what a thing does. Spirits and results offer nothing to use.
- Things hidden from a ghost's own screen (`Interactable.offered`) stay usable for the friends, whoever hosts.
- Difficulty (`HorrorRules.LEVELS`): her pace, hearing, quiet start, how long she hunts, extra chances, breath, battery.
- Own view: the arm with the torch (`GunArms.hold_thing`) with a faint glow so that it is seen, own body as shadow
  only. Others hold the torch in their hand.
- Ghosts have three levels: near about 110 000 triangles, from 7 m about 23 000, from 17 m about 6 000 with a few
  broad strands of hair, so that it does not shimmer.
- The mansion has a dim pool of moonlight at each `Lamp_` marker (ember in the cellar) and 23 hiding places.

## Files
`activities/horror_night.gd` (host rules), `horror_rules.gd` (all numbers and the layout of a night), `horror_things.gd`,
`horror_mood.gd` (own screen: dark, lights, sounds, capture), `horror_moments.gd`, `ghost_mind.gd`, `ghost.gd` with
`ghost_skin|hair|cloth.gdshader`, `ghost_weakness.gd`, `ui/horror_hud.gd`, `art/ghost.py`, `art/horror_things.py`.
After changing a model script, run it with Blender (`-b --factory-startup -P`) and import again.

## Checks
G = the Godot console exe. Each command takes about a minute or less; different parts may run side by side.

    G --headless --path games/island -s tests/horror_test.gd -- part=front|back|hide|ghost|weak|friend|review [house=school]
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
- Cloth and hair only sway, they are not simulated, and robe and sari pass through the legs in a wide stride.
- The hand with the torch is lit strongly by the beam that starts beside it.
- Frame time in a night with her and four torches, 1080p High, GTX 1660 Ti, at every patrol point: school mean 9 ms
  (worst 12), mansion 10 ms (worst 13).
