# Architecture

```
Friend's PC                              VPS (Docker)
+--------------------------+
| Launcher (Tauri)         |--HTTPS/WSS--> Platform API + SQLite
|  friends, party, updates |                 | starts / stops
|  voice stays connected --|--WebRTC/UDP--> LiveKit (voice)
|      | starts game       |                 v
|      v                   |
| Game (Godot client)      |--UDP--------> Match server (Godot, no graphics)
+--------------------------+
```

Voice lives in the launcher, so it keeps running when you change games.

## Folders

```
apps/launcher/        Tauri desktop app
apps/platform-api/    accounts, friends, parties, rooms
games/tdm/            first game: client and server in one Godot project
assets_src/           original assets and their licences
tools/                scripts that download and prepare assets
packages/game-sdk/    shared by all games: login token, party, voice status, settings
infra/                Docker files and deploy scripts
docs/                 this documentation
```

## Adding a game

Each game is a folder in `games/` with a `game.json` (id, version, player count, server command). The launcher reads the list from the API. A new game gets friends, party, voice and updates through `game-sdk`, with no launcher changes.

## Joining a match

1. Leader invites friends; everyone presses Ready.
2. Leader presses Start. The API starts a match server and gets its port.
3. Each launcher receives the address and a one-time ticket, then opens the game.
4. The server checks the ticket and puts the player in a team.
5. After a disconnect, the slot is held for 60 seconds.

A friend can also join mid-match from the friends list if a slot is open. A bot leaves to make room.

## Latency plan

Measured ping to the server is 39 ms.

| Problem | Solution | Result |
|---|---|---|
| Own movement feels late | Client prediction | Instant |
| Own shots feel late | Flash, sound and recoil play locally | Instant |
| Enemies look jumpy | Interpolation, about 33 ms | Smooth |
| "I hit him but it missed" | Server rewinds to what the shooter saw (200 ms limit) | Fair hits |
| Hit confirmation | 39 ms ping + up to 17 ms server tick | About 40-60 ms |

- Server runs at 60 ticks per second.
- Movement is sent often and can be lost; kills and score are sent reliably.
- Hit confirmation time is calculated, not measured. Phase 1 measures it.

## Voice

- Party channel by default. In a match: team channel, with an option to talk to everyone.
- Push-to-talk works while the game is in focus.
- The launcher tells the game who is speaking, so the HUD can show it.

## Code rules

- One system per file (movement, camera, weapon, health, match).
- Weapon and match values live in data files, not code.
- The same movement code runs on client and server.
- Automated tests for damage, scoring and party rules. A bot match runs before each release.
- No unused code, and no "maybe later" features.
