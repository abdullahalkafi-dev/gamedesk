# Handover: where the project stands

Written 25 December 2026. Read this first when you continue the work, then [08-island.md](08-island.md), [09-building-guide.md](09-building-guide.md) and [10-working-on-a-part.md](10-working-on-a-part.md).

## In short

- `games/island` is the game: one Godot 4.8 project with a 2 x 2 km Japan and Bangladesh island for up to 8 friends.
- `main` runs as a real Windows exe. Last check: 25 s without script errors, 95 frames a second at 1600x900, spawn view, High, GTX 1660 Ti. Size: 1.06 GB.
- Four parts were stopped half way. Each sits **committed on its own branch, not merged**, with its own note (see "Unfinished parts").
- The rules of the army camp are designed but not written.

## Done and on `main`

| Part | State | Where |
|---|---|---|
| Terrain, rivers, sea, waterfall, roads | done | `world/`, `tools/build_terrain.py`, `world/layout.json` |
| Plants, sakura, grass from the cover map | done, clean speed measurement still open | `nature/`, `world/planting.gd`, `tools/build_cover.py`, `tools/place_plants.py` |
| Day and night clock, showers, area sounds | done, same for everybody | `world/clock.gd`, `world/daylight.gd` |
| Bazaar, Bangladeshi village | done | `zones/bazaar`, `zones/bangla` |
| Japanese village, shrine, pagoda, hot spring | done | `zones/japan`, `shrine`, `pagoda`, `onsen` |
| River port and team deathmatch with bots | playable | `zones/port`, `activities/port_match.gd`, `activities/bot.gd` |
| Island Hunt (everybody against everybody, ghosts) | playable | `activities/hunt/` |
| Mansion | first version | `zones/mansion` |
| Guns, sights, grenades, barrels, shooting range | done | `weapons/`, `gear/` |
| Cars, truck, boats, rickshaw | done | `vehicles/` |
| Walking, running, swimming, climbing steps, two cameras | done | `player/` |
| People, gestures, clothes | done: six faces and four hair styles for each sex. Weak: about 33k triangles each, pale skin too bright in full sun | `characters/` |
| Network for 8, voice, chat, map, compass, menus | done; voice to be tried with real microphones | `core/net.gd`, `audio/voice.gd`, `ui/` |
| 42 relics | table and first models only | `activities/relics/` |

## Unfinished parts

Run `git worktree list` to see the full path of each folder. The branch has the same name with `worktree-` in front.

| Part | State | Folder | Note |
|---|---|---|---|
| First-person arms | not started; the people of this branch are merged | `agent-a7c0e804b50fb47f9` | [handover/people.md](handover/people.md) |
| Army camp, the place itself | all models built; the game scripts never ran, no navigation, no pictures yet | `agent-a64d9165ca532c306` | [handover/camp.md](handover/camp.md) |
| Horror night, old school, mansion finishing | school, ghosts, rules, HUD and sounds written; never played, no test | `agent-afc385d2825052c5b` | [handover/horror.md](handover/horror.md) |
| Relic models, exploration, towers, lighthouse, shared house | all 42 relic models rebuilt; the rest not started | `agent-acaedabe9d99ab8f2` | [handover/exploration.md](handover/exploration.md) |
| Speed: benchmark, threaded plants, draw calls | benchmark and threaded plants work, tests pass; short stops while moving not solved | `agent-a47472d867906c070` | [handover/speed.md](handover/speed.md) |

To continue a part: go to its folder, `git merge main`, read its note, work, commit, then merge the branch into `main`.
After merging a place: run `tools/build_cover.py <godot>`, `tools/place_plants.py`, import, all tests, then `tools/export_game.py <godot>`.

## Next steps, in this order

1. Look at the character menu with the new people, and check how they hold guns seen from outside.
2. Finish and merge the camp place, then write `activities/camp_raid.gd`. The rules are in [11-activities.md](11-activities.md). `Bot.match_` is typed `PortMatch`: make a small shared base for it, and add patrol, suspicion and alarm.
3. Finish the horror night, then exploration.
4. Finish the speed work and run a clean benchmark (`tools/gpu.py --alone`). Target: 60 or more everywhere on High with a GTX 1660 Ti.
5. First-person arms that hold the gun. Now the gun floats.
6. Connect what exists but does nothing yet: `NoticeBoard` and `Wardrobe` in the bazaar, `TeaStall` in the village, sitting on benches.
7. Use the size budget (5 to 6 GB installed): sharper textures as an extra step for strong cards, more plant and house variety, better sounds, baked light indoors. Video memory is the real limit, so keep mip levels per preset.
8. Test with real friends over the internet. Nothing has been put on the server yet.

## Known faults

- `tests/ui_test.gd` does not pass reliably in a window. Last run: 4 failures at two of three window sizes, after "Character" is opened from the pause menu ("Esc returned to pause", "button missing: Resume"). The cause is not found; it may only be timing on a busy PC.
- The hunt was tested with one PC only, not with several copies. Doors between two PCs are untested.
- `nature/plant_field.gd` gives an engine warning in `_sort`. One view in the Bangladeshi village needs 5,307 draw calls; the target is under 2,500.
- Port: team names run over their panels, the warehouse roof is invisible from below, the floor is too dark and wet.
- Villages are too bright at night, some rooms too dim. The motor boat needs a better parking place. No explosive barrels stand in the port yet.
- The shader global `player_pos` for grass that bends is not set.
- The old build scripts write one harmless message about resources "still in use at exit".

## Commands

```
G="C:/Users/<you>/AppData/Local/Programs/Godot/Godot_v4.8-stable_win64_console.exe"
.venv/Scripts/python tools/gpu.py -- "$G" --path games/island --import
"$G" --headless --path games/island -s tests/load_test.gd        # also match, hunt, world, walk, vehicle
.venv/Scripts/python tools/gpu.py -- "$G" --path games/island -s tests/ui_test.gd
.venv/Scripts/python tools/export_game.py "$G" 25                # builds the exe, runs it, reads its log
games/island/build/GameDesk-Island/GameDesk-Island.exe           # play; add -- --alone to skip the menu
```

A good test in the editor program is not enough: the release engine is stricter. `Class.new` passed as a function without a lambda broke it once. Always run `export_game.py`.

## Decisions of the owner that still hold

- Private and non-commercial, for 5 to 8 friends. Graphics come first, but it must stay fast. High quality for strong cards, a Low level for a PC without a card.
- Commits stay local. Nothing is pushed or published. The server is not touched without a clear yes.
- Server addresses, passwords and keys never go in the repo. The key for the sound service is kept in the user profile, outside the repo. The budget is 10,000 credits, 0 used: one try for each sound, no repeats.
- Only CC0 assets from outside. Exceptions and open questions: [../assets_src/SOURCES.md](../assets_src/SOURCES.md).
- No names of tools, assistants or co-authors in code, docs or commits.
- Simple English on screen and in docs. Clean code, no unused files.
