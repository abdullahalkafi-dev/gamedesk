# GameDesk

A private, non-commercial Windows game for a small group of friends: one shared 2 x 2 km island, half Japan and half Bangladesh, for up to 8 players with built-in voice.

**What you can do there:** a horror night in an old school or a mansion, a team match in the river port, Island Hunt, car races, a camp raid, hide and seek, 42 hidden relics, more than 60 cars, boats and helicopters.

- **State:** playable. What is done and what comes next: [docs/HANDOVER.md](docs/HANDOVER.md)
- **How to play:** [docs/HOW-TO-PLAY.txt](docs/HOW-TO-PLAY.txt)
- **All documents:** [docs/INDEX.md](docs/INDEX.md)
- **Changes:** [CHANGELOG.md](CHANGELOG.md)

## Folders

| Folder | What is in it |
|---|---|
| `games/island` | The game, a Godot 4.8 project |
| `games/island/core`, `ui`, `player`, `characters` | Start, network, settings, menus, walking, people |
| `games/island/world`, `nature`, `zones` | Ground, roads, plants, and one folder for each place |
| `games/island/activities` | The rules of each game: horror, match, hunt, camp, races, relics |
| `games/island/vehicles`, `weapons`, `gear`, `audio`, `life` | Cars and boats, guns, things to carry, sound, villagers |
| `games/island/art` | Blender scripts that make the models |
| `games/island/tests` | Tests, each started from the command line |
| `games/tdm` | The first graphics test, kept for its models |
| `assets_src` | Raw textures, people and sounds, with their sources |
| `tools` | Build the ground, plants, sounds, the exe and the server |
| `docs` | Plans, guides, handover notes, detailed changes |

## Start it from the source

Needs Godot 4.8, and Python 3 for the tools. Blender 5.3 only to change models.

```
godot --path games/island --import          the first time, takes some minutes
godot --path games/island                   play
godot --headless --path games/island -s tests/load_test.gd
python tools/export_game.py <godot>         makes games/island/build/GameDesk-Island
```

- **Together:** one friend chooses "Host for friends", the others enter that address. For an own server see [docs/04-server.md](docs/04-server.md).
- The ready game is not in git, and neither is the address of the server.

## Whose work is in it

Every asset with its source and licence: [assets_src/SOURCES.md](assets_src/SOURCES.md). Guns and cars were supplied for private use only.
