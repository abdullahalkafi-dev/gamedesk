# Small games: fishing, races, football, ludo

Code in `games/island/activities/games/`. Each game is an `Activity` (through `mini_game.gd`) with the same title as on the notice board. The host decides, late joiners get the state, Esc or walking away stops, and guns come back.

## Works

| Game | Where (x, z) | How |
|---|---|---|
| Fishing | rod stands at the bazaar jetty (80, 43) and two village ponds (-395, 428), (-244, 548) | F takes a rod, hold left mouse to cast, click when the float dips, reel without breaking the line. 12 fish. |
| Car race | start board (62, 31), port road to the port and back | F on the board joins, F again starts. Everybody gets a coupe. 8 gates, R goes back to the last one. |
| Boat race | start board (68, 55), main river down and back | The same with motor boats, 10 gates. |
| Football | village field between the goal posts, centre (-228, 422) | F on the board. Left mouse kicks, right mouse passes, running into the ball dribbles. First to 5. |
| Ludo | bazaar ludo table | Sitting on its two seats joins. Left mouse rolls and moves, 1 to 4 or wheel picks a token, V changes the view, 30 s a turn. |

Best results are kept on the host in `user://games_records.cfg` and shown under "Records" on the notice board.

## Changes outside `activities/games/`

- `core/main.tscn`: node `Games`.
- `vehicles/vehicle.gd`: `held`, `put_driver()`, `put_back()` for the races.
- `zones/bazaar/notice_panel.gd`: five new lines and the records view.
- `tests/places_test.gd`: the board lists ten lines.
- No change to `world/layout.json`: football uses the flat field that was already there.

## Weak

- Sounds are reused (splash, thud, bell); there is no reel or whistle sound of its own.
- The fish list, the race courses and the strength of the fish are not tuned by real play.
- Football has no goal nets and no walls; a lost ball is put back after a second.
- Ludo draws a thick board over the pieces that belong to the table model.
- A kick and the rod use only hand and foot targets, not real animation clips.
- A player who joins late may print one "node not found" line while the players appear.
- The games were not tried over the internet, only with three copies on one PC.

## Commands (in games/island)

- `godot --headless --path . -s tests/games_test.gd -- fishing` (also `race`, `boat`, `football`, `ludo`; they run side by side)
- Three copies at the same time: the same with `-- host`, `-- join` and `-- late`.
