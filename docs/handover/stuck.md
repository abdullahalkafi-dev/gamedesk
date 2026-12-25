# Nobody stays stuck, and F does what it says

## How it works
- `player/unstuck.gd`: after 3 s of walking keys without getting anywhere it offers "Hold P to get free" (also
  "Get free" in the pause menu). It goes back to a place the player walked over, else to a free spot with no wall in
  between, else (outside activities) to a start of the island. A teleport empties the list, so it never leads out of
  an activity. 20 s between jumps, the host agrees to each.
- `player/player_motion.gd`: no falling below the ground or off the island's edge, jumping works when jammed between
  two steep faces, swimmers reach banks and jetties up to 1.4 m above the water.
- F (`core/interactable.gd`, `player/player.gd`): middle of the view first, then the nearest; nothing through walls.
  A refusal says why. `keep_clear(shapes)` keeps a door from closing on a person.

## Checks
```
"$G" --headless --path games/island -s tests/stuck_test.gd -- part=bazaar,japan      # no part= runs all, long
"$G" --headless --path games/island -s tests/places_test.gd -- things 0/3            # also 1/3 and 2/3
```
`stuck_test` moves the real body from every spot of a place and lists the pockets it cannot leave; `free` and `flow`
check Get free, Esc, death and leaving. Run it again after a place or its solid things changed. At most 3 copies,
a part takes up to 3 minutes. `places_test -- things` tries every thing that F can use (about 9 minutes a third).

## Not covered
- Cars and boats (the search ignores them), things that are hidden or locked until an activity runs.
- Horror locked doors give no line, F just shows nothing there.
- Sloping jumps from a sprint and lying down under things are not searched.
