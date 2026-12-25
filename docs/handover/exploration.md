# Handover: exploration

## Works
- 42 relic models (`art/relics*.py`), one shared atlas; `Relics.make(id)`.
- `activities/exploration/`: one `Exploration` node in `world/island.tscn`. The host decides finds, puzzles and lookouts, saves them in `user://island_save.json` and shares them, late joiners too.
- 42 hiding places (`spots.gd`): clue trails, shrine bells, water pots, teahouse lamps, two gongs, two spyglasses, three dives, four night relics (night stones move the shared clock), two locks (diary opens letter, key opens chest).
- Lookouts clear the map: shrine hill, two summits, three wooden watch towers.
- Journal (J): finds, clues, progress, rewards, a relic to turn in the hand. Map: fog and find marks.
- Shared house: relic number n of `Relics.ITEMS` stands on `Shelves/Shelf_n` of any place, scaled to 0.34 m.
- Rewards: `Exploration.current.unlocked(id)` and `.rewards`; names in `ExplorationSpots.REWARD_NAMES`.

## Weak or missing
- Rewards are only listed: hats, clothes colours and gun skins do not use them yet.
- The shelves were tested with made-up markers, not with the real house.
- Night relics at the mansion and the forest are very dark without the torch.
- No hiding place is inside the camp, school, lighthouse or home zones. After those are merged, or after `place_plants`, run the test again and look for plants over the relics.
- Puzzle props and towers are simple shapes. Draw calls and GPU time were not measured.
- Puzzle progress of a half-done order and lamp positions are not saved.

## Commands (from games/island)
- Test (starts a second copy as a friend, uses port 24733): `<godot> --headless --path . -s tests/exploration_test.gd`
- Models: `python art/relics_tex.py`, then `blender -b --factory-startup -P art/relics.py [-- name ...]`, then import.
