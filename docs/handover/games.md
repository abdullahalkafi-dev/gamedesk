# Small games: fishing, races, football, ludo, hide and seek

Code in `games/island/activities/games/`. Each game is an `Activity` (through `mini_game.gd`) with the same title as on the notice board. The host decides, late joiners get the state, Esc or walking away stops, and guns come back.

## Works

| Game | Where (x, z) | How |
|---|---|---|
| Fishing | rod stands at the bazaar jetty (80, 43) and two village ponds (-395, 428), (-244, 548) | F takes a rod, hold left mouse to cast, click when the float dips, reel without breaking the line. 12 fish. |
| Car race | start board (62, 31), port road to the port and back | F on the board joins, F again starts. 8 gates, R goes back to the last one. |
| Boat race | start board (68, 55), main river down and back | The same with motor boats, 10 gates. |
| Football | village field, centre (-228, 422) | F on the board. Left mouse kicks, right mouse passes, Q or E curls, R dives as keeper. First to 5. |
| Ludo | bazaar ludo table | Sitting on its two seats joins. Left mouse rolls and moves, 1 to 4 or wheel picks a token, V changes the view, 30 s a turn. |
| Hide and seek | a board in the Bangladeshi village (-308, 488) and one in the Japanese village (-300, -376) | F joins. 40 s to hide, the seeker sees nothing. Keys 1 to 4 turn a hider into a pot, crate, basket or lantern, 5 back; left mouse locks. Touch catches, found ones seek too. 3 rounds. |

- With fewer than three people a race gets computer rivals; with one person hide and seek gets computer hiders.
- Races help the last a little and show a wrong-way warning. Racers do not collide with each other.
- Goals have moving nets, ropes keep the ball in, and a goal gets whistle, cheer and confetti.
- Lamps at the games light up at night.
- Best results are kept on the host in `user://games_records.cfg` and shown under "Records" on the notice board.

## Changes outside `activities/games/`

- `core/main.tscn`: node `Games`.
- `vehicles/vehicle.gd`: `held`, `put_driver()`, `put_back()`, `boost` (push factor) and `pilot` (a computer driver).
- `vehicles/car.gd`, `vehicles/boat.gd`: the push is multiplied by `boost`.
- `zones/bazaar/notice_panel.gd`: six new lines and the records view.
- `tests/places_test.gd`: the board lists eleven lines.
- New sounds in `audio/games/`, made by `tools/make_game_sounds.py`.
- Physics layer 64 is used for walls only the football meets.
- No change to `world/layout.json`.

## Weak

- Fish strength, bite times, rival speeds and hide-and-seek times were tuned with scripts only, not by people.
- Kick, cast and reel poses move hands and feet to targets; they are not animation clips.
- The keeper dive tilts the whole figure.
- Race vehicles are kept for their racers only once `player.release_seat()` and `vehicle.reserved_for` are in the shared scripts; the races already call both.
- Race boats cannot be painted, so computer boats look like the players' boats.
- Ludo draws a thick board over the pieces that belong to the table model.
- A player who joins late may print one "node not found" line while the players appear.
- The games were not tried over the internet, only with three copies on one PC.

## Commands (in games/island)

- `godot --headless --path . -s tests/games_test.gd -- fishing` (also `fights`, `race`, `boat`, `lapcar`, `lapboat`, `football`, `hide`, `ludo`; they run side by side)
- Three copies at the same time: the same with `-- host`, `-- join` and `-- late`; add `port=<n>` if the port is taken.
