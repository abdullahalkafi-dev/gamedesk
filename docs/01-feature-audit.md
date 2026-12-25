# Feature audit

The original list was written for a public platform with thousands of players. This one is for 5-20 friends, so each item is sorted by whether it makes a match night better.

## Build first (playable match)

- **Movement:** walk, sprint, jump, crouch, prone, slide, vault
- **Camera:** TPP/FPP switch, shoulder aim, ADS, camera collision
- **Guns:** 6 to start: 2 AR, 1 SMG, 1 shotgun, 1 sniper, 1 pistol, plus melee
- **Sights:** iron, red dot, 2x, 4x
- **Shooting:** recoil patterns, spread, head/body/limb damage, hit markers
- **Match:** 1v1 up to 5v5, 40 kills or 10 minutes, respawn with spawn protection
- **HUD:** health, ammo, score, timer, kill feed, minimap, scoreboard, ping
- **One polished map**
- **Bots** to fill uneven teams. With 5-6 players this matters more than most of the list.

## Build second (friends and lobby)

- Accounts by invite code, profile, friends, online status
- Party lobby with 3D characters: invite, kick, ready, cancel, change leader
- Voice rooms: push-to-talk, open mic, mute, volume per friend, speaking indicator in game
- Reconnect to a running match
- Launcher: install, update, play
- Settings: key binds, sensitivity per scope, graphics presets, crosshair

## Build third (depth and fun)

- Outfits, gun skins, emotes
- Frag, smoke and flash grenades
- Killcam, MVP screen, match history, all-time stats between friends
- Lobby shooting range to play in while people join
- Breakable props, explosive barrels, ziplines, jump pads
- Extra modes on the same map: Gun Game, Free For All, Sniper Only, 1v1 Duel
- Maps 2 and 3, more guns, 3x/6x/8x scopes

## Cut

| Cut | Why |
|---|---|
| Skill/region matchmaking, queues | Everyone is a friend on one server. A room list and "balance teams" cover it. |
| Heavy anti-cheat, DDoS service | Server-side checks are enough for invited players. |
| Redis, S3, CDN, microservices | One small service and one database file cover 20 users. |
| Clans, tournaments, trading, workshop | Need a large player base. |
| Seasons, daily/weekly challenges | Constant content work for little gain. |
| Report player, support desk, news | You can just talk to each other. |
| Swimming, macOS and Linux clients | Not needed for TDM; everyone targets Windows. |

## Fair-play rules

- The server decides hits, damage, ammo and score.
- Skins never change damage, speed or hitbox.
- The room host picks TPP only, FPP only, or both, and the server enforces it. TPP can see around corners, so mixed rooms favour TPP.
