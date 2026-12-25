# Island life: vehicles, villagers, things that react

All checks are `tests/life_test.gd` (`-- vehicles`, `villagers`, `things`, or `ride host`/`ride join` and `folk host`/`folk join` for copies side by side, ports 25200 up).

## Vehicles
- Helicopter: hold Space to lift off; the HUD names the real keys. Passenger seats, parachutes with a key hint, damage and repair.
- Leaving a seat picks dry, free ground; in the air or in water there is a roof fallback.
- A flipped vehicle with nobody in it is turned back from any seat. Lost or sunk vehicles go home after four minutes with nobody near.
- Lamps come on by themselves at night. Car dust, camera shake on bumps.
- Watchers and passengers see smooth motion (samples carry the sender's clock).
- Vehicles no longer collide with players, only with the world and each other.

## Villagers (`life/`)
- 24 people in the bazaar, both villages, the shrine and the port; no children. Their day follows the island clock: work, evening walk, home at night, shelter from rain. Port people go home during a match.
- The use key talks to them; several lines point to relics and activities. They greet aloud, duck at shots and wait for a player in their way.
- The host decides; far ones are animated less often or hidden. About 0.4 ms GPU in the bazaar; CPU cost is small but the measurement was noisy.
- To add one, add a row to `life/people.gd`; the walk grid finds the way.

## Things
Drums, swings, the pagoda bell, switchable lamps, stall food (small healing), water (petals, stones, paper lanterns), the tea stall radio, fireworks at night in the bazaar, a gate, and a cat to pet. All go through `core/interactable.gd`. Positions are in `life/things.gd`.

## Light
`world/daylight.gd` mixes a cool fill into the sky's light after sunset, and dusk has a stronger low sun. Day is unchanged.

## Weak or open
- Villagers have no body: players and bullets pass through them. They talk among themselves only by gestures.
- Paper lanterns already let go are not sent to a friend who joins later. Swings differ slightly in phase between PCs.
- The new sounds are computed (`life/synth.gd`) and nobody has listened to them. The nouka's horn is unchanged.
- After merging, run `tools/build_cover.py` and the planting tool so that plants keep clear of the new things.
