# Menus and network

## Works
- One style for all screens: `ui/theme.tres`, `ui/widgets.gd` (controls, menu sounds, keyboard focus), `ui/motif.gd` (stitch and blossoms).
- Character screen: large figure, face close-up, drag to turn, every choice visible without scrolling.
- Four copies on one PC agree on: walking, voice, chat, doors, barrels, car seats and driving, clock and rain,
  port match with bots, Island Hunt with ghosts, late joiners, leaving, a lost connection, the host leaving.
- A host without a player: two friends start a match and a hunt.
- Bad connection (60 ms each way, up to 20 ms uneven, 3 % lost): others walk evenly.
- Router port opening (UPnP) while hosting, with plain messages. Tried only with a pretend router.

## Host upload to each friend
Measured with 3 players: standing 5 kB/s, walking 9, three talking 27, one car 12, six bots 10.
Estimate for 8: 35 kB/s walking with two talking, about 60 with four cars driven, about 75 if all seven talk at once.

## Commands
```
"$G" --headless --path games/island -s tests/net_test.gd            # -- lag, or -- server
"$G" --headless --path games/island -s tests/router_test.gd
.venv/Scripts/python tools/gpu.py -- "$G" --path games/island -s tests/ui_test.gd -- out=<folder>
```

## In the game
- Every word on screen stands on the `HudPlate` of `ui/theme.tres` (`ui/hud_card.gd`), with drawn key caps and mouse buttons (`ui/hud_key.gd`).
- F prompt (`ui/hud_prompt.gd`): key, verb, thing, a gold mark on the thing; grey with a reason for a taken seat, or
  for any thing that has a `blocked` text. `Hud.hold(action, words, amount)` shows a filling ring for held keys.
- Frame rate and ping (`ui/hud_perf.gd`), following the "Show FPS" setting.
- Health, stance and breath only when they matter (`ui/hud_state.gd`).
- Three or four keys for the situation (`ui/hud_keys.gd`, list `KEYS`: a new key is one line): the first 3 minutes,
  15 s after a change, 30 s after the key page. Hidden in a helicopter (it lists its own) and when `Hud.bare`.
- First evening tips (`ui/hints.gd`): one at a time, saved per player, Backspace skips, never in an activity. Tips for
  horror night, port match and car race put a gold mark on the compass.
- Tried only alone on one PC: the ping beside the frame rate has not been seen with a friend.

## Weak or open
- Not tried: two real PCs, a real router, real microphones, sound of the menus by ear.
- The walking check in `net_test.gd` can fail on a busy PC when a copy stops for a moment; run it again.
- `net_test.gd` prints engine lines about static strings and leaked pages when the host copy ends.
- Hits are decided on the shooter's PC, so somebody just behind cover can still be hit for about a quarter second.
- Vehicles of others still use the time of arrival, not the driver's clock, so they can wobble on a bad line.
- The match and hunt panels got the new colours through the theme but no pictures of their own.
