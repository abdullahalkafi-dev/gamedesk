# Handover: where the project stands

Written 25 December 2026. Read this first when you continue the work, then [08-island.md](08-island.md), [09-building-guide.md](09-building-guide.md) and [10-working-on-a-part.md](10-working-on-a-part.md).

## In short

- `games/island` is the game: one Godot 4.8 project with a 2 x 2 km Japan and Bangladesh island for up to 8 friends.
- `main` runs as a real Windows exe. Last check: 25 s without script errors, 75 frames a second at 1600x900 while seven workers used the PC (95 before on a quiet PC), spawn view, High, GTX 1660 Ti. Size: 1.11 GB.
- Seven parts are being built at the same time, each on its own branch with its own note (see "Work in progress").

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
| Camp raid, two modes with guard bots | playable; its test is not stable yet | `activities/camp/`, [camp_rules.md](handover/camp_rules.md) |
| Sitting, tea stall, notice board, wardrobe, life in the villages | done | `zones/`, [places.md](handover/places.md) |
| Speed, first round | done: driving no longer stalls, worst village view from 5,387 to 2,438 draws | `world/zone_merge.gd`, [12-speed.md](12-speed.md) |
| Server without a screen | works on the real server with 6 test players | `tools/server.py`, [04-server.md](04-server.md) |

## Work in progress

Started again on 25 December at 08:15, nine parts at the same time; the finished ones are merged and moved to the table above. Each has its own folder and branch, and commits there often. Not merged into `main` yet. Run `git worktree list` for the folders; the branch has the same name with `worktree-` in front.

| Part | Folder | Starts from | Note |
|---|---|---|---|
| Camp raid: stable test, exits with vehicles, better props, balance | `agent-a56cadcf397cf4450` | `main` | [camp_rules.md](handover/camp_rules.md) |
| Speed, second round: camp views, Low memory, loading picture, people far away | `agent-ab48f20e7c165fb7d` | `main` | [12-speed.md](12-speed.md) |
| People, second round: hair under hats, hands, clothes, falls | `agent-a35714b433072b46f` | `main` | [people.md](handover/people.md) |
| Small games: football, race, fishing, board game | `agent-a7e0633d17fddcb6b` | `main` | [places.md](handover/places.md) |
| Horror night | `agent-a54907db74c22c97d` | `worktree-agent-afc385d2825052c5b` | [horror.md](handover/horror.md) |
| Menus and network tests | `agent-aa8b8a20dc930bef8` | `main` | "Known faults" below |
| Helicopter with parachutes and helipads | `agent-aa4aaf30064c7b871` | `main` | [10-working-on-a-part.md](10-working-on-a-part.md) |

To continue a part: go to its folder, look at `git log` and `git status`, `git merge main`, work, commit, then merge the branch into `main`.
After merging a place: run `tools/build_cover.py <godot>`, `tools/place_plants.py`, import, all tests, then `tools/export_game.py <godot>`.

## Next steps, in this order

1. Look at the character menu with the new people, and check how they hold guns seen from outside.
2. Finish and merge the camp place, then write `activities/camp_raid.gd`. The rules are in [11-activities.md](11-activities.md). `Bot.match_` is typed `PortMatch`: make a small shared base for it, and add patrol, suspicion and alarm.
3. Finish the horror night, then exploration.
4. Finish the speed work and run a clean benchmark (`tools/gpu.py --alone`). Target: 60 or more everywhere on High with a GTX 1660 Ti.
5. Wearable rewards from the exploration.
6. Connect what exists but does nothing yet: `NoticeBoard` and `Wardrobe` in the bazaar, `TeaStall` in the village, sitting on benches.
7. Use the size budget (5 to 6 GB installed): sharper textures as an extra step for strong cards, more plant and house variety, better sounds, baked light indoors. Video memory is the real limit, so keep mip levels per preset.
8. Test with real friends over the internet. Test players already played on the real server, see [04-server.md](04-server.md).

## Known faults

- `tests/ui_test.gd` does not pass reliably in a window. Last run: 4 failures at two of three window sizes, after "Character" is opened from the pause menu ("Esc returned to pause", "button missing: Resume"). The cause is not found; it may only be timing on a busy PC.
- The hunt was tested with one PC only, not with several copies. Doors between two PCs are untested.
- `nature/plant_field.gd` gives an engine warning in `_sort`. Looking west over the camp needs about 4,900 draw calls; the target is under 2,500.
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
