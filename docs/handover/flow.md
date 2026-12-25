# The flow of the game: first evening, activities, network

## How it works
- New player: tips at the bottom (walk, F, map, notice board, F1) until each was done once (`ui/hints.gd`, saved in the
  settings). F1 opens the key page (`ui/help.gd`), also from the pause menu. The map shows every activity place from the
  first day. The notice board says for each activity how to start it. The last address is filled in.
- Leaving: the pause menu offers "Leave ..." for the port arena, the hunt and the camp raid. An activity gives back its
  own things in `quit_member(peer)`; `can_quit` turns the button on. `Activity.tell()` writes to one friend.
- Outside every activity the host lets health come back after 5 quiet seconds (`core/main.gd`).
- Island Hunt: pistol at the start, 10 to 18 guns in gold rings on the roads within 450 m of the centre
  (`activities/hunt/gun_caches.gd`). Circle 1100 m to 60 m between minute 2.5 and 12. A vote is counted again when the
  number of free friends changes. Who gives up is not taken back into that hunt.
- Port arena: `activities/port_bot.gd` falls back behind cover, throws grenades and drops a way that leads nowhere;
  each bot keeps to one of three lanes. Shooting ends the spawn protection. The result names the best player.
- The port navigation was baked again so that it goes round the 10 red barrels. Bake it again when solid things move
  there: the barrels are static bodies, and the old bake ran straight through them.
- Activity texts (`hunt_hud`, `match_hud`) hide while a full screen is open (`Hud.covered()`).

## Checks
```
"$G" --headless --path games/island -s tests/match_test.gd        # also hunt_test.gd
"$G" --headless --path games/island -s tests/net_test.gd -- part=world     # then part=match, part=hunt, server, lag
.venv/Scripts/python tools/gpu.py -- "$G" --path games/island -s tests/ui_test.gd -- out=<folder> size=1280x720
```
The three window sizes and the three network parts take about a minute each. Window sizes may run side by side; the
network parts use one port (25110, 25111 with lag) and four copies, so run them one after another.

## Learned
- The old failure of the menu test (pause menu, Character, Esc) was a click lost to the real cursor between two frames;
  releasing in the same frame fixed it. It passed at all three sizes in every run since.
- Network checks must compare values that all copies read at one moment (say a value, meet, then compare), and a copy
  must not undo the state before the others have looked.
- On a busy PC "a moves evenly" in the world part can fail; run it again.

## Weak or open
- Horror night has no way to give up: it needs `func quit_member(peer)` (as in `_on_left`, plus a place at the gate)
  and `can_quit = true`; the pause menu then offers it.
- Players who sit in a car when an activity moves them are only asked to leave the seat in the port arena.
- Bot grenades and cover were checked by rule, not by playing against them for long. Remote copies do not see a bot
  crouch, so bots do not crouch.
- The hunt's balance (guns, circle) has not been played by real friends.
- Not tried: two real PCs, a real router, real microphones.
