# Handover: where the project stands

Written 25 December 2026. Read this first when you continue the work, then [08-island.md](08-island.md), [09-building-guide.md](09-building-guide.md) and [10-working-on-a-part.md](10-working-on-a-part.md).

## In short

- `games/island` is the game: one Godot 4.8 project with a 2 x 2 km Japan and Bangladesh island for up to 8 friends.
- `main` runs as a real Windows exe. Last check on 25 December, early afternoon: 20 s without script errors, 110 frames a second at 1600x900, spawn view, High, GTX 1660 Ti. Size: 1.14 GB.
- Seven parts are being worked on at the same time, each on its own branch (see "Work in progress").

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
| Exploration: 42 relics, puzzles, journal, lookouts | done; rewards can be worn | `activities/exploration/`, [exploration.md](handover/exploration.md) |
| Hands on all ten guns, clear sights | done | `characters/arms.gd`, `characters/hats.gd`, `weapons/finishes.gd` |
| Lighthouse and shared house with 42 shelves | done | `zones/lighthouse`, `zones/home`, [lighthouse-home.md](handover/lighthouse-home.md) |
| Army camp, the place | done; the view west over the camp is over the drawing budget | `zones/camp`, [camp.md](handover/camp.md) |
| Character voices, sounds for each situation, music | done; nobody has listened yet, some sounds are not connected | `audio/`, [sound.md](handover/sound.md) |
| Camp raid, two modes with guard bots | playable from start to escape by truck or boat; all three test parts pass | `activities/camp/`, [camp_rules.md](handover/camp_rules.md) |
| Sitting, tea stall, notice board, wardrobe, life in the villages | done | `zones/`, [places.md](handover/places.md) |
| Horror night in the mansion and the old school | playable, all parts of `horror_test` pass; three difficulties, two own ghost models, real chests and tools | `activities/horror_*.gd`, `ghost*.gd`, [horror.md](handover/horror.md) |
| Helicopter with parachutes and helipads | flies, tested | `vehicles/helicopter.gd` |
| Menus in one style, network checks with lag | done | `ui/`, `tests/router_test.gd` |
| Speed, first round | done: driving no longer stalls, worst village view from 5,387 to 2,438 draws | `world/zone_merge.gd`, [12-speed.md](12-speed.md) |
| Server without a screen | works on the real server with 6 test players | `tools/server.py`, [04-server.md](04-server.md) |

## Work in progress

Stopped on 25 December at 14:00. Nobody is working now. Everything finished is merged into `main`: camp raid, gunfight and port, small games with hide and seek, living island, horror houses, horror night with the new ghosts, shared rules, and the fix for the freeze when the graphics quality changes.

**Start here: [handover/open-jobs.md](handover/open-jobs.md).** It says for each unfinished job what is begun, what is left and how to check it.

| Unfinished part | Folder in `.claude/worktrees/` | State |
|---|---|---|
| Port arena, third look | `agent-aa8b8a20dc930bef8` | begun, saved, not looked at |
| Bazaar and villages close up | `agent-aa4aaf30064c7b871` | begun (road edges), saved |
| Processor work, second round | `cpu-work` | about half, saved, not tested |
| Second review of the rules | `codex-port` | only reading done |

The other worktrees are merged; `codex-ui` holds 25 uncommitted files of an old job and was left alone.

[handover/logic-review.md](handover/logic-review.md) lists 40 faults found by reading the code. All that broke a game are fixed on `main`. Requests that a cheating friend could send (11, 25 in part, 31 in part) are left as they are on purpose: the game is only for friends.

[handover/cpu.md](handover/cpu.md) lists what still costs processor time; the ones marked "Proposed" are open.

Tests that press F must stand beside the thing first: the host refuses anyone further than 4.3 m away.

To continue a part: go to its folder, look at `git log` and `git status`, `git merge main`, work, commit, then merge the branch into `main`.
After merging a place: run `tools/build_cover.py <godot>`, `tools/place_plants.py`, import, all tests, then `tools/export_game.py <godot>`.

## Next steps, in this order

1. Finish the jobs in [open-jobs.md](handover/open-jobs.md), merge them one after the other, with all tests after each.
   After the last merge (horror) the tests load and horror (front, back, hide, ghost, friend) passed; the exe was built just before it: run `tools/export_game.py` again.
2. Speed, second round, then a clean benchmark (`tools/gpu.py --alone`). Target: 60 or more everywhere on High with a GTX 1660 Ti.
3. Use the size budget (5 to 6 GB installed): sharper textures as an extra step for strong cards, more variety, baked light indoors. Video memory is the real limit.
4. Test with real friends over the internet, with real microphones.

## Known faults

- The hunt was tested with four copies on one PC, never with real people. No test with two PCs, a real router or microphones yet.
- `nature/plant_field.gd` gives an engine warning in `_sort`. The Bangladeshi street needs about 3,500 draw calls and the bazaar 3,080; the target is under 2,500.
- A relic found on a server without a screen is lost when that server stops.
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
- Commits stay local. Nothing is pushed or published. The owner allowed tests on the server: own folder, at most 3 cores and 8 GB. Other services and the firewall stay as they are.
- Server addresses, passwords and keys never go in the repo. The key for the sound service is kept in the user profile, outside the repo. The budget is 9,500 of 10,000 credits, about 9,390 used: one try for each sound, no repeats (`tools/fetch_sounds.py`). It is allowed for small sounds.
- Only CC0 assets from outside. Exceptions and open questions: [../assets_src/SOURCES.md](../assets_src/SOURCES.md).
- No names of tools, assistants or co-authors in code, docs or commits.
- Simple English on screen and in docs. Clean code, no unused files.
